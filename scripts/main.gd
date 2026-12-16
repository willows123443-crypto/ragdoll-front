extends Node3D
# Sets up the scene, runs the simulation tick, and handles game setup, spawning and game modes.

var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var reinf_t = [0.0, 0.0]
var markers: Node3D
var point_flags: Array = []
var spawn_flags: Array = []
var tick_us = 0
var prof = [0, 0]
var force_cls: Array = []   # classes for the next soldiers made (bought squads)
var spawn_q: Array = []      # soldiers still to be made, a couple a frame

func queue_spawn(f: Callable) -> void:
	spawn_q.append(f)
var sim_ms = 0.0        # smoothed cost of one simulation tick, for the performance readout
var tick_n = 0

# The interface is laid out for a window of 1280 x 720 or more. In a smaller one (a small browser window, a
# phone held sideways) it is drawn smaller instead of running off the edges: the campaign screen alone is
# over 1200 wide.
# The "Text and buttons size" setting scales all of it up from there (1 to 1.5), as far as the window has
# room for: past about 1150 x 650 of the interface's own size, panels would start running off the edges.
var room_min = Vector2(900, 500)     # the least room (in UI units) bigger text may leave; past 1150x650 panels are shrunk to fit (UI._process)

func _fit_ui() -> void:
	var s = Vector2(get_window().size)
	var k = clampf(minf(s.x / 1280.0, s.y / 720.0), 0.5, 1.0)
	var ts = clampf(float(G.settings.get("text_scale", 1.0)), 1.0, 1.5)
	if ts > 1.0:
		k = maxf(k, minf(k * ts, minf(s.x / room_min.x, s.y / room_min.y)))
	if absf(get_window().content_scale_factor - k) > 0.005:
		get_window().content_scale_factor = k
		# (the buy bar fits its cards to the room there is: laid out again for the new room)
		if G.ui != null and G.ui.dock != null and G.ui.dock.visible:
			G.ui._render_tools.call_deferred()

func _ready() -> void:
	G.main = self
	BugBox.install()
	Watch.replay_dir = _arg("replays", "")
	randomize()
	get_window().size_changed.connect(_fit_ui)
	_fit_ui()
	# (not under the tests: they run as fast as the machine goes)
	if G.user_args().is_empty():
		apply_display.call_deferred()
	_build_environment()
	G.fx = preload("res://scripts/fx.gd").new()
	add_child(G.fx)
	G.audio = preload("res://scripts/audio.gd").new()
	add_child(G.audio)
	G.world = preload("res://scripts/world.gd").new()
	add_child(G.world)
	G.pc = preload("res://scripts/player_cam.gd").new()
	G.pc.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(G.pc)
	G.ui = preload("res://scripts/ui.gd").new()
	add_child(G.ui)
	add_child(preload("res://scripts/editor.gd").new())
	G.navviz = NavViz.new()
	add_child(G.navviz)
	markers = Node3D.new()
	add_child(markers)
	preview_map("town")
	if G.user_args().is_empty():
		start_attract.call_deferred()
	if "--autotest" in G.user_args():
		_autotest()
	for a in G.user_args():
		if a.begins_with("--shot="):
			_shot_mode(a.substr(7))
		if a == "--maptest":
			_map_test()
		if a == "--ammotest":
			_ammo_test()
		if a.begins_with("--probe="):
			_probe(a.substr(8))
		if a == "--breachtest":
			_breach_test()
		if a == "--hqwatch":
			_hq_watch_test()
		if a == "--razetest":
			_raze_test()
		if a == "--vehtest":
			_veh_test()
		if a == "--warptest":
			_war_test()
		if a.begins_with("--warshot="):
			_war_shot(a.substr(10))
		if a == "--warfight":
			_war_fight()
		if a == "--crawltest":
			_crawl_test()
		if a.begins_with("--helmshot="):
			_helm_shot(a.substr(11))
		if a.begins_with("--kitshot="):
			_kit_shot(a.substr(10))
		if a.begins_with("--meleeshot="):
			_melee_shot(a.substr(12))
		if a == "--audtest":
			_aud_test()
		if a == "--stacktest":
			_stack_test()
		if a == "--restest":
			_res_test()
		if a == "--campsave":
			_camp_save_test()
		if a.begins_with("--hordeshot="):
			_horde_shot(a.substr(12))
		if a == "--hordex":
			_horde_x_test()
		if a == "--forttest":
			_fort_test()
		if a == "--keeptest":
			_keep_test()
		if a == "--bartest":
			_bar_test()
		if a.begins_with("--replay="):
			_replay(a.substr(9))
		if a == "--snipetest":
			_snipe_test()
		if a == "--deathwhy":
			_death_why()
		if a == "--endtest":
			_end_test()
		if a == "--abtest":
			_ab_test()
		if a == "--idlewhy":
			_idle_why()
		if a == "--rlog":
			Combat.rlog = true
		if a == "--ffwhy":
			set_meta("ffwhy", true)
		if a == "--noroadsmoke":
			set_meta("noroadsmoke", true)
		if a == "--matrix":
			_matrix_test()
		if a == "--fuzz":
			_fuzz_test()
		if a == "--playtest":
			_play_test()
		if a == "--soak":
			_soak_test()
		if a == "--monkey":
			_monkey_test()
		if a == "--bugtest":
			_bug_test()
		if a == "--navtest":
			_nav_test()
		if a == "--hordeplay":
			_horde_play()
		if a == "--uptest":
			_up_test()
		if a == "--slottest":
			_slot_test()
		if a.begins_with("--slotshot="):
			_slot_shot(a.substr(11))
		if a == "--bosstest":
			_boss_test()
		if a == "--soundcheck":
			_sound_check()
		if a.begins_with("--bossshot="):
			_boss_shot(a.substr(11))
		if a.begins_with("--zedshot="):
			_zed_shot(a.substr(10))
		if a == "--zedwalk":
			_zed_walk()
		if a == "--hivetest":
			_hive_test.call_deferred()
		if a == "--zlessontest":
			_zlesson_test.call_deferred()
		if a == "--reacttest":
			_react_test()
		if a.begins_with("--menushot="):
			_menu_shot(a.substr(11))
		if a.begins_with("--textshot="):
			_text_shot(a.substr(11))
		if a == "--zwalltest":
			_zwall_test()
		if a == "--yardtest":
			_yard_test()
		if a == "--brutestage":
			_brute_stage()
		if a.begins_with("--fortshot="):
			_fort_shot(a.substr(11))
		if a == "--lobbytest":
			_lobby_test()
		if a == "--mintest":
			_ministry_test()
		if a == "--walltest":
			_wall_test()
		if a == "--savetest":
			_save_test()
		if a == "--baltest":
			_bal_test()
		if a == "--difftest":
			_diff_test()
		if a.begins_with("--finishshot="):
			_finish_shot(a.substr(13))
		if a.begins_with("--casshot="):
			_cas_shot(a.substr(10))
		if a == "--zedtest":
			_zed_test()
		if a == "--zbench":
			_z_bench()
		if a == "--flanktest":
			_flank_test()
		if a == "--orderstest":
			_orders_test()
		if a == "--bigtest":
			_big_test()
		if a == "--doortest":
			_door_test()
		if a == "--laddertest":
			_ladder_test()
		if a == "--ordertest":
			_order_test()
		if a == "--spittest":
			_spit_test()
		if a == "--prodtest":
			_prod_test()
		if a == "--hordetest":
			_horde_test()
		if a == "--dogtest":
			_dog_test()
		if a == "--depottest":
			_depot_test()
		if a == "--econtest":
			_econ_test()
		if a.begins_with("--hudshot="):
			_hud_shot(a.substr(10))
		if a == "--mapinfo":
			_map_info()
		if a == "--vstuck":
			_vstuck()
		if a == "--turntest":
			_turn_test()
		if a == "--boattest":
			_boat_test()
		if a == "--cptest":
			_cp_test()
		if a == "--spot":
			_spot_probe()
		if a == "--vtrace":
			_vtrace()
		if a == "--leveltest":
			_level_test()
		if a == "--levelbattle":
			_level_battle()
		if a == "--wandertest":
			_wander_test()
		if a.begins_with("--arc="):
			Vehicle.ARC_DRIVER = a.substr(6) == "1"
		if a.begins_with("--arcprog="):
			Vehicle.ARC_PROG = a.substr(10) == "1"
		if a.begins_with("--plant="):
			Soldier.PLANT = a.substr(8) == "1"
		if a.begins_with("--walkshot="):
			_walk_shot(a.substr(11))
		if a.begins_with("--trail="):
			Squad.TRAIL = a.substr(8) == "1"
		if a == "--cohesion":
			_cohesion_test()
		if a.begins_with("--poseshot="):
			_pose_shot(a.substr(11))
		if a.begins_with("--vaultshot="):
			_vault_shot(a.substr(12))
		if a == "--camtest":
			_cam_test()
		if a == "--perfrun":
			_perf_run()
		if a == "--sbtips" or a.begins_with("--sbtips="):
			_sbtips_test(a.substr(9) if a.begins_with("--sbtips=") else "")
		if a == "--blindtest":
			_blind_test()
		if a == "--titlepanels":
			_title_panels_test()
		if a == "--voicetest":
			_voice_test()
		if a == "--voicetest2":
			_voice_test2()
		if a == "--linesample":
			_line_sample()
		if a == "--ceasetest":
			_cease_test()
		if a == "--walktest":
			_walk_test()
		if a == "--rangetest":
			_range_test()
		if a == "--mgtest":
			_mg_test()
		if a == "--moveprobe":
			_move_probe()
		if a == "--helmettest":
			_helmet_test()
		if a == "--treetest":
			_tree_test()
		if a == "--basetest":
			_base_test()
		if a == "--pacetest":
			_pace_test()
		if a == "--posttest":
			_post_test()
		if a == "--camptest":
			_camp_test()
		if a == "--campfull":
			_camp_full()
		if a.begins_with("--firstlook="):
			_first_look(a.substr(12))
		if a.begins_with("--merge="):
			G.merge_boxes = a.substr(8) == "1"
		if a.begins_with("--rails="):
			Vehicle.RAILS = a.substr(8) == "1"
			Vehicle.WATCH = _arg("watch", "1") != "0"
		if a == "--crashtest":
			_crash_test()
		if a == "--invtest":
			_inv_test()
		if a == "--groundtest":
			_ground_test()
		if a == "--rooftest":
			_roof_test()
		if a == "--tutorialtest":
			_tutorial_test()
		if a == "--drawtest":
			_draw_test()
		if a == "--nighttest":
			_night_test()
		if a == "--edtest":
			_ed_test()
		if a.begins_with("--weather="):
			G.settings["weather"] = a.substr(10)
		if a.begins_with("--polishshot="):
			_polish_shot(a.substr(13))
		if a == "--lanetest":
			_lane_test()
		if a == "--tanktest":
			_tank_test()
		if a == "--recrewtest":
			_recrew_test()
		if a == "--wintest":
			_win_test()
		if a == "--ferrytest":
			_ferry_test()
		if a.begins_with("--camshot="):
			_cam_shot(a.substr(10))
		if a == "--pathbench":
			if _arg("crowd", "") == "1":
				_crowd_bench()
			elif _arg("veh", "") == "1":
				_veh_bench()
			else:
				_path_bench()
		if a == "--guntest":
			_gun_test()
		if a == "--jittertest":
			_jitter_test()
		if a == "--sweeptest":
			_sweep_test()
		if a == "--baserecruit":
			_base_recruit_test()
		if a == "--radiojam":
			_radio_jam_test()
		if a.begins_with("--vehshot="):
			_veh_shot(a.substr(10))
		if a.begins_with("--gunshot="):
			_gun_shot(a.substr(10))
		if a.begins_with("--tankshot="):
			_tank_shot(a.substr(11))
		if a.begins_with("--roomshot="):
			_room_shot(a.substr(11))
		if a == "--stuckdump":
			StuckLog.dump = true
		if a == "--stuckrun":
			_stuck_run()
		if a.begins_with("--floorshot="):
			_floor_shot(a.substr(12))
		if a.begins_with("--hqshot="):
			_hq_shot(a.substr(9))
		if a == "--distest":
			_dis_test()
		if a == "--rtstest":
			_rts_test()
		if a == "--crouchtest":
			_crouch_test()
		if a == "--vfeattest":
			_vfeat_test()
		if a.begins_with("--uishot="):
			_ui_shot(a.substr(9))
		if a == "--stretchtest":
			_stretch_test()
		if a.begins_with("--mapshots="):
			_map_shots(a.substr(11))
		if a == "--camptest2":
			_camp_test2()
		if a == "--stairtest":
			_stair_test()
		if a == "--ambtest":
			_amb_test()
		if a == "--cbtest":
			_cb_test()
		if a.begins_with("--attest="):
			_at_test(a.substr(9))
		if a.begins_with("--lightshot="):
			_light_shot(a.substr(12))
		if a.begins_with("--helptest"):
			_help_test(_arg("helpshot", ""))
		if a == "--jamtest":
			_jam_test()
		if a == "--ctltest":
			_ctl_test()
		if a.begins_with("--loadtest="):
			_load_test(a.substr(11))
		if a == "--recruittest":
			_recruit_test()
		if a.begins_with("--varshot="):
			_var_shot(a.substr(10))
		if a == "--balance":
			_balance()
		if a.begins_with("--buildertest="):
			_builder_test(a.substr(14))
		if a.begins_with("--physshot="):
			_phys_shot(a.substr(11))
		if a == "--towtest":
			_tow_test()
		if a.begins_with("--attractshot="):
			_attract_shot(a.substr(14))
		if a.begins_with("--fxshot="):
			_fx_shot(a.substr(9))
		if a.begins_with("--lookshot="):
			_look_shot(a.substr(11))
		if a.begins_with("--camoshot="):
			_camo_shot(a.substr(11))
		if a.begins_with("--batchshot="):
			_batch_shot(a.substr(12))
		if a == "--ruintest":
			_ruin_test()
		if a.begins_with("--modetest="):
			_mode_test(a.substr(11))
		if a.begins_with("--edtest="):
			_editor_test(a.substr(9))

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var sm = ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.36, 0.52, 0.72)
	sm.sky_horizon_color = Color(0.68, 0.7, 0.71)
	sm.ground_horizon_color = Color(0.6, 0.6, 0.58)
	sm.ground_bottom_color = Color(0.3, 0.29, 0.26)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.66, 0.72)
	env.ambient_light_energy = float(_arg("amb", "0.38"))
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(_arg("exp", "0.68"))
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.69, 0.7)
	env.fog_density = 0.0016
	env.fog_aerial_perspective = 0.25
	env.fog_sky_affect = 0.6
	# (the visual pass: a little of the sun's warmth in the haze looking towards it)
	env.fog_sun_scatter = 0.12
	# a little more punch: contrast and colour
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.1
	env.adjustment_saturation = 1.18
	env.adjustment_brightness = 1.0
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.1
	sky_mat = sm
	var we = WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = float(_arg("sun", "0.95"))
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 140.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.shadow_blur = 1.4
	sun.rotation = Vector3(deg_to_rad(-52), deg_to_rad(-35), 0)
	add_child(sun)
	apply_time()

const NIGHT_OP_T = 600.0      # the night assault: ten minutes to first light
const NIGHT_OP_C0 = 0.76
const NIGHT_OP_C1 = 1.115

# day, dusk or night: sky, light and how far soldiers can see
var clock = 0.25          # 0.25 = midday ... 0.6 = dusk ... 0.8 = night ... 1.25 = midday again
var clock_t = 0.0

var was_night = false

func _cycle_step(dt: float) -> void:
	var tm = G.tod()
	if tm != "cycle" and tm != "dawn":
		return
	if G.night_op:
		# the night assault: dark when it starts, the first grey of dawn at the deadline
		clock = NIGHT_OP_C0 + (NIGHT_OP_C1 - NIGHT_OP_C0) * clampf((G.sim_time - G.night_op_t0) / NIGHT_OP_T, 0.0, 1.0)
		tm = "night_op"
	if tm == "night_op":
		pass
	elif tm == "dawn":
		# one long day: first light to full dark over about eighteen minutes, then it stays night
		if clock < 0.8:
			clock = minf(0.8, clock + dt * 0.72 / 1500.0)     # first light to dark in about twenty-five minutes
	else:
		# long days and short nights: about sixteen minutes of daylight, two and a half of darkness
		var c = fposmod(clock, 1.0)
		# the clock speeds up through the night and slows into the day gradually: a sudden change of pace
		# made the last of dusk collapse into night in a few seconds
		var nf = maxf(smoothstep(0.64, 0.8, c), 1.0 - smoothstep(0.0, 0.1, c))
		clock += dt / 900.0 * lerpf(0.6, 2.2, nf)
	clock_t -= dt
	if clock_t <= 0.0:
		clock_t = 0.2      # the light changes in small steps, five times a second
		apply_time()
		var n = is_night()
		if n != was_night and G.started and not G.over:
			for t in range(G.team_count()):
				G.ui.radio(t, "Night is falling. Lights out, keep your heads down." if n else "First light. Eyes open.")
		was_night = n

# the hour shown on the HUD for the passing day
func hour_text() -> String:
	var h = fposmod(6.0 + (fposmod(clock, 1.0) - 0.1) * 25.0, 24.0)
	return "%02d:%02d" % [int(h), int(fposmod(h, 1.0) * 60.0)]

func apply_time() -> void:
	var t = G.tod()
	if t == "cycle" or t == "dawn":
		_blend_time(fposmod(clock, 1.0))
		return
	var amb = float(_arg("amb", "0.38"))
	var ex = float(_arg("exp", "0.68"))
	var sn = float(_arg("sun", "0.95"))
	apply_shadows()
	match t:
		"dusk":
			sky_mat.sky_top_color = Color(0.32, 0.36, 0.55)
			sky_mat.sky_horizon_color = Color(0.86, 0.55, 0.35)
			sky_mat.ground_horizon_color = Color(0.5, 0.36, 0.28)
			sun.light_color = Color(1.0, 0.68, 0.42)
			sun.light_energy = sn * 0.8
			sun.rotation = Vector3(deg_to_rad(-12), deg_to_rad(-70), 0)
			env.ambient_light_color = Color(0.62, 0.52, 0.5)
			env.ambient_light_energy = amb * 0.8
			env.fog_light_color = Color(0.72, 0.55, 0.45)
			env.tonemap_exposure = ex
			G.view_range = 110.0
		"night":
			sky_mat.sky_top_color = Color(0.02, 0.03, 0.07)
			sky_mat.sky_horizon_color = Color(0.06, 0.08, 0.14)
			sky_mat.ground_horizon_color = Color(0.04, 0.05, 0.08)
			sun.light_color = Color(0.55, 0.65, 0.9)
			sun.light_energy = 0.3
			sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(30), 0)
			env.ambient_light_color = Color(0.3, 0.38, 0.6)
			env.ambient_light_energy = 0.3
			env.fog_light_color = Color(0.04, 0.05, 0.09)
			env.tonemap_exposure = ex * 1.4
			G.view_range = 45.0
		_:
			# The visual pass: a deeper blue sky, a warmer sun lower in the sky (longer shadows that show
			# the shape of things), cooler shade, and clearer air - the day was a flat, washed-out grey at
			# a distance. Measured on the look test's wide view.
			sky_mat.sky_top_color = Color(0.26, 0.45, 0.74)
			sky_mat.sky_horizon_color = Color(0.72, 0.76, 0.79)
			sky_mat.ground_horizon_color = Color(0.6, 0.6, 0.58)
			sun.light_color = Color(1.0, 0.92, 0.8)
			sun.light_energy = sn * 1.08
			sun.rotation = Vector3(deg_to_rad(-40), deg_to_rad(-35), 0)
			env.ambient_light_color = Color(0.58, 0.65, 0.76)
			env.ambient_light_energy = amb * 0.9
			env.fog_light_color = Color(0.68, 0.73, 0.78)
			env.tonemap_exposure = ex
			G.view_range = 150.0
	sky_mat.ground_bottom_color = sky_mat.ground_horizon_color.darkened(0.5)
	if G.world != null:
		G.world.set_water_sky(sky_mat.sky_horizon_color.lerp(sky_mat.sky_top_color, 0.35))
	_storm_tint()

# campaign storm: grey sky, weak light, rain haze and shorter sight
func _storm_tint() -> void:
	# (clear weather: thinner haze than the 0.0016 it was, which greyed out everything past 150 m)
	env.fog_density = 0.0016 if G.tod() != "day" else 0.0011
	if not G.storm:
		if Weather.kind == "rain":
			# a wet day: low grey cloud, flat light, a little haze (looks only: nobody sees any less far)
			var gr = Color(0.45, 0.48, 0.51)
			sky_mat.sky_top_color = sky_mat.sky_top_color.lerp(gr * 0.82, 0.6)
			sky_mat.sky_horizon_color = sky_mat.sky_horizon_color.lerp(gr, 0.55)
			sky_mat.ground_horizon_color = sky_mat.ground_horizon_color.lerp(gr * 0.85, 0.45)
			sun.light_energy *= 0.62
			env.fog_light_color = env.fog_light_color.lerp(gr, 0.5)
			env.fog_density = 0.0036
		elif Weather.kind == "cold":
			# a hard frost: pale sky, thin cold light, breath hanging in the air
			sky_mat.sky_top_color = sky_mat.sky_top_color.lerp(Color(0.6, 0.7, 0.82), 0.45)
			sky_mat.sky_horizon_color = sky_mat.sky_horizon_color.lerp(Color(0.87, 0.9, 0.93), 0.6)
			sun.light_color = sun.light_color.lerp(Color(0.88, 0.94, 1.0), 0.55)
			sun.light_energy *= 0.9
			env.ambient_light_color = env.ambient_light_color.lerp(Color(0.68, 0.77, 0.92), 0.5)
			env.fog_light_color = env.fog_light_color.lerp(Color(0.86, 0.89, 0.93), 0.6)
			env.fog_density = 0.003
		return
	var grey = Color(0.42, 0.45, 0.48)
	sky_mat.sky_top_color = sky_mat.sky_top_color.lerp(grey * 0.8, 0.75)
	sky_mat.sky_horizon_color = sky_mat.sky_horizon_color.lerp(grey, 0.7)
	sky_mat.ground_horizon_color = sky_mat.ground_horizon_color.lerp(grey * 0.85, 0.6)
	sun.light_energy *= 0.4
	env.ambient_light_energy *= 0.85
	env.fog_light_color = env.fog_light_color.lerp(grey, 0.7)
	env.fog_density = 0.0075
	G.view_range *= 0.72

func is_night() -> bool:
	var tm = G.tod()
	return tm == "night" or ((tm == "cycle" or tm == "dawn") and G.view_range < 80.0)

# the cycle mixes the three looks: day (0.25), dusk (0.55), night (0.75), dawn back to day
func _blend_time(c: float) -> void:
	var keys = [[0.0, "night"], [0.06, "night"], [0.12, "dawn"], [0.22, "day"], [0.5, "day"], [0.62, "dusk"], [0.75, "night"], [1.0, "night"]]
	var a = keys[0]
	var b = keys[1]
	for i in range(keys.size() - 1):
		if c >= keys[i][0] and c <= keys[i + 1][0]:
			a = keys[i]
			b = keys[i + 1]
	var k = (c - a[0]) / maxf(0.0001, b[0] - a[0])
	var A = _tod(a[1])
	var B = _tod(b[1])
	sky_mat.sky_top_color = A[0].lerp(B[0], k)
	sky_mat.sky_horizon_color = A[1].lerp(B[1], k)
	if G.world != null:
		G.world.set_water_sky(sky_mat.sky_horizon_color)
	sky_mat.ground_horizon_color = A[2].lerp(B[2], k)
	sky_mat.ground_bottom_color = sky_mat.ground_horizon_color.darkened(0.5)
	sun.light_color = A[3].lerp(B[3], k)
	sun.light_energy = lerpf(A[4], B[4], k)
	env.ambient_light_color = A[5].lerp(B[5], k)
	env.ambient_light_energy = lerpf(A[6], B[6], k)
	env.fog_light_color = A[7].lerp(B[7], k)
	G.view_range = lerpf(A[8], B[8], k)
	# the sun climbs from the east at dawn, peaks around noon and goes down in the west at dusk
	var day_k = clampf((c - 0.1) / 0.56, 0.0, 1.0)
	var elev = lerpf(-5.0, -62.0, sin(day_k * PI))
	if c < 0.08 or c > 0.7:
		elev = -40.0       # moonlight
	sun.rotation = Vector3(deg_to_rad(elev), deg_to_rad(-100.0 + day_k * 160.0), 0)
	apply_shadows()
	_storm_tint()

func _tod(n: String) -> Array:
	match n:
		"dawn":
			return [Color(0.38, 0.45, 0.62), Color(0.95, 0.7, 0.6), Color(0.56, 0.45, 0.42), Color(1.0, 0.78, 0.6), 0.62, Color(0.6, 0.58, 0.66), 0.3, Color(0.78, 0.66, 0.62), 115.0]
		"dusk":
			return [Color(0.32, 0.36, 0.55), Color(0.86, 0.55, 0.35), Color(0.5, 0.36, 0.28), Color(1.0, 0.68, 0.42), 0.76, Color(0.62, 0.52, 0.5), 0.3, Color(0.72, 0.55, 0.45), 110.0]
		"night":
			return [Color(0.02, 0.03, 0.07), Color(0.06, 0.08, 0.14), Color(0.04, 0.05, 0.08), Color(0.55, 0.65, 0.9), 0.22, Color(0.3, 0.38, 0.6), 0.2, Color(0.04, 0.05, 0.09), 45.0]
	return [Color(0.45, 0.55, 0.66), Color(0.68, 0.7, 0.71), Color(0.6, 0.6, 0.58), Color(1.0, 0.95, 0.86), 0.95, Color(0.62, 0.66, 0.72), 0.38, Color(0.66, 0.69, 0.7), 150.0]

func follow_sun(_cam_pos: Vector3, _fwd: Vector3) -> void:
	pass   # directional shadows already follow the camera in Godot

# ---------------------------------------------------------------- setting up battles
func _clear() -> void:
	if G.player != null:
		G.pc.leave_soldier()
	for v in G.vehicles.duplicate():
		v.remove()
	G.vehicles.clear()
	for s in G.soldiers:
		if is_instance_valid(s):
			s._drop_chute()
			s.queue_free()
	G.soldiers.clear()
	G.squads.clear()
	AI.batch_stack.clear()
	Combat.clear_all()
	G.fx.clear_all()
	if G.ui.nv != null:
		G.ui.nv_on = false
		G.ui.nv.visible = false
	G.score = []
	G.cap_score = []
	for t in range(G.team_count()):
		G.score.append(0)
		G.cap_score.append(0.0)
	G.cap_owner = -1
	G.cap_prog = 0.0
	G.over = false
	G.ceasefire = false
	G.game_time = 0.0
	G.orders = []
	for t in range(4):
		G.orders.append({"mode": "free", "point": null})
	get_tree().paused = false
	Engine.time_scale = 1.0

func quit_to_title() -> void:
	Tutorial.stop()
	ZLesson.stop(false)
	SandboxTips.stop()
	Hive.stop()
	var m = G.map_id if G.map_id != "custom" else "town"
	Modes.daily = {}
	Campaign.leave_battle()
	G.storm = false
	G.winter = false
	G.fx.set_storm(false)
	Weather.reset()
	apply_time()
	preview_map(m)

func preview_map(id: String) -> void:
	_clear()
	G.started = false
	G.attract = false
	G.builder = false
	G.world.load_map(id)
	refresh_markers()

# behind the title screen: a small battle on the menu map, fighting on its own while the camera circles
func start_attract() -> void:
	if G.started or G.editor.active:
		return
	var keep = G.ui.title.visible
	start_game({"map": G.map_id, "mode": "capture", "size": 6, "limit": 999999, "reinforce": true, "armor": "light", "reinf_mode": "truck", "teams": 2, "quiet": true})
	G.attract = true
	G.ui.title.visible = keep
	G.ui.menu.visible = false

func stop_attract() -> void:
	if G.attract:
		preview_map(G.map_id)

func start_game(o: Dictionary) -> void:
	Watch.reset()
	BugBox.note("battle", "a new battle: %s" % JSON.stringify(o))
	SessionLog.battle_started(o)
	G.audio.speech.reset()
	Helmets.clear()
	G.pc.clear_held()
	G.pc.plan_mode = false
	apply_graphics()
	shadow_ups = 0
	shadow_low_t = 0.0
	shadow_high_t = 0.0
	if not Tutorial.starting:
		Tutorial.stop()
	if not ZLesson.starting:
		ZLesson.stop(false)
	if not SandboxTips.starting:
		SandboxTips.stop()
	if not Hive.starting:
		Hive.stop()
	# (what the last battle was saying, the one behind the title screen included, isn't news in this one)
	for box in [G.ui.radio_box, G.ui.feed_box]:
		if box != null and is_instance_valid(box):
			for c in box.get_children():
				c.queue_free()
	G.attract = false
	G.bal = {}
	G.win_team = -2
	G.night_op = o.get("night_op", false) and o.get("mode", "") == "assault"
	G.time_over = "cycle" if G.night_op else ""
	if G.night_op:
		clock = NIGHT_OP_C0
	# the battle builder: an empty sandbox where both sides are set out by hand
	var bld = G.ui.builder_next
	G.ui.builder_next = false
	G.builder = false
	if G.ui.builder_bar != null:
		G.ui.builder_bar.visible = false
	if bld:
		o = o.duplicate()
		o["mode"] = "sandbox"
		o["size"] = 0
		o["reinforce"] = false
		o["armor"] = "none"
		o["teams"] = 2
		o["armies"] = false
	_clear()
	spawn_q.clear()
	Prep.reset()
	G.storm = false
	G.winter = false
	G.fx.set_storm(false)
	Weather.reset()
	# (the sky put back as well: a campaign storm left its grey sky, weak sun and fog on whatever battle
	# was started next, without the rain)
	apply_time()
	if G.ui.title != null:
		G.ui.title.visible = false
		G.ui.menu.visible = false
	G.mode = o.get("mode", "sandbox")
	G.factions = o.get("factions", G.factions).duplicate()
	if Campaign.active:
		G.factions = ["army", "army", "army", "army"]
	G.teams = clampi(o.get("teams", G.teams), 2, 4)
	if G.mode in ["frontline", "assault", "laststand", "breakthrough", "sabotage", "siege", "escort", "rescue", "koth", "commander", "horde", "general"]:
		G.teams = 2
	G.pc.set_rts(false)
	G.apply_teams()
	G.score = []
	G.cap_score = []
	for t in range(G.team_count()):
		G.score.append(0)
		G.cap_score.append(0.0)
	G.team_size = o.get("size", 10)
	G.team_caps = o.get("caps", [])
	if G.mode == "sabotage":
		var keep_t = G.settings["time"]
		G.settings["time"] = "night"
		apply_time()
		G.settings["time"] = keep_t
	if G.tod() == "dawn":
		clock = 0.08
		apply_time()
	was_night = is_night()
	G.limit = o.get("limit", G.default_limit(G.mode))
	G.reinforce = o.get("reinforce", true)
	# (the test tools use the sandbox as a test bench, wiping a side out and putting new men in: there it
	# doesn't end unless the test asks for it)
	G.sb_end = bool(o.get("sb_end", G.user_args().is_empty()))
	G.reinf_mode = o.get("reinf_mode", G.reinf_mode)
	G.armor = o.get("armor", G.armor)
	G.winter = Campaign.winter_battle() or o.get("winter", false)
	G.world.load_map(o.get("map", "town"))
	Stats.reset()
	Reinforce.reset()
	Obj.reset()
	Commander.reset()
	Support.reset()
	Comms.reset()
	Build.reset()
	Modes.reset()
	Build.setup_bases()
	Obj.setup_mode()
	for t in range(G.team_count()):
		if (G.mode == "laststand" or G.mode == "horde") and t == 1:
			continue
		var n_here = G.size_of(t) if o.get("armies", true) else 0
		if G.mode == "sabotage" and t == 0:
			n_here = maxi(4, G.team_size / 2)
		# a campaign army fights with the men it actually has, class by class
		var cl_list: Array = o.get("cls", [])
		if t < cl_list.size() and not cl_list[t].is_empty():
			force_cls = cl_list[t].duplicate()
		# (the defenders of a fortified line start on it, dug in at their flags, not back at their HQ: on the
		# beach the first flag is 40 m from where the boats come in and 120 m from the defenders' HQ, and it
		# fell in ten seconds to men who found nobody there, the defenders coming up a few at a time after)
		# (not in a breakthrough: men already in the trenches and the MG nests from the first second killed 46
		# attackers for 3 in the trench line, which played well with them coming up from behind it)
		if t == 1 and G.mode == "assault" and not Obj.points.is_empty() and n_here > 0:
			_spawn_at_flags(t, n_here)
			n_here = 0
		# (a capture battle on a long map starts with the men forward of their camp, 45 m short of the
		# nearest flag: on the valley the flags are 160 m from each camp, and in the automatic test nobody
		# fired a shot in the first minute. The camp's guards and the vehicles' crews still start there.)
		if G.mode == "capture" and not Obj.points.is_empty() and n_here > 0 and not Campaign.active and FORWARD_START:
			n_here = _spawn_forward(t, n_here)
		for i in range(n_here):
			if G.mode == "laststand":
				var c: Vector3 = Obj.points[0]["p"]
				spawn_soldier(0, c.x + randf_range(-8, 8), c.z + randf_range(-8, 8), "")
			else:
				base_spawn(t)
		force_cls = []
		if G.mode == "sabotage" and t == 0:
			# the raiders: satchels, knives, wire cutters, and silenced pistols for half of them
			var k = 0
			for sd in G.soldiers:
				if sd.team == 0:
					sd.satchels = 2
					sd.set_meta("knife", true)
					if k % 2 == 0 and not sd.W["rocket"]:
						sd.set_weapon("silenced")
					k += 1
		elif not (G.mode == "escort" and t == 0) and o.get("armies", true) and not (Campaign.active and t == 0) and not o.get("armies_veh", false):
			_starting_vehicles(t)
	Modes.setup()
	if G.night_op:
		G.night_op_t0 = G.sim_time
		apply_time()
		G.ui.message("Night assault: take all three flags before first light, in %d minutes. Engineers cut the wire, leaders put up flares; watch for Bravo's searchlights" % int(NIGHT_OP_T / 60.0))
	# (an assault in the dark: one more searchlight for the defenders, just behind their first flag)
	if G.mode == "assault" and G.tod() in ["night", "dawn", "cycle"] and G.armor != "none" and Obj.points.size() > 1 \
			and not Faction.militia(1) and not Campaign.active:
		for k in range(2 if G.night_op else 1):
			var fp: Vector3 = Obj.points[k]["p"]
			var tw = G.flat(G.world.spawn[0] - fp).normalized()
			spawn_vehicle("searchlight", 1, _free_spot(fp - tw * 12.0), atan2(tw.x, tw.z))
	Ferry.setup()
	Medical.reset_hospitals()
	Faction.setup()
	Fog.reset()
	Tactics.reset()
	# (and the ammunition counts: they ran on from battle to battle, so the test battles' lines added up)
	AmmoShare.reset()
	RadioPack.reset()
	Salvage.reset()
	if o.get("armies", true) and G.armor != "none":
		Salvage.place(3 if G.world.is_large() else 2)
	Ops.reset()
	Stretcher.reset()
	Prod.reset()
	if G.mode not in ["sandbox", "horde"] and G.team_count() == 2 and not Tutorial.starting and not o.get("quiet", false):
		# (your own side's AI commander, when it has one; when you're in command, what's known of theirs)
		if G.settings.get("ai_side", false):
			G.ui.radio(0, "Your commander is %s" % Commander.STYLE_TEXT[Commander.style_of(0)])
		else:
			G.ui.radio(0, "Intelligence: their commander is %s" % Commander.STYLE_TEXT[Commander.style_of(1)])
	Scripted.reset()
	if G.map_id == "custom":
		Scripted.setup(G.custom_map)
		if not o.get("armies", true):
			G.team_size = maxi(Scripted.placed_count(G.custom_map, 0), Scripted.placed_count(G.custom_map, 1))
	G.started = true
	if Weather.wanted() != "clear":
		Weather.apply()
		apply_time()
	refresh_markers()
	G.pc.free_pos = Vector3(-62, G.world.ground_y(-62, -6) + 7.0, -6)
	G.pc.free_yaw = PI / 2.0 + 0.12
	G.pc.free_pitch = -0.12
	G.started = true
	Career.battle_started()
	# (the row of tools at the bottom belongs to the mode: it was left showing the last battle's tabs
	# until one of them was clicked)
	G.ui.tab = ""
	G.ui._render_tools()
	if bld:
		G.builder = true
		G.ui.builder_bar_show(true)
		G.pc.set_rts(true)
		G.ui.tab = "units"
		G.ui.tool = G.ui._cards("units")[0][0]
		G.ui._render_tools()

# the battle builder's Start: everybody goes at it
func builder_start() -> void:
	if not G.builder:
		return
	G.builder = false
	G.ui.builder_bar_show(false)
	for t in range(G.team_count()):
		G.orders[t] = {"mode": "free"}
	for s in G.soldiers:
		s.decide_t = 0.0
	Commander.timers = Commander.timers.map(func(x): return 1.0)
	G.audio.radio_click()
	G.ui.message("Battle on!")

func spawn_soldier(team: int, x: float, z: float, wid: String):
	var cap = mini(int(G.settings["max_soldiers"]), maxi(160, G.team_size * G.teams + 60))
	if G.soldiers.size() >= cap:
		cleanup_bodies(true)
	if G.soldiers.size() >= cap:
		return null
	var p = Vector3(x, G.world.ground_y(x, z), z)
	p = G.world.push_out_circle(p, 0.35)[0]
	var s = Soldier.new()
	add_child(s)
	var cl = "rifleman" if wid != "" else (force_cls.pop_front() if not force_cls.is_empty() else Faction.pick_class(team))
	# a side that keeps meeting enemy armour sends more anti-tank men
	if wid == "" and cl == "rifleman" and randf() < Ops.at_bias(team):
		cl = "at"
	if wid == "":
		cl = Ops.class_swap(team, cl)
	if wid == "":
		wid = Faction.weapon_for(team, cl)
	s.setup(team, p.x, p.z, wid)
	s.set_class(cl)
	var tgt: Vector3 = G.world.capture
	s.face(atan2(tgt.x - p.x, (tgt.z - p.z) * 0.3))
	G.soldiers.append(s)
	Stats.register(s)
	AI.assign_squad(s)
	return s

# a vehicle with its crew (driver, and a gunner if it has a gun)
func spawn_vehicle(kind: String, team: int, p: Vector3, yaw: float, crew: bool = true):
	p = Vector3(p.x, G.world.ground_y(p.x, p.z), p.z)
	var v = Vehicle.make(kind, team, p, yaw)
	if crew:
		AI.batch_begin(AI.CREW)
		var d = spawn_soldier(team, p.x, p.z, "rifle")
		if d != null:
			d.mount(v, 0)
		var gs = v.gunner_seat()
		if gs >= 0:
			var g = spawn_soldier(team, p.x, p.z, "rifle")
			if g != null:
				g.mount(v, gs)
		for i in range(v.seats.size()):
			if v.spec["seats"][i]["pose"] == "hatch" and v.seats[i] == null:
				var c = spawn_soldier(team, p.x, p.z, "rifle")
				if c != null:
					c.mount(v, i)
		AI.batch_end()
	return v

func _starting_vehicles(t: int) -> void:
	if G.armor == "none":
		return
	var home: Vector3 = G.world.rally_point(t)
	var enemy: Vector3 = G.world.capture
	var yaw = atan2(enemy.x - home.x, enemy.z - home.z)
	var side = Vector3(cos(yaw), 0, -sin(yaw))
	spawn_vehicle(Faction.vehicle_kind(t, "jeep"), t, _free_spot(home + side * 16.0), yaw)
	if G.armor == "heavy":
		spawn_vehicle(Faction.vehicle_kind(t, "tank"), t, _free_spot(home - side * 18.0), yaw)
	# a mortar pit at the base and machine-gun nests out in front of it (two-sided battles only, to keep it fast)
	if G.team_count() > 2:
		return
	var fwd = G.flat(enemy - home).normalized()
	spawn_vehicle("mortar", t, _free_spot(home - fwd * 6.0 + side * 6.0), yaw)
	if G.mode != "laststand" and G.mode != "sabotage" and not Faction.militia(t):
		spawn_vehicle("radar", t, _free_spot(home - fwd * 16.0 - side * 8.0), yaw)
	# (no anti-tank gun at the start: it's bought once enemy armour shows up, and then sets up behind the line)
	if G.mode != "laststand" or t == 0:
		for k in [-1.0, 1.0]:
			var np = _free_spot(home + fwd * minf(40.0, G.dist2d(home, enemy) * 0.3) + side * k * 14.0)
			spawn_vehicle("nest", t, np, yaw)
	# a battle that is or will be fought in the dark: a searchlight behind the nests
	if G.tod() in ["night", "dawn", "cycle"] and not Faction.militia(t):
		spawn_vehicle("searchlight", t, _free_spot(home + fwd * minf(28.0, G.dist2d(home, enemy) * 0.2) + side * 4.0), yaw)

func _free_spot(p: Vector3) -> Vector3:
	for k in range(20):
		var q = p + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * k * 1.5
		var clear = true
		for dx in [-2.5, 0.0, 2.5]:
			for dz in [-3.5, 0.0, 3.5]:
				if G.world.inside_any(q.x + dx, q.z + dz, 0.5):
					clear = false
		if clear:
			return q
	return p

# a squad of five at each flag in turn, the one nearest the attackers first, a few metres behind it
func _spawn_at_flags(t: int, n: int) -> void:
	var foe: Vector3 = G.world.spawn[(t + 1) % 2]
	var pts = Obj.points.duplicate()
	pts.sort_custom(func(a, b): return G.dist2d(a["p"], foe) < G.dist2d(b["p"], foe))
	var left = n
	var i = 0
	while left > 0:
		var pt = pts[i % pts.size()]
		var m = mini(5, left)
		var away = G.flat(pt["p"] - foe).normalized()
		AI.batch_begin()
		for j in range(m):
			var placed = false
			for k in range(10):
				var q: Vector3 = pt["p"] + away * randf_range(2.0, 12.0) + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))
				if not G.world.inside_any(q.x, q.z, 0.4) and not G.world.in_water(q.x, q.z) and G.world.bounds.has_point(Vector2(q.x, q.z)):
					spawn_soldier(t, q.x, q.z, "")
					placed = true
					break
			if not placed:
				base_spawn(t)
		AI.batch_end()
		left -= m
		i += 1

var FORWARD_START = true   # (--moveprobe --fwd=0: everyone starts at the camp, as before)

# The men of side t that start forward of their camp on a long capture map; returns how many are left to
# start at the camp (none, unless there was no room forward).
func _spawn_forward(t: int, n: int) -> int:
	var home: Vector3 = G.world.spawn[t]
	var near = null
	for p in Obj.points:
		if near == null or G.dist2d(p["p"], home) < G.dist2d(near, home):
			near = p["p"]
	var d = G.dist2d(near, home)
	if d < 130.0:
		return n
	var fwd = G.flat(near - home).normalized()
	var side = Vector3(-fwd.z, 0, fwd.x)
	var c: Vector3 = home + fwd * (d - 45.0)
	var left = n
	AI.batch_begin()
	for j in range(n):
		for k in range(12):
			var q: Vector3 = c + side * randf_range(-22.0, 22.0) + fwd * randf_range(-12.0, 6.0)
			if not G.world.inside_any(q.x, q.z, 0.4) and not G.world.in_water(q.x, q.z) and G.world.bounds.has_point(Vector2(q.x, q.z)):
				spawn_soldier(t, q.x, q.z, "")
				left -= 1
				break
	AI.batch_end()
	return left

func base_spawn(team: int) -> void:
	var b: Vector3 = G.world.spawn[team]
	if Build.bases_matter():
		var sp = Build.spawn_pos(team)
		if sp == null:
			return
		b = sp
	for k in range(6):
		var x = b.x + randf_range(-8, 8)
		var z = b.z + randf_range(-14, 14)
		if not G.world.inside_any(x, z, 0.4):
			spawn_soldier(team, x, z, "")
			return
	spawn_soldier(team, b.x, b.z, "")

func cleanup_bodies(force: bool) -> void:
	var dead = G.soldiers.filter(func(s): return s.state == "dead" and s != G.player)
	# (a horde leaves bodies faster than anything: fewer of them are kept lying about)
	# (and the settings' "bodies left lying about": a slow machine keeps fewer ragdolls)
	var keep = int(G.settings.get("max_bodies", 60))
	var lim = maxi(0, dead.size() - 10) if force else (mini(24, keep) if G.mode == "horde" and Soldier.horde_lean else keep)
	if dead.size() > lim:
		dead.sort_custom(func(a, b): return a.dead_t > b.dead_t)
		for i in range(dead.size() - lim):
			G.soldiers.erase(dead[i])
			dead[i].queue_free()

func clear_bodies() -> void:
	for s in G.soldiers.duplicate():
		if s.state == "dead" and s != G.player:
			G.soldiers.erase(s)
			s.queue_free()

# ---------------------------------------------------------------- simulation
var prof2 = [0, 0, 0, 0, 0, 0]      # combat steps, effects, squads, support and fog, commander

func _physics_process(_delta: float) -> void:
	if not G.started:
		return
	var t0 = Time.get_ticks_usec()
	_sim_step()
	var used = Time.get_ticks_usec() - t0
	tick_us += used
	tick_n += 1
	sim_ms = lerpf(sim_ms, used / 1000.0, 0.05)

# Thirty ticks a second in place of sixty (each one a thirtieth of a second of battle): half the steps
# for the same battle. `on` is asked for by _step_cap under load; --hz30 forces it for tests.
var half_rate = false
func _rate(on: bool) -> void:
	if on == half_rate:
		return
	half_rate = on
	Engine.physics_ticks_per_second = 30 if on else 60
	G.STEP = 1.0 / (30.0 if on else 60.0)
	G.DT = G.STEP

# the camera's view, worked out once a tick: is a point on the screen (or within `pad` metres of it)?
var _scr_planes: Array = []
var _scr_frame = -1
func _on_screen(p: Vector3, pad: float = 4.0) -> bool:
	var fr = Engine.get_physics_frames()
	if fr != _scr_frame:
		_scr_frame = fr
		var cam = get_viewport().get_camera_3d()
		_scr_planes = cam.get_frustum() if cam != null else []
	if _scr_planes.is_empty():
		return true
	var q = p + Vector3(0, 1.0, 0)
	for pl in _scr_planes:
		if pl.distance_to(q) > pad:
			return false
	return true

func _sim_step() -> void:
	G.sim_time += G.DT
	Prep.step(G.DT)
	if not G.over and not Prep.active():
		G.game_time += G.DT
	G.path_budget = 4
	for k in range(mini(2, spawn_q.size())):
		var f: Callable = spawn_q.pop_front()
		f.call()
	Reinforce.step(G.DT)
	Build.step(G.DT)
	Campaign.battle_step()
	var ta = Time.get_ticks_usec()
	for v in G.vehicles.duplicate():
		if is_instance_valid(v):
			v.step(G.DT)
	var tb = Time.get_ticks_usec()
	G.rebuild_sgrid()
	# performance: frozen far-away soldiers think and move every other tick, with a double time step
	var big = G.soldiers.size() >= 36
	var fr = Engine.get_physics_frames()
	for s in G.soldiers.duplicate():
		if not is_instance_valid(s):
			continue
		if (big or s.zombie) and s.lod_frozen and s.state == "alive":
			# the far ones think every third tick (every other while they're in a fight)
			# every third tick when they're not in a fight (every other while they are): with their rifles
			# gliding along with them in between, it doesn't show from the commander view
			var every = 2 if s.vis_t != null or s.supp > 0.3 or s.zombie else 3
			if half_rate and s.zombie:
				# (a tick is twice as long already, and the far-off dead are not moved in between)
				every = 1
			# (under load the far-off living think one tick in four while they're in a fight and one in
			# six out of it: see _step_cap)
			if far_slow and not s.zombie and not half_rate:
				every *= 2
			var rem = (fr + s.id) % every
			if rem != 0 and s.zombie and Soldier.horde_lean:
				# (the far-off dead move thirty times a second, not sixty: nothing of theirs is touched on
				# the frames in between, which is most of what each one cost)
				continue
			if rem != 0:
				# (off the screen, not even that: the glide is only for looks, and is taken back before his next
				# full tick. Seen or not is judged with four metres to spare, so a man coming onto the screen is
				# already moving smoothly)
				if not _on_screen(s.pos):
					continue
				# (of the in-between frames, one in two gets a fresh pose; on the other he's carried along as he is)
				if Soldier.PERF:
					var g0 = Time.get_ticks_usec()
					s.lod_glide(rem == 1 or far_slow)
					Soldier.pf[3] += Time.get_ticks_usec() - g0
				else:
					s.lod_glide(rem == 1 or far_slow)
				continue
			G.DT = float(every) * G.STEP
			s.lod_unglide()
			var y0: float = s.body_yaw
			var a0: float = s.aim_yaw
			s.tick()
			if is_instance_valid(s):
				s.yaw_rate = clampf(G.wrap_a(s.body_yaw - y0) / G.DT, -8.0, 8.0)
				s.aim_rate = clampf(G.wrap_a(s.aim_yaw - a0) / G.DT, -8.0, 8.0)
			G.DT = G.STEP
		elif big and s.state == "riding" and not s.is_player and s.mount_t <= 0.0 and (s.hidden_in_vehicle or s.lod_frozen):
			# crews shut inside a vehicle think every third tick; far-off men riding in the open every other
			# one, carried along with their seats in between
			var ev = (3 if s.hidden_in_vehicle else 2) - (1 if half_rate else 0)
			if (fr + s.id) % ev != 0:
				if not s.hidden_in_vehicle:
					s.rider_glide()
				continue
			G.DT = float(ev) * G.STEP
			if Soldier.PERF:
				var r0 = Time.get_ticks_usec()
				s.tick()
				AI.pf["state:riding"] = AI.pf.get("state:riding", 0) + Time.get_ticks_usec() - r0
			else:
				s.tick()
			G.DT = G.STEP
		else:
			if s.glide_off != Vector3.ZERO or s.glide_ph != 0.0 or s.glide_yaw != 0.0 or s.glide_aim != 0.0:
				s.lod_unglide()
			if Soldier.PERF and s.state != "alive":
				var d0 = Time.get_ticks_usec()
				var st0: String = s.state
				s.tick()
				AI.pf["state:" + st0] = AI.pf.get("state:" + st0, 0) + Time.get_ticks_usec() - d0
			else:
				s.tick()
	var tc = Time.get_ticks_usec()
	prof[0] += tb - ta
	prof[1] += tc - tb
	Doors.step()
	Levels.step(G.DT)
	Combat.step_grenades()
	Combat.step_rockets()
	Combat.step_strikes()
	Combat.step_flares()
	Combat.step_mines()
	Combat.step_fires()
	var td = Time.get_ticks_usec()
	G.fx.step(G.DT)
	Weather.step(G.DT)
	Tutorial.step(G.DT)
	ZLesson.step(G.DT)
	SandboxTips.step(G.DT)
	var te = Time.get_ticks_usec()
	Stats.step(G.DT)
	Squad.step(G.DT)
	var tf = Time.get_ticks_usec()
	Support.step(G.DT)
	Fog.step(G.DT)
	var tg = Time.get_ticks_usec()
	Prod.step(G.DT)
	if not Prep.active():
		if not G.builder:
			Commander.step(G.DT)
		Ops.step(G.DT)
	var th = Time.get_ticks_usec()
	prof2[0] += td - tc
	prof2[1] += te - td
	prof2[2] += tf - te
	prof2[3] += tg - tf
	prof2[4] += th - tg
	Stretcher.step(G.DT)
	if not Prep.active():
		Obj.step(G.DT)
	Modes.step(G.DT)
	Watch.step(G.DT)
	Ferry.step(G.DT)
	Medical.hospitals_tick(G.DT)
	Faction.step(G.DT)
	Comms.step(G.DT)
	Scripted.step(G.DT)
	if randf() < 0.05:
		cleanup_bodies(false)

# Shadows: "all", "near" (only what's close to the view casts one), "off", or "auto", which starts with
# all of them and turns them down a step when the frame rate stays low (they are about half of everything
# a frame draws), and back up a step if there's plenty to spare.
var shadow_auto = 2
var shadow_low_t = 0.0
var shadow_high_t = 0.0
var shadow_ups = 0
# ---------------------------------------------------------------- graphics presets
# Low, medium and high set several things at once: how sharp the 3D picture is drawn, shadows, how far
# off men and vehicles are shown in full detail, how many soldiers there can be, and the grass.
# "verylow" is for a cheap laptop: the picture drawn smaller still, men and vehicles in full detail only close
# by, a smaller army, only twenty bodies left lying about, and the frame rate held at 30 so it runs even rather
# than racing and stalling (and the laptop keeps cooler)
const GRAPHICS = {
	"verylow": {"render_scale": 0.6, "shadow_mode": "off", "lod_dist": 30.0, "max_soldiers": 120, "grass": false, "max_bodies": 20, "fps_cap": 30},
	"low": {"render_scale": 0.75, "shadow_mode": "off", "lod_dist": 30.0, "max_soldiers": 200, "grass": false, "max_bodies": 40},
	"medium": {"render_scale": 1.0, "shadow_mode": "auto", "lod_dist": 55.0, "max_soldiers": 300, "grass": true, "max_bodies": 60},
	"high": {"render_scale": 1.0, "shadow_mode": "all", "lod_dist": 80.0, "max_soldiers": 450, "grass": true, "max_bodies": 100},
}

# which preset the settings match now ("custom" if none)
func graphics_preset() -> String:
	for k in GRAPHICS:
		var ok = true
		for f in GRAPHICS[k]:
			if str(G.settings.get(f, GRAPHICS["medium"].get(f, 0))) != str(GRAPHICS[k][f]):
				ok = false
		if ok:
			return k
	return "custom"

func set_graphics(k: String) -> void:
	# (leaving "very low" lifts its frame-rate cap again; the others don't touch one the player set)
	if graphics_preset() == "verylow" and not GRAPHICS[k].has("fps_cap"):
		G.settings["fps_cap"] = 0
	for f in GRAPHICS[k]:
		G.settings[f] = GRAPHICS[k][f]
	apply_display()
	G.settings["shadows"] = true
	shadow_auto = 2
	apply_graphics()
	apply_shadows()
	G.ui.message("Graphics: %s%s" % [k, " (grass changes with the next battle)" if G.started else ""])

func apply_graphics() -> void:
	get_viewport().scaling_3d_scale = clampf(float(G.settings.get("render_scale", 1.0)), 0.5, 1.0)

# window mode, VSync and the frame-rate cap, from the settings (the browser decides these itself, so
# there only the cap applies)
func apply_display() -> void:
	Engine.max_fps = int(G.settings.get("fps_cap", 0))
	if OS.has_feature("web") or DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if G.settings.get("vsync", true) else DisplayServer.VSYNC_DISABLED)
	var wm: String = str(G.settings.get("window_mode", "windowed"))
	var want = {"windowed": DisplayServer.WINDOW_MODE_WINDOWED, "borderless": DisplayServer.WINDOW_MODE_FULLSCREEN, "fullscreen": DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN}.get(wm, DisplayServer.WINDOW_MODE_WINDOWED)
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)

func apply_shadows() -> void:
	if sun == null:
		return
	var mode: String = G.settings.get("shadow_mode", "auto")
	if not G.settings.get("shadows", true):
		mode = "off"
	var lv: int = {"all": 2, "near": 1, "off": 0}.get(mode, shadow_auto)
	sun.shadow_enabled = lv > 0
	sun.directional_shadow_max_distance = 140.0 if lv >= 2 else 70.0

func _shadow_auto(dt: float) -> void:
	if G.settings.get("shadow_mode", "auto") != "auto" or not G.started or get_tree().paused or DisplayServer.get_name() == "headless":
		return
	var fps = Engine.get_frames_per_second()
	shadow_low_t = shadow_low_t + dt if (fps > 1.0 and fps < 38.0) else 0.0
	shadow_high_t = shadow_high_t + dt if fps >= 57.0 else 0.0
	if shadow_low_t > 5.0 and shadow_auto > 0:
		shadow_auto -= 1
		shadow_low_t = 0.0
		apply_shadows()
		G.ui.message("Shadows turned down to keep the frame rate up (Settings, Shadows, to choose for yourself)")
	elif shadow_high_t > 30.0 and shadow_auto < 2 and shadow_ups < 1:
		shadow_auto += 1
		shadow_ups += 1
		shadow_high_t = 0.0
		apply_shadows()

# In a browser a big battle's physics step can take nearly the whole sixtieth of a second it stands for.
# The engine then runs up to eight steps for every picture to keep the clock true, and the picture rate
# collapses: 100 men measured 7.6 steps and 118 ms of physics to a picture, 9 ms of drawing, 8 pictures
# a second. So when the steps are heavy, no more than two are run to a picture: the battle runs slow
# instead (two-thirds speed, measured in that case) and shows 20 pictures a second.
var step_avg = 0.0
var step_cap_t = 0.0

var far_slow = false
var rate_hold = 0.0
var rate_said = false
func _step_cap(dt: float) -> void:
	if "--far3" in G.user_args():
		far_slow = true
	if "--hz30" in G.user_args():
		_rate(true)
		return
	# (in a browser, in a finished desktop build, or when a test asks for it: not in the tests, which
	# must come out the same every time)
	if not OS.has_feature("web") and OS.is_debug_build() and not ("--stepcap" in G.user_args()):
		return
	step_avg = lerpf(step_avg, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, 0.05)
	step_cap_t -= dt
	if step_cap_t > 0.0:
		return
	step_cap_t = 1.0
	# Heavy steps: no more than two to a picture, and the far-off living think less often (see _sim_step).
	# (Going over to thirty steps a second, each a thirtieth of a second of battle, was tried here. In a
	# browser with 119 men a step at thirty took 35 ms where a step at sixty took 16 to 20: what a step
	# costs goes with how much battle it covers, since nearly all of it is men thinking on their own
	# timers. At thirty the battle ran at 74% of its speed and 11 pictures a second; at sixty, 62 to 68%
	# and 19 to 20. It is still there for tests as --hz30.)
	if step_avg > 8.0:
		Engine.max_physics_steps_per_frame = 2
		far_slow = true
	elif step_avg < 5.5:
		Engine.max_physics_steps_per_frame = 8
		far_slow = false
	# (Drawing in the distance inside which bodies are fully simulated while the steps are heavy was tried
	# here: with the camera down among 100 men it took the simulated living from 16 to 3 and the battle
	# ran 1.5% faster. Simulated bodies are not where the time goes: about two-thirds of a step is the
	# game's own per-man logic, spread thin, and the physics engine itself about an eighth.)

func _process(dt: float) -> void:
	if not SessionLog._started:
		SessionLog.start()
	SessionLog.frame(dt)
	_shadow_auto(dt)
	_step_cap(dt)
	if G.started:
		_cycle_step(dt * Engine.time_scale)
	var hp0 = Time.get_ticks_usec()
	G.fx.update_callouts(dt)
	var hp1 = Time.get_ticks_usec()
	G.ui.update_hud(dt)
	G.hp["callouts"] = G.hp.get("callouts", 0) + hp1 - hp0
	G.hp["HUD labels and cards"] = G.hp.get("HUD labels and cards", 0) + Time.get_ticks_usec() - hp1
	for f in point_flags:
		if is_instance_valid(f):
			f.get_child(1).rotation.y = sin(Time.get_ticks_msec() * 0.003 + f.position.x) * 0.3

func on_kill(_s, _attacker) -> void:
	SessionLog.kill()
	G.audio.speech.on_kill(_s, _attacker)
	Obj.on_death(_s)
	Scripted.on_death(_s)
	if G.mode == "deathmatch" and not G.over:
		for t in range(2):
			if G.score[t] >= G.limit:
				end_game(t)

func end_game(t: int) -> void:
	if G.over or G.attract:
		return
	G.win_team = t
	G.audio.speech.on_end(t)
	Career.battle_ended(t, G.sim_time)
	SessionLog.battle_over(t)
	if G.user_args().has("--enddbg"):
		print("ENDGAME team ", t, " at ", G.sim_time, " ", get_stack())
	G.over = true
	# a cease-fire, through the aftermath and the result: the shooting stops, the medics see to the wounded.
	# Not against the dead (they don't stop) - nor in a sandbox with nothing to win.
	G.ceasefire = not (G.mode in ["horde", "hive"] or Modes.horde_endless) and G.soldiers.all(func(s): return not s.zombie or s.state == "dead")
	if G.ceasefire:
		for s in G.soldiers:
			s.decide_t = minf(s.decide_t, randf_range(0.0, 0.4))
	if G.player != null:
		G.pc.leave_soldier()
	if _finish_ok():
		_finish_start(t)
		return
	if _after_ok():
		_after_start(t)
		return
	_finish_end(t)

# ---------------------------------------------------------------- the slow-motion finish
# When a battle ends the result doesn't come up at once: for a few seconds everything runs at a quarter
# speed while the camera circles the last thing that happened (the shell that settled it, or the last
# man to fall), then the result is shown. Any key or click skips it. It isn't a recording played back:
# it's the end of the battle itself, slowed down.
var finish_left = 0.0
var finish_team = 0
var finish_p = Vector3.ZERO
var finish_a = 0.0
var finish_ms = 0

func _finish_ok() -> bool:
	# (not in the automatic tests, which end battles by the dozen and wait on what follows)
	var testing = not G.user_args().is_empty() and _arg("finishshot", "") == ""
	return G.settings.get("finish_cam", true) and not testing and DisplayServer.get_name() != "headless" and not G.editor.active

func _finish_start(t: int) -> void:
	finish_team = t
	finish_skipped = false
	finish_left = 4.5
	finish_ms = Time.get_ticks_msec()
	var cap = "The field is %s" % ("ours" if t == 0 else "theirs")
	finish_p = G.world.capture
	if G.sim_time - float(Combat.last_boom["t"]) < 2.5 and float(Combat.last_boom["pow"]) >= 1.0:
		finish_p = Combat.last_boom["p"]
		cap = "The last shell"
	elif G.sim_time - float(Combat.last_kill["t"]) < 6.0:
		finish_p = Combat.last_kill["p"]
		cap = "The last to fall: %s" % str(Combat.last_kill["name"])
	finish_p.y = G.world.ground_y(finish_p.x, finish_p.z) + 1.0
	var cam = get_viewport().get_camera_3d()
	finish_a = atan2(cam.global_position.z - finish_p.z, cam.global_position.x - finish_p.x) if cam != null else 0.0
	Engine.time_scale = 0.22
	G.ui.finish_bars(true, cap)
	if not RenderingServer.frame_pre_draw.is_connected(_finish_cam):
		RenderingServer.frame_pre_draw.connect(_finish_cam)

# (run just before each frame is drawn, so it has the last word on where the camera is)
func _finish_cam() -> void:
	if finish_left <= 0.0:
		return
	var now = Time.get_ticks_msec()
	var real = (now - finish_ms) / 1000.0
	finish_ms = now
	finish_left -= real
	finish_a += real * 0.28
	var cam = get_viewport().get_camera_3d()
	if cam != null:
		var k = clampf(1.0 - finish_left / 4.5, 0.0, 1.0)
		var rad = lerpf(11.0, 7.5, k)
		var from = finish_p + Vector3(cos(finish_a) * rad, lerpf(4.5, 2.2, k), sin(finish_a) * rad)
		from.y = maxf(from.y, G.world.ground_y(from.x, from.z) + 1.2)
		cam.global_position = from
		cam.look_at(finish_p, Vector3.UP)
		cam.force_update_transform()      # (this late in the frame the move isn't passed on to the renderer otherwise)
	if finish_left <= 0.0:
		_finish_stop()

func _finish_stop() -> void:
	if finish_left > -50.0:
		finish_left = -99.0
		Engine.time_scale = 1.0
		if _after_ok() and not finish_skipped:
			_after_start(finish_team)
			return
		G.ui.finish_bars(false, "")
		_finish_end(finish_team)

var finish_skipped = false

func _input(ev: InputEvent) -> void:
	var press = (ev is InputEventKey and ev.pressed) or (ev is InputEventMouseButton and ev.pressed)
	if finish_left > 0.0 and press:
		# (a key or a click skips the slow motion and the aftermath both)
		finish_skipped = true
		finish_left = 0.0
		_finish_stop()
		get_viewport().set_input_as_handled()
	elif after_left > 0.0 and press:
		after_left = 0.0
		_after_stop()
		get_viewport().set_input_as_handled()

# ---------------------------------------------------------------- the aftermath
# After the slow-motion finish (or straight away, if that's off), before the result comes up: the camera
# drifts for a few seconds over what the battle left - a wreck still burning, the wounded and the medics
# working on them, where the last shell came down - with the smoke still hanging and the wounded crying
# out. The battle is still running under it (the medics carry on). Any key or click skips it. Settings:
# "Aftermath before the result".
var AFTER_T = 9.0
var after_left = 0.0
var after_pts: Array = []        # [where, what it is]
var after_ms = 0
var after_team = 0
var after_moan = 0.0
var after_cam0 = Transform3D()
var after_step = 0.0             # (tests: a fixed step a frame, in place of the clock)

func _after_ok() -> bool:
	var testing = not G.user_args().is_empty() and _arg("finishshot", "") == ""
	return bool(G.settings.get("aftermath", true)) and not testing and DisplayServer.get_name() != "headless" and not G.editor.active and not G.attract

func _after_points(t: int) -> Array:
	var out = []
	# a wreck, burning if there is one, near where the fighting was
	var hot: Vector3 = Combat.last_kill["p"] if G.sim_time - float(Combat.last_kill["t"]) < 60.0 else G.world.capture
	var best = null
	var bs = -1e9
	for v in G.vehicles:
		if v.spec.get("air", false) or v.spec.get("static", false):
			continue
		if not (v.dead or v.burning):
			continue
		var sc = (30.0 if v.burning or v.dead else 0.0) - G.dist2d(v.pos, hot) * 0.2
		if sc > bs:
			bs = sc
			best = v
	if best != null:
		var whose = G.TEAM_NAMES[best.team] + "'s " if best.team >= 0 and best.team < G.TEAM_NAMES.size() else "A "
		out.append([best.pos + Vector3(0, 1.0, 0), whose + str(best.spec["name"]).to_lower() + (", burning" if best.burning else ", knocked out")])
	# the wounded, and a medic with them if there is one
	var hurt = G.soldiers.filter(func(s): return s.state in ["wounded", "down"] and not s.zombie)
	var hb = null
	var hn = 0
	for s in hurt:
		var n = 0
		for o in hurt:
			if G.dist2d(o.pos, s.pos) < 12.0:
				n += 1
		if n > hn:
			hn = n
			hb = s
	if hb != null:
		var medic = false
		for o in G.soldiers_near(hb.pos):
			if o.state == "alive" and o.cls == "medic" and G.dist2d(o.pos, hb.pos) < 12.0:
				medic = true
		out.append([hb.pos + Vector3(0, 0.6, 0), "A medic at work" if medic else ("The wounded, waiting for the medics" if hn > 1 else "One of the wounded")])
	# where the last shell came down; or, with little else to see, the ground they fought over
	var lb = Combat.last_boom
	if G.sim_time - float(lb["t"]) < 90.0:
		out.append([lb["p"] + Vector3(0, 0.8, 0), "Where the last shell came down"])
	if out.size() < 2:
		out.append([G.world.capture + Vector3(0, 0.8, 0), "The ground they fought over"])
	# (the ones far apart from each other only; and ground under each)
	var keep = []
	for p in out:
		var ok = true
		for q in keep:
			if G.dist2d(q[0], p[0]) < 10.0:
				ok = false
		if ok:
			p[0].y = maxf(p[0].y, G.world.ground_y(p[0].x, p[0].z) + 0.6)
			p.append(_after_angle(p[0], keep.size()))
			keep.append(p)
	return keep

# the side to drift round it from: the first of eight where nothing (a wall, sandbags, a house) stands
# between the camera and the thing, all the way through its drift
func _after_angle(p: Vector3, i: int) -> float:
	for k in range(8):
		var a0 = 0.7 + i * 2.1 + k * TAU / 8.0
		var clear = true
		for f in [0.0, 0.5, 1.0]:
			var a = a0 + f * 0.45
			var r = lerpf(13.0, 11.0, f)
			var from = p + Vector3(cos(a) * r, lerpf(6.5, 5.0, f), sin(a) * r)
			from.y = maxf(from.y, G.world.ground_y(from.x, from.z) + 1.5)
			var hit = G.ray(from, p, G.L_WORLD)
			if not hit.is_empty() and (hit.position as Vector3).distance_to(p) > 1.5:
				clear = false
				break
		if clear:
			return a0
	return 0.7 + i * 2.1

func _after_start(t: int) -> void:
	after_pts = _after_points(t)
	if after_pts.is_empty():
		G.ui.finish_bars(false, "")
		_finish_end(t)
		return
	after_team = t
	AFTER_T = clampf(after_pts.size() * 3.2, 6.0, 9.6)
	after_left = AFTER_T
	after_ms = Time.get_ticks_msec()
	after_moan = 0.8
	var cam = get_viewport().get_camera_3d()
	after_cam0 = cam.global_transform if cam != null else Transform3D()
	G.ui.finish_bars(true, after_pts[0][1])
	if not RenderingServer.frame_pre_draw.is_connected(_after_cam):
		RenderingServer.frame_pre_draw.connect(_after_cam)

# the camera for stop i at time k (0..1) of its share: drifting round it, a little above
func _after_view(i: int, k: float) -> Array:
	var p: Vector3 = after_pts[i][0]
	var a = float(after_pts[i][2]) + k * 0.45
	var from = p + Vector3(cos(a) * lerpf(13.0, 11.0, k), lerpf(6.5, 5.0, k), sin(a) * lerpf(13.0, 11.0, k))
	from.y = maxf(from.y, G.world.ground_y(from.x, from.z) + 1.5)
	return [from, p]

func _after_cam() -> void:
	if after_left <= 0.0:
		return
	var now = Time.get_ticks_msec()
	var real = (now - after_ms) / 1000.0 if after_step <= 0.0 else after_step
	after_ms = now
	after_left -= real
	var n = after_pts.size()
	var el = clampf(AFTER_T - after_left, 0.0, AFTER_T)
	var seg = AFTER_T / n
	var i = mini(n - 1, int(el / seg))
	var k = (el - i * seg) / seg
	var v = _after_view(i, k)
	# (eased in from where the last view was, over the first second of each stop)
	var e = clampf((el - i * seg) / 1.2, 0.0, 1.0)
	e = e * e * (3.0 - 2.0 * e)
	var from: Vector3 = v[0]
	var at: Vector3 = v[1]
	if e < 1.0:
		var pf: Vector3
		var pa: Vector3
		if i == 0:
			pf = after_cam0.origin
			pa = after_cam0.origin - after_cam0.basis.z * 20.0
		else:
			var pv = _after_view(i - 1, 1.0)
			pf = pv[0]
			pa = pv[1]
		from = pf.lerp(from, e)
		at = pa.lerp(at, e)
	var cam = get_viewport().get_camera_3d()
	if cam != null:
		cam.global_position = from
		cam.look_at(at, Vector3.UP)
		cam.force_update_transform()
	if G.ui.fin_label != null and not G.ui.fin_label.text.begins_with(after_pts[i][1]):
		G.ui.finish_bars(true, after_pts[i][1])
	# the wounded near what you're looking at cry out now and then
	after_moan -= real
	if after_moan <= 0.0:
		after_moan = randf_range(1.0, 2.0)
		var hurt = G.soldiers_near(at).filter(func(s): return s.state in ["wounded", "down"] and not s.zombie and G.dist2d(s.pos, at) < 25.0)
		if not hurt.is_empty():
			var s = G.pick(hurt)
			if randf() < 0.3 and G.audio.speech != null:
				G.audio.speech.bark(s, G.pick(["Medic!", "Help!", "I'm hit!"]))
			else:
				G.audio.voice(s, "pain")
	if after_left <= 0.0:
		_after_stop()

func _after_stop() -> void:
	if after_left > -50.0:
		after_left = -99.0
		G.ui.finish_bars(false, "")
		_finish_end(after_team)

func _finish_end(t: int) -> void:
	G.ui.show_win(t)
	G.audio.sting(t == 0)
	var dres = Modes.daily_over(t)
	if dres != "":
		G.ui.message(dres)
	if Campaign.active:
		var res = Campaign.battle_over(t)
		G.ui.campaign_result(res)

func on_point_changed(i: int, prev: int, owner: int) -> void:
	var pt = Obj.points[i]
	_set_flag_color(point_flags[i] if i < point_flags.size() else null, G.TEAM_BAND[owner] if owner >= 0 else Color(0.85, 0.85, 0.85))
	if owner >= 0:
		Support.earn(owner, 10)
		G.ui.message("%s captured point %s" % [G.TEAM_NAMES[owner], pt["name"]])
		# (an assault: each flag taken for the first time brings a quarter of the attackers' starting tickets
		# back, so a push that's working keeps going. Without it a valley assault was a twelve-minute grind
		# through five flags on the tickets it started with, and was lost at the second flag as often as not)
		if G.mode == "assault" and owner == 0 and not pt.get("bonus_given", false) and Obj.tickets.size() > 0:
			pt["bonus_given"] = true
			var bonus = maxi(5, int(round(G.limit * 0.25))) if G.limit < 100000 else 25
			Obj.tickets[0] += bonus
			G.ui.message("Point %s taken: +%d tickets" % [pt["name"], bonus])
		G.ui.radio(owner, "Point %s is ours!" % pt["name"])
		for s in G.soldiers:
			if s.state != "dead" and s.team < 2:
				if s.team == owner:
					Morale.boost(s, 10.0)
				else:
					Morale.shock(s, 6.0)
	elif prev >= 0:
		G.ui.message("%s lost point %s" % [G.TEAM_NAMES[prev], pt["name"]])
	for q in G.squads:
		q["obj_t"] = -1.0

# ---------------------------------------------------------------- flags
func _make_flag(col: Color, big: bool) -> Node3D:
	var g = Node3D.new()
	var pole = MeshInstance3D.new()
	var pm = BoxMesh.new()
	pm.size = Vector3(0.08, 3.2, 0.08)
	pole.mesh = pm
	pole.position.y = 1.6
	g.add_child(pole)
	var fl = MeshInstance3D.new()
	var fm = BoxMesh.new()
	fm.size = Vector3(0.9, 0.55, 0.03)
	fl.mesh = fm
	var mat = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fl.material_override = mat
	fl.position = Vector3(0.47, 2.85, 0)
	g.add_child(fl)
	var ring = MeshInstance3D.new()
	var tm = TorusMesh.new()
	tm.inner_radius = 7.6 if big else 1.2
	tm.outer_radius = 8.0 if big else 1.45
	ring.mesh = tm
	var rm = StandardMaterial3D.new()
	rm.albedo_color = Color(col.r, col.g, col.b, 0.6)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = rm
	ring.scale = Vector3(1, 0.05, 1)
	ring.position.y = 0.1
	g.add_child(ring)
	markers.add_child(g)
	return g

func _set_flag_color(f: Node3D, col: Color) -> void:
	if f == null:
		return
	f.get_child(1).material_override.albedo_color = col
	f.get_child(2).material_override.albedo_color = Color(col.r, col.g, col.b, 0.6)

func refresh_markers() -> void:
	for c in markers.get_children():
		c.queue_free()
	spawn_flags = []
	for t in range(G.team_count()):
		spawn_flags.append(_make_flag(G.TEAM_BAND[t], false))
	for t in range(G.team_count()):
		var p: Vector3 = G.world.spawn[t]
		spawn_flags[t].position = Vector3(p.x, G.world.ground_y(p.x, p.z), p.z)
	point_flags = []
	var pts = Obj.points
	if not G.started:
		pts = []
		for o in G.world.objectives:
			pts.append({"p": o["p"], "name": o["name"], "owner": -1})
	for pt in pts:
		var f = _make_flag(G.TEAM_BAND[pt["owner"]] if pt["owner"] >= 0 else Color(0.85, 0.85, 0.85), true)
		var c: Vector3 = pt["p"]
		f.position = Vector3(c.x, G.world.ground_y(c.x, c.z), c.z)
		var lbl = Label3D.new()
		lbl.text = pt["name"]
		lbl.font_size = 96
		lbl.pixel_size = 0.02
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.no_depth_test = true
		lbl.modulate = Color(1, 1, 1, 0.85)
		lbl.position = Vector3(0, 5.0, 0)
		f.add_child(lbl)
		point_flags.append(f)

# ---------------------------------------------------------------- automatic test (run by the GitHub build)
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, true).timeout

func _report(tag: String) -> void:
	var bl = []
	for st in Build.sites:
		bl.append("%s%d:%s" % [st["kind"], st["team"], "dead" if st["dead"] else ("ok" if st["done"] else "%d%%" % int(100.0 * st["work"] / st["need"]))])
	var lean_n = 0
	var ctypes = {}
	for o in G.soldiers:
		if o.state == "alive" and o.in_cover and o.cover != null:
			ctypes[o.cover.type] = ctypes.get(o.cover.type, 0) + 1
			if o.cover.type == "wall" and o.cover.side != 0.0:
				lean_n += 1
	print("AUTOTEST %s | cover types %s" % [tag, str(ctypes)])
	var qo = []
	for q in G.squads:
		qo.append("%d:%s" % [q["team"], str(q.get("obj", -1))])
	print("AUTOTEST %s | squad objectives %s" % [tag, " ".join(qo)])
	print("AUTOTEST %s | builds %s | spawnable %s | wall-leaners %d" % [tag, ", ".join(bl), str([Build.can_respawn(0), Build.can_respawn(1)]), lean_n])
	var alive = [G.alive_count(0), G.alive_count(1)]
	var dead = G.soldiers.filter(func(s): return s.state == "dead").size()
	var ms = (tick_us / 1000.0) / maxi(tick_n, 1)
	var mor = [0.0, 0.0]
	var brk = [0, 0]
	var low = [0, 0]
	var cnt = [0, 0]
	for o in G.soldiers:
		if o.state == "alive" and o.team < 2:
			mor[o.team] += o.morale
			cnt[o.team] += 1
			if o.broken:
				brk[o.team] += 1
			if o.ammo_frac() < 0.3:
				low[o.team] += 1
	var leaders = 0
	for q in G.squads:
		if q.get("leader") != null and is_instance_valid(q["leader"]) and q["leader"].state != "dead":
			leaders += 1
	print("AUTOTEST %s | morale %d/%d broken %d/%d lowammo %d/%d leaders %d/%d squads | routs %d/%d shots %d/%d hits %d/%d" % [tag, int(mor[0] / maxi(cnt[0], 1)), int(mor[1] / maxi(cnt[1], 1)), brk[0], brk[1], low[0], low[1], leaders, G.squads.size(), Stats.teams[0]["routs"], Stats.teams[1]["routs"], Stats.teams[0]["shots"], Stats.teams[1]["shots"], Stats.teams[0]["hits"], Stats.teams[1]["hits"]])
	var vs = []
	for v in G.vehicles:
		var crew = 0
		for q in v.seats:
			if q != null:
				crew += 1
		vs.append("%s%d hp%d crew%d spd%.1f%s%s" % [v.kind, v.team, int(v.hp), crew, v.speed, " WRECK" if v.dead else "", (" st%d d%.0f" % [v.mission.get("stage", -1), G.dist2d(v.pos, v.mission.get("drop", v.pos))]) if v.mission != null else ""])
	var rid = 0
	var chu = 0
	for o in G.soldiers:
		if o.state == "riding":
			rid += 1
		elif o.state == "chute":
			chu += 1
	print("AUTOTEST %s | vehicles: %s | riding %d chute %d" % [tag, ", ".join(vs), rid, chu])
	var cen = []
	for t in range(G.team_count()):
		var c = Vector3.ZERO
		var n = 0
		for o in G.soldiers:
			if o.team == t and o.state != "dead":
				c += o.pos
				n += 1
		cen.append("t%d spawn(%d,%d) avg(%d,%d)" % [t, int(G.world.spawn[t].x), int(G.world.spawn[t].z), int(c.x / maxi(n, 1)), int(c.z / maxi(n, 1))])
	print("AUTOTEST %s | %s" % [tag, " ".join(cen)])
	var kn = _knee_stats()
	print("AUTOTEST %s | knees ok/backward: body %d/%d, target %d/%d" % [tag, kn[0], kn[1], kn[2], kn[3]])
	print("AUTOTEST %s | teams %d alive %s" % [tag, G.team_count(), str(range(G.team_count()).map(func(t): return G.alive_count(t)))])
	print("AUTOTEST %s | prof vehicles %.2f soldiers %.2f ms/tick" % [tag, prof[0] / 1000.0 / maxi(tick_n, 1), prof[1] / 1000.0 / maxi(tick_n, 1)])
	prof = [0, 0]
	var inb = 0
	for o in G.soldiers:
		if o.state == "alive" and Squad._building_at(o.pos) != null:
			inb += 1
	print("AUTOTEST %s | soldiers inside buildings %d" % [tag, inb])
	print("AUTOTEST %s | squad events %s | ammo %s | officers %s" % [tag, str(Squad.events), str(AmmoShare.events), str(range(G.team_count()).map(func(t): return Commander.officer(t) != null))])
	print("AUTOTEST %s | alive %d v %d | dead %d | score %d-%d | sim %.2f ms/tick" % [tag, alive[0], alive[1], dead, G.score[0], G.score[1], ms])
	tick_us = 0
	tick_n = 0

func _autotest() -> void:
	print("AUTOTEST start")
	var scen = [["town", "capture", 30.0, "truck"], ["field", "capture", 30.0, "para"], ["trenches", "capture", 30.0, "truck"], ["valley", "capture", 60.0, "truck"],
		["valley", "frontline", 75.0, "heli"], ["front", "assault", 50.0, "para"], ["town", "laststand", 45.0, "truck"],
		["field", "capture", 40.0, "truck", 4, "night"], ["town", "deathmatch", 30.0, "para", 3, "dusk"],
		["field", "destroy", 45.0, "truck"], ["town", "breakthrough", 35.0, "truck"], ["field", "sabotage", 35.0, "truck"], ["town", "siege", 35.0, "truck"], ["factory", "capture", 35.0, "truck"],
		["field", "horde", 30.0, "truck"], ["town", "koth", 25.0, "truck"], ["field", "escort", 30.0, "truck"], ["field", "rescue", 25.0, "truck"], ["town", "general", 30.0, "truck"], ["river", "frontline", 30.0, "truck"]]
	var only = _arg("scen", "")
	for sc in scen:
		var m = sc[0]
		if only != "" and only != m + ":" + sc[1]:
			continue
		var tag = m + "/" + sc[1]
		var nteams = sc[4] if sc.size() > 4 else 2
		G.settings["time"] = sc[5] if sc.size() > 5 else "day"
		apply_time()
		tag += " %dt %s" % [nteams, G.settings["time"]]
		start_game({"map": m, "mode": sc[1], "size": 10, "limit": 100, "reinforce": true, "armor": "heavy", "reinf_mode": sc[3], "teams": nteams})
		await _wait(12.0)
		_report(tag + " 12s")
		var s = null
		for o in G.soldiers:
			if o.state == "alive":
				s = o
				break
		if s != null:
			G.pc.possess(s)
			await _wait(3.0)
			if G.player != null:
				G.pc.leave_soldier()
		# orders: send three soldiers somewhere and a squad following someone
		var picked = G.soldiers.filter(func(o): return o.team == 0 and o.state == "alive" and o.vehicle == null).slice(0, 3)
		var goal = G.world.spawn[0] + Vector3(6, 0, 6)
		for o in picked:
			o.order = {"mode": "move", "point": goal}
			o.decide_t = 0.0
		var lead = null
		for o in G.soldiers:
			if o.team == 1 and o.state == "alive" and o.vehicle == null and o.squad != null and o.squad["members"].size() > 2:
				lead = o
				break
		if lead != null:
			G.pc._toggle_follow(lead)
		Combat.explode(G.world.capture + Vector3(0, 0.5, 0), null, 1.0)
		Combat.mortar_strike(G.world.capture, 4)
		if sc.size() <= 4:
			for t in range(2):
				Support.points[t] = 200
			Support.call_in(0, "gunship", G.world.capture)
			Support.call_in(0, "airstrike", G.world.capture)
			Support.call_in(1, "armoredcar", G.world.capture)
			Support.call_in(1, "halftrack", G.world.capture)
			Support.call_in(0, "motorbike", G.world.capture)
			Support.call_in(1, "artillery", G.world.capture)
		await _wait(10.0)
		var dd = []
		for o in picked:
			if is_instance_valid(o) and o.state == "alive":
				dd.append(int(G.dist2d(o.pos, goal)))
		var fd = []
		if lead != null and is_instance_valid(lead):
			for mb in lead.squad["members"]:
				if is_instance_valid(mb) and mb != lead and mb.state == "alive":
					fd.append(int(G.dist2d(mb.pos, lead.pos)))
		print("AUTOTEST %s | ordered soldiers dist to goal %s | followers dist to leader %s" % [tag, str(dd), str(fd)])
		await _wait(maxf(1.0, sc[2] - 25.0))
		_report(tag + " %ds" % int(sc[2]))
		var pts = []
		for pt in Obj.points:
			pts.append("%s:%d%s" % [pt["name"], pt["owner"], "*" if pt["contested"] else ""])
		print("AUTOTEST %s | points %s | %s | over=%s" % [tag, " ".join(pts), Obj.status_text(), G.over])
	print("AUTOTEST done")
	get_tree().quit()

# ---------------------------------------------------------------- screenshot mode (development aid)
# --shot=OUTDIR [--map=town] [--wait=6] [--size=6]
func _arg(name: String, def: String) -> String:
	for a in G.user_args():
		if a.begins_with("--" + name + "="):
			return a.substr(name.length() + 3)
	return def

func _snap(dir: String, name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir + "/" + name + ".png")

func _look(from: Vector3, at: Vector3) -> void:
	G.pc.free_pos = from
	var d = at - from
	G.pc.free_yaw = atan2(d.x, d.z)
	G.pc.free_pitch = atan2(d.y, Vector2(d.x, d.z).length())
	await get_tree().process_frame
	await get_tree().process_frame

func _shot_mode(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = _arg("time", "day")
	apply_time()
	G.ui.visible = false
	G.pc.force_free = true
	await _wait(0.5)
	start_game({"map": _arg("map", "town"), "mode": _arg("mode", "capture"), "size": int(_arg("size", "6")), "limit": 9999, "reinforce": true,
		"armor": _arg("armor", "light"), "reinf_mode": _arg("reinf", "truck"), "teams": int(_arg("teams", "2")),
		"factions": (_arg("fac", "army,army") + ",army,army").split(","), "armies": _arg("armies", "1") != "0"})
	if _arg("milshot", "") != "":
		# a few militia fighters and a technical up close
		await _wait(1.0)
		var ms = G.soldiers.filter(func(x): return x.team == 0 and x.state == "alive" and x.vehicle == null)
		if not ms.is_empty():
			var m0 = ms[0]
			var f0 = Vector3(sin(m0.body_yaw), 0, cos(m0.body_yaw))
			await _look(m0.pos + f0 * 4.0 + Vector3(1.5, 1.7, 0), m0.pos + Vector3(0, 1.0, 0))
			await _snap(dir, "militia")
	if _arg("faceshot", "") != "":
		# a line of soldiers seen close up: faces, then the whole kit
		for s0 in G.soldiers.duplicate():
			if s0.state != "dead":
				s0.queue_free()
				G.soldiers.erase(s0)
		var bnd2: Rect2 = G.world.bounds
		var cp: Vector3 = G.world.capture
		for tries in range(300):
			var q2 = Vector3(randf_range(bnd2.position.x + 30, bnd2.end.x - 30), 0, randf_range(bnd2.position.y + 30, bnd2.end.y - 30))
			if G.world.cols_in_rect(q2.x - 10, q2.z - 10, q2.x + 10, q2.z + 10).is_empty() and not G.world.in_water(q2.x, q2.z):
				cp = q2
				break
		var row = []
		for i in range(5):
			var sx = spawn_soldier(int(_arg("fteam", "0")), cp.x + (i - 2) * 0.9, cp.z, "")
			if sx != null:
				sx.order = {"mode": "hold", "point": sx.pos}
				sx.face(0.0)
				if _arg("fwid", "") != "":
					sx.set_weapon(_arg("fwid", "").split(",")[i % _arg("fwid", "").split(",").size()])
				if _arg("fcls", "") != "":
					sx.set_class(_arg("fcls", "").split(",")[i % _arg("fcls", "").split(",").size()])
				if _arg("fbayo", "") != "" and i % 2 == 1:
					sx.set_weapon("rifle")
					sx.fix_bayonet()
				if _arg("fbayo", "") != "" and i == 4:
					sx.to_sidearm()
				row.append(sx)
		await _wait(1.2)
		for sx in row:
			sx.face(0.0)
			sx.aim_yaw = 0.0
		await _wait(0.4)
		await _look(cp + Vector3(0.0, 1.62, 2.3), cp + Vector3(0, 1.5, 0))
		await _snap(dir, "faces")
		await _look(cp + Vector3(1.2, 1.4, 4.6), cp + Vector3(0, 0.9, 0))
		await _snap(dir, "kit")
		await _look(cp + Vector3(2.4, 1.7, 1.2), cp + Vector3(0.4, 1.3, 0))
		await _snap(dir, "kit_side")
	if _arg("zombieshot", "") != "":
		# a mixed pack of the dead walking past, each with its own gait
		for s0 in G.soldiers.duplicate():
			if s0.state != "dead":
				s0.queue_free()
				G.soldiers.erase(s0)
		var zc: Vector3 = _free_spot(G.world.capture)
		var bait = spawn_soldier(0, zc.x - 26.0, zc.z, "pistol")
		bait.order = {"mode": "hold", "point": bait.pos}
		bait.mag = 0
		bait.reserve = 0
		var kinds = ["walker", "walker", "walker", "runner", "brute", "armored", "bloater", "spitter", "walker", "runner"]
		for i in range(kinds.size()):
			Soldier.zombie_next = kinds[i]
			var zz = spawn_soldier(1, zc.x + (i % 5) * 1.6, zc.z - 4.0 + (i / 5) * 3.0 + (i % 5) * 0.8, "pistol")
			Soldier.zombie_next = ""
			if zz != null:
				Modes.make_zombie(zz, kinds[i])
		await _wait(float(_arg("zombieshot", "2.0")))
		print("ZOMBIESHOT spits ", Modes.spits.size(), " puddles ", Modes.puddles.size(), " bait hp ", bait.hp)
		await _look(zc + Vector3(-6.0, 1.8, 9.0), zc + Vector3(-6.0, 1.0, 0))
		await _snap(dir, "zombies")
		await _wait(0.6)
		await _snap(dir, "zombies2")
	if _arg("rocketshot", "") != "":
		# a bazooka round in flight, seen from the side
		var rp0: Vector3 = _free_spot(G.world.capture + Vector3(10, 0, 10))
		var shooter = spawn_soldier(0, rp0.x, rp0.z, "rpg")
		shooter.order = {"mode": "hold", "point": shooter.pos}
		await _wait(0.5)
		var o0 = shooter.pos + Vector3(0, 1.5, 0)
		Combat.launch_rocket(shooter, o0 + Vector3(0, 1.0, 0), Vector3(1, 0.1, 0).normalized())
		await _wait(float(_arg("rocketshot", "0.6")))
		var rk = Combat.rockets[0]["p"] if not Combat.rockets.is_empty() else o0 + Vector3(25, 0, 0)
		if not Combat.rockets.is_empty():
			var rm = Combat.rockets[0]["mesh"]
			print("ROCKETSHOT mesh ", rm.global_position, " vis ", rm.is_visible_in_tree(), " kids ", rm.get_child_count(), " cam ", get_viewport().get_camera_3d().global_position)
		print("ROCKETSHOT rockets ", Combat.rockets.size(), " at ", rk)
		# the camera position takes two frames to apply: aim where the rocket will be by then
		var still = G.fx.rocket_model(false)
		G.fx.add_child(still)
		still.global_position = rk + Vector3(1.6, 0.6, 0.5)
		still.look_at(still.global_position + Vector3(1, 0.1, 0), Vector3.UP)
		for k in range(6):
			G.fx.rocket_trail(still.global_position - Vector3(0.6 + k * 0.5, 0.05 * k, 0))
		await _look(rk + Vector3(1.0, 0.8, 3.2), rk + Vector3(1.6, 0.1, 0))
		await _wait(0.3)
		await _snap(dir, "rocket")
		print("ROCKETSHOT cam after ", get_viewport().get_camera_3d().global_position, " rockets ", Combat.rockets.size())
	if _arg("stretchshot", "") != "":
		# a stretcher run back to the field hospital, and a medic dragging a man in with both hands
		var home: Vector3 = _free_spot(G.world.capture + Vector3(-40, 0, 0))
		var fw = Vector3(1, 0, 0)
		var hsp = _free_spot(home)
		Build.place("hospital", 0, hsp, fw, true)
		var groups = [[hsp + Vector3(70, 0, 0), 2], [hsp + Vector3(26, 0, -16), 1]]
		var ws = []
		for g in groups:
			var wp = _free_spot(g[0])
			var w = spawn_soldier(0, wp.x, wp.z, "rifle")
			force_cls = ["medic"]
			spawn_soldier(0, wp.x + 5.0, wp.z + 1.0, "")
			force_cls = []
			if g[1] == 2:
				spawn_soldier(0, wp.x - 5.0, wp.z - 1.0, "rifle")
			ws.append(w)
		await _wait(0.4)
		for w in ws:
			w.hp = 30.0
			w.make_wounded()
			w.bleed = 0.0
		await _wait(float(_arg("stretchshot", "7")))
		for w in ws:
			var c: Vector3 = w.parts[1].global_position
			await _look(c + (Vector3(1.5, 1.5, 4.2) if w.has_meta("stretcher") else Vector3(2.8, 2.6, -2.8)), c + Vector3(0, -0.1, 0))
			await _wait(0.2)
			await _snap(dir, "stretcher" if w.has_meta("stretcher") else ("drag" if w.dragger != null else "medic_%s" % w.state))
	if _arg("chuteshot", "") != "":
		var cq: Vector3 = _free_spot(G.world.capture)
		var para = spawn_soldier(0, cq.x, cq.z, "rifle")
		para.start_chute(cq + Vector3(0, 60, 0))
		await _wait(float(_arg("chuteshot", "2")))
		var pp: Vector3 = para.pos
		await _look(pp + Vector3(0, 2.0, 6.5), pp + Vector3(0, 2.4, 0))
		await _snap(dir, "chute_front")
		pp = para.pos
		await _look(pp + Vector3(6.5, 1.0, 0.5), pp + Vector3(0, 2.4, 0))
		await _snap(dir, "chute_side")
	if _arg("nightshot", "") != "":
		# two men with weapon lights sweeping a street, then the same with night vision on
		var c1: Vector3 = _free_spot(G.world.capture)
		var lights = []
		for k in range(2):
			var m = spawn_soldier(0, c1.x + k * 2.5, c1.z, "rifle")
			m.order = {"mode": "hold", "point": m.pos}
			m.light_on = true
			m.set_meta("force_light", true)
			m.aim_yaw = 0.4 - k * 0.6
			lights.append(m)
		await _wait(1.5)
		await _look(c1 + Vector3(-4.5, 2.4, -5.0), c1 + Vector3(1.0, 0.6, 6.0))
		await _wait(0.3)
		await _snap(dir, "torches")
		var jp = spawn_vehicle("jeep", 0, _free_spot(c1 + Vector3(9, 0, -6)), 0.5)
		jp.set_meta("force_light", true)
		await _wait(1.0)
		await _look(jp.pos + Vector3(-6.0, 2.6, -6.5), jp.pos + Vector3(2.0, 0.4, 9.0))
		await _snap(dir, "headlights")
		G.ui.toggle_nv()
		await _wait(0.3)
		await _look(G.world.capture + Vector3(-30, 25, -30), G.world.capture)
		await _snap(dir, "nightvision")
		G.ui.toggle_nv()
		await _snap(dir, "night_plain")
	if _arg("postshot", "") != "":
		# men climbing up to their posts on upper floors and crouching there
		var men = []
		for T in G.world.towers:
			if T.get("ladder", false) or T["cps"].is_empty() or men.size() >= 2:
				continue
			var sb: Vector3 = T["stair_bottom"]
			var m = spawn_soldier(0, sb.x, sb.z, "rifle")
			AI.take_post(m, T["cps"][0])
			men.append(m)
		await _wait(float(_arg("postshot", "25")))
		var i3 = 0
		for m in men:
			for k in range(3):
				await _look(m.pos + Vector3(-2.2, 1.4, -2.2), m.pos + Vector3(0, 0.5, 0))
				await _snap(dir, "post%d_%d" % [i3, k])
				print("POSTSHOT %d y %.2f fl %.2f crouch %.2f peek %s state %s task %s" % [i3, m.pos.y, m.pos.y - G.world.ground_y(m.pos.x, m.pos.z), m.crouch, m.want_peek, m.state, m.task])
				await _wait(0.4)
			i3 += 1
	if _arg("bldshot", "") != "":
		# a big farmhouse from outside, then looking down into it with the roof lifted off, then after a blast inside
		var bi = -1
		var bd = 1e9
		for i in range(G.world.buildings.size()):
			var b = G.world.buildings[i]
			if b.get("kind", "") == "bighouse":
				var dd = G.dist2d(Vector3(b["x"], 0, b["z"]), G.world.capture)
				if dd < bd:
					bd = dd
					bi = i
		if bi < 0:
			print("BLDSHOT no big house")
		else:
			var b = G.world.buildings[bi]
			var bc = Vector3(b["x"], G.world.ground_y(b["x"], b["z"]), b["z"])
			await _look(bc + Vector3(-b["w"] * 1.1, 6.0, -b["d"] * 1.6), bc + Vector3(0, 2.0, 0))
			await _snap(dir, "bighouse_out")
			await _look(bc + Vector3(0.5, 4.0, -b["d"] * 1.1), bc + Vector3(0, 0.6, 0))
			await _snap(dir, "bighouse_side")
			G.world.set_cut({bi: 2.3})
			await _look(bc + Vector3(-3.0, 16.0, -9.0), bc)
			await _wait(0.2)
			await _snap(dir, "bighouse_cut")
			Combat.explode(bc + Vector3(b["w"] * 0.2, 0.3, 0.0), null, 0.8)
			await _wait(2.0)
			await _snap(dir, "bighouse_blast")
			G.world.set_cut({})
	if _arg("markshot", "") != "":
		# a tank and a jeep driving off across the grass, leaving their tracks behind them
		var mp: Vector3 = _free_spot(G.world.spawn[0].lerp(G.world.capture, 0.2))
		var tk = spawn_vehicle("tank", 0, mp, atan2(G.world.capture.x - mp.x, G.world.capture.z - mp.z))
		var jp = spawn_vehicle("jeep", 0, _free_spot(mp + Vector3(8, 0, 6)), atan2(G.world.capture.x - mp.x, G.world.capture.z - mp.z))
		await _wait(float(_arg("markshot", "10")))
		var back = -tk.forward()
		await _look(tk.pos + back * 9.0 + Vector3(3.0, 4.0, 0), tk.pos + back * 2.0)
		await _snap(dir, "marks_tank")
		var mid = mp.lerp(tk.pos, 0.5)
		await _look(mid + Vector3(-9.0, 12.0, -9.0), mid)
		await _snap(dir, "marks_trail")
		var gp = G.world.capture + Vector3(6, 0, 6)
		G.fx.explosion(_free_spot(gp), 1.2)
		await _look(gp + Vector3(-12.0, 4.5, -12.0), gp + Vector3(0, 1.5, 0))
		await _wait(0.12)
		await _snap(dir, "boom1")
		await _wait(0.45)
		await _snap(dir, "boom2")
	if _arg("propshot", "") != "":
		# sandbags and bushes up close
		var pc: Vector3 = _free_spot(G.world.spawn[0].lerp(G.world.capture, 0.25) + Vector3(0, 0, 12))
		G.world.build_now(func():
			G.world.sandbags(pc.x, pc.z, 4.5, true, 1.0)
			G.world.sandbags(pc.x + 2.6, pc.z + 1.9, 3.2, false, 1.0)
			G.world.bush(pc.x - 3.5, pc.z + 3.0, 1.0)
			G.world.bush(pc.x + 4.5, pc.z + 5.0, 1.3)
			G.world.bush(pc.x - 1.0, pc.z + 6.5, 0.8))
		await _wait(0.5)
		await _look(pc + Vector3(-3.0, 2.2, -4.5), pc + Vector3(0.5, 0.4, 2.0))
		await _snap(dir, "props_close")
		await _look(pc + Vector3(-7.0, 5.0, -8.0), pc + Vector3(0.5, 0.4, 3.0))
		await _snap(dir, "props_wide")
		var tp = _free_spot(pc + Vector3(14, 0, 4))
		var st1 = spawn_vehicle("supplytruck", 0, tp, 0.6, false)
		var at1 = spawn_vehicle("ammotruck", 0, _free_spot(tp + Vector3(7, 0, -2)), -0.5, false)
		await _wait(0.4)
		await _look(tp + Vector3(-6.0, 4.0, -9.0), tp + Vector3(3.0, 1.2, 0.0))
		await _snap(dir, "trucks_rear")
		await _look(tp + Vector3(9.0, 3.5, 10.0), tp + Vector3(3.0, 1.2, 0.0))
		await _snap(dir, "trucks_front")
		var opp = _free_spot(pc + Vector3(-12, 0, 10))
		Build.place("observer", 0, opp, Vector3(0, 0, 1), true)
		var ow = spawn_soldier(0, opp.x + 0.6, opp.z, "rifle")
		await _wait(0.8)
		await _look(opp + Vector3(-5.5, 3.2, -6.0), opp + Vector3(0, 1.0, 0))
		await _snap(dir, "observer")
	if _arg("polishshot", "") != "":
		# a tank with riders, a mine plough, a jeep, builders at work, and a machine gunner with the bipod down
		var c2: Vector3 = _free_spot(G.world.capture + Vector3(-95, 0, 25))
		var tk = spawn_vehicle("tank", 0, c2, 0.0)
		for k in range(3):
			var rr = spawn_soldier(0, c2.x + 3.0, c2.z, "rifle")
			rr.mount(tk, tk.free_seat("pass"))
		var pl = spawn_vehicle("plough", 0, _free_spot(c2 + Vector3(11, 0, 0)), 0.0)
		var jp = spawn_vehicle("jeep", 0, _free_spot(c2 + Vector3(-10, 0, 2)), 0.0)
		jp.tyres = 0
		var bs = _free_spot(c2 + Vector3(0, 0, -22))
		var st = Build.place("mgnest", 0, bs, Vector3(0, 0, 1), false, true)
		var workers = []
		force_cls = ["engineer", "engineer", "rifleman"]
		for k in range(3):
			workers.append(spawn_soldier(0, bs.x - 3.0 + k * 3.0, bs.z - 4.0, ""))
		force_cls = []
		for w in workers:
			ClassAI._start_construct(w, st)
			w.order = {"mode": "hold", "point": w.pos}
		var mgp = _free_spot(c2 + Vector3(-12, 0, -14))
		var mg = spawn_soldier(0, mgp.x, mgp.z, "lmg")
		mg.order = {"mode": "hold", "point": mg.pos}
		await _wait(float(_arg("polishshot", "6")))
		mg.prone_t = true
		mg.ready_ = true
		mg.bipod_k = 1.0
		mg._pose_bipod()
		await _look(tk.pos + Vector3(-6.5, 3.8, -7.5), tk.pos + Vector3(0, 1.4, -1.5))
		await _snap(dir, "riders")
		await _look(pl.pos + Vector3(5.0, 3.0, 8.5), pl.pos + Vector3(0, 0.8, 3.0))
		await _snap(dir, "plough")
		await _look(bs + Vector3(5.5, 3.5, -7.5), bs + Vector3(0, 0.6, -2))
		await _snap(dir, "builders")
		await _wait(1.5)
		await _snap(dir, "builders2")
		var mgf = Vector3(sin(mg.body_yaw), 0, cos(mg.body_yaw))
		var mgr = Vector3(-mgf.z, 0, mgf.x)
		await _look(mg.pos + mgf * 1.6 + mgr * 1.8 + Vector3(0, 0.9, 0), mg.pos + mgf * 0.6 + Vector3(0, 0.3, 0))
		await _snap(dir, "bipod")
	if _arg("homeshot", "") != "":
		# what's around each side's starting area: HQ, rally point, structures
		await _wait(float(_arg("homeshot", "3")))
		G.pc.rts = false
		for t in [0, 1]:
			var rp: Vector3 = G.world.rally_point(t)
			await _look(rp + Vector3(0, 45, 28), rp)
			await _snap(dir, "home%d" % t)
			await _look(rp + Vector3(-14, 6, 16), rp + Vector3(-6, 1, 6))
			await _snap(dir, "camp%d" % t)
			for st in Build.sites:
				if st["team"] == t and st["kind"] == "hq":
					await _look(st["p"] + Vector3(14, 13, 16), st["p"])
					await _snap(dir, "hq%d" % t)
			for st in Build.sites:
				if st["team"] == t:
					print("HOMESHOT team %d site %s at %s done %s" % [t, st["kind"], str(st["p"]), str(st["done"])])
	if _arg("dogshot", "") != "":
		# fighters over the field: one smoking and on fire, and a pilot coming down under his canopy
		var c0: Vector3 = G.world.capture + Vector3(0, 70, 0)
		var a = spawn_vehicle("fighter", 0, c0, 0.0)
		var b = spawn_vehicle("fighter", 1, c0 + Vector3(0, 0, 60), 0.0)
		var e = spawn_vehicle("fighter", 1, c0 + Vector3(60, 10, -60), 0.0)
		for v in [a, b, e]:
			v.pos.y = c0.y + (10.0 if v == e else 0.0)
			v.life_t = 999.0
		await _wait(0.2)
		b.take_damage(b.spec["hp"] * 0.7, null, b.pos)
		e.destroy(null)
		await _wait(float(_arg("dogshot", "2.5")))
		var bd: Vector3 = b.get_meta("dir", b.forward())
		var bp: Vector3 = b.pos + bd * b.get_meta("spd", 40.0) / 30.0
		await _look(bp - bd * 24.0 + Vector3(0, 5, 0) + bd.cross(Vector3.UP) * 9.0, bp - bd * 7.0)
		await _snap(dir, "dogfight")
		var ewatch = e
		await _wait(2.5)
		var ch = G.soldiers.filter(func(x): return x.state == "chute")
		print("DOGSHOT chutes ", ch.size())
		if not ch.is_empty():
			var cp: Vector3 = ch[0].pos
			await _look(cp + Vector3(7, 1.5, 7), cp + Vector3(0, 2.5, 0))
			await _snap(dir, "bailout")
		for q in range(30):
			if ewatch.has_meta("crashed"):
				break
			await _wait(0.5)
		await _wait(1.5)
		print("DOGSHOT wreck crashed ", ewatch.has_meta("crashed"), " at ", ewatch.pos)
		var wc = ewatch.pos + Vector3(14, 0, 12)
		wc.y = G.world.ground_y(wc.x, wc.z) + 7.0
		await _look(wc, ewatch.pos + Vector3(0, 1, 0))
		await _snap(dir, "wreck")
	if _arg("fxshot", "") != "":
		# a crater, a felled tree and a furnished room
		var tree = null
		for c in G.world.cols:
			if c.has_meta("tree") and not c.has_meta("dead_tree") and G.dist2d((c.lo + c.hi) * 0.5, G.world.capture) < 90.0:
				tree = c
				break
		if tree != null:
			var tp = (tree.lo + tree.hi) * 0.5
			tp.y = tree.lo.y
			tree.set_meta("fall", Vector3(1, 0, 0))
			G.world.destroy_col(tree)
			Combat.explode(tp + Vector3(-4.0, 0.1, 3.0), null, 1.6)
			await _wait(2.5)
			await _look(tp + Vector3(-9, 5, 10), tp + Vector3(-1, 0, 1))
			await _snap(dir, "fx")
		if not G.world.tables.is_empty():
			var tb = G.world.tables[0]
			var p0: Vector3 = tb["p"]
			await _look(p0 + Vector3(2.2, 1.7, 2.2), p0)
			await _snap(dir, "room")
	if _arg("titleshot", "") != "":
		G.ui.visible = true
		G.pc.force_free = false
		G.main.quit_to_title()
		G.ui.show_menu()
		await _wait(1.0)
		await _snap(dir, "title")
	if _arg("recordshot", "") != "":
		G.ui.visible = true
		G.main.quit_to_title()
		G.ui.show_menu()
		Career.load_data()
		Career.data["battles"] = 23; Career.data["wins"] = 15; Career.data["losses"] = 8; Career.data["kills"] = 212; Career.data["heads"] = 31
		Career.data["secs"] = 14520.0; Career.data["maps"] = {"town": 9, "snowvillage": 4}; Career.data["best_wave"] = 12
		Career.data["ach"] = {"first_win": 1796000000, "ten_wins": 1796500000, "wave10": 1796600000, "kills100": 1796700000}
		G.ui._fill_title()
		await _wait(0.5)
		await _snap(dir, "title_rec")
		G.ui._show_record()
		await _wait(0.8)
		await _snap(dir, "record")
		G.ui.record_panel.visible = false
		G.ui._show_news()
		await _wait(0.8)
		await _snap(dir, "news")
		G.ui.news_panel.visible = false
		Career.pending.append(Career.ACH[3])
		await _wait(0.8)
		await _snap(dir, "ach_toast")
	if _arg("settingsshot", "") != "":
		G.ui.visible = true
		G.pc.force_free = false
		G.main.quit_to_title()
		G.ui.show_menu()
		G.ui._show_settings()
		await _wait(1.0)
		await _snap(dir, "settings")
	if _arg("vehshot", "") != "":
		# each vehicle on its own, empty, lit from the camera's side
		var c0v: Vector3 = G.world.capture
		var bnd: Rect2 = G.world.bounds
		for tries in range(300):
			var q = Vector3(randf_range(bnd.position.x + 30, bnd.end.x - 30), 0, randf_range(bnd.position.y + 30, bnd.end.y - 30))
			if G.world.cols_in_rect(q.x - 16, q.z - 16, q.x + 16, q.z + 16).is_empty() and not G.world.in_water(q.x, q.z):
				c0v = q
				break
		var ld: Vector3 = sun.global_transform.basis.z
		var cam_dir = G.flat(ld).normalized()
		for kind in _arg("vehshot", "").split(","):
			for v0 in G.vehicles.duplicate():
				v0.remove()
			var vv = spawn_vehicle(kind, int(_arg("vteam", "0")), c0v, 0.6, _arg("vcrew", "") != "")
			if _arg("vcrew", "") != "":
				for si in range(vv.seats.size()):
					if vv.seats[si] == null:
						var rr = spawn_soldier(int(_arg("vteam", "0")), c0v.x, c0v.z, "")
						if rr != null:
							rr.mount(vv, si)
				for x0 in G.soldiers:
					if x0.vehicle == null:
						x0.order = {"mode": "hold", "point": x0.pos}
				await _wait(float(_arg("vcrew", "1")))
			await _wait(0.3)
			var L = vv.spec["len"]
			var side = Vector3(-cam_dir.z, 0, cam_dir.x)
			if _arg("vside", "") != "":
				# close on the cab from the driver's side, a little in front
				var vs = Vector3(cos(vv.yaw), 0, -sin(vv.yaw))
				await _look(vv.pos + vs * 4.2 + vv.forward() * 3.2 + Vector3(0, 2.0, 0), vv.pos + vv.forward() * 0.6 + Vector3(0, 1.2, 0))
			else:
				await _look(vv.pos + cam_dir * L * 1.1 + side * L * 0.55 + Vector3(0, L * 0.45, 0), vv.pos + Vector3(0, 1.0, 0))
			await _snap(dir, "veh_" + kind)
	if _arg("unloadshot", "") != "":
		Reinforce.truck(0, 8)
		var tv = G.vehicles[G.vehicles.size() - 1]
		for k in range(120):
			await _wait(0.5)
			if not is_instance_valid(tv) or (tv.mission != null and tv.mission["stage"] >= 1):
				break
		await _wait(float(_arg("unloadshot", "1.0")))
		if is_instance_valid(tv):
			var bk = -tv.forward()
			await _look(tv.pos + bk * 11.0 + Vector3(-bk.z, 0, bk.x) * 5.0 + Vector3(0, 4.0, 0), tv.pos - tv.forward() * 3.0)
			await _snap(dir, "unload")
			print("UNLOAD truck stage %d speed %.2f" % [tv.mission["stage"] if tv.mission != null else -1, tv.speed])
	if _arg("campshot", "") != "":
		G.ui.visible = true
		Campaign.new_campaign()
		Campaign.move(Campaign.army_at(2, 0), 5)
		Campaign.selected = Campaign.army_at(1, 0)["id"]
		G.ui._show_campaign("3rd Company takes Mud Flats unopposed.")
		await _wait(0.6)
		await _snap(dir, "campaign")
		Campaign.selected = -1
		G.ui._show_campaign()
		await _wait(0.4)
		await _snap(dir, "campaign_list")
		G.ui.camp_panel.visible = false
	if _arg("climbshot", "") != "":
		var lads = G.world.towers.filter(func(T): return T.get("ladder", false))
		if not lads.is_empty():
			var T = lads[0]
			var lo: Vector3 = T["stair_bottom"]
			var sl = spawn_soldier(0, lo.x + T["n"].x * 3.0, lo.z + T["n"].z * 3.0, "rifle")
			AI.take_post(sl, T["cps"][0])
			await _wait(float(_arg("climbshot", "5")))
			var n: Vector3 = T["n"]
			var side = Vector3(-n.z, 0, n.x)
			await _look(sl.pos + n * 5.0 + side * 3.0 + Vector3(0, 2.0, 0), sl.pos + Vector3(0, 1.0, 0))
			await _snap(dir, "climb")
	if _arg("menushot", "") != "":
		G.ui.visible = true
		G.ui.show_menu()
		await _wait(0.5)
		await _snap(dir, "menu")
	if _arg("uishot", "") != "":
		# the HUD and tool dock as a player sees them, with a structure being placed
		G.ui.visible = true
		G.ui.menu.visible = false
		G.ui.help.visible = false
		G.pc.force_free = false
		G.pc.free_pos = G.world.capture + Vector3(-30, 18, 10)
		G.pc.free_yaw = PI / 2.0
		G.pc.free_pitch = -0.45
		G.ui.tab = _arg("uitab", "build")
		G.ui.tool = _arg("uitool", "b:bunker")
		G.ui._render_tools()
		var mv = _arg("mouse", "640,360").split(",")
		G.pc.test_mouse = Vector2(float(mv[0]), float(mv[1]))
		if _arg("rot", "") != "":
			for k in range(int(_arg("rot", "0"))):
				G.pc.rotate_place(1)
		await _wait(float(_arg("uishot", "2")))
		await _snap(dir, "ui")
	if _arg("rtsshot", "") != "":
		await _wait(float(_arg("rtsshot", "5")))
		G.pc.force_free = false
		G.pc.set_rts(true)
		G.pc.select_squad(0)
		G.pc._order_move(get_viewport().get_visible_rect().size * Vector2(0.62, 0.4))
		G.pc.select_squad(1)
		G.pc.select_squad(0)
		await _wait(1.0)
		await _snap(dir, "rts_orders")
	if _arg("zshot", "") != "":
		await _wait(float(_arg("zshot", "20")))
		var zs = G.soldiers.filter(func(x): return x.zombie and x.state == "alive")
		if not zs.is_empty():
			var z = zs[0]
			var f = Vector3(sin(z.body_yaw), 0, cos(z.body_yaw))
			await _look(z.pos + f * 4.5 + Vector3(1.5, 1.6, 0), z.pos + Vector3(0, 1.0, 0))
			await _snap(dir, "zombie")
			if G.pc.rts or true:
				G.pc.force_free = false
				G.pc.set_rts(true)
				G.pc.rts_focus = z.pos
				await _wait(0.5)
				await _snap(dir, "rts")
	if _arg("vtypes", "") != "":
		for v in G.vehicles.duplicate():
			v.remove()
		var c0: Vector3 = G.world.capture
		var k = 0
		var vl = ["halftrack", "armoredcar", "motorbike", "artillery", "gunship", "heli"]
		if _arg("vtypes", "") != "1":
			vl = _arg("vtypes", "").split(",")
		for kind in vl:
			spawn_vehicle(kind, k % 2, _free_spot(c0 + Vector3(-30 + k * 12, 0, 22)), 0.4)
			k += 1
	if _arg("builds", "") != "":
		var k = 0
		for kind in Build.ORDER:
			var bp = G.world.capture + Vector3(-36 + (k % 4) * 16, 0, -40 + (k / 4) * 16)
			Build.place(kind, k % 2, bp, Vector3(0, 0, 1), _arg("builds", "") == "1")
			k += 1
	if _arg("smoke", "") != "":
		Combat.smoke_at(G.world.capture + Vector3(0, 0, 10), 30.0)
		Combat.throw_grenade(G.soldiers[0], G.world.capture + Vector3(4, 0, 12), "smoke")
	if _arg("flare", "") != "":
		Combat.flare(G.world.capture + Vector3(-20, 0, 0), G.world.capture)
	await _wait(float(_arg("wait", "6")))
	var c: Vector3 = G.world.capture
	await _look(c + Vector3(-40, 25, -10), c)
	await _snap(dir, "overview")
	if _arg("cam", "") != "":
		var cv = _arg("cam", "").split(",")
		var av = _arg("at", "0,0,0").split(",")
		await _look(c + Vector3(float(cv[0]), float(cv[1]), float(cv[2])), c + Vector3(float(av[0]), float(av[1]), float(av[2])))
		await _snap(dir, "cam")
	if _arg("hud", "") != "":
		for s in G.soldiers:
			if s.state == "alive" and s.team == 0:
				G.pc.possess(s)
				G.pc.force_free = false
				break
		G.ui.visible = true
		G.ui.menu.visible = false
		await _wait(1.5)
		await _snap(dir, "hud")
		G.ui.visible = false
		G.pc.force_free = true
	if _arg("tacmap", "") != "":
		G.ui.visible = true
		G.ui.tacmap = preload("res://scripts/tacmap.gd").new()
		G.ui.root.add_child(G.ui.tacmap)
		G.ui.tacmap.toggle()
		await _wait(0.3)
		await _snap(dir, "tacmap")
		G.ui.tacmap.toggle()
		G.ui.visible = false
	if _arg("builders", "") != "":
		var bn = 0
		for s in G.soldiers:
			if s.state == "alive" and s.tool_mode == "hammer" and bn < 3:
				var f = Vector3(sin(s.aim_yaw), 0, cos(s.aim_yaw))
				await _look(s.pos + Vector3(-f.z, 0, f.x) * 2.6 + f * 1.2 + Vector3(0, 1.4, 0), s.pos + Vector3(0, 0.9, 0))
				await _snap(dir, "builder%d" % bn)
				bn += 1
		print("SHOT builders found ", bn)
	if _arg("cams", "") != "":
		var ci = 0
		for spec in _arg("cams", "").split(";"):
			var v = spec.split(",")
			await _look(c + Vector3(float(v[0]), float(v[1]), float(v[2])), c + Vector3(float(v[3]), float(v[4]), float(v[5])))
			await _snap(dir, "cam%d" % ci)
			ci += 1
	if _arg("smoke", "") != "":
		await _look(c + Vector3(-14, 4, 4), c + Vector3(0, 1, 11))
		await _snap(dir, "smoke")
	if _arg("fp", "") != "":
		for s in G.soldiers:
			if s.state == "alive":
				G.pc.first_person = _arg("fp", "") == "1"
				G.pc.possess(s)
				G.pc.force_free = false
				await _wait(1.5)
				await _snap(dir, "player_view")
				G.ui.visible = true
				await _wait(0.2)
				await _snap(dir, "player_view_hud")
				G.ui.visible = false
				G.pc.force_free = true
				break
	var pose = _arg("pose", "")
	if pose != "":
		for s in G.soldiers:
			if s.state == "alive":
				G.pc.possess(s)
				s.p_crouch = pose == "crouch"
				s.p_prone = pose == "prone"
				break
		await _wait(2.5)
	var vi = 0
	for v in G.vehicles:
		if vi >= int(_arg("vshots", "0")):
			break
		var f = v.forward()
		var r = Vector3(f.z, 0, -f.x)
		get_tree().paused = true
		await _look(v.pos + r * 9.0 + f * 5.0 + Vector3(0, 4.0, 0), v.pos + Vector3(0, 1.0, 0))
		await _snap(dir, "vehicle%d" % vi)
		get_tree().paused = false
		vi += 1
	var n = 0
	var order = G.soldiers.duplicate()
	if G.player != null:
		order.erase(G.player)
		order.push_front(G.player)
	for s in order:
		if s.state != "alive" or n >= int(_arg("close", "3")):
			continue
		var p = s.pos
		var f = Vector3(sin(s.aim_yaw), 0, cos(s.aim_yaw))
		var r = Vector3(f.z, 0, -f.x)
		get_tree().paused = true
		await _look(p + r * float(_arg("dist", "3.0")) + Vector3(0, 0.8, 0), p + Vector3(0, 0.6, 0))
		await _snap(dir, "side%d" % n)
		await _look(p + f * 3.0 + Vector3(0, 1.4, 0), p + Vector3(0, 0.9, 0))
		await _snap(dir, "front%d" % n)
		get_tree().paused = false
		await _wait(0.3)
		n += 1
	get_tree().quit()

func _knee_stats() -> Array:
	# counts legs bending the right way (shin swings back) vs backwards, for real bodies and for the pose targets
	var out = [0, 0, 0, 0]
	for s in G.soldiers:
		if s.state != "alive":
			continue
		var f = Vector3(sin(s.aim_yaw), 0, cos(s.aim_yaw))
		for pr in [[7, 8], [9, 10]]:
			var yt = s.parts[pr[0]].global_basis.y
			var ys = s.parts[pr[1]].global_basis.y
			var d = (ys - yt).dot(f)
			if absf(d) > 0.25:
				out[0 if d < 0.0 else 1] += 1
			var tt = s.targets[pr[0]].basis.y
			var ts = s.targets[pr[1]].basis.y
			var e = (ts - tt).dot(f)
			if absf(e) > 0.25:
				out[2 if e < 0.0 else 3] += 1
	return out

# exercises the map editor end to end: sculpt, place, save, reopen, play
func _editor_test(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await _wait(0.5)
	var ed = G.editor
	ed.new_map(Vector2(260, 190))
	ed.tool = "raise"
	for k in range(20):
		ed._brush(Vector3(-20, 0, 30), 0.1)
	ed._terrain_changed()
	ed.tool = "road"
	ed._drag_done(Vector3(-120, 0, -2), Vector3(120, 0, 2))
	ed.tool = "trench"
	ed._drag_done(Vector3(30, 0, -40), Vector3(34, 0, 40))
	ed.tool = "crater"
	ed._click(Vector3(-50, 0, -30))
	for t in [["house", -10, -15], ["tower", 10, 15], ["wall", 0, -30], ["sandbags", 20, 0], ["crate", 22, 4], ["hedge", -40, 20],
			["tree", -60, -50], ["deadtree", 60, 50], ["hedgehog", 45, -10], ["tankwreck", -30, 45], ["truckwreck", 40, -45], ["ammo", 0, 8]]:
		ed.tool = t[0]
		ed._click(Vector3(t[1], 0, t[2]))
	ed.tool = "point"
	ed._click(Vector3(-40, 0, 0))
	ed._click(Vector3(40, 0, 0))
	ed.tool = "erase"
	ed._click(Vector3(22, 0, 4))
	# ground paint, placed units with orders, and triggers
	ed.brush = 12.0
	for pt in [["paint:5", -60, 30], ["paint:3", 0, 0], ["paint:7", 60, -40], ["paint:8", 20, 40]]:
		ed.tool = pt[0]
		for k in range(6):
			ed._paint(Vector3(pt[1] + k * 4.0, 0, pt[2]))
	G.world.build_terrain(ed.data["ground"])
	ed.tool = "squadA"
	ed._click(Vector3(-90, 0, -10))
	ed.sel["order"] = "patrol"
	ed.wp_mode = true
	ed._click(Vector3(-40, 0, -20))
	ed._click(Vector3(-40, 0, 20))
	ed.wp_mode = false
	ed.tool = "squadB"
	ed._click(Vector3(40, 0, 5))
	ed.sel["size"] = 8
	ed.tool = "vehB"
	ed.veh_pick = "tank"
	ed._click(Vector3(70, 0, 20))
	ed.sel["order"] = "move"
	ed.sel["wp"] = [Vector3(30, 0, 20)]
	ed.tool = "trigger"
	ed._click(Vector3(-40, 0, 0))
	ed.sel["when"] = "time"
	ed.sel["t"] = 4.0
	ed.sel["then"] = "message"
	ed.sel["text"] = "Trigger test fired"
	ed._click(Vector3(-40, 0, 25))
	ed.sel["when"] = "enter"
	ed.sel["team"] = 0
	ed.sel["then"] = "reinforce"
	ed.sel["ateam"] = 1
	ed.sel["n"] = 5
	ed.spot_mode = true
	ed._click(Vector3(10, 0, 30))
	ed._rebuild_markers()
	print("EDTEST items %d points %d units %d triggers %d painted %d" % [ed.data["items"].size(), ed.data["points"].size(), ed.data["units"].size(), ed.data["triggers"].size(), Array(G.world.paint).filter(func(x): return x > 0).size()])
	ed.name_edit.text = "Test map"
	ed.save()
	ed.new_map(Vector2(260, 190))
	ed.open_saved("Test map")
	print("EDTEST reopened items %d units %d triggers %d paint %d" % [ed.data["items"].size(), ed.data["units"].size(), ed.data["triggers"].size(), ed.data["paint"].size()])
	ed.tool = "sel"
	ed._click(Vector3(-40, 0, 25))
	G.pc.free_pos = Vector3(-70, 45, -60)
	G.pc.free_yaw = 0.7
	G.pc.free_pitch = -0.55
	await _wait(0.5)
	await _snap(dir, "editor")
	ed.mode_opt.select(3)
	ed.armies_opt.select(1)
	ed.play()
	await _wait(1.0)
	print("EDTEST playing map=%s mode=%s soldiers=%d points=%d groups=%d vehicles=%d" % [G.map_id, G.mode, G.soldiers.size(), Obj.points.size(), Scripted.groups.size(), G.vehicles.size()])
	await _wait(5.0)
	print("EDTEST triggers fired %s" % [Scripted.fired.keys()])
	G.pc.free_pos = Vector3(-70, 45, -60)
	G.pc.free_yaw = 0.7
	G.pc.free_pitch = -0.55
	await _wait(20.0)
	await _snap(dir, "played")
	print("EDTEST after 20s alive %d v %d" % [G.alive_count(0), G.alive_count(1)])
	get_tree().quit()

# bases: knock out a team's HQ, check it stops getting reinforcements, then that a new FOB brings them back
func _base_test() -> void:
	await _wait(0.5)
	Engine.time_scale = 4.0
	start_game({"map": "field", "mode": "destroy", "size": 8, "limit": 9999, "reinforce": true, "armor": "none", "reinf_mode": "instant", "teams": 2})
	await _wait(2.0)
	var h = Build.hq(1)
	print("HQWATCH hq1 ", h != null, " can_respawn ", Build.can_respawn(1))
	for c in h["cols"]:
		if c.alive:
			G.world.destroy_col(c)
	for st in Build.sites.duplicate():
		if st["team"] == 1 and st["kind"] == "fob":
			Build.dismantle(st)
	await _wait(1.5)
	print("HQWATCH after hq loss: hq_alive ", Build.hq_alive(1), " can_respawn ", Build.can_respawn(1), " fob sites ", Build.sites.filter(func(st): return st["team"] == 1 and st["kind"] == "fob").size())
	var n0 = G.alive_count(1)
	for s in G.soldiers:
		if s.team == 1 and s.state != "dead" and randf() < 0.5:
			Combat.kill(s, null, false)
	await _wait(15.0)
	print("HQWATCH alive before/after %d -> %d (should not grow)" % [n0, G.alive_count(1)])
	# a finished FOB brings reinforcements back
	var spot = Build.find_spot(G.world.spawn[1] * 0.6, "fob", 30.0, 40, true)
	var f = Build.place("fob", 1, spot, Vector3(-1, 0, 0))
	var k = 0
	while not f["done"] and k < 200:
		Build.add_work(f, 1.0)
		k += 1
	print("HQWATCH fob done ", f["done"], " can_respawn ", Build.can_respawn(1), " spawn_pos ", Build.spawn_pos(1))
	var n1 = G.alive_count(1)
	await _wait(20.0)
	print("HQWATCH alive after fob %d -> %d (should grow)" % [n1, G.alive_count(1)])
	# lose everything and everyone: the team is out
	Build.dismantle(f)
	for s in G.soldiers:
		if s.team == 1 and s.state != "dead":
			Combat.kill(s, null, false)
	await _wait(3.0)
	print("HQWATCH over ", G.over, " out ", Build.out)
	get_tree().quit()

# planes dogfight, the AA gun fires, the bridge layer bridges, the truck tows and runs on fuel
func _veh_test() -> void:
	await _wait(0.5)
	Engine.time_scale = 3.0
	start_game({"map": "river", "mode": "sandbox", "size": 4, "limit": 9999, "reinforce": false, "armor": "none", "teams": 2})
	var c: Vector3 = G.world.capture
	var f0 = spawn_vehicle("fighter", 0, c + Vector3(-150, 0, 0), PI / 2.0)
	var f1 = spawn_vehicle("fighter", 1, c + Vector3(150, 0, 30), -PI / 2.0)
	var b0 = spawn_vehicle("bomber", 0, c + Vector3(-160, 0, -40), PI / 2.0)
	var aa = spawn_vehicle("aagun", 1, c + Vector3(60, 0, -30), -PI / 2.0)
	var br = spawn_vehicle("bridger", 0, G.world.spawn[0], PI / 2.0)
	var tr = spawn_vehicle("truck", 0, G.world.spawn[0] + Vector3(0, 0, 14), PI / 2.0)
	var gun = spawn_vehicle("artillery", 0, G.world.spawn[0] + Vector3(-9, 0, 14), PI / 2.0, false)
	var msg = VehExt.try_tow(tr)
	print("VEHTEST tow: ", msg)
	print("VEHTEST bridge site ", VehExt.bridge_site(br), " driver ", br.driver(), " obj ", Build._objective(0), " water ", G.world.water)
	for k in range(14):
		await _wait(4.0)
		var line = []
		for v in [f0, f1, b0, aa, br, tr, gun]:
			if is_instance_valid(v):
				line.append("%s%d hp%d alt%d %s%s fuel%.2f p(%d,%d)" % [v.kind, v.team, int(v.hp), int(v.alt), "DEAD" if v.dead else "", v.get_meta("why", ""), v.fuel, int(v.pos.x), int(v.pos.z)])
			else:
				line.append("gone")
		if k >= 9 and is_instance_valid(br):
			print("VEHTEST bridger speed %.2f yaw %.2f bstuck %.1f site %s msg %s" % [br.speed, br.yaw, br.get_meta("bstuck", 0.0), str(VehExt.bridge_site(br)), VehExt.lay_bridge(br) if k == 13 else ""])
		print("VEHTEST t%d | %s | bridges %d | gun-tr dist %.1f" % [k, " · ".join(line), G.world.bridges.size(), G.dist2d(gun.pos, tr.pos) if is_instance_valid(gun) and is_instance_valid(tr) else -1.0])
	get_tree().quit()

# campaign battle, scenario code round trip, upgrades, carrying
func _camp_test() -> void:
	await _wait(0.5)
	Campaign.new_campaign()
	Campaign.attack(3)
	await _wait(3.0)
	var vets = 0
	for s in G.soldiers:
		if s.team == 0 and s.has_meta("roster"):
			vets += 1
	print("CAMPTEST battle map ", G.map_id, " mode ", G.mode, " roster soldiers ", vets)
	var code = Scenario.encode(Scenario.capture())
	print("CAMPTEST code length ", code.length())
	var d = Scenario.decode(code)
	print("CAMPTEST decoded soldiers ", d["soldiers"].size(), " vehicles ", d["vehicles"].size(), " sites ", d["sites"].size())
	Campaign.active = true
	end_game(0)
	print("CAMPTEST owner after win ", Campaign.data["owner"])
	await _wait(1.0)
	Scenario.apply(d)
	await _wait(2.0)
	print("CAMPTEST after load: soldiers ", G.soldiers.size(), " vehicles ", G.vehicles.size(), " sites ", Build.sites.size())
	# upgrades and camo
	var fob = null
	for st in Build.sites:
		if st["kind"] == "hq":
			Build.add_camo(st)
	var sp = Build.find_spot(G.world.spawn[0] * 0.7, "fob", 30.0, 40, true)
	fob = Build.place("fob", 0, sp, Vector3(1, 0, 0), true)
	var up = Build.upgrade(fob)
	print("CAMPTEST upgraded to ", up["kind"] if up != null else "none")
	for k in range(200):
		Build.add_work(up, 1.0)
	print("CAMPTEST fob2 done ", up["done"], " fobs ", Build.fobs(0).size())
	get_tree().quit()

# 100 v 100 (or --size=N): how long a simulation tick takes with far soldiers simplified
func _big_test() -> void:
	await _wait(0.5)
	start_game({"map": _arg("map", "valley"), "mode": "capture", "size": int(_arg("size", "100")), "limit": 9999, "reinforce": true,
		"armor": "light", "reinf_mode": "instant", "teams": 2})
	G.pc.free_pos = Vector3(0, 30, 0)
	for k in range(3):
		tick_us = 0
		tick_n = 0
		prof = [0, 0]
		await _wait(8.0)
		var frozen = 0
		for s in G.soldiers:
			if s.lod_frozen:
				frozen += 1
		print("BIGTEST %ds soldiers %d frozen %d sim %.2f ms/tick  veh %.2f soldiers %.2f" % [(k + 1) * 8, G.soldiers.size(), frozen,
			(tick_us / 1000.0) / maxi(tick_n, 1), prof[0] / 1000.0 / maxi(tick_n, 1), prof[1] / 1000.0 / maxi(tick_n, 1)])

	get_tree().quit()

# campaign: what gets wrecked in a region stays wrecked next time
func _ruin_test() -> void:
	await _wait(0.5)
	Campaign.new_campaign()
	Campaign.attack(1)
	await _wait(1.0)
	var n0 = G.world.static_cols.size()
	var c = G.world.capture
	G.world.damage_area(c + Vector3(0, 1, 0), 14.0, 6.0)
	await _wait(1.0)
	var dead = 0
	for col in G.world.static_cols:
		if not col.alive:
			dead += 1
	var sp = Build.find_spot(G.world.spawn[0] * 0.6, "sandbags", 20.0, 30, true)
	if sp != null:
		Build.place("sandbags", 0, sp, Vector3(1, 0, 0), true)
	Campaign.active = true
	end_game(1)
	print("RUINTEST first battle: %d pieces, %d wrecked, recorded %d" % [n0, dead, Campaign.ruins(1).size()])
	await _wait(1.0)
	Campaign.data["owner"][1] = 1
	Campaign.attack(1)
	await _wait(1.0)
	var t0v = G.vehicles.filter(func(v): return v.team == 0).size()
	print("RUINTEST second battle: %d pieces, ruined at start %d, doors %d, pool %s, alpha vehicles %d, saved sites %d, sites now %d" % [G.world.static_cols.size(), G.world.ruined_at_start, Doors.doors.size(), Campaign.data["pool"], t0v, Campaign.data["sites"].get(1, []).size(), Build.sites.size()])
	get_tree().quit()

# the newer modes: run one for a while and print how it is going
func _stuck_count() -> int:
	var n = 0
	for x in G.soldiers:
		if x.state == "alive" and x.stuck_n > 0:
			n += 1
	return n

func _inside_count() -> int:
	var n = 0
	for x in G.soldiers:
		if x.state != "alive":
			continue
		for b in G.world.buildings:
			if absf(x.pos.x - b["x"]) < b["w"] * 0.5 - 0.3 and absf(x.pos.z - b["z"]) < b["d"] * 0.5 - 0.3:
				n += 1
				break
	return n

func _mode_test(mode: String) -> void:
	await _wait(0.5)
	if _arg("time", "") != "":
		G.settings["time"] = _arg("time", "day")
		apply_time()
	if _arg("aiside", "") != "":
		G.settings["ai_side"] = true
	if mode == "daily":
		Modes.start_daily()
		print("MODETEST daily ", Modes.daily_text(Modes.daily))
	else:
		start_game({"map": _arg("map", "field"), "mode": mode, "size": int(_arg("size", "10")), "limit": 100, "reinforce": true, "armor": _arg("armor", "light"), "reinf_mode": "truck", "teams": 2,
			"factions": (_arg("fac", "army,army") + ",army,army").split(",")})
	if _arg("style", "") != "":
		for t in range(Commander.style.size()):
			Commander.style[t] = _arg("style", "cunning")
			Commander.feint_cd[t] = 20.0
	if _arg("noradio", "") != "":
		for v in G.vehicles.duplicate():
			if v.kind == "radar":
				v.destroy(null)
		for s in G.soldiers:
			if s.cls == "radio":
				s.set_class("rifleman")
		Support.points = [40, 40]
	if _arg("dbg", "") != "":
		for j in range(int(_arg("dbgn", "10"))):
			await _wait(float(_arg("dbgdt", "0.8")))
			if Modes.pilot != null and is_instance_valid(Modes.pilot):
				var la = Modes.pilot.last_attacker
				print("DBG pilot hp %.1f state %s attacker %s" % [Modes.pilot.hp, Modes.pilot.state, (la.sname + " t" + str(la.team)) if la != null and is_instance_valid(la) else "none"])
			for v2 in G.vehicles:
				if v2.mission != null and v2.mission.get("lead", false):
					print("DBG lead car spd %.1f pos %s path %d/%d drv %s stuck %.1f rev %.1f" % [v2.speed, v2.pos, v2.path_i, v2.path.size(), v2.driver() != null, v2.stuck_t, v2.reverse_t])
			for v in Modes.convoy:
				if is_instance_valid(v):
					var f = v.forward()
					for so in G.soldiers:
						if so.team == v.team and so.state == "alive" and so.vehicle == null:
							var rel = G.flat(so.pos - v.pos)
							var aa = rel.dot(f)
							if aa > 0.0 and aa < v.spec["len"] * 0.5 + 5.0 and absf(rel.dot(Vector3(f.z, 0, -f.x))) < v.spec["wid"] * 0.5 + 0.8:
								print("   blocker %s task %s order %s mt %s" % [so.sname, so.task, so.order, so.move_target])
					print("DBG truck drv %s spd %.1f stage %d go %.0f pos %s path %d/%d rev %.1f why %s wait %.1f hp %.0f" % [v.driver() != null, v.speed, v.mission["stage"], v.mission["go_t"], v.pos, v.path_i, v.path.size(), v.reverse_t, v.mission.get("why", "?"), v.mission.get("wait_esc", 0.0), v.hp])
					break
	var hist = {}
	for k in range(int(_arg("secs", "48")) / 8):
		for q4 in range(4):
			await _wait(2.0)
			for s in G.soldiers:
				if s.state != "alive" or s.vehicle != null or s.zombie:
					continue
				var hh: Array = hist.get(s.get_instance_id(), [])
				hh.append([s.pos, s.vis_t != null or G.sim_time - s.seen_t < 4.0, s.task])
				if hh.size() > 20:
					hh.pop_front()
				hist[s.get_instance_id()] = hh
		# going round in circles: plenty of walking over the last 40 s, nothing to show for it, no fighting
		var loops = []
		for s in G.soldiers:
			var hh2: Array = hist.get(s.get_instance_id(), [])
			if s.state != "alive" or hh2.size() < 20:
				continue
			var walked = 0.0
			var fought = false
			for j in range(1, hh2.size()):
				walked += G.dist2d(hh2[j][0], hh2[j - 1][0])
				fought = fought or hh2[j][1]
			if walked > 22.0 and G.dist2d(hh2[0][0], hh2[-1][0]) < 10.0 and (not fought or _arg("loops", "") == "2"):
				loops.append(s)
		if _arg("hqdbg", "") != "" and Build.hq(0) != null:
			var hp0: Vector3 = Build.hq(0)["p"]
			var near = []
			for s in G.soldiers:
				if s.team == 1 and s.state == "alive":
					var ob = AI.objective_for(s)
					near.append("%d:%s/%s/%s%s o%d/%d mt%s cmd%s" % [int(G.dist2d(s.pos, hp0)), s.task, AI.order_of(s)["mode"], "v" if s.vis_t != null else "", "s%d" % int(G.sim_time - s.seen_t), int(G.dist2d(ob, hp0)), int(G.dist2d(ob, s.pos)), s.move_target != null, Commander.target_for(s) != null])
			print("HQDBG ", " ".join(near))
		if _arg("loops", "") != "":
			var lt = []
			for s in loops.slice(0, 4):
				var tasks = {}
				for e in hist[s.get_instance_id()]:
					tasks[str(e[2])] = true
				lt.append("%s[%s ord %s bld %d cov %s up %.1f]" % [s.cls, ",".join(tasks.keys()), AI.order_of(s)["mode"], G.world.building_index(s.pos, 3.0), s.cover != null, s.pos.y - G.world.ground_y(s.pos.x, s.pos.z)])
			print("LOOPS %d %s" % [loops.size(), " ".join(lt)])
		var z = 0
		for s in G.soldiers:
			if s.zombie and s.state != "dead":
				z += 1
		var pz = ""
		if Modes.pilot != null and is_instance_valid(Modes.pilot):
			pz = " pilot %s %s d_home %.0f" % [Modes.pilot.state, Modes.rescued, G.dist2d(Modes.pilot.pos, Modes._home(0))]
		var lead = Modes._lead_truck()
		if lead != null:
			pz += " lead %.0f m to go" % G.dist2d(lead.pos, Modes.convoy_goal)
		var up = 0
		for s in G.soldiers:
			if s.state == "alive" and s.pos.y - G.world.ground_y(s.pos.x, s.pos.z) > 2.5:
				up += 1
		if up > 0:
			pz += " upstairs %d" % up
		var lads = G.world.towers.filter(func(T): return T.get("ladder", false)).size()
		var climbing = 0
		for s in G.soldiers:
			if s.climb != null:
				climbing += 1
		if lads > 0:
			pz += " ladders %d climbing %d" % [lads, climbing]
		var bl = 0
		var dressing = 0
		for s in G.soldiers:
			if s.state != "dead" and s.bleed > 0.0:
				bl += 1
			if s.bandage_t > 0.0:
				dressing += 1
		pz += " bleeding %d dressing %d tables %d flipped %d" % [bl, dressing, G.world.tables.size(), G.world.tables.filter(func(t): return t["flipped"]).size()]
		var sw = 0
		var wade = 0
		var faust = 0
		for s in G.soldiers:
			if s.state == "alive" and s.swim:
				sw += 1
			elif s.state == "alive" and not G.world.water.is_empty() and G.world.in_water(s.pos.x, s.pos.z):
				wade += 1
			if s.wid == "pfaust":
				faust += 1
		if sw + wade > 0:
			pz += " swim %d wade %d" % [sw, wade]
		if faust > 0:
			pz += " faust_up %d" % faust
		for b in Ferry.boats:
			if is_instance_valid(b["v"]):
				var ab = 0
				for i in range(1, b["v"].seats.size()):
					if b["v"].seats[i] != null:
						ab += 1
				pz += " boat[%s st%d ab%d x%.0f]" % ["dead" if b["v"].dead else "ok", b["v"].mission["stage"] if b["v"].mission != null else -1, ab, b["v"].pos.x]
		if G.mode == "general" and Modes.generals.size() == 2:
			for g in Modes.generals:
				if g != null and is_instance_valid(g):
					pz += " gen%d[%s %.0f,%.0f f%.2f hp%.0f %s %s %s %s]" % [g.team, g.state, g.pos.x, g.pos.z, Modes._frac(g.team, g.pos), g.hp, g.task, AI.order_of(g)["mode"], "BROKEN" if g.broken else "", "carried" if g.carried_by != null else ""]
		if Faction.militia(0) or Faction.militia(1):
			var mines_n = Combat.mines.filter(func(m): return m["kind"] == "ied").size()
			var tech = G.vehicles.filter(func(v): return v.kind == "technical" and not v.dead).size()
			pz += " caches %d ieds %d technicals %d tunnels %d" % [Faction.caches.filter(func(c): return c["alive"]).size(), mines_n, tech, Faction.tunnels.size()]
		var hosp_n = Medical.recovering.size()
		if hosp_n > 0:
			pz += " recovering %d" % hosp_n
		var scouts = 0
		var sprung = 0
		for s in G.soldiers:
			if s.state == "alive" and s.has_meta("scout"):
				scouts += 1
		for q in G.squads:
			if G.sim_time - q.get("sprung_t", -99.0) < 8.0:
				sprung += 1
		pz += " styles %s/%s scouts %d sight %d,%d sprung %d ambush %d/%d" % [Commander.style_of(0), Commander.style_of(1), scouts, Commander.sightings[0].size(), Commander.sightings[1].size(), sprung, AI.ambushes, AI.ambush_waits]
		if not Comms.queue.is_empty():
			pz += " comms[%s %s q%d,%d run%s,%s ok%d,%d dl%d]" % [Comms.ok(0), Comms.ok(1), Comms.queue[0].size(), Comms.queue[1].size(), Comms.runner[0] != null, Comms.runner[1] != null, Comms.reinf_ok[0], Comms.reinf_ok[1], Comms.delivered]
		for v in G.vehicles:
			if v.kind == "atgun":
				pz += " at[%s %.1f]" % ["dead" if v.dead else ("crew" if v.gunner() != null else "nocrew"), G.sim_time - v.get_meta("fire_t", -99.0)]
		print("MODETEST %s %ds | %s | alive %d v %d zombies %d | over %s | score %s%s" % [G.mode, (k + 1) * 8, Obj.status_text(), G.alive_count(0), G.alive_count(1), z, G.over, G.cap_score, pz + " tac" + str(Tactics.events) + " ops" + str(Ops.events) + " cmd" + str(Commander.events) + " losses" + str(Ops.losses.slice(0, 2)) + " flips %d logs %d drums %d" % [G.vehicles.filter(func(v): return v.has_meta("flipped")).size(), G.world.cols.filter(func(c): return c.alive and c.has_meta("log")).size(), G.world.cols.filter(func(c): return c.alive and c.has_meta("boom")).size()] + " fuel %s" % str(G.vehicles.filter(func(v): return not v.dead and not v.spec.get("static", false) and not v.spec.get("air", false)).map(func(v): return snappedf(v.fuel, 0.01))) + " raze %d hq %s" % [G.soldiers.filter(func(x): return x.state == "alive" and x.task == "raze").size(), str(Build.sites.filter(func(x): return x["kind"] == "hq").map(func(x): return "%d/%d%s" % [x["cols"].filter(func(c): return c.alive).size(), x["cols"].size(), "X" if x["dead"] else ""]))] + " fleet %d/%d runs %s dumps %d" % [Logistics.count(0), Logistics.count(1), str(Logistics.delivered), Build.sites.filter(func(x): return x["kind"] == "supply" and not x["dead"]).size()] + " salvage %d/%d radio %d/%d" % [Salvage.claimed, Salvage.wrecks.size(), RadioPack.taken, RadioPack.dropped.size()] + " inside %d/%d" % [_inside_count(), G.soldiers.filter(func(x): return x.state == "alive").size()] + " route %s stuck %d" % [str(G.world.route_stats), _stuck_count()] + " pts %s earned %s" % [str(Support.points), str(Support.earned)] + " cveh %d/%d depots %d" % [G.vehicles.filter(func(v): return v.team == 0 and not v.dead and v.kind in Support.AI_VEH).size(), G.vehicles.filter(func(v): return v.team == 1 and not v.dead and v.kind in Support.AI_VEH).size(), Build.sites.filter(func(x): return x["kind"] == "depot" and not x["dead"]).size()]])
		if G.over:
			break
	get_tree().quit()

# doors get kicked open by people walking through them, grenades go in through windows
# the turn-based campaign: move, fight, Bravo's turn, supply
# this batch's features in pictures: order ghosts, a dragged line, waypoints, the kill feed with icons,
# squad cards, the path debug view, wall dust, and a campaign battle in prep during a storm
func _batch_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	await _wait(0.5)
	start_game({"map": _arg("map", "field"), "mode": "commander", "size": 10, "limit": 999, "reinforce": true, "armor": "light", "reinf_mode": "truck", "teams": 2})
	await _wait(5.0)
	var pc = G.pc
	pc.force_free = false
	pc.set_rts(true)
	pc.select_squad(0)
	pc.dismount_selected(true)
	await _wait(3.0)
	pc.select_squad(0)
	var men = pc._foot_men()
	print("BATCHSHOT foot men ", men.size())
	var c = Vector3.ZERO
	for m in men:
		c += m.pos
	c /= maxf(1.0, men.size())
	var fwd = G.flat(G.world.capture - c).normalized()
	pc.rts_focus = c + fwd * 14.0
	pc.rts_dist = 46.0
	await _wait(0.6)
	var vs = get_viewport().get_visible_rect().size
	pc.test_mouse = pc.cam.unproject_position(c + fwd * 22.0 + Vector3(fwd.z, 0, -fwd.x) * 6.0)
	await _wait(0.4)
	await _snap(dir, "ghosts")
	# one man clicked: his card
	var keep_sel = pc.selection.duplicate()
	pc.selection = [men[0]]
	G.ui.show_unit(men[0])
	await _wait(0.5)
	await _snap(dir, "unit_card")
	pc.selection = keep_sel
	G.ui.hide_info()
	print("BATCHSHOT ghosts ", pc.pghosts.filter(func(x): return x.visible).size(), " tool ", G.ui.tool, " menu ", G.ui.menu_open(), " mouse ", pc.test_mouse, " ground ", pc._ground_at(pc.test_mouse))
	# a dragged line across their front
	pc.test_mouse = Vector2(-5000, -5000)
	var side = Vector3(fwd.z, 0, -fwd.x)
	pc.fdrag_a = c + fwd * 18.0 - side * 9.0
	pc.fdrag_b = c + fwd * 18.0 + side * 9.0
	pc.fdrag = true
	await _wait(0.4)
	await _snap(dir, "line_drag")
	pc._order_line(pc.fdrag_a, pc.fdrag_b, false)
	pc.fdrag = false
	# and two more stops queued after it
	for m in men:
		if m.order != null:
			m.order["queue"] = [m.order["point"] + fwd * 14.0 + side * 8.0, m.order["point"] + fwd * 28.0]
	# kill feed rows with icons, and a +1 over one of ours
	var foes = G.soldiers.filter(func(x): return x.team == 1 and x.state == "alive")
	if men.size() >= 3 and foes.size() >= 3:
		men[0].set_weapon("lmg")
		G.ui.feed(men[0], foes[0], false)
		G.ui.feed(men[1], foes[1], true)
		G.ui.feed(foes[2], men[2], false, "", "blast")
		G.ui.feed(men[2], null, false, "Jeep")
	await _wait(1.0)
	await _snap(dir, "waypoints_feed")
	print("BATCHSHOT flags ", pc.wp_flags.filter(func(x): return x.visible).size(), " queue ", men[0].order)
	# path debug, after they've been moving for a while
	await _wait(5.0)
	G.navviz.toggle()
	pc.rts_dist = 90.0
	await _wait(1.0)
	await _snap(dir, "pathdebug")
	G.navviz.toggle()
	print("BATCHSHOT route ", G.world.route_stats, " cards ", G.ui.squad_cards.visible, " ", G.ui.squad_cards.cards.size())
	# a wall comes down: dust you can't see through
	var wall = null
	for col in G.world.cols:
		if col.alive and col.dest and col.prop == 0 and not col.has_meta("tree") and col.hi.y - col.lo.y > 2.0 and maxf(col.hi.x - col.lo.x, col.hi.z - col.lo.z) > 3.0:
			wall = col
			break
	if wall != null:
		var wc: Vector3 = (wall.lo + wall.hi) / 2.0
		pc.set_rts(false)
		pc.force_free = true
		await _look(wc + Vector3(12, 6, 12), wc)
		print("BATCHSHOT wall size ", wall.hi - wall.lo, " prop ", wall.prop, " gy ", wall.gy, " started ", G.started)
		G.world.destroy_col(wall)
		print("BATCHSHOT wall alive ", wall.alive, " clouds ", G.smoke_clouds.size())
		await _wait(2.2)
		await _snap(dir, "dust")
		print("BATCHSHOT dust clouds ", G.smoke_clouds.size())
		pc.force_free = false
	# a campaign battle: prep countdown, in a storm
	Campaign.new_campaign()
	Campaign.data["weather"] = "storm"
	var a1 = Campaign.army_at(1, 0)
	print("BATCHSHOT attack: ", Campaign.move(a1, 4))
	await _wait(3.0)
	pc.force_free = false
	pc.set_rts(true)
	pc.rts_focus = G.world.rally_point(0)
	pc.rts_dist = 60.0
	await _wait(1.0)
	await _snap(dir, "prep_storm")
	print("BATCHSHOT prep ", Prep.active(), " %.0f" % Prep.t, " storm ", G.storm, " air ok ", Rules.callin_ok(0, "airstrike"), " held ", Prep.held)
	Prep.finish()
	await _wait(2.0)
	print("BATCHSHOT after prep ", Prep.active(), " orders ", G.soldiers.filter(func(x): return x.order != null and x.order.get("prep", false)).size())
	# a few turns of events
	for k in range(6):
		Campaign._event([])
		print("BATCHSHOT event ", Campaign.data.get("event", ""), " weather ", Campaign.data.get("weather", ""), " funds ", Campaign.data["funds"])
	get_tree().quit()

# men sent upstairs by the stairs; then the floor is blown away and they're sent again (they mustn't
# keep climbing into thin air); then a ladder's wall comes down (the ladder must fall)
func _stair_test() -> void:
	await _wait(0.5)
	start_game({"map": _arg("map", "town"), "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(1.0)
	var T = null
	var L = null
	for t in G.world.towers:
		if t.get("ladder", false):
			if L == null:
				L = t
		elif T == null and not t.get("posts", []).is_empty():
			T = t
	print("STAIR towers ", G.world.towers.size(), " house ", T != null, " ladder ", L != null)
	if T == null:
		get_tree().quit()
		return
	var inside: Vector3 = T["inside"]
	var men = []
	for i in range(3):
		var sx = spawn_soldier(0, inside.x + i * 0.8, inside.z + 3.0, "rifle")
		men.append(sx)
	await _wait(0.5)
	var post = T["posts"][0]
	var goal = Vector3(post[0], T["stair_top"].y + G.world.ground_y(post[0], post[1]), post[1])
	print("STAIR under-stairs blockers ", G.world.cols.filter(func(c): return c.has_meta("under_stairs")).size(), " floor at goal ", G.world.floor_at(goal.x, goal.z, goal.y), " tower ok ", G.world.tower_ok(T))
	for m in men:
		m.order = {"mode": "move", "point": goal}
		AI.route_to(m, goal, 4.4)
	for k in range(10):
		await _wait(1.5)
		print("STAIR up t%d " % k + " | ".join(men.map(func(m): return "y%.1f route %s task %s" % [m.pos.y - G.world.ground_y(m.pos.x, m.pos.z), m.route != null, m.task])))
	# blow the upper floor away
	var gone = 0
	for c in G.world.cols.duplicate():
		if c.alive and c.dest and c.hi.y - c.lo.y < 0.7 and absf(c.hi.y - c.gy - T["floor_y"]) < 0.5 and absf((c.lo.x + c.hi.x) / 2.0 - T["x"]) < T["w"] / 2.0 and absf((c.lo.z + c.hi.z) / 2.0 - T["z"]) < T["d"] / 2.0:
			G.world.destroy_col(c)
			gone += 1
	print("STAIR floor pieces destroyed ", gone, " tower ok now ", G.world.tower_ok(T))
	await _wait(3.0)
	for m in men:
		m.order = {"mode": "move", "point": goal}
		m.decide_t = 0.0
	var climbs = 0
	for k in range(8):
		await _wait(1.5)
		for m in men:
			if m.route != null:
				climbs += 1
		print("STAIR after t%d " % k + " | ".join(men.map(func(m): return "y%.1f route %s state %s" % [m.pos.y - G.world.ground_y(m.pos.x, m.pos.z), m.route != null, m.state])))
	print("STAIR route ticks after floor gone ", climbs)
	if L != null:
		var lp: Vector3 = L["lad_pts"][1]
		var wall = null
		for c in G.world.cols:
			if c.alive and lp.x > c.lo.x - 0.6 and lp.x < c.hi.x + 0.6 and lp.z > c.lo.z - 0.6 and lp.z < c.hi.z + 0.6 and lp.y > c.lo.y - 0.3 and lp.y < c.hi.y + 0.3:
				wall = c
				break
		print("STAIR ladder wall found ", wall != null)
		if wall != null:
			G.world.destroy_col(wall)
		print("STAIR ladder down ", L.get("ladder_down", false), " tower ok ", G.world.tower_ok(L))
	get_tree().quit()

# recruit squads in commander mode and follow their trucks: where they go, how fast, why they stop
func _recruit_test() -> void:
	await _wait(0.5)
	start_game({"map": _arg("map", "field"), "mode": "commander", "size": 10, "limit": 999, "reinforce": true, "armor": "light", "reinf_mode": "truck", "teams": 2})
	await _wait(2.0)
	var before = G.vehicles.duplicate()
	var t0 = Time.get_ticks_usec()
	for k in range(4):
		spawn_soldier(0, -150.0 + k, 0.0, "")
	print("RECRUIT perf: 4 soldiers %.1f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
	for k in range(int(_arg("n", "3"))):
		var t1 = Time.get_ticks_usec()
		Reinforce.truck_cls(0, ["rifleman", "rifleman", "mg", "rifleman", "at", "medic", "rifleman", "rifleman"])
		print("RECRUIT perf: truck of 8 %.1f ms" % ((Time.get_ticks_usec() - t1) / 1000.0))
		await _wait(float(_arg("gap", "4")))
	var trucks = G.vehicles.filter(func(v): return not (v in before))
	for k in range(int(_arg("secs", "70")) / 2):
		await _wait(2.0)
		var parts = []
		for v in trucks:
			if not is_instance_valid(v):
				parts.append("gone")
				continue
			var m = v.mission
			parts.append("%s(%.0f,%.0f) spd%.1f %s st%s drop%.0f riders%d" % [v.kind, v.pos.x, v.pos.z, v.speed, v.why, str(m.get("stage", "-")) if m != null else "-", G.dist2d(v.pos, m["drop"]) if m != null and m.has("drop") else -1.0, v.seats.filter(func(x): return x != null).size()])
		print("RECRUIT t%02d " % (k * 2) + " | ".join(parts))
	get_tree().quit()

# --campfull [--seed=3 --short=1 --play=3 --cap=240 --turns=40]: a whole campaign, start to finish. Each
# turn every one of our companies goes for the weakest enemy region next to it; the first --play battles are
# fought out (the AI commanding both sides, up to --cap seconds, then settled by who has more men standing),
# the rest settled on paper; then the enemy's turn and any battle it brings. After every turn the campaign
# is saved and loaded again and the two compared. Ends when one side has won, or after --turns turns.
func _camp_full() -> void:
	await _wait(0.5)
	seed(int(_arg("seed", "3")))
	Campaign.new_campaign(_arg("short", "1") == "1" and _arg("winter", "") == "", false, "normal", false, _arg("winter", "") != "")
	var play_n = int(_arg("play", "3"))
	var cap = float(_arg("cap", "240"))
	var turns = int(_arg("turns", "40"))
	var fights = [0]
	var bad = []
	var nreg = Campaign.REGIONS.size()
	print("CAMPFULL start: %d regions, we hold %d, %d companies of ours, %d of theirs" % [nreg, Campaign.data["owner"].count(0), Campaign.data["armies"].filter(func(a): return a["team"] == 0).size(), Campaign.data["armies"].filter(func(a): return a["team"] == 1).size()])
	var turn = 0
	while turn < turns and Campaign.over() < 0:
		var D = Campaign.data
		# (spend the war chest as a player would: men first, for the weakest company, then a new company)
		if _arg("buy", "1") == "1":
			var spent = true
			while spent:
				spent = false
				var mine = D["armies"].filter(func(x): return x["team"] == 0)
				mine.sort_custom(func(x, y): return int(x["str"]) < int(y["str"]))
				for a in mine:
					for pk in Campaign.PACKS.keys():
						if not Campaign.PACKS[pk].has("veh") and Campaign.buy(a, pk) == "":
							spent = true
							break
					if spent:
						break
			Campaign.raise_army(0)
		for a in D["armies"].duplicate():
			if a["team"] != 0 or a.get("moved", false) or Campaign.army(a["id"]) == null or Campaign.over() >= 0:
				continue
			var best = -1
			var bs = -1e9
			for j in Campaign.neighbours(a["region"]):
				if not Campaign.can_move(a, j) or D["owner"][j] == 0:
					continue
				var f = Campaign.army_at(j, 1)
				var sc = 10.0 - (float(f["str"]) if f != null else 0.0) * 0.5 + (20.0 if j == Campaign.HQ[1] else 0.0)
				if sc > bs:
					bs = sc
					best = j
			if best < 0:
				continue
			# (only with a fair chance: our company no weaker than three-quarters of what holds it)
			var fb = Campaign.army_at(best, 1)
			if _arg("careful", "1") == "1" and fb != null and float(a["str"]) < float(fb["str"]) * 0.75:
				continue
			var from_r = a["region"]
			var r = Campaign.move(a, best)
			print("CAMPFULL   move %s: %s -> %s (%s)" % [a["name"], Campaign.REGIONS[from_r]["name"], Campaign.REGIONS[best]["name"], r.substr(0, 80)])
			if r == "battle":
				var res = await _camp_fight(fights, play_n, cap)
				if res != "":
					bad.append("turn %d: %s" % [turn, res])
		if Campaign.over() >= 0:
			break
		var lines = Campaign.end_turn()
		var k = 0
		while Campaign.pending_battle() != null and k < 4:
			var res = await _camp_fight(fights, play_n, cap)
			if res != "":
				bad.append("turn %d (their move): %s" % [turn, res])
			k += 1
		if Campaign.pending_battle() != null:
			bad.append("turn %d: a battle still waiting after four tries" % turn)
			Campaign.data["battle"] = null
		# saved and loaded again: nothing lost
		Campaign.save()
		var before = JSON.stringify(Campaign.data, "", true)
		var ok = Campaign.load_saved()
		var after = JSON.stringify(Campaign.data, "", true)
		if not ok or before != after:
			var i = 0
			while i < mini(before.length(), after.length()) and before[i] == after[i]:
				i += 1
			bad.append("turn %d: the save didn't come back the same (load %s, first difference at %d: %s | %s)" % [turn, str(ok), i, before.substr(maxi(0, i - 60), 140), after.substr(maxi(0, i - 60), 140)])
		var ours = Campaign.data["armies"].filter(func(a): return a["team"] == 0)
		var theirs = Campaign.data["armies"].filter(func(a): return a["team"] == 1)
		print("CAMPFULL turn %2d: we hold %2d of %d | our companies %d (%d men) v %d (%d men) | chest %d v %d | battles so far %d | %s" % [turn, Campaign.data["owner"].count(0), nreg, ours.size(), ours.reduce(func(t, a): return t + int(a["str"]), 0), theirs.size(), theirs.reduce(func(t, a): return t + int(a["str"]), 0), int(Campaign.data["funds"][0]), int(Campaign.data["funds"][1]), fights[0], " / ".join(lines).substr(0, 160)])
		print("CAMPFULL   positions: ours %s | theirs %s | their capital threatened %s" % [", ".join(ours.map(func(a): return "%s %d@%s" % [a["name"].split(" ")[0], int(a["str"]), Campaign.REGIONS[a["region"]]["name"]])), ", ".join(theirs.map(func(a): return "%s %d@%s" % [a["name"].split(" ")[0], int(a["str"]), Campaign.REGIONS[a["region"]]["name"]])), str(Campaign._capital_threat())])
		turn += 1
	var ov = Campaign.over()
	print("CAMPFULL over after %d turns: %s" % [turn, "we won" if ov == 0 else ("we lost" if ov == 1 else "not decided")])
	for b in bad:
		print("CAMPFULL PROBLEM " + b)
	print("CAMPFULL RESULT: %s" % ("PASS" if bad.is_empty() and ov >= 0 else ("FAIL: " + str(bad.size()) + " problems" if not bad.is_empty() else "UNDECIDED")))
	get_tree().quit()

# --firstlook=DIR: what a new player sees - the title, the first tutorial step, a little way into it, and
# the quick-battle screen - as pictures, with every button's text printed
func _first_look(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await _wait(4.0)
	await _snap(dir, "1_title")
	var bt = []
	for b in G.ui.title.find_children("*", "Button", true, false):
		if b.is_visible_in_tree():
			bt.append(b.text)
	print("FIRSTLOOK title buttons: ", bt)
	G.main.stop_attract()
	G.ui.title.visible = false
	G.ui.menu.visible = false
	Tutorial.start()
	await _wait(3.0)
	await _snap(dir, "2_tutorial_start")
	await _wait(12.0)
	await _snap(dir, "3_tutorial_12s")
	Tutorial.stop()
	G.ui.title.visible = true
	G.ui._open_setup()
	await _wait(1.0)
	await _snap(dir, "4_quick_battle")
	print("FIRSTLOOK done")
	get_tree().quit()

# one battle of the campaign: fought (the first few) or settled on paper; "" if it went as it should
func _camp_fight(fights: Array, play_n: int, cap: float) -> String:
	var b = Campaign.data.get("battle")
	if b == null:
		return ""
	var reg = Campaign.REGIONS[int(b["region"])]["name"]
	fights[0] += 1
	if fights[0] > play_n:
		var txt = Campaign.auto_resolve()
		# (the Capital taken leaves the Ministry to storm: a second battle, settled the same way)
		if Campaign.data.get("battle") != null and int(Campaign.data["battle"].get("stage", 1)) == 2:
			print("CAMPFULL   paper battle for %s: %s" % [reg, txt.split("\n")[0].substr(0, 120)])
			txt = Campaign.auto_resolve()
		if Campaign.data.get("battle") != null:
			return "settling the battle for %s on paper left it waiting" % reg
		print("CAMPFULL   paper battle for %s: %s" % [reg, txt.split("\n")[0].substr(0, 120)])
		return ""
	Campaign.start_battle("command")
	G.settings["ai_side"] = true
	await _wait(2.0)
	var t = 0.0
	var mode = G.mode
	var mp = G.map_id
	while not G.over and t < cap:
		await _wait(5.0)
		t += 5.0
	var settled = G.over
	if not G.over:
		end_game(0 if G.alive_count(0) >= G.alive_count(1) else 1)
	var w = 0.0
	while Campaign.data.get("battle") != null and w < 30.0:
		await _wait(1.0)
		w += 1.0
	print("CAMPFULL   fought %s (%s on %s): %s after %.0f s | %d v %d standing" % [reg, mode, mp, "ended by itself" if settled else "settled at the cap", t, G.alive_count(0), G.alive_count(1)])
	G.settings["ai_side"] = false
	if Campaign.data.get("battle") != null:
		return "the battle for %s never handed back to the campaign" % reg
	return ""

func _camp_test2() -> void:
	await _wait(0.5)
	Campaign.new_campaign()
	var D = Campaign.data
	print("CAMP2 owner ", D["owner"])
	for a in D["armies"]:
		print("CAMP2 army ", a["name"], " team ", a["team"], " at ", Campaign.REGIONS[a["region"]]["name"], " str ", a["str"])
	var a2 = Campaign.army_at(2, 0)
	print("CAMP2 move to Mud Flats: ", Campaign.move(a2, 5))
	var a1 = Campaign.army_at(1, 0)
	print("CAMP2 attack The River: ", Campaign.move(a1, 4))
	await _wait(3.0)
	print("CAMP2 battle map ", G.map_id, " mode ", G.mode, " alive ", G.alive_count(0), " v ", G.alive_count(1), " caps ", G.team_caps)
	end_game(0)
	print("CAMP2 after win owner ", D["owner"])
	for a in D["armies"]:
		print("CAMP2 army ", a["name"], " at ", Campaign.REGIONS[a["region"]]["name"], " str ", a["str"], " supplied ", Campaign.supplied(a["team"], a["region"]))
	for k in range(4):
		var lines = Campaign.end_turn()
		print("CAMP2 end turn %d: %s | battle %s" % [k, " / ".join(lines), Campaign.battle_text()])
		if Campaign.pending_battle() != null:
			Campaign._start_battle()
			await _wait(2.0)
			print("CAMP2 defence battle map ", G.map_id, " mode ", G.mode, " alive ", G.alive_count(0), " v ", G.alive_count(1))
			end_game(1 if k % 2 == 0 else 0)
			print("CAMP2 after defence ", D["log"][0])
	print("CAMP2 owner ", D["owner"], " turn ", D["turn"], " over ", Campaign.over())
	get_tree().quit()

# a soldier is sent up onto a flat roof by its ladder, then back down; and one goes through a window
# a quick look at each map from a few angles (to catch colour and texture problems)
func _map_shots(list: String) -> void:
	var dir = _arg("dir", "/tmp/mapshots")
	DirAccess.make_dir_recursive_absolute(dir)
	G.ui.visible = false
	G.pc.force_free = true
	await _wait(0.3)
	for m in list.split(","):
		start_game({"map": m, "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
		await _wait(1.5)
		var c: Vector3 = G.world.capture
		await _look(c + Vector3(-40, 25, -10), c)
		await _snap(dir, m + "_a")
		await _look(c + Vector3(30, 70, 60), c)
		await _snap(dir, m + "_b")
		await _look(c + Vector3(22, 3.5, 18), c + Vector3(0, 2, 0))
		await _snap(dir, m + "_c")
		print("MAPSHOT ", m)
	get_tree().quit()

# zombie mode: the shop and boarded windows
func _horde_test() -> void:
	await _wait(0.5)
	Engine.time_scale = 2.0
	start_game({"map": "town", "mode": "horde", "size": 10, "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
	await _wait(1.0)
	Support.points[0] = 100
	var bi = -1
	var bd = 1e9
	for i in range(G.world.buildings.size()):
		var b = G.world.buildings[i]
		var d = G.dist2d(Vector3(b["x"], 0, b["z"]), G.world.capture)
		var nwin = Doors.panes.filter(func(pn): return pn["b"] == i).size()
		if d < bd and nwin > 0:
			bd = d
			bi = i
	var bp = Vector3(G.world.buildings[bi]["x"], 0, G.world.buildings[bi]["z"])
	print("HORDETEST board: ", Modes.shop("board", bp))
	print("HORDETEST lmg: ", Modes.shop("lmg", G.world.capture), " | ammo: ", Modes.shop("ammo", G.world.capture), " | points left ", Support.points[0])
	print("HORDETEST lmgs now ", G.soldiers.filter(func(x): return x.team == 0 and x.wid == "lmg").size(), " boards ", G.world.cols.filter(func(c): return c.alive and c.has_meta("board")).size())
	for k in range(6):
		await _wait(10.0)
		print("HORDETEST t%d wave %d left %d alive %d points %d boards %d" % [k * 10, Modes.horde_wave, Modes.horde_left, G.alive_count(0), Support.points[0], G.world.cols.filter(func(c): return c.alive and c.has_meta("board")).size()])
	get_tree().quit()

# commander mode with no starting vehicles: mark a depot, let engineers build it, then buy a jeep through the dock
func _depot_test() -> void:
	await _wait(0.5)
	Engine.time_scale = 3.0
	start_game({"map": "field", "mode": "commander", "size": 6, "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
	await _wait(1.0)
	Support.points[0] = 200
	var home: Vector3 = G.world.rally_point(0)
	var fw = G.flat(G.world.capture - home).normalized()
	var spot = _free_spot(home - fw * 15.0 + Vector3(fw.z, 0, -fw.x) * 18.0)
	var dep = Build.place("depot", 0, spot, fw, false)
	G.ui._recruit("eng") if false else null
	force_cls = ["engineer", "engineer", "engineer"]
	for k in range(3):
		spawn_soldier(0, spot.x + k * 2.0, spot.z + 6.0, "")
	force_cls = []
	print("DEPOTTEST callins has jeep: ", Rules.callin_ok(0, "jeep"), " site ", dep != null, " card text: ", Support.need_text("jeep"))
	for k in range(30):
		await _wait(4.0)
		if dep != null and dep["done"]:
			break
		if k % 5 == 0:
			print("DEPOTTEST t%d depot %.0f/%.0f" % [k * 4, dep["work"], dep["need"]])
	print("DEPOTTEST depot done ", dep["done"], " unlocked ", Support.unlocked(0, "jeep"))
	var v0 = G.vehicles.filter(func(x): return x.team == 0).size()
	G.ui._card_clicked("sup:jeep")
	print("DEPOTTEST after click points ", Support.points[0], " | ", Prod.status(0))
	for k in range(12):
		await _wait(5.0)
	var mine = G.vehicles.filter(func(x): return x.team == 0)
	print("DEPOTTEST vehicles %d -> %d" % [v0, mine.size()])
	for v in mine:
		print("   ", v.kind, " at ", v.pos, " d_depot %.0f" % G.dist2d(v.pos, dep["p"]))
	get_tree().quit()

# the AI commander's economy: it recruits, answers our planes with AA guns and sends a squad to ambush our convoys
func _econ_test() -> void:
	await _wait(0.5)
	Engine.time_scale = 3.0
	start_game({"map": "field", "mode": "commander", "size": 8, "limit": 999, "reinforce": true, "armor": "light", "teams": 2})
	await _wait(1.0)
	var home: Vector3 = G.world.rally_point(0)
	var fw = G.flat(G.world.capture - home).normalized()
	Build.place("supply", 0, _free_spot(home + Vector3(fw.z, 0, -fw.x) * -18.0), fw, true)
	Support.points[1] = 150
	var fp = spawn_vehicle("fighter", 0, Reinforce.entry_point(0), 0.0)
	fp.life_t = 999.0
	var n0 = G.soldiers.filter(func(x): return x.team == 1 and x.state != "dead").size()
	Ops.raid_cd[1] = G.sim_time + 5.0
	for k in range(18):
		await _wait(10.0)
		var aa = Build.sites.filter(func(st): return st["team"] == 1 and st["kind"] == "aa").map(func(st): return "%d%%" % int(100.0 * st["work"] / st["need"]))
		var r = Ops.raids[1]
		print("ECONTEST t%d | eng %d | AI men %d (start %d) pts %d | AA %s | raid %s %s" % [k * 10, G.soldiers.filter(func(x): return x.team == 1 and x.state == "alive" and x.cls == "engineer").size(), G.soldiers.filter(func(x): return x.team == 1 and x.state != "dead").size(), n0, Support.points[1], str(aa), str(Ops.events["raid"]), ("leader d %.0f" % G.dist2d(Squad.leader_of(r["q"]).pos, r["p"])) if r != null and Squad.leader_of(r["q"]) != null else "-"])
	get_tree().quit()

# RTS orders: select riflemen, send them to build a marked-out site, two to man a mortar, then a move that should start at once
func _rts_test() -> void:
	await _wait(0.5)
	start_game({"map": "field", "mode": "commander", "size": 6, "limit": 999, "reinforce": false, "armor": "light", "teams": 2})
	await _wait(1.0)
	var home: Vector3 = G.world.rally_point(0)
	var fw = G.flat(G.world.capture - home).normalized()
	var c = _free_spot(home + fw * 10.0)
	var men = []
	force_cls = ["rifleman", "rifleman", "rifleman", "mg", "medic", "rifleman"]
	for k in range(6):
		men.append(spawn_soldier(0, c.x + k * 1.5, c.z, ""))
	force_cls = []
	var st = Build.place("sandbags", 0, _free_spot(c + fw * 12.0), fw, false, true)
	var mortar = spawn_vehicle("mortar", 0, _free_spot(c - fw * 10.0), atan2(fw.x, fw.z), false)
	await _wait(0.5)
	G.pc.selection = men.slice(0, 3)
	G.pc._update_rings()
	print("RTSTEST summary: ", G.pc._sel_summary())
	print("RTSTEST build order ", G.pc._order_build(st))
	var st2 = Build.place("sandbags", 0, _free_spot(c + fw * 12.0 + Vector3(fw.z, 0, -fw.x) * 9.0), fw, false, true)
	print("RTSTEST queue order ", G.pc._order_build(st2, true), " queues ", men.slice(0, 3).map(func(x): return x.get_meta("build_queue", []).size()))
	G.pc.selection = men.slice(3, 5)
	print("RTSTEST board order ", G.pc._order_board(mortar))
	G.pc.selection = [men[5]]
	var p0: Vector3 = men[5].pos
	men[5].order = {"mode": "move", "point": c + fw * 30.0}
	G.pc._obey(men[5], c + fw * 30.0)
	for q in range(5):
		await _wait(0.2)
		var mm = men[5]
		print("RTSTEST mover %.1fs went %.1f m | state %s task %s mt %s path %d want %s vel %s order %s" % [0.2 * (q + 1), G.dist2d(mm.pos, p0), mm.state, str(mm.task), str(mm.move_target), mm.path.size(), str(mm.want), str(mm.vel), str(mm.order)])
	for k in range(14):
		await _wait(3.0)
		print("RTSTEST t%d site2 %.0f/%.0f | site %.0f/%.0f done %s | mortar crew %s | builders %s" % [k * 3, st2["work"], st2["need"], st["work"], st["need"], str(st["done"]), str(mortar.seats.map(func(x): return x != null)), str(men.slice(0, 3).map(func(x): return x.task))])
	get_tree().quit()

# vehicle features: a flat tyre and a thrown track fixed by the crew, riders jumping off, a burning tank's crew
# bailing out, a mine plough clearing a mine, headlights at night and an engineer sweeping for mines
func _vfeat_test() -> void:
	await _wait(0.5)
	G.settings["time"] = "night"
	apply_time()
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(0.5)
	var c: Vector3 = _free_spot(G.world.capture)
	var jeep = spawn_vehicle("jeep", 0, c, 0.0)
	var tank = spawn_vehicle("tank", 0, _free_spot(c + Vector3(20, 0, 0)), 0.0)
	var tank2 = spawn_vehicle("tank", 1, _free_spot(c + Vector3(-160, 0, 60)), PI)
	var pl = spawn_vehicle("plough", 0, _free_spot(c + Vector3(0, 0, 40)), 0.0)
	await _wait(0.5)
	for k in range(6):
		jeep.take_damage(10.0, null, jeep.global_transform * Vector3(1.0, 0.4, 1.0))
	tank.tracks_broken = true
	print("VFEAT jeep tyres %d, tank tracks %s, lights jeep %s tank %s" % [jeep.tyres, str(tank.tracks_broken), str(jeep.lights_on), str(tank.lights_on)])
	# riders
	var riders = []
	for k in range(2):
		var r = spawn_soldier(0, tank.pos.x + 3.0, tank.pos.z, "rifle")
		r.mount(tank, tank.free_seat("pass"))
		riders.append(r)
	# a mine in front of the plough, and one in the road for the engineer
	Combat.mines.append({"p": pl.pos + pl.forward() * 9.0, "team": 1, "kind": "at", "arm": 0.0, "owner": null, "node": Node3D.new()})
	G.main.add_child(Combat.mines[-1]["node"])
	pl.command(pl.pos + pl.forward() * 30.0)
	force_cls = ["engineer"]
	var eng = spawn_soldier(0, c.x - 30.0, c.z - 10.0, "")
	force_cls = []
	Combat.mines.append({"p": eng.pos + Vector3(4.0, 0, 0), "team": 1, "kind": "ap", "arm": 0.0, "owner": null, "node": Node3D.new()})
	G.main.add_child(Combat.mines[-1]["node"])
	await _wait(1.0)
	tank.take_damage(30.0, null, tank.center())
	await _wait(0.5)
	print("VFEAT riders aboard after a hit: %s" % str(riders.map(func(x): return x.vehicle != null)))
	tank2.burning = true
	for k in range(10):
		await _wait(2.0)
		print("VFEAT t%d | jeep tyres %d fix %s | tank tracks %s fix %s | burning tank crew out %d | plough mines left %d plough hp %.0f | eng task %s mines %d | lights jeep %s" % [k * 2,
			jeep.tyres, str(jeep.fix_by.task) if jeep.fix_by != null and is_instance_valid(jeep.fix_by) else "-", str(tank.tracks_broken), str(tank.fix_by.task) if tank.fix_by != null and is_instance_valid(tank.fix_by) else "-",
			G.soldiers.filter(func(x): return x.team == 1 and x.state == "alive" and x.vehicle == null).size(), Combat.mines.size(), pl.hp, str(eng.task), Combat.mines.size(), str(jeep.lights_on)])
	get_tree().quit()

# the menus, for checking how they look
func _ui_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await _wait(3.0)
	await _snap(dir, "title")
	G.ui._show_playtest()
	await _wait(0.5)
	await _snap(dir, "playtest")
	G.ui.playtest_panel.queue_free()
	G.ui._open_setup()
	await _wait(0.6)
	await _snap(dir, "setup")
	var mi = G.ui.MODE_IDS.find("commander")
	G.ui.opt_mode.select(mi)
	G.ui._show_mode_info()
	await _wait(0.4)
	await _snap(dir, "setup_commander")
	get_tree().quit()

func _hud_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	await _wait(0.3)
	start_game({"map": _arg("map", "field"), "mode": "commander", "size": 10, "limit": 999, "reinforce": true, "armor": "light", "reinf_mode": "truck", "teams": 2})
	await _wait(1.0)
	var h = Build.hq(0)
	var dump = Build.find_spot(h["p"] + G.flat(G.world.capture - h["p"]).normalized() * 50.0, "supply", 15.0, 30, true)
	if dump != null:
		Build.place("supply", 0, dump, G.flat(G.world.capture - dump), true)
	Support.points[0] += 30
	Support.call_in(0, "supplytruck", h["p"])
	await _wait(float(_arg("secs", "30")))
	var trucks = G.vehicles.filter(func(v): return v.kind == "supplytruck" and v.team == 0 and not v.dead)
	var at: Vector3 = trucks[0].pos if not trucks.is_empty() else h["p"]
	G.pc.rts_focus = at
	G.pc.rts_dist = 45.0
	G.ui.radio(0, "Supply truck heading for the supply dump at B4")
	G.ui.cmdhud.alert("test", "Second squad pinned", at, 1.0, Hud.WARN)
	await _wait(1.0)
	print("HUDSHOT trucks ", trucks.size(), " states ", trucks.map(func(v): return G.ui.cmdhud.truck_state(v)[0]))
	await _snap(dir, "commander_hud")
	G.ui.side_list.visible = true
	await _wait(0.3)
	await _snap(dir, "menu_open")
	get_tree().quit()

# how fair a map is: each side's distance to the points, and how much cover lies on each half
func _map_info() -> void:
	await _wait(0.3)
	for m in _arg("maps", "field,valley,town,river").split(","):
		start_game({"map": m, "mode": "capture", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
		await _wait(0.3)
		var line = "MAPINFO %s spawn0 (%.0f,%.0f) spawn1 (%.0f,%.0f) rally0 (%.0f,%.0f) rally1 (%.0f,%.0f) |" % [m, G.world.spawn[0].x, G.world.spawn[0].z, G.world.spawn[1].x, G.world.spawn[1].z,
			G.world.rally_point(0).x, G.world.rally_point(0).z, G.world.rally_point(1).x, G.world.rally_point(1).z]
		for pt in Obj.points:
			line += " %s d0=%.0f d1=%.0f |" % [pt["name"], G.dist2d(pt["p"], G.world.spawn[0]), G.dist2d(pt["p"], G.world.spawn[1])]
		var cov = [0, 0]
		var mid: Vector3 = (G.world.spawn[0] + G.world.spawn[1]) * 0.5
		var ax = G.flat(G.world.spawn[1] - G.world.spawn[0]).normalized()
		for cp in G.world.cover:
			cov[0 if G.flat(cp.p - mid).dot(ax) < 0.0 else 1] += 1
		line += " cover %d/%d" % [cov[0], cov[1]]
		print(line)
	get_tree().quit()

# vehicles that want to go somewhere but haven't moved for 20 s: where, why, and what's around them
# --vtrace: catch vehicles see-sawing (going forward, stopping, backing, forward again) and say which rule did it
func _vtrace() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	seed(int(_arg("seed", "5")))
	start_game({"map": _arg("map", "town"), "mode": _arg("mode", "commander"), "size": int(_arg("size", "12")), "limit": 999, "reinforce": true, "armor": _arg("armor", "light"), "reinf_mode": "truck", "teams": 2})
	await _wait(0.5)
	var rec = {}
	var eps = 0
	var cool = {}
	var tot = {}
	for k in range(int(_arg("n", "240")) * 4):
		await _wait(0.25)
		for v in G.vehicles:
			if v.dead or v.spec.get("air", false) or v.spec.get("static", false) or v.driver() == null or v.driver().is_player:
				continue
			var id = v.get_instance_id()
			var r: Array = rec.get(id, [])
			var thr = v._drive_cache[0] if v._drive_cache.size() > 0 else 0.0
			var tags = [v.why, "hm:" + v.hold_mode]
			if v.reverse_t > 0.0: tags.append("rev")
			if v.yield_t > 0.0: tags.append("yield")
			if v.get_meta("leg", 0) != 0 and G.sim_time < v.get_meta("leg_t", 0.0): tags.append("leg%d" % v.get_meta("leg", 0))
			if v.detour != null and G.sim_time < v.detour_t: tags.append("detour")
			if v.stuck_t > 0.5: tags.append("stuck_t")
			if v.get_meta("fw_t", 0.0) > 0.0: tags.append("fw")
			if v.mission != null: tags.append("mis:" + str(v.mission.get("type", "")))
			r.append([v.pos, signf(v.speed) if absf(v.speed) > 0.4 else 0.0, thr, tags])
			if r.size() > 60:
				r.pop_front()
			rec[id] = r
			if r.size() < 60 or G.sim_time < cool.get(id, 0.0):
				continue
			var flips = 0
			var last = 0.0
			for e in r:
				if e[1] != 0.0 and last != 0.0 and e[1] != last:
					flips += 1
				if e[1] != 0.0:
					last = e[1]
			var disp = G.dist2d(r[0][0], r[r.size() - 1][0])
			if flips >= 3 and disp < 12.0:
				eps += 1
				cool[id] = G.sim_time + 20.0
				var h = {}
				for e in r:
					for t in e[3]:
						h[t] = h.get(t, 0) + 1
						tot[t] = tot.get(t, 0) + 1
				print("VTRACE t%d %s T%d (%.0f,%.0f) flips=%d disp=%.1f %s" % [int(G.sim_time), v.kind, v.team, v.pos.x, v.pos.z, flips, disp, str(h)])
	print("VTRACE episodes ", eps, " totals ", tot)
	get_tree().quit()

# --vehshot=DIR --kind=K: one vehicle on open ground, from the front quarter and from the side
func _veh_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	await _wait(0.3)
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	G.ui.visible = false
	await _wait(0.5)
	var p = G.main._free_spot(Vector3(float(_arg("x", "30")), 0, float(_arg("z", "-60"))))
	var v = spawn_vehicle(_arg("kind", "jammer"), int(_arg("team", "1")), p, 0.6, false)
	await _wait(1.5)
	await _look(v.pos + Vector3(7.0, 4.0, 9.0), v.pos + Vector3(0, 2.5, 0))
	await _snap(dir, "quarter")
	await _look(v.pos + Vector3(-11.0, 3.0, 2.0), v.pos + Vector3(0, 2.8, 0))
	await _snap(dir, "side")
	get_tree().quit()

# --gunshot=DIR: the gun in a man's hands, close up from the side, every other tick: a rifleman firing at an
# enemy 25 m off (fire_*), then a man walking (walk_*)
func _gun_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	await _wait(0.3)
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(0.5)
	G.ui.visible = false
	var p0 = G.main._free_spot(Vector3(float(_arg("x", "-70")), 0, float(_arg("z", "-30"))))
	var s = spawn_soldier(0, p0.x, p0.z, _arg("wid", "rifle"))
	var e = spawn_soldier(1, p0.x, p0.z + 25.0, "rifle")
	e.hp = 99999.0
	if _arg("harmless", "1") == "1":
		# (the target can't shoot back, so the man isn't driven to ground and stays in the picture)
		e.mag = 0
		e.reserve = 0
		e.grenades = 0
		e.set_weapon("pistol")
		e.mag = 0
		e.reserve = 0
	s.order = {"mode": "hold", "point": s.pos}
	e.order = {"mode": "hold", "point": e.pos}
	await _wait(float(_arg("after", "5")))
	var step = int(_arg("step", "2"))
	var cam_side = Vector3(cos(s.aim_yaw), 0, -sin(s.aim_yaw))
	if G.blocked(s.pos + cam_side * 2.4 + Vector3(0, 1.3, 0), s.pos + Vector3(0, 1.2, 0)):
		cam_side = -cam_side
	for i in range(int(_arg("n", "24"))):
		for k in range(step):
			await get_tree().physics_frame
		# (with --step=1 the camera stays put, so what moves between pictures is the man and his gun)
		var side = cam_side if step == 1 else Vector3(cos(s.aim_yaw), 0, -sin(s.aim_yaw))
		if step != 1 and G.blocked(s.pos + side * 2.4 + Vector3(0, 1.3, 0), s.pos + Vector3(0, 1.2, 0)):
			side = -side
		await _look(s.chest() + side * float(_arg("cd", "2.4")) + Vector3(0, 0.15, 0), s.chest())
		await _snap(dir, "fire_%02d" % i)
	e.queue_free()
	G.soldiers.erase(e)
	var goal = s.pos + Vector3(30, 0, 0)
	s.order = {"mode": "move", "point": goal}
	AI.go_to(s, goal, 1.6)
	await _wait(1.5)
	for i in range(int(_arg("n", "24"))):
		await get_tree().physics_frame
		await get_tree().physics_frame
		if s.move_target == null:
			AI.go_to(s, goal, 1.6)
		await _look(s.pos + Vector3(0, 1.3, 2.4), s.pos + Vector3(0, 1.1, 0))
		await _snap(dir, "walk_%02d" % i)
	get_tree().quit()

# --walkshot=DIR: one man walking, then running, then turning on the spot, seen from the side; and how far
# his feet slide over the ground while they're down (metres slid per metre walked)
func _walk_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	await _wait(0.3)
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(0.5)
	var p0 = G.main._free_spot(Vector3(0, 0, 40))
	var s = spawn_soldier(0, p0.x, p0.z, "rifle")
	var shots = _arg("shots", "1") == "1"
	for leg in [["walk", 1.6, 6.0], ["run", 5.2, 5.0]]:
		var goal = s.pos + Vector3(leg[1] * leg[2] + 4.0, 0, 0)
		s.order = {"mode": "move", "point": goal}
		AI.go_to(s, goal, leg[1])
		await _wait(1.0)
		var slid = 0.0
		var walked = 0.0
		var hover = 0.0
		var n = 0
		var prev = [s.P[11], s.P[14]]
		var ppos = s.pos
		var frames = int(leg[2] * 60.0) - 60
		for i in range(frames):
			await get_tree().physics_frame
			if s.move_target == null:
				AI.go_to(s, goal, leg[1])
			s.speed_t = leg[1]
			walked += G.dist2d(s.pos, ppos)
			ppos = s.pos
			for k in range(2):
				var fp: Vector3 = s.P[11 + k * 3]
				var gyf = G.world.ground_y(fp.x, fp.z) + 0.07
				if fp.y - gyf < 0.02 and prev[k].y - gyf < 0.02:
					slid += G.dist2d(fp, prev[k])
				prev[k] = fp
			# the lower foot should be on the ground, not hanging above it
			var lowest = minf(s.P[11].y - G.world.ground_y(s.P[11].x, s.P[11].z), s.P[14].y - G.world.ground_y(s.P[14].x, s.P[14].z)) - 0.07
			hover += maxf(0.0, lowest)
			n += 1
			if _arg("dbg", "") != "" and i % 6 == 0 and i < 60:
				print("WS i%d spd=%.1f ok=%s sw=%s L=(%.2f,%.2f,%.2f) R=(%.2f,%.2f,%.2f) hipL=%.2f pos=(%.2f,%.2f) gy=%.2f prone=%s cr=%.1f ph=%.1f stum=%.1f vy=%.1f lod=%s" % [i, s.vel.length(), str(s.foot_ok), str(s.foot_sw), s.P[11].x - s.pos.x, s.P[11].y - s.pos.y, s.P[11].z - s.pos.z, s.P[14].x - s.pos.x, s.P[14].y - s.pos.y, s.P[14].z - s.pos.z, s.P[9].y - s.pos.y, s.pos.x, s.pos.z, G.world.ground_y(s.pos.x, s.pos.z) - s.pos.y, str(s.prone), s.crouch, s.phase, s.stumble, s.vy, str(s.lod_frozen)])
			if shots and i % 9 == 0 and i < 9 * 6:
				await _look(s.pos + Vector3(0.5, 1.0, 4.2), s.pos + Vector3(0.5, 0.8, 0))
				await _snap(dir, "%s_%d" % [leg[0], i / 9])
		print("WALKSHOT %s plant=%s speed=%.1f walked=%.1fm slid=%.2fm (%.0f%%) lowest-foot hover avg=%.3fm" % [leg[0], str(Soldier.PLANT), leg[1], walked, slid, 100.0 * slid / maxf(walked, 0.1), hover / maxf(n, 1)])
	# turning on the spot
	AI.stop_move(s)
	s.order = {"mode": "hold", "point": s.pos}
	await _wait(1.0)
	for i in range(6):
		s.aim_yaw += 0.5
		await _wait(0.25)
		if shots:
			await _look(s.pos + Vector3(0.5, 1.6, 3.6), s.pos + Vector3(0, 0.7, 0))
			await _snap(dir, "turn_%d" % i)
	get_tree().quit()

# --cohesion: an AI battle; for squads on the move and out of contact, how far the men are from their leader
func _cohesion_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	seed(int(_arg("seed", "21")))
	start_game({"map": _arg("map", "city"), "mode": _arg("mode", "capture"), "size": 14, "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
	var sum = 0.0
	var n = 0
	var far = 0
	for t in range(int(_arg("secs", "150")) * 2):
		await _wait(0.5)
		for q in G.squads:
			var L = Squad.leader_of(q)
			if L == null or L.vehicle != null or L.state != "alive" or G.sim_time - L.seen_t < 10.0 or L.move_target == null:
				continue
			for m in q["members"]:
				if m == L or not is_instance_valid(m) or m.state != "alive" or m.vehicle != null or m.task != "advance":
					continue
				var d = G.dist2d(m.pos, L.pos)
				sum += d
				n += 1
				if d > 18.0:
					far += 1
	print("COHESION trail=%s map=%s samples=%d avg_dist_to_leader=%.1fm far(>18m)=%.1f%% trail_uses=%d stuck=%s" % [str(Squad.TRAIL), _arg("map", "city"), n, sum / maxf(n, 1), 100.0 * far / maxf(n, 1), Squad.events.get("trail", 0), StuckLog.summary()])
	get_tree().quit()

# --poseshot=DIR: one man going to ground, getting up, and turning on the spot: how far his head jumps
# in a single frame (a snap shows as a big jump), how many steps he takes to turn, and pictures of each
func _pose_shot(dir: String) -> void:
	var shots = dir != "-"
	if shots:
		DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	await _wait(0.3)
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(0.5)
	var p0 = G.main._free_spot(Vector3(0, 0, 60))
	var s = spawn_soldier(0, p0.x, p0.z, "rifle")
	s.order = {"mode": "hold", "point": s.pos}
	await _wait(1.5)
	for ph in [["down", true], ["up", false]]:
		var worst = 0.0
		var prev: Vector3 = s.parts[2].global_position - s.pos
		for i in range(54):
			s.prone_t = ph[1]
			AI.stop_move(s)
			await get_tree().physics_frame
			var cur: Vector3 = s.parts[2].global_position - s.pos
			worst = maxf(worst, cur.distance_to(prev))
			prev = cur
			if _arg("dbg", "0") == "1" and i % 6 == 0:
				print("PH %s i%d st=%s prone=%s pel=%s stun=%.2f" % [ph[0], i, s.state, str(s.prone), str(s.parts[0].global_position - s.pos), s.stun])
			if shots and i % 9 == 4:
				await _look(s.pos + Vector3(0.3, 1.0, 4.0), s.pos + Vector3(0, 0.6, 0))
				await _snap(dir, "%s_%d" % [ph[0], i / 9])
		print("POSESHOT going %s: biggest head jump in one frame %.3fm" % [ph[0], worst])
	# turning on the spot: half a turn, in steps
	await _wait(0.5)
	var swings = 0
	var was = [false, false]
	var y0 = s.body_yaw
	for i in range(150):
		s.prone_t = false
		AI.stop_move(s)
		s.aim_yaw = y0 + minf(float(i) / 60.0, 1.0) * PI
		s.body_yaw = s.aim_yaw
		await get_tree().physics_frame
		for k in range(2):
			if s.foot_sw[k] and not was[k]:
				swings += 1
			was[k] = s.foot_sw[k]
		if _arg("dbg", "0") == "1" and i % 6 == 0:
			print("TURN i%d sw=%s by=%.2f cr=%.2f ok=%s seen=%.2f now=%.2f fwL=%s fwR=%s spd=%.2f st=%s veh=%s" % [i, str(s.foot_sw), s.body_yaw, s.crouch, str(s.foot_ok), s.foot_seen, G.sim_time, str(s.foot_w[0] - s.pos), str(s.foot_w[1] - s.pos), s.vel.length(), s.state, str(s.stumble)])
		if shots and i % 15 == 7 and i < 90:
			await _look(s.pos + Vector3(0.3, 2.2, 3.4), s.pos + Vector3(0, 0.5, 0))
			await _snap(dir, "turn_%d" % (i / 15))
	var f = Vector3(sin(s.body_yaw), 0, cos(s.body_yaw))
	var r = Vector3(-f.z, 0, f.x)
	var offL = G.dist2d(s.foot_w[0], s.pos - r * 0.13)
	var offR = G.dist2d(s.foot_w[1], s.pos + r * 0.13)
	print("POSESHOT half turn: body turned %.2f rad, steps taken %d, feet end %.2fm and %.2fm from under him" % [absf(G.wrap_a(s.body_yaw - y0)), swings, offL, offR])
	get_tree().quit()

# --nighttest [--map= --mode= --secs= --pic=DIR]: a battle at night. Every 5 s: each searchlight (crewed,
# on, what it has in its beam, how far the beam gets), and how many men are lit up by a beam or a flare;
# at the end, how often each side's lights caught someone. With --pic (under xvfb): a picture from behind
# each side's searchlight and one from above.
func _night_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	G.settings["time"] = "night"
	seed(int(_arg("seed", "5")))
	start_game({"map": _arg("map", "field"), "mode": _arg("mode", "capture"), "size": int(_arg("size", "12")), "limit": 999, "reinforce": true, "armor": "light", "teams": 2})
	var secs = float(_arg("secs", "180"))
	var caught = [0, 0]
	var lit_n = 0
	var samples = 0
	var t0 = G.sim_time
	var pic = _arg("pic", "")
	var shot = false
	if pic != "":
		for o in G.soldiers:
			o.flares = 0          # (no flares for the pictures: they light the whole field)
	while G.sim_time - t0 < secs and not G.over:
		await _wait(5.0)
		samples += 1
		var lines = []
		for v in G.vehicles:
			if v.kind != "searchlight":
				continue
			var tg = "-"
			if v.sl_tgt != null and is_instance_valid(v.sl_tgt):
				tg = ("man %d m" % int(v.pos.distance_to(v.sl_tgt.pos))) if v.sl_tgt is Soldier else "vehicle"
				caught[v.team] += 1
			lines.append("T%d %s crew %s on %s beam %d m target %s" % [v.team, "dead" if v.dead else "ok", str(v.gunner() != null), str(v.lights_on), int(v.sl_len), tg])
		var n = 0
		for o in G.soldiers:
			if o.state == "alive" and Combat.lit(o.pos):
				n += 1
		lit_n += n
		print("NIGHTTEST %4.0f s: %s | men lit %d | flares up %d" % [G.sim_time - t0, " ; ".join(lines), n, Combat.flares.size()])
		if pic != "" and not shot and G.sim_time - t0 > 30.0:
			shot = true
			G.pc.set_rts(true)
			for v in G.vehicles:
				if v.kind == "searchlight" and not v.dead:
					var f = v.forward()
					G.pc.rts_focus = v.pos + f * 14.0
					G.pc.rcam_focus = G.pc.rts_focus
					G.pc.rts_dist = 30.0
					G.pc.rcam_dist = 30.0
					await _wait(1.5)
					get_tree().paused = true
					for i in range(4):
						await get_tree().process_frame
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("%s/night_T%d.png" % [pic, v.team])
					get_tree().paused = false
			G.pc.rts_dist = 110.0
			G.pc.rcam_dist = 110.0
			await _wait(1.5)
			get_tree().paused = true
			for i in range(4):
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(pic + "/night_above.png")
			get_tree().paused = false
	print("NIGHTTEST RESULT: %d s | searchlight samples with someone in the beam: Alpha %d, Bravo %d | men lit per sample %.1f " % [int(G.sim_time - t0), caught[0], caught[1], float(lit_n) / maxf(1.0, samples)])
	get_tree().quit()

# --edtest [--pic=DIR]: the map editor from start to finish, as a player would use it: a new map, houses,
# a two-storey, walls, sandbags, trees, a road, a trench, the two spawns and three control points; save
# it, open it again, then play a capture battle on it for a minute and check both sides are fighting
func _ed_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	G.settings["time"] = "day"
	var e0 = BugBox.script_err_n
	var E = G.editor
	E.new_map(Vector2(220, 160))
	await _wait(0.5)
	var place = func(t: String, p: Vector3):
		E.tool = t
		E._click(p)
	for p in [Vector3(-20, 0, 20), Vector3(10, 0, -25), Vector3(30, 0, 18)]:
		place.call("house", p)
	place.call("tower", Vector3(0, 0, 0))
	for p in [Vector3(-40, 0, -10), Vector3(40, 0, 10)]:
		place.call("wall", p)
	for k in range(6):
		place.call("sandbags", Vector3(-15 + k * 6, 0, 8))
		place.call("tree", Vector3(-60 + k * 9, 0, 45))
	E.tool = "road"
	E._drag_done(Vector3(-90, 0, -3), Vector3(90, 0, 3))
	E.tool = "trench"
	E._drag_done(Vector3(-30, 0, -40), Vector3(-30, 0, -20))
	E.tool = "spawnA"
	E._click(Vector3(-85, 0, 0))
	E.tool = "spawnB"
	E._click(Vector3(85, 0, 0))
	E.data["points"] = []
	E.tool = "point"
	for p in [Vector3(-30, 0, 0), Vector3(0, 0, 25), Vector3(30, 0, -10)]:
		E._click(p)
	# the new props, one of each
	var newk = ["bighouse", "flathouse", "church", "warehouse", "apartment", "fence", "bunker", "strongpoint", "bush", "drums", "tent"]
	for i in range(newk.size()):
		place.call(newk[i], Vector3(-80 + i * 15, 0, -60))
	# undo, redo, copy and paste
	var before = E.data["items"].size()
	place.call("crate", Vector3(50, 0, 50))
	var u_ok = E.data["items"].size() == before + 1
	E.undo()
	u_ok = u_ok and E.data["items"].size() == before
	E.redo()
	u_ok = u_ok and E.data["items"].size() == before + 1
	E.copy_at(Vector3(50, 0, 50))
	E.paste_at(Vector3(55, 0, 55))
	E.paste_at(Vector3(60, 0, 60))
	var c_ok = E.data["items"].size() == before + 3 and E.data["items"][-1]["t"] == "crate"
	E.undo()
	c_ok = c_ok and E.data["items"].size() == before + 2
	# a unit copied with its waypoints
	E.tool = "squadA"
	E._click(Vector3(-50, 0, 30))
	E.sel["wp"] = [Vector3(-40, 0, 30)]
	E.copy_at(Vector3(-50, 0, 30))
	E.paste_at(Vector3(-50, 0, 40))
	c_ok = c_ok and E.data["units"].size() == 2 and E.data["units"][1]["wp"][0].z == 40.0
	print("EDTEST undo/redo %s, copy/paste %s" % [str(u_ok), str(c_ok)])
	var n_items = E.data["items"].size()
	E.name_edit.text = "edtest"
	E.save()
	var saved = E.list_maps().has("edtest")
	E.open_saved("edtest")
	await _wait(0.5)
	var reopened = E.data["items"].size()
	if _arg("pic", "") != "":
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_arg("pic", "") + "/editor.png")
	E.mode_opt.selected = 2      # capture
	E.play()
	await _wait(60.0)
	var alive = [G.alive_count(0), G.alive_count(1)]
	var kills = Stats.teams.map(func(x): return int(x.get("kills", 0)))
	print("EDTEST map made with %d items (%d after saving and opening it again), saved %s | battle on it: map %s, mode %s, started %s, %d flags, alive %d v %d, kills %s | script errors %d" % [
		n_items, reopened, str(saved), G.map_id, G.mode, str(G.started), Obj.points.size(), alive[0], alive[1], str(kills), BugBox.script_err_n - e0])
	var ok = saved and reopened == n_items and G.map_id == "custom" and G.started and Obj.points.size() == 3 and alive[0] > 0 and alive[1] > 0 and BugBox.script_err_n == e0 and u_ok and c_ok
	# and straight back into the editor from the battle
	G.editor.back_to_editor()
	await _wait(0.5)
	var back_ok = G.editor.active and G.editor.data["items"].size() == n_items
	print("EDTEST back to the editor: %s" % str(back_ok))
	ok = ok and back_ok
	if _arg("pic", "") != "":
		G.pc.set_rts(true)
		await _wait(1.5)
		get_viewport().get_texture().get_image().save_png(_arg("pic", "") + "/edbattle.png")
	print("EDTEST RESULT: %s" % ("PASS" if ok else "FAIL"))
	DirAccess.remove_absolute("user://maps/edtest.map")
	get_tree().quit()

# --drawtest --map=: what the picture costs to draw in a commander battle: how many separate draws a
# frame takes, and how many of them go when the soldiers, the vehicles, the shadows or the effects are
# taken out (needs a display: run it under xvfb)
func _draw_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	seed(7)
	start_game({"map": _arg("map", "town"), "mode": "commander", "size": int(_arg("size", "16")), "limit": 999, "reinforce": true, "armor": "light", "reinf_mode": "truck", "teams": 2})
	await _wait(float(_arg("warm", "25")))
	G.pc.set_rts(true)
	var c = Vector3.ZERO
	var n = 0
	for s in G.soldiers:
		if s.state == "alive":
			c += s.pos
			n += 1
	c /= maxf(n, 1.0)
	G.pc.rts_focus = c
	G.pc.rts_dist = 75.0
	get_tree().paused = true
	var meas = func() -> Array:
		for i in range(4):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		return [int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))]
	var all: Array = await meas.call()
	print("DRAWTEST %s: %d men, %d vehicles in the battle, %d batches of map boxes | whole picture: %d draws, %d objects, %d triangles" % [_arg("map", "town"), G.soldiers.size(), G.vehicles.size(), G.world.groups.size(), all[0], all[1], all[2]])
	if _arg("pic", "") != "":
		get_viewport().get_texture().get_image().save_png(_arg("pic", ""))
	# who the separate pieces belong to: every visible mesh, by what it's part of
	var census = {}
	var stack: Array = [self]
	while not stack.is_empty():
		var nd = stack.pop_back()
		for ch in nd.get_children():
			stack.append(ch)
		if nd is GeometryInstance3D and nd.is_visible_in_tree():
			var key = "other"
			var up = nd
			while up != null and up != self:
				if up is Soldier:
					key = "men"
					break
				if up is Vehicle:
					key = "vehicles"
					break
				if up == G.world.dyn_root:
					key = "things built (bases, HQ, sandbags, works): one mesh a box"
					break
				if up == G.fx:
					key = "effects"
					break
				if up == G.world.geo_root:
					key = "the map (" + ("batched" if nd is MultiMeshInstance3D else "single meshes") + ")"
					break
				if up == G.world:
					key = "the world, other (" + nd.get_class() + ")"
					break
				up = up.get_parent()
			if key == "other":
				var top = nd
				while top.get_parent() != null and top.get_parent() != self:
					top = top.get_parent()
				key = "other: under " + str(top.name).rstrip("0123456789@")
			census[key] = census.get(key, 0) + 1
	var ck = census.keys()
	ck.sort_custom(func(a, b): return census[a] > census[b])
	for k in ck.slice(0, 14):
		print("DRAWTEST   pieces: %5d  %s" % [census[k], k])
	sun.shadow_enabled = false
	var a1: Array = await meas.call()
	print("DRAWTEST   without shadows: %d draws (shadows cost %d)" % [a1[0], all[0] - a1[0]])
	for s in G.soldiers:
		s.visible = false
	var a2: Array = await meas.call()
	print("DRAWTEST   and without the men: %d draws (men cost %d, %.1f each)" % [a2[0], a1[0] - a2[0], (a1[0] - a2[0]) / maxf(G.soldiers.size(), 1.0)])
	for v in G.vehicles:
		v.visible = false
	var a3: Array = await meas.call()
	print("DRAWTEST   and without the vehicles: %d draws (vehicles cost %d, %.1f each)" % [a3[0], a2[0] - a3[0], (a2[0] - a3[0]) / maxf(G.vehicles.size(), 1.0)])
	G.fx.visible = false
	var a4: Array = await meas.call()
	print("DRAWTEST   and without effects (smoke, marks, tracers): %d draws (effects cost %d)" % [a4[0], a3[0] - a4[0]])
	G.ui.root.visible = false
	var a5: Array = await meas.call()
	print("DRAWTEST   and without the interface: %d draws (interface cost %d); what's left is the map itself" % [a5[0], a4[0] - a5[0]])
	get_tree().quit()

# --tutorialtest: the first battle played through by doing what each step asks, the way a player would:
# does every step notice it's been done and move on, and does the enemy stay put?
func _tutorial_test() -> void:
	await _wait(0.5)
	# (the way the title screen does it: with the little battle behind the menu running first)
	if _arg("attract", "") != "":
		start_attract()
		await _wait(float(_arg("attract", "15")))
		stop_attract()
		G.ui.title.visible = false
		G.ui.menu.visible = false
	Tutorial.start()
	await _wait(1.0)
	if _arg("attract", "") != "":
		var lines = []
		if G.ui.radio_box != null:
			for c in G.ui.radio_box.get_children():
				if not c.is_queued_for_deletion() and c.get_child_count() > 0:
					lines.append(c.get_child(0).get_parsed_text())
		print("TUTORIALTEST radio lines at the start: %s | tool %s | attract %s" % [str(lines), G.ui.tool, G.attract])
	var times = []
	var last = -1
	var t = 0.0
	var acted = -1
	while t < 400.0 and Tutorial.on and Tutorial.step_i < 6:
		await _wait(0.5)
		t += 0.5
		if Tutorial.step_i != last:
			times.append("%d at %.0fs" % [Tutorial.step_i + 1, t])
			if StuckLog.dump:
				print("TUTORIALDBG sim %.1f step %d t %.1f pts %s pts0 %s men %d men0 %s" % [G.sim_time, Tutorial.step_i + 1, t, str(Support.points), str(Tutorial.d.get("pts0", "-")), G.soldiers.filter(func(s): return s.team == 0).size(), str(Tutorial.d.get("men0", "-"))])
			last = Tutorial.step_i
		var mine = G.soldiers.filter(func(s): return s.team == 0 and s.state == "alive")
		# (pictures, under xvfb: the first panel, and the squad's tag once it's in the fight)
		var pic = _arg("pic", "")
		if pic != "":
			if Tutorial.step_i == 0 and Tutorial.t_step > 1.0 and not has_meta("tpic0"):
				set_meta("tpic0", true)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(pic + "/tut_panel.png")
			if Tutorial.step_i == 1 and Tutorial.t_step > 0.6 and not has_meta("tpic1"):
				set_meta("tpic1", true)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(pic + "/tut_send.png")
			if Tutorial.step_i == 3 and Tutorial.t_step > 3.0 and not has_meta("tpic3"):
				set_meta("tpic3", true)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(pic + "/tut_attack.png")
			if Tutorial.step_i == 3 and Tutorial.t_step > 3.0 and (mine.any(func(s): return G.sim_time - s.fired_t < 2.0) or Tutorial.t_step > 40.0):
				if mine.size() > 0:
					G.pc.rts_focus = mine[0].pos
					G.pc.rts_dist = 34.0
				await _wait(0.6)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(pic + "/tut_fight.png")
				print("TUTORIALTEST pictures saved")
				get_tree().quit()
				return
		acted = Tutorial.step_i
		match Tutorial.step_i:
			0:
				G.pc.selection = mine.duplicate()
			1, 3:
				var goal: Vector3 = Tutorial.d["p1"] if Tutorial.step_i == 1 else Tutorial.d["p2"] - Tutorial.d["to"] * 22.0
				for s in mine:
					s.order = {"mode": "move", "point": goal}
					AI.go_to(s, goal + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), 4.0)
			2:
				G.pc.rts_focus += Vector3(20, 0, 0)
				G.pc.rts_dist += 14.0
				G.pc.rts_yaw += 0.6
			4:
				Support.call_in(0, "artillery", Tutorial.d["p3"])
				await _wait(9.0)
				t += 9.0
				var goal2: Vector3 = Tutorial.d["p3"] - Tutorial.d["to"] * 24.0
				for s in mine:
					s.order = {"mode": "move", "point": goal2}
					AI.go_to(s, goal2 + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), 4.0)
			5:
				G.ui._recruit(G.ui.RECRUIT.keys()[0], Tutorial.d["p1"])
	print("TUTORIALTEST my side: %s" % str(G.soldiers.filter(func(s): return s.team == 0).map(func(s): return "%s %s hp%d at(%.0f,%.0f) %s" % [s.cls, s.state, int(s.hp), s.pos.x, s.pos.z, str(s.get_meta("death_why", ""))])))
	var foes_moved = 0.0
	for f in Tutorial.foes:
		if is_instance_valid(f) and f.state == "alive":
			foes_moved = maxf(foes_moved, G.dist2d(f.pos, Tutorial.d["p3"]))
	print("TUTORIALTEST reached step %d of 7 (%s) | my men left %d | enemy on the field %d (furthest from its post %.0fm) | enemy vehicles %d, structures %d" % [Tutorial.step_i + 1, ", ".join(times),
		G.soldiers.filter(func(s): return s.team == 0 and s.state == "alive").size(), G.soldiers.filter(func(s): return s.team == 1 and s.state == "alive").size(), foes_moved,
		G.vehicles.filter(func(v): return v.team == 1).size(), Build.sites.filter(func(st): return st["team"] == 1).size()])
	get_tree().quit()

# --rooftest: twelve heavy shells on the Ministry's roof and four grenades in a corridor: what's left of
# the walls, the furniture, and the men on the floor below the roof
func _roof_test() -> void:
	await _wait(0.5)
	start_game({"map": "office", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(1.0)
	var count = func() -> Array:
		var walls = 0
		var furn = 0
		for c in G.world.cols:
			if c.alive and Levels.inside(Vector3((c.lo.x + c.hi.x) * 0.5, 0, (c.lo.z + c.hi.z) * 0.5), 0.5):
				if c.hi.y - c.lo.y > 2.0:
					walls += 1
				elif c.dest:
					furn += 1
		return [walls, furn]
	var c0: Array = count.call()
	var men = []
	for i in range(4):
		var m = spawn_soldier(0, -20.0 + i * 6.0, 0.0, "rifle")
		m.pos.y = Levels.floor_y(2)
		m.order = {"mode": "hold", "point": m.pos}
		men.append(m)
	await _wait(1.0)
	var roof_y: float = Levels.floor_y(3) + 0.1
	for i in range(12):
		Combat.explode(Vector3(-30.0 + i * 5.0, roof_y, randf_range(-8.0, 8.0)), null, 2.0)
		await _wait(0.2)
	await _wait(1.0)
	var c1: Array = count.call()
	var hurt = men.filter(func(m): return m.hp < 99.0 or m.state != "alive").size()
	print("ROOFTEST 12 shells on the roof: walls %d -> %d, furniture %d -> %d, men two storeys below the roof hurt %d of 4 (standing at y %.1f)" % [c0[0], c1[0], c0[1], c1[1], hurt, men[0].pos.y])
	for i in range(4):
		Combat.explode(Vector3(-20.0 + i * 8.0, Levels.floor_y(1) + 0.2, 0.0), null, 1.0)
		await _wait(0.2)
	await _wait(1.0)
	var c2: Array = count.call()
	var hurt2 = men.filter(func(m): return m.hp < 99.0 or m.state != "alive").size()
	print("ROOFTEST 4 grenades in the first-floor corridor: walls %d -> %d, furniture %d -> %d, men standing in that corridor hurt %d of 4" % [c1[0], c2[0], c1[1], c2[1], hurt2])
	var lo = 0
	for d in G.fx.decals:
		if d.visible and Levels.inside(d.global_position, 0.5) and d.global_position.y < Levels.floor_y(1):
			lo += 1
	print("ROOFTEST scorch marks left on the ground floor: %d" % lo)
	get_tree().quit()

# --groundtest --map= --mode=: is the ground the physics knows about the same ground everything else
# stands on? (where it isn't, anything knocked down sinks into the earth, or lies on thin air)
func _ground_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	seed(31)
	start_game({"map": _arg("map", "office"), "mode": _arg("mode", "capture"), "size": 16, "limit": 999, "reinforce": true, "armor": "light", "reinf_mode": "truck", "teams": 2})
	await _wait(float(_arg("secs", "3")))
	var b: Rect2 = G.world.bounds
	var worst = 0.0
	var n = 0
	var bad = 0
	var ex = []
	var x = b.position.x + 1.0
	while x < b.end.x:
		var z = b.position.y + 1.0
		while z < b.end.y:
			var g: float = G.world.ground_y(x, z)
			var hit = G.ray(Vector3(x, g + 60.0, z), Vector3(x, g - 60.0, z), G.L_WORLD)
			n += 1
			# the first thing a ray from the sky meets is a roof as often as not: what matters is whether the
			# terrain itself is where it should be, so ask the terrain body alone
			var th = G.world.terrain_height_physics(x, z) if G.world.has_method("terrain_height_physics") else (hit.position.y if not hit.is_empty() else -999.0)
			var d = absf(th - g)
			if d > 0.35:
				bad += 1
				if ex.size() < 8:
					ex.append("(%.0f, %.0f): stands at %.2f, physics %.2f" % [x, z, g, th])
			worst = maxf(worst, d)
			z += 2.0
		x += 2.0
	print("GROUNDTEST %s: %d points, %d where the physics ground is more than 35 cm off (worst %.2f m) %s" % [_arg("map", "office"), n, bad, worst, str(ex)])
	get_tree().quit()

# --invtest --map= --mode= --secs= --armor=: an AI battle watched for things that should never be true:
# men hanging in the air or sunk in the ground, standing inside a wall, off the map, lying "getting up"
# for ever, bodies and rubble at rest on nothing, vehicles in the air or under the ground
func _inv_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	seed(int(_arg("seed", "31")))
	start_game({"map": _arg("map", "town"), "mode": _arg("mode", "commander"), "size": int(_arg("size", "16")), "limit": 999, "reinforce": true, "armor": _arg("armor", "heavy"), "reinf_mode": "truck", "teams": 2})
	var secs = float(_arg("secs", "200"))
	var bad = {}
	var ex = {}
	var note = func(k: String, txt: String):
		bad[k] = bad.get(k, 0) + 1
		if not ex.has(k):
			ex[k] = []
		if ex[k].size() < 3:
			ex[k].append(txt)
	var t = 0.0
	var b: Rect2 = G.world.bounds
	while t < secs:
		await _wait(1.0)
		t += 1.0
		for s in G.soldiers:
			if not is_instance_valid(s) or s.parts.is_empty():
				continue
			var p: Vector3 = s.pos
			if is_nan(p.x) or is_nan(p.y) or is_nan(p.z):
				note.call("man: position not a number", "%s %s" % [s.state, str(s.task)])
				continue
			var tag = "%s/%s at (%.0f, %.1f, %.0f) t=%.0f" % [s.state, str(s.task), p.x, p.y, p.z, t]
			if s.state == "alive" and s.vehicle == null and s.vault == null and s.climb == null and not s.swim:
				var sy: float = G.world.surface_y(p.x, p.z, p.y + 0.6)
				var k1 = "air" if p.y - sy > 1.3 and absf(s.vy) < 0.5 else ("sunk" if sy - p.y > 0.7 else "")
				if k1 != "":
					var n1: int = s.get_meta("iv_" + k1, 0) + 1
					s.set_meta("iv_" + k1, n1)
					if n1 == 3:
						note.call("man: standing %s for 3 s" % ("in the air" if k1 == "air" else "sunk in the ground"), tag + " surface %.1f" % sy)
				else:
					s.set_meta("iv_air", 0)
					s.set_meta("iv_sunk", 0)
				if G.world.inside_any(p.x, p.z, -0.12, p.y + 0.9):
					var n2: int = s.get_meta("iv_wall", 0) + 1
					s.set_meta("iv_wall", n2)
					if n2 == 4:
						note.call("man: inside something solid for 4 s", tag)
				else:
					s.set_meta("iv_wall", 0)
				if not b.grow(8.0).has_point(Vector2(p.x, p.z)):
					var n3: int = s.get_meta("iv_out", 0) + 1
					s.set_meta("iv_out", n3)
					if n3 == 20:
						note.call("man: off the map for 20 s", tag)
				if s.hp <= 0.0:
					note.call("man: alive with no health", tag)
			if s.state == "getup" or s.state == "down":
				var n4: int = s.get_meta("iv_down", 0) + 1
				s.set_meta("iv_down", n4)
				if n4 == 15:
					note.call("man: down or getting up for 15 s", tag)
			else:
				s.set_meta("iv_down", 0)
			if s.state == "dead" and s.settled and s.dragger == null and s.carried_by == null:
				var pp: Vector3 = s.parts[0].global_position
				var sy2: float = G.world.surface_y(pp.x, pp.z, pp.y + 0.3)
				if pp.y - sy2 > 1.0 and not s.has_meta("iv_body"):
					s.set_meta("iv_body", true)
					note.call("body: at rest in the air", "(%.0f, %.1f, %.0f) surface %.1f t=%.0f" % [pp.x, pp.y, pp.z, sy2, t])
		for v in G.vehicles:
			if not is_instance_valid(v):
				continue
			var vp: Vector3 = v.pos
			if is_nan(vp.x) or is_nan(vp.z):
				note.call("vehicle: position not a number", v.kind)
				continue
			if v.spec.get("air", false) or v.spec.get("boat", false):
				continue
			var gy: float = G.world.surface_y(vp.x, vp.z, vp.y + 1.0)
			if (vp.y - gy > 2.0 or gy - vp.y > 1.2) and not v.has_meta("iv_y"):
				v.set_meta("iv_y", true)
				note.call("vehicle: %s the ground" % ("above" if vp.y > gy else "under"), "%s%s at (%.0f, %.1f, %.0f) ground %.1f t=%.0f" % [v.kind, " (wreck)" if v.dead else "", vp.x, vp.y, vp.z, gy, t])
			if not b.grow(40.0).has_point(Vector2(vp.x, vp.z)) and not v.has_meta("iv_o"):
				v.set_meta("iv_o", true)
				note.call("vehicle: far off the map", "%s at (%.0f, %.0f) t=%.0f" % [v.kind, vp.x, vp.z, t])
		for d in G.fx.debris_list:
			var db = d["b"]
			if is_instance_valid(db) and d.get("still", false) and not d.has("iv"):
				var dp: Vector3 = db.global_position
				# (the game lets a piece fall again within a second of what held it up going: only one still
				# hanging three seconds after it was first seen like that counts)
				if dp.y - G.world.ground_y(dp.x, dp.z) > 0.6 and G.ray(dp + Vector3(0, 0.1, 0), dp - Vector3(0, 0.8, 0), G.L_WORLD).is_empty():
					if not d.has("iv_t"):
						d["iv_t"] = t
					elif t - float(d["iv_t"]) >= 3.0:
						d["iv"] = true
						note.call("rubble: at rest in the air", "(%.0f, %.1f, %.0f) t=%.0f" % [dp.x, dp.y, dp.z, t])
				else:
					d.erase("iv_t")
		for i in range(G.fx.clod_xf.size()):
			if G.fx.clod_xf[i] != null:
				var cp3: Vector3 = G.fx.clod_xf[i].origin
				if cp3.y - G.world.surface_y(cp3.x, cp3.z, cp3.y + 0.3) > 0.5:
					note.call("clod: at rest in the air (per second)", "(%.0f, %.1f, %.0f) t=%.0f" % [cp3.x, cp3.y, cp3.z, t])
	var keys = bad.keys()
	keys.sort()
	print("INVTEST %s/%s %.0fs: %d kinds of trouble; men %d, vehicles %d" % [_arg("map", "town"), _arg("mode", "commander"), secs, keys.size(), G.soldiers.size(), G.vehicles.size()])
	var booms = {}
	for k in G.bal.keys():
		if str(k).begins_with("boom: "):
			booms[str(k).substr(6)] = G.bal[k]
	print("INVTEST   explosions: %s" % str(booms))
	var built = [0, 0]
	var going = [0, 0]
	var inside_b = 0
	for st in Build.sites:
		if st["team"] >= 0 and st["team"] < 2 and not st["dead"]:
			if st["done"]:
				built[st["team"]] += 1
			else:
				going[st["team"]] += 1
			if Levels.on and Levels.inside(st["p"], 0.0):
				inside_b += 1
	print("INVTEST   structures finished %s, still going up %s, inside the storeyed building %d | fire missions so far: next allowed at %s (now %.0f)" % [str(built), str(going), inside_b, str(Support.arty_next.slice(0, 2).map(func(v): return int(v))), G.sim_time])
	for k in keys:
		print("INVTEST   %s x%d  e.g. %s" % [k, bad[k], " | ".join(ex[k])])
	get_tree().quit()

# do two vehicles' outlines (seen from above, a little inside their real edges) overlap?
func _veh_overlap(a, b, shrink: float) -> bool:
	var ca: Vector3 = a.pos
	var cb: Vector3 = b.pos
	var fa: Vector3 = a.forward()
	var fb: Vector3 = b.forward()
	var axes = [Vector2(fa.x, fa.z), Vector2(fa.z, -fa.x), Vector2(fb.x, fb.z), Vector2(fb.z, -fb.x)]
	var ha = [a.spec["len"] * 0.5 - shrink, a.spec["wid"] * 0.5 - shrink]
	var hb = [b.spec["len"] * 0.5 - shrink, b.spec["wid"] * 0.5 - shrink]
	var d = Vector2(cb.x - ca.x, cb.z - ca.z)
	for ax in axes:
		var ra = absf(axes[0].dot(ax)) * ha[0] + absf(axes[1].dot(ax)) * ha[1]
		var rb = absf(axes[2].dot(ax)) * hb[0] + absf(axes[3].dot(ax)) * hb[1]
		if absf(d.dot(ax)) > ra + rb:
			return false
	return true

# --crashtest --map= --mode= --secs= --armor=: an AI battle with vehicles, counting every time two of them
# run into each other (their outlines overlapping), who was moving, and how long they stayed locked together
var stall = {}
var stall_max = 0.0
var stall_at = ""
func _crash_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = _arg("aiside", "1") == "1"
	seed(int(_arg("seed", "21")))
	start_game({"map": _arg("map", "town"), "mode": _arg("mode", "commander"), "size": int(_arg("size", "14")), "limit": 999, "reinforce": true, "armor": _arg("armor", "heavy"), "reinf_mode": "truck", "teams": 2})
	var secs = float(_arg("secs", "240"))
	var touching = {}
	var events = 0
	var stuck_s = 0.0
	var kinds = {}
	var veh_s = 0.0
	var shown = 0
	var t = 0.0
	while t < secs:
		await _wait(0.1)
		t += 0.1
		var vs = G.vehicles.filter(func(v): return is_instance_valid(v) and not v.spec.get("air", false) and not v.spec.get("static", false) and v.kind != "mortar")
		# (--dump=1: you're in command and have had a supply dump built 75 m out from your headquarters)
		if _arg("dump", "") != "" and absf(t - 3.0) < 0.05:
			var hq0 = Build.hq(0)
			if hq0 != null:
				var out: Vector3 = (G.world.capture - hq0["p"])
				out.y = 0.0
				var dp = G.main._free_spot(hq0["p"] + out.normalized() * 75.0)
				Build.place("supply", 0, dp, out.normalized(), true, true)
		# (--dry=1: every supply lorry's tank is all but empty, twenty seconds in)
		if _arg("dry", "") != "" and absf(t - 20.0) < 0.05:
			for v in G.vehicles:
				if v.kind == "supplytruck" or v.kind == "ammotruck":
					v.fuel = 0.01
		if int(t * 10.0 + 0.5) % 600 == 0:
			var sites = [{}, {}]
			for st in Build.sites:
				if st["team"] < 2:
					var kk = str(st["kind"]) + ("" if Build.alive(st) else "(x)")
					sites[st["team"]][kk] = sites[st["team"]].get(kk, 0) + 1
			print("CRASHTEST t=%.0f fleets %d/%d started %s runs %s pts %s alive %d/%d sites %s" % [t, Logistics.count(0), Logistics.count(1), str(Logistics.started), str(Logistics.delivered), str(Support.points), G.alive_count(0), G.alive_count(1), str(sites)])
		for v in vs:
			if not v.dead and (v.kind == "supplytruck" or v.kind == "ammotruck") and v.mission != null and (v.why == "drive" or _arg("dump", "") != ""):
				var st0 = stall.get(v.get_instance_id(), [v.pos, 0.0])
				if G.dist2d(v.pos, st0[0]) > 4.0:
					st0 = [v.pos, 0.0]
				else:
					st0[1] += 0.1
					if st0[1] > stall_max:
						stall_max = st0[1]
						stall_at = "%s t%d at (%.0f, %.0f) rails %s gap %.1f why '%s' driver %s goal %.0f m path %d mission %s" % [v.kind, v.team, v.pos.x, v.pos.z, v._on_rails(), v.rail_gap, v.why, v.driver() != null, G.dist2d(v.goal, v.pos), v.path.size(), str(v.mission).substr(0, 160)]
				stall[v.get_instance_id()] = st0
		for v in vs:
			if not v.dead and absf(v.speed) > 0.5:
				veh_s += 0.1
		var now = {}
		for i in range(vs.size()):
			for j in range(i + 1, vs.size()):
				var a = vs[i]
				var b = vs[j]
				if a.dead and b.dead:
					continue
				if a.towing == b or b.towing == a:
					continue
				if G.dist2d(a.pos, b.pos) > (a.spec["len"] + b.spec["len"]) * 0.5 + 1.0 or absf(a.pos.y - b.pos.y) > 2.5:
					continue
				# (two parked out of sight beyond the edge of the map, waiting to come on, don't count)
				if not G.world.bounds.has_point(Vector2(a.pos.x, a.pos.z)) and not G.world.bounds.has_point(Vector2(b.pos.x, b.pos.z)):
					continue
				if not _veh_overlap(a, b, 0.12):
					continue
				var key = "%d_%d" % [a.get_instance_id(), b.get_instance_id()]
				now[key] = true
				stuck_s += 0.1
				if not touching.has(key):
					events += 1
					var why = "%s%s" % ["wreck" if (a.dead or b.dead) else ("friends" if a.team == b.team else "enemies"), "/both moving" if (absf(a.speed) > 0.8 and absf(b.speed) > 0.8) else ("/one moving" if (absf(a.speed) > 0.8 or absf(b.speed) > 0.8) else "/neither moving")]
					kinds[why] = kinds.get(why, 0) + 1
					if shown < 14:
						shown += 1
						print("CRASH t=%.0f %s(%s spd %.1f %s%s) into %s(%s spd %.1f %s%s) %s at (%.0f, %.0f)" % [t, a.kind, "dead" if a.dead else "t%d" % a.team, a.speed, str(a.get_meta("arc_why", "")), " ghost" if (not a.dead and a.ghosting()) else "",
							b.kind, "dead" if b.dead else "t%d" % b.team, b.speed, str(b.get_meta("arc_why", "")), " ghost" if (not b.dead and b.ghosting()) else "", why, a.pos.x, a.pos.z])
						if StuckLog.dump:
							for m in [a, b]:
								if absf(m.speed) > 0.8:
									print("CRASHDBG %s yaw %.2f pick %s block %.1f hold %.1f mission %s | %s" % [m.kind, m.yaw, str(m.arc_pick), m.arc_block, m.arc_hold, str(m.mission.get("type", "?")) if m.mission != null else "-", str(m.get_meta("arc_dbg", "")).substr(0, 420)])
		touching = now
	print("CRASHTEST %s: %d collisions in %.0f vehicle-seconds of driving (%.1f per 100) | %.0f s spent overlapping | %s" % [_arg("map", "town"), events, veh_s, events * 100.0 / maxf(veh_s, 1.0), stuck_s, str(kinds)])
	print("CRASHTEST supply runs delivered %s, stuck events: %s | longest a lorry sat still on a run: %.0f s (%s)" % [str(Logistics.delivered), StuckLog.summary(), stall_max, stall_at])
	for v in G.vehicles:
		if not v.dead and (v.kind == "supplytruck" or v.kind == "ammotruck"):
			print("CRASHTEST   lorry t%d %s at (%.0f, %.0f) spd %.1f mission %s rails %s wait %.1f gap %.1f path %d driver %s" % [v.team, v.kind, v.pos.x, v.pos.z, v.speed, str(v.mission.get("type", "?")) + "/" + str(v.mission.get("state", v.mission.get("leg", "?"))) if v.mission != null else "-", v._on_rails(), v.rail_wait, v.rail_gap, v.path.size(), v.driver() != null])
	print("CRASHTEST   fleets %d/%d points %s" % [Logistics.count(0), Logistics.count(1), str(Support.points)])
	get_tree().quit()

# --blindtest --map= --mode= --secs= --size=: an AI battle watched for men who have an enemy in plain view
# close by and either haven't noticed him or aren't shooting: man-seconds of each, and what those men were doing
# --pacetest --map= --mode= --secs= --size=: men who walk a long way and get nowhere. Every half-minute,
# anyone who covered more than 22 m but never got 7 m from where he started, with no enemy in sight and
# without firing, is counted as pacing, and the last places he was sent (and by what) are printed.
func _pace_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = _arg("aiside", "1") == "1"
	seed(int(_arg("seed", "5")))
	AI.pace_dbg = true
	start_game({"map": _arg("map", "town"), "mode": _arg("mode", "commander"), "size": int(_arg("size", "14")), "limit": 999, "reinforce": true, "armor": _arg("armor", "light"), "reinf_mode": "truck", "teams": 2})
	var secs = float(_arg("secs", "240"))
	var win = {}
	var t = 0.0
	var paced = 0
	var man_windows = 0
	var shown = 0
	var by_who = {}
	while t < secs:
		await _wait(0.5)
		t += 0.5
		for s in G.soldiers:
			if s.state != "alive" or s.vehicle != null or s.is_player:
				win.erase(s.id)
				continue
			if not win.has(s.id):
				win[s.id] = {"p0": s.pos, "last": s.pos, "len": 0.0, "far": 0.0, "busy": false, "t": 0.0, "in": 0}
			var w = win[s.id]
			w["len"] += G.dist2d(s.pos, w["last"])
			w["last"] = s.pos
			w["far"] = maxf(w["far"], G.dist2d(s.pos, w["p0"]))
			w["t"] += 0.5
			if s.vis_t != null or G.sim_time - s.fired_t < 3.0 or s.supp > 0.3:
				w["busy"] = true
			if G.world.inside_any(s.pos.x, s.pos.z, 0.2):
				w["in"] += 1
			if w["t"] >= 30.0:
				man_windows += 1
				if w["len"] > float(_arg("len", "22")) and w["far"] < float(_arg("far", "7")) and (not w["busy"] or _arg("busy", "") != "") and (w["in"] >= 30 or _arg("anywhere", "") != ""):
					paced += 1
					var lg: Array = s.get_meta("pace_log", [])
					var key = ""
					if not lg.is_empty():
						key = str(lg[lg.size() - 1]).split(" ")[1]
					by_who[key] = by_who.get(key, 0) + 1
					if shown < 8:
						shown += 1
						print("PACE t=%.0f team %d %s walked %.0f m inside %.0f m (indoors %d%%) task %s order %s cover %s | %s" % [t, s.team, s.cls, w["len"], w["far"], int(100.0 * w["in"] / 60.0), str(s.task),
							str(s.order.get("tag", s.order.get("mode", "?"))) if s.order != null else "free", s.cover != null, " | ".join(lg.slice(maxi(0, lg.size() - 8)))])
				win.erase(s.id)
	print("PACETEST %s/%s: %d pacing half-minutes out of %d (%.1f%%) | sent by: %s" % [_arg("map", "town"), _arg("mode", "commander"), paced, man_windows, 100.0 * paced / maxf(1.0, man_windows), str(by_who)])
	get_tree().quit()

# --posttest --map= --secs=: how long men stay at a lookout post (a roof, a tower, an upstairs window) once
# they've reached it, and what they were doing when they left
func _post_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	seed(int(_arg("seed", "9")))
	AI.pace_dbg = true
	start_game({"map": _arg("map", "town"), "mode": _arg("mode", "capture"), "size": int(_arg("size", "16")), "limit": 999, "reinforce": true, "armor": "none", "reinf_mode": "truck", "teams": 2,
		"cls": [["sniper", "spotter", "sniper", "spotter", "sniper", "rifleman", "rifleman", "mg", "sniper", "rifleman", "rifleman", "mg", "sniper", "spotter", "rifleman", "rifleman"], ["sniper", "spotter", "sniper", "spotter", "sniper", "rifleman", "rifleman", "mg", "sniper", "rifleman", "rifleman", "mg", "sniper", "spotter", "rifleman", "rifleman"]]})
	var secs = float(_arg("secs", "240"))
	var at = {}
	var stays = []
	var shown = 0
	var t = 0.0
	while t < secs:
		await _wait(0.25)
		t += 0.25
		for s in G.soldiers:
			var up = s.state == "alive" and s.task == "post" and s.in_cover and s.pos.y - G.world.ground_y(s.pos.x, s.pos.z) > 1.8
			if up and not at.has(s.id):
				at[s.id] = t
			elif not up and at.has(s.id):
				var d: float = t - at[s.id]
				at.erase(s.id)
				if s.state == "alive":
					stays.append(d)
					if d < 8.0 and shown < 6:
						shown += 1
						var lg: Array = s.get_meta("pace_log", [])
						print("POST t=%.0f %s (team %d) left after %.1f s: task %s order %s supp %.2f hp %d sees %s | %s" % [t, s.cls, s.team, d, str(s.task), str(s.order.get("mode", "?")) if s.order != null else "free", s.supp, int(s.hp), s.vis_t != null, " | ".join(lg.slice(maxi(0, lg.size() - 3)))])
	for id in at:
		stays.append(t - at[id])
	stays.sort()
	print("POSTTEST %s: %d stays at a post | shortest %.1f s, middle %.1f s, longest %.1f s | under 8 s: %d" % [_arg("map", "town"), stays.size(), stays[0] if not stays.is_empty() else 0.0,
		stays[stays.size() / 2] if not stays.is_empty() else 0.0, stays[stays.size() - 1] if not stays.is_empty() else 0.0, stays.filter(func(x): return x < 8.0).size()])
	get_tree().quit()

# --orderstest: the new orders do what they say: hold fire, ambush, patrol, and garrisoning a building
func _orders_test() -> void:
	await _wait(0.3)
	seed(12)
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(0.5)
	var c: Vector3 = G.main._free_spot(Vector3(0, 0, 0))
	var men = []
	for k in range(5):
		men.append(spawn_soldier(0, c.x + (k - 2) * 2.0, c.z, "rifle"))
	G.pc.selection = men.duplicate()
	G.pc.order_selected("holdfire")
	var foes = []
	for k in range(2):
		var e = spawn_soldier(1, c.x + k * 4.0, c.z + 50.0, "rifle")
		e.order = {"mode": "hold", "point": e.pos}
		e.set_meta("hold_fire", 1)
		foes.append(e)
	var t0 = G.sim_time
	await _wait(8.0)
	var early = men.filter(func(m): return m.fired_t > t0).size()
	G.pc.order_selected("holdfire")
	await _wait(6.0)
	var late = men.filter(func(m): return m.fired_t > t0 + 8.0).size()
	print("ORDERTEST hold fire: %d of 5 fired in 8 s with the enemy in view at 50 m; after weapons free, %d fired within 6 s" % [early, late])
	# ambush: enemy walks in
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(0.5)
	men = []
	for k in range(5):
		men.append(spawn_soldier(0, c.x + (k - 2) * 2.0, c.z, "rifle"))
	G.pc.selection = men.duplicate()
	G.pc.order_selected("ambush")
	foes = []
	for k in range(3):
		var e2 = spawn_soldier(1, c.x + (k - 1) * 3.0, c.z + 75.0, "rifle")
		e2.order = {"mode": "move", "point": Vector3(c.x, 0, c.z - 20.0)}
		e2.set_meta("hold_fire", 1)
		AI.go_to(e2, Vector3(c.x + (k - 1) * 3.0, 0, c.z - 20.0), 3.0)
		foes.append(e2)
	var first = -1.0
	var t = 0.0
	t0 = G.sim_time
	while t < 40.0 and first < 0.0:
		await _wait(0.1)
		t += 0.1
		if men.any(func(m): return m.fired_t > t0):
			var near = 1e9
			for e3 in foes:
				for m in men:
					near = minf(near, G.dist2d(e3.pos, m.pos))
			first = near
	await _wait(4.0)
	print("ORDERTEST ambush: first shot when the nearest enemy was %.0f m off (set at 75 m, sprung at 30); %d of 5 firing after it's sprung" % [first, men.filter(func(m): return G.sim_time - m.fired_t < 4.0).size()])
	# patrol
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(0.5)
	men = []
	for k in range(4):
		men.append(spawn_soldier(0, c.x + (k - 2) * 2.0, c.z, "rifle"))
	var far_end = c + Vector3(34.0, 0, 0)
	for m in men:
		m.order = {"mode": "move", "point": far_end, "patrol": [m.pos, far_end], "attack": true, "tag": "patrol"}
		AI.go_to(m, far_end, 3.2)
	var seen_far = {}
	var back = {}
	t = 0.0
	while t < 90.0:
		await _wait(0.5)
		t += 0.5
		for m in men:
			if G.dist2d(m.pos, far_end) < 7.0:
				seen_far[m.id] = true
			elif seen_far.has(m.id) and G.dist2d(m.pos, c) < 9.0:
				back[m.id] = true
	print("ORDERTEST patrol: %d of 4 reached the far end of a 34 m beat, %d of 4 came back again, in 90 s" % [seen_far.size(), back.size()])
	# garrison
	start_game({"map": "town", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(0.5)
	var bld = null
	for col in G.world.cols:
		if col.has_meta("bld"):
			var b = col.get_meta("bld")
			if bld == null or b["w"] * b["d"] > bld["w"] * bld["d"]:
				bld = b
	if bld == null:
		print("ORDERTEST garrison: no building found")
	else:
		var mid = Vector3(bld["x"], G.world.ground_y(bld["x"], bld["z"]), bld["z"])
		men = []
		for k in range(6):
			var sp = G.main._free_spot(mid + Vector3(bld["w"] * 0.5 + 8.0 + k * 1.5, 0, 0))
			men.append(spawn_soldier(0, sp.x, sp.z, "rifle"))
		G.pc.selection = men.duplicate()
		var ok = G.pc._garrison(mid)
		await _wait(30.0)
		var inside = men.filter(func(m): return m.state == "alive" and absf(m.pos.x - bld["x"]) < bld["w"] * 0.5 + 0.8 and absf(m.pos.z - bld["z"]) < bld["d"] * 0.5 + 0.8).size()
		print("ORDERTEST garrison: order taken %s; after 30 s %d of 6 are inside the %.0f x %.0f m building, %d at a window or door, %d upstairs" % [ok, inside, bld["w"], bld["d"],
			men.filter(func(m): return m.cover != null and m.in_cover).size(), men.filter(func(m): return m.pos.y - mid.y > 1.8).size()])
	get_tree().quit()

# --flanktest --old=1 --runs=: (1) a squad in a firefight to its front has two enemies appear behind it: how
# long until one of its men fires at them, and who's left; (2) a squad sent across the front of an enemy
# section on a plain move order: do they stop and fight, or walk on past
func _flank_test() -> void:
	await _wait(0.3)
	AI.react_fix = _arg("old", "") == ""
	var runs = int(_arg("runs", "4"))
	var react = []
	var never = 0
	var left = 0
	var fl_dead = 0
	var walked = 0
	var fought = 0
	var mv_left = 0
	for run in range(runs):
		seed(100 + run)
		start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
		await _wait(0.5)
		var c: Vector3 = G.main._free_spot(Vector3(0, 0, 0))
		var mine = []
		for k in range(5):
			var s = spawn_soldier(0, c.x + (k - 2) * 2.0, c.z, "rifle")
			s.order = {"mode": "hold", "point": s.pos}
			mine.append(s)
		for k in range(4):
			var e = spawn_soldier(1, c.x + (k - 1.5) * 3.0, c.z + 62.0, "rifle")
			e.order = {"mode": "hold", "point": e.pos}
		await _wait(7.0)
		var fl = []
		for k in range(2):
			var e2 = spawn_soldier(1, c.x + (k - 0.5) * 5.0, c.z - 36.0, "rifle")
			e2.order = {"mode": "hold", "point": e2.pos}
			fl.append(e2)
		var t0 = -1.0
		var t = 0.0
		var got = -1.0
		while t < 30.0:
			await _wait(0.1)
			t += 0.1
			if t0 < 0.0 and fl.any(func(x): return G.sim_time - x.fired_t < 0.2):
				t0 = t
			if t0 >= 0.0 and got < 0.0 and mine.any(func(m): return m.state == "alive" and m.target in fl and G.sim_time - m.fired_t < 0.2):
				got = t - t0
		if got >= 0.0:
			react.append(got)
		else:
			never += 1
		left += mine.filter(func(m): return m.state == "alive").size()
		fl_dead += fl.filter(func(x): return x.state != "alive").size()
		# (2) the walk-past
		start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
		await _wait(0.5)
		var movers = []
		for k in range(5):
			var s2 = spawn_soldier(0, c.x - 60.0 + (k - 2) * 1.5, c.z, "rifle")
			movers.append(s2)
		for k in range(3):
			var e3 = spawn_soldier(1, c.x + (k - 1) * 3.0, c.z + 30.0, "rifle")
			e3.order = {"mode": "hold", "point": e3.pos}
		await _wait(1.0)
		var dest = Vector3(c.x + 70.0, 0, c.z)
		for s2 in movers:
			s2.order = {"mode": "move", "point": dest}
			AI.go_to(s2, dest, 4.4)
		var stopped = false
		var t2 = 0.0
		while t2 < 40.0:
			await _wait(0.2)
			t2 += 0.2
			if movers.any(func(m): return m.state == "alive" and m.task == "hold" and m.pos.x < c.x + 40.0):
				stopped = true
		if stopped:
			fought += 1
		else:
			walked += 1
		mv_left += movers.filter(func(m): return m.state == "alive").size()
	react.sort()
	print("FLANKTEST %s: shot from behind, first return fire after %s s (never in %d of %d) | squad left %.1f of 5, flankers down %.1f of 2 | on a move order across the enemy's front: stopped to fight %d, walked on %d, left %.1f of 5" % [
		"old" if not AI.react_fix else "new", str(react.map(func(x): return snappedf(x, 0.1))), never, runs, float(left) / runs, float(fl_dead) / runs, fought, walked, float(mv_left) / runs])
	get_tree().quit()

# --kitshot=DIR: close-ups of how the kit sits on a man: each side's helmet, the officer's cap, and a
# rifle in the hands of a man who's aiming
# --crawltest [--old=1] [--secs=] [--map=]: how much of a battle the men spend crawling (on their bellies
# and moving), and how many are killed doing it, with the old rule (a pinned man crawls for cover) or the
# new (he runs for it).
func _crawl_test() -> void:
	await _wait(0.5)
	AI.crawl_old = _arg("old", "") != ""
	var tot_c = 0.0
	var tot_m = 0.0
	var died_c = 0
	var died = 0
	var runs = int(_arg("runs", "3"))
	for r in range(runs):
		seed(11 + r)
		G.settings["ai_side"] = true
		start_game({"map": _arg("map", "field"), "mode": "capture", "size": 20, "limit": 9999, "reinforce": true, "armor": "none", "teams": 2})
		var secs = float(_arg("secs", "150"))
		var t = 0.0
		var was = {}
		while t < secs:
			await _wait(0.5)
			t += 0.5
			var now = {}
			for s in G.soldiers:
				if s.zombie:
					continue
				if s.state == "alive" and s.vehicle == null:
					tot_m += 0.5
					var cr = s.prone and Vector2(s.vel.x, s.vel.z).length() > 0.25
					if cr:
						tot_c += 0.5
					now[s.id] = cr
				elif s.state == "dead" and was.has(s.id):
					died += 1
					if was[s.id]:
						died_c += 1
			was = now
	print("CRAWLTEST %s rule, %d battles on %s: men spent %.1f%% of their time crawling (%.0f of %.0f man-seconds) | killed %d, of whom %d were crawling at the time (%.0f%%) | pinned men who ran where they would have crawled: %d ticks" % [
		"old" if AI.crawl_old else "new", runs, _arg("map", "field"), 100.0 * tot_c / maxf(tot_m, 1.0), tot_c, tot_m, died, died_c, 100.0 * died_c / maxf(died, 1.0), AI.crawl_saved])
	get_tree().quit()

# --helmshot=DIR: heads and helmets close up, from the front, the side, behind and above, for each side's
# helmet, and again from far enough off that the small pieces are no longer drawn.
func _helm_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	G.ui.visible = false
	G.pc.force_free = true
	await _wait(0.3)
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 4})
	await _wait(0.5)
	G.builder = true           # (everyone stands where he is put: they are four different sides)
	var p0: Vector3 = G.main._free_spot(Vector3(0, 0, 60))
	var men = []
	for k in range(4):
		var s = spawn_soldier(k, p0.x + k * 0.9, p0.z, "rifle")
		s.order = {"mode": "hold", "point": s.pos}
		s.set_meta("frozen_ai", true)
		men.append(s)
	await _wait(1.0)
	for s in men:
		s.pos = Vector3(s.pos.x, s.pos.y, p0.z)
		s.body_yaw = 0.0
		s.aim_yaw = 0.0
	await _wait(0.5)
	var mid: Vector3 = Vector3(p0.x + 1.35, men[1].pos.y + 1.66, p0.z)
	for v in [["front", Vector3(0.0, 0.1, 1.5)], ["back", Vector3(0.0, 0.25, -1.5)], ["above", Vector3(0.0, 1.5, -0.75)], ["side", Vector3(-1.7, 0.15, 0.4)]]:
		await _look(mid + v[1], mid)
		await _wait(0.3)
		await _snap(dir, "helm_" + v[0])
	# one man from close above and behind, as when you follow him
	var one: Vector3 = men[0].pos + Vector3(0, 1.66, 0)
	await _look(one + Vector3(0.25, 0.75, -0.7), one)
	await _wait(0.3)
	await _snap(dir, "helm_follow")
	await _look(mid + Vector3(0.0, 3.0, -9.0), mid)
	await _wait(0.5)
	await _snap(dir, "helm_far")
	get_tree().quit()

func _kit_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	G.ui.visible = false
	G.pc.force_free = true
	await _wait(0.3)
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(0.5)
	var p0: Vector3 = G.main._free_spot(Vector3(0, 0, 60))
	var men = []
	for k in range(4):
		var s = spawn_soldier(0, p0.x + k * 1.1, p0.z, "rifle")
		s.order = {"mode": "hold", "point": s.pos}
		s.body_yaw = 0.0
		s.aim_yaw = 0.0
		s.set_meta("frozen_ai", true)
		men.append(s)
	men[2].set_class("officer")
	men[3].set_class("sniper")
	await _wait(1.2)
	for s in men:
		s.pos = Vector3(s.pos.x, s.pos.y, p0.z)
		s.body_yaw = 0.0
		s.aim_yaw = 0.0
	await _wait(0.4)
	var mid: Vector3 = Vector3(p0.x + 1.65, men[1].pos.y + 1.72, p0.z)
	await _look(mid + Vector3(0.2, 0.12, 1.75), mid)
	await _snap(dir, "kit_front")
	await _look(mid + Vector3(-0.2, 0.2, -1.75), mid)
	await _snap(dir, "kit_side")
	# a man aiming: an enemy out in front of him
	var foe = spawn_soldier(1, p0.x, p0.z + 45.0, "rifle")
	foe.order = {"mode": "hold", "point": foe.pos}
	await _wait(1.6)
	var a = men[0]
	var hp: Vector3 = a.pos + Vector3(0, 1.35, 0)
	var f = Vector3(sin(a.aim_yaw), 0, cos(a.aim_yaw))
	var r = Vector3(f.z, 0, -f.x)
	await _look(hp + f * 1.3 + r * 1.3 + Vector3(0, 0.25, 0), hp + f * 0.25)
	await _snap(dir, "kit_aim_front")
	await _look(hp - r * 1.7 + f * 0.3 + Vector3(0, 0.15, 0), hp + f * 0.3)
	await _snap(dir, "kit_aim_left")
	get_tree().quit()

# --zbench: what one zombie costs. An empty field, one man a long way off for them to walk at, and the
# dead added thirty at a time; the whole physics frame is timed at each size, with the horde savings on
# and off, from high up and from close by.
func _z_bench() -> void:
	await _wait(0.5)
	for lean in [true, false]:
		for cam_h in [60.0, 4.0]:
			Soldier.horde_lean = lean
			seed(2)
			start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
			await _wait(1.0)
			var bait = spawn_soldier(0, -150.0, 0.0, "rifle")
			bait.mag = 0
			bait.reserve = 0
			bait.grenades = 0
			bait.hp = 100000.0
			bait.order = {"mode": "hold", "point": bait.pos}
			await _look(Vector3(60, cam_h, 0), Vector3(40, 1, 0))
			var line = "ZBENCH savings %s, camera %s:" % ["on" if lean else "off", "high" if cam_h > 10.0 else "low among them"]
			var base = 0.0
			var zn = 0
			for n in [0, 30, 60]:
				while zn < n:
					var z = spawn_soldier(1, 30.0 + (zn % 10) * 2.2, -12.0 + (zn / 10) * 2.2, "rifle")
					Modes.make_zombie(z)
					zn += 1
				await _wait(4.0)
				var samples = []
				for f in range(300):
					await get_tree().physics_frame
					samples.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
				samples.sort()
				var ms: float = samples[samples.size() / 2]
				if n == 0:
					base = ms
				var frozen = 0
				for sl in G.soldiers:
					if sl.zombie and sl.lod_frozen:
						frozen += 1
				line += "  %d: %.1f ms%s" % [n, ms, "" if n == 0 else " (%.2f each, %d posed)" % [(ms - base) / n, frozen]]
			print(line)
			end_game(0)
			await _wait(1.0)
	get_tree().quit()

# --zedtest: a zombie battle left to run. What the men do when the dead get close (shoves, how many
# are wedged with nowhere to go), what they throw, how many bodies are kept lying about, how many of the
# dead cast shadows, and what a tick and a frame cost.
func _zed_test() -> void:
	await _wait(0.5)
	seed(int(_arg("seed", "5")))
	Soldier.horde_lean = _arg("old", "") == ""
	start_game({"map": _arg("map", "town"), "mode": "horde", "size": int(_arg("size", "12")), "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
	G.pc.free_pos = G.world.capture + Vector3(-20, 45, 0)
	await _look(G.world.capture + Vector3(-20, 45, 0), G.world.capture)
	if _arg("low", "") != "":
		# (down among the defenders, as when you're playing one of them)
		await _look(G.world.capture + Vector3(-6, 3.0, 0), G.world.capture + Vector3(10, 1.5, 0))
	var secs = float(_arg("secs", "180"))
	var t = 0.0
	var worst_ms = 0.0
	var corner_s = 0.0
	var close_s = 0.0
	var busy_ms = 0.0
	var busy_z = 0.0
	var busy_n = 0
	while t < secs:
		await _wait(1.0)
		t += 1.0
		worst_ms = maxf(worst_ms, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		var zup = 0
		for s in G.soldiers:
			if s.zombie and s.state != "dead":
				zup += 1
		if zup >= 10 and t > 5.0:
			busy_ms += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			busy_z += zup
			busy_n += 1
		for s in G.soldiers:
			if s.state == "alive" and not s.zombie:
				if G.sim_time - float(s.get_meta("cornered_t", -99.0)) < 1.0:
					corner_s += 1.0
				var zn = s.get_meta("znear") if s.has_meta("znear") else null
				if zn != null and is_instance_valid(zn) and zn.state != "dead" and G.dist2d(zn.pos, s.pos) < 3.0:
					close_s += 1.0
		if int(t) % 30 == 0:
			var men = 0
			var zs = 0
			var bodies = 0
			var zshadow = 0
			for s in G.soldiers:
				if s.state == "dead":
					bodies += 1
				elif s.zombie:
					zs += 1
					for g in s.parts[1].find_children("*", "GeometryInstance3D", true, false):
						if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
							zshadow += 1
							break
				else:
					men += 1
			print("ZEDTEST %3ds: men %d, the dead up %d (casting shadows %d), bodies lying %d | shoves %d, thrown %s | tick %.1f ms (worst %.1f)%s" % [int(t), men, zs, zshadow, bodies, Combat.shove_n, str(Combat.thrown),
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, worst_ms,
				"" if DisplayServer.get_name() == "headless" else " | draws %d, fps %d" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), Engine.get_frames_per_second()]])
	print("ZEDTEST with ten or more of the dead up (%d samples): mean tick %.1f ms with %.0f of them on average" % [busy_n, busy_ms / maxf(busy_n, 1), busy_z / maxf(busy_n, 1)])
	# the things that give a reason to move
	var pts0 = Support.points[0]
	var d_before = Modes.drops.size()
	Modes._new_drop()
	var dp: Vector3 = Modes.drops[Modes.drops.size() - 1]["p"]
	var runner = null
	for s in G.soldiers:
		if s.team == 0 and s.state == "alive":
			runner = s
			break
	var line = "wave %d from the %s | drops waiting before %d | new drop %.0f m from the middle" % [Modes.horde_wave, Modes.SIDE_NAMES[maxi(Modes.horde_side, 0)], d_before, G.dist2d(dp, G.world.capture)]
	if runner != null:
		runner.pos = dp + Vector3(1.0, 0, 0)
		runner.reserve = 0
		await _wait(0.5)
		line += " | fetched: points %d -> %d, his reserve %d, drops left %d" % [pts0, Support.points[0], runner.reserve, Modes.drops.size()]
	print("ZEDTEST ", line)
	print("ZEDTEST keep: building %d at %.0f m from the middle | %s | spade blows so far %d" % [Modes.keep(), G.dist2d(Modes.keep_pos(), G.world.capture), Modes.fall_back(), Combat.spade_n])
	await _wait(12.0)
	var inside = 0
	var men_n = 0
	for s in G.soldiers:
		if s.team == 0 and s.state == "alive":
			men_n += 1
			if Doors.building_at(s.pos) == Modes.keep():
				inside += 1
	var dbg = []
	for s in G.soldiers:
		if s.team == 0 and s.state == "alive":
			dbg.append("%.0fm %s %s mv=%s" % [G.dist2d(s.pos, Modes.keep_pos()), str(s.task), "ord" if s.order != null else "-", str(s.move_target != null)])
	print("ZEDTEST 12 s after the order: %d of %d men inside the keep | %s" % [inside, men_n, str(dbg)])
	# a brute against a line of sandbags with a man behind it
	var bp: Vector3 = G.main._free_spot(G.world.capture + Vector3(0, 0, 26))
	var site = Build.place("sandbags", 0, bp, Vector3(0, 0, 1), true)
	await _wait(0.5)
	var c0 = site["cols"].filter(func(c): return c.alive).size()
	var bait2 = spawn_soldier(0, bp.x, bp.z - 3.0, "rifle")
	bait2.mag = 0
	bait2.reserve = 0
	bait2.hp = 5000.0
	Soldier.zombie_next = "brute"
	var br = spawn_soldier(1, bp.x, bp.z + 4.0, "pistol")
	Soldier.zombie_next = ""
	Modes.make_zombie(br, "brute")
	br.hp = 99999.0
	await _wait(8.0)
	print("ZEDTEST brute at the sandbags: pieces standing %d -> %d, smashed so far this battle %d, brute %.1f m from the man behind them" % [c0, site["cols"].filter(func(c): return c.alive).size(), Modes.smashed, G.dist2d(br.pos, bait2.pos)])
	print("ZEDTEST over %ds: man-seconds with a zombie within 3 m %d, of which wedged with no way out %d" % [int(secs), int(close_s), int(corner_s)])
	get_tree().quit()

# --casshot=DIR: casualties as the commander sees them. Two of your men are put down wounded in a battle
# you're commanding, and a picture is taken from above.
func _cas_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await _wait(0.5)
	start_game({"map": "field", "mode": "commander", "size": 8, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(3.0)
	var down = []
	for s in G.soldiers:
		if s.team == 0 and s.state == "alive" and s.cls != "medic" and down.size() < 2:
			s.hp = 30.0
			s.fall(0.5)
			s.make_wounded()
			down.append(s)
	await _wait(4.0)
	var mid: Vector3 = (down[0].pos + down[1].pos) * 0.5 if down.size() == 2 else G.world.rally_point(0)
	await _look(mid + Vector3(-14, 24, 0), mid)
	await _wait(1.0)
	var helped = 0
	for s in down:
		if s.medic != null and is_instance_valid(s.medic):
			helped += 1
	print("CASSHOT %d men down (%s), %d with someone coming, command view %s" % [down.size(), str(down.map(func(x): return x.state)), helped, G.ui.cmdhud.active() if "cmdhud" in G.ui else "?"])
	await _snap(dir, "casualties")
	get_tree().quit()

# --finishshot=DIR: the slow-motion finish. A small battle is ended just after a man falls; a picture is
# taken part way through the finish and another once the result is up, with the state at each point.
func _finish_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await _wait(0.5)
	start_game({"map": "town", "mode": "deathmatch", "size": 8, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(6.0)
	var victim = null
	for s in G.soldiers:
		if s.team == 1 and s.state == "alive":
			victim = s
			break
	after_step = 1.0 / 30.0
	victim.hp = 0.0
	Combat.kill(victim, null, false)
	# (and something for the aftermath to look at: a burning wreck, two of ours wounded with a medic)
	var wp: Vector3 = _free_spot(victim.pos + Vector3(12, 0, 0))
	var wk = spawn_vehicle("truck", 1, wp, 0.0, false)
	wk.burning = true
	var hp0: Vector3 = _free_spot(victim.pos + Vector3(-14, 0, 6))
	for i in range(2):
		var h = spawn_soldier(0, hp0.x + i * 1.2, hp0.z, "rifle")
		h.set_meta("frozen_ai", true)
		h.make_wounded()
	var md = spawn_soldier(0, hp0.x + 2.0, hp0.z + 1.5, "smg")
	md.set_class("medic")
	await _wait(0.2)
	end_game(0)
	print("FINISHSHOT started: left %.1f s, time scale %.2f, win panel up %s, focus %.0f m from the man who fell" % [finish_left, Engine.time_scale, G.ui.win.visible, G.dist2d(finish_p, victim.pos)])
	for k in range(3):
		await get_tree().process_frame
	await _snap(dir, "finish_slowmo")
	var guard = 0
	while finish_left > 0.0 and guard < 600:
		guard += 1
		await get_tree().process_frame
	await get_tree().process_frame
	print("FINISHSHOT ended after %d frames: time scale %.2f, win panel up %s, bars shown %s" % [guard, Engine.time_scale, G.ui.win.visible, G.ui.fin_bars[0].visible])
	# the aftermath, if it's on: pictures at each stop, then the result
	print("FINISHSHOT aftermath: %s, %.1f s, stops %s" % [after_left > 0.0, after_left, str(after_pts.map(func(p): return p[1]))])
	var shots = 0
	guard = 0
	while after_left > 0.0 and guard < 1200:
		guard += 1
		var el = AFTER_T - after_left
		if after_pts.size() > 0 and shots < after_pts.size() and el > (shots + 0.6) * AFTER_T / after_pts.size():
			await _snap(dir, "after_%d" % shots)
			print("FINISHSHOT   stop %d at %.1f s: \"%s\", camera at %s" % [shots, el, G.ui.fin_label.text, str(get_viewport().get_camera_3d().global_position.round())])
			shots += 1
		await get_tree().process_frame
	await get_tree().process_frame
	print("FINISHSHOT aftermath over after %d frames: win panel up %s, bars shown %s, moans %d" % [guard, G.ui.win.visible, G.ui.fin_bars[0].visible, G.audio.speech.stats["shouts"]])
	await _snap(dir, "finish_result")
	get_tree().quit()

# --difftest: what the difficulty setting does. The same commander battle, the computer running both
# sides, at each setting (the setting only handicaps Bravo): who has killed how many after five minutes.
func _diff_test() -> void:
	await _wait(0.5)
	var keep = G.settings["difficulty"]
	var keep_ai = G.settings["ai_side"]
	G.settings["ai_side"] = true
	for dn in ["easy", "normal", "hard"]:
		var k0 = 0.0
		var k1 = 0.0
		var runs = int(_arg("runs", "2"))
		for r in range(runs):
			seed(40 + r)
			G.settings["difficulty"] = dn
			start_game({"map": _arg("map", "town"), "mode": "commander", "size": 10, "limit": 999, "reinforce": true, "armor": "light", "teams": 2})
			await _wait(float(_arg("secs", "300")))
			k0 += G.score[0]
			k1 += G.score[1]
			end_game(0)
			await _wait(0.5)
		print("DIFFTEST %-6s (aim x%.2f, income x%.2f, waits %.0f s): Alpha kills %.0f, Bravo kills %.0f a battle (mean of %d) -> Bravo's share %.0f%%" % [dn, Commander.HANDICAP[dn]["aim"], Commander.HANDICAP[dn]["income"], Commander.HANDICAP[dn]["grace"], k0 / runs, k1 / runs, runs, 100.0 * k1 / maxf(k0 + k1, 1.0)])
	G.settings["difficulty"] = keep
	G.settings["ai_side"] = keep_ai
	get_tree().quit()

# --baltest: the balance sheet. Every infantry weapon's output on paper, then six men with it against six
# riflemen in the open at close, middling and long range (several fights each): who's left standing.
# --only=a,b limits the fights to some weapons; --trials=N.
func _bal_test() -> void:
	await _wait(0.5)
	var ids = ["rifle", "carbine", "smg", "shotgun", "bar", "lmg", "dmr", "sniper", "pistol", "silenced", "atrifle"]
	print("BALTEST %-9s %5s %4s %5s %4s %5s %6s %8s %8s  %s" % ["weapon", "dmg", "pel", "rof", "mag", "reload", "spread", "burst/s", "sust/s", "range"])
	for id in ids:
		if not G.WEAPONS.has(id):
			continue
		var W = G.WEAPONS[id]
		var per = float(W["dmg"]) * float(W.get("pellets", 1))
		print("BALTEST %-9s %5.0f %4d %5.2f %4d %5.1f %6.3f %8.0f %8.0f  %s" % [id, W["dmg"], int(W.get("pellets", 1)), W["rof"], int(W["mag"]), W["reload"], W["spread"],
			per / float(W["rof"]), per * float(W["mag"]) / (float(W["mag"]) * float(W["rof"]) + float(W["reload"])), str(W.get("range", ""))])
	var only = _arg("only", "")
	var trials = int(_arg("trials", "3"))
	for id in ids:
		if (id == "rifle" and only == "") or not G.WEAPONS.has(id) or (only != "" and not (id in only.split(","))):
			continue
		var line = "BALTEST %-9s v rifles (6 a side, men left, mean of %d):" % [id, trials]
		for rng in [12.0, 35.0, 90.0]:
			var mine = 0.0
			var theirs = 0.0
			for tr in range(trials):
				seed(100 + tr)
				start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
				await _wait(0.3)
				var c: Vector3 = G.main._free_spot(Vector3(0, 0, 70))
				var aa = []
				var bb = []
				for k in range(6):
					# (whoever is put down first sees and fires first, and in an even fight that decides it:
					# the two sides take turns at being first, and at which end of the field they're on)
					var flip = tr % 2 == 1
					var sx = -1.0 if (tr / 2) % 2 == 0 else 1.0
					var a = null
					var b = null
					if flip:
						b = spawn_soldier(1, c.x + sx * rng * 0.5, c.z + (k - 2.5) * 2.5, "rifle")
						a = spawn_soldier(0, c.x - sx * rng * 0.5, c.z + (k - 2.5) * 2.5, id)
					else:
						a = spawn_soldier(0, c.x - sx * rng * 0.5, c.z + (k - 2.5) * 2.5, id)
						b = spawn_soldier(1, c.x + sx * rng * 0.5, c.z + (k - 2.5) * 2.5, "rifle")
					for m in [a, b]:
						m.grenades = 0
						m.smokes = 0
						m.order = {"mode": "hold", "point": m.pos}
					aa.append(a)
					bb.append(b)
				var t0 = G.sim_time
				while G.sim_time - t0 < 35.0:
					await _wait(1.0)
					if aa.filter(func(x): return x.state == "alive").is_empty() or bb.filter(func(x): return x.state == "alive").is_empty():
						break
				mine += aa.filter(func(x): return x.state == "alive").size()
				theirs += bb.filter(func(x): return x.state == "alive").size()
				end_game(0)
				await _wait(0.3)
			line += "  %d m: %.1f v %.1f" % [int(rng), mine / trials, theirs / trials]
		print(line)
	get_tree().quit()

# --savetest: a battle saved part way and loaded again: what was there before against what comes back.
func _save_test() -> void:
	await _wait(0.5)
	seed(9)
	var cfgs = [["town", "capture"], ["town", "horde"], ["field", "siege"]]
	if _arg("only", "") != "":
		cfgs = [_arg("only", "").split("/")]
	for cfg in cfgs:
		start_game({"map": cfg[0], "mode": cfg[1], "size": 10, "limit": 100, "reinforce": true, "armor": "light", "teams": 2})
		await _wait(45.0)
		if Prep.active():
			Prep.finish()
			await _wait(25.0)
		# knock a few pieces of the map down so there's something to remember
		var knocked = 0
		for c in G.world.static_cols:
			if c.alive and c.dest and knocked < 5:
				G.world.ruin_col(c)
				knocked += 1
		var count = func() -> Array:
			var men = [0, 0]
			var hp = 0.0
			var z = 0
			for s in G.soldiers:
				if s.state != "dead":
					men[mini(s.team, 1)] += 1
					hp += s.hp
					if s.zombie:
						z += 1
			var aboard = G.soldiers.filter(func(x): return x.state != "dead" and x.vehicle != null).size()
			var sq_sizes = []
			for q in G.squads:
				var live_m = q["members"].filter(func(x): return is_instance_valid(x) and x.state != "dead").size()
				if live_m > 0:
					sq_sizes.append(live_m)
			sq_sizes.sort()
			return [men[0], men[1], int(hp), z, aboard, str(sq_sizes), G.vehicles.filter(func(v): return is_instance_valid(v) and not v.dead).size(),
				G.world.static_cols.filter(func(c): return not c.alive and c.dest).size(), str(G.score), str(Support.points), Build.sites.filter(func(st): return not st["dead"]).size(), Modes.horde_wave,
				"siege %d supply, %d s left, wave %d" % [int(Obj.supply), int(Obj.siege_t), Obj.wave],
				str(G.vehicles.filter(func(v): return is_instance_valid(v) and not v.dead).map(func(v): return "%s%d" % [v.kind, v.team]))]
		var before: Array = count.call()
		var named = ""
		for s in G.soldiers:
			if s.team == 0 and s.state == "alive":
				named = "%s/%s/%d rounds" % [s.sname, s.wid, s.reserve]
				break
		var msg = Scenario.save_battle()
		var saved_names = {}
		for s in G.soldiers:
			if s.state != "dead":
				saved_names[s.sname] = true
		end_game(1)
		await _wait(2.0)
		var msg2 = Scenario.load_battle()
		await _wait(1.0)
		var after: Array = count.call()
		var found = ""
		for s in G.soldiers:
			if s.team == 0 and named.begins_with(s.sname + "/"):
				found = "%s/%s/%d rounds" % [s.sname, s.wid, s.reserve]
				break
		print("SAVETEST %s/%s: %s | %s" % [cfg[0], cfg[1], msg, msg2])
		var extra = []
		for s in G.soldiers:
			if s.state != "dead" and not saved_names.has(s.sname):
				var nv = 999.0
				var nk = ""
				for v in G.vehicles:
					if is_instance_valid(v) and G.dist2d(v.pos, s.pos) < nv:
						nv = G.dist2d(v.pos, s.pos)
						nk = v.kind + ("(fleet)" if v.has_meta("fleet") else "")
				extra.append("%s t%d %s %s near %s %.0fm metas %s" % [s.sname, s.team, s.cls, s.state, nk, nv, str(s.get_meta_list())])
		print("SAVETEST   there now but not saved: %s" % str(extra))
		print("SAVETEST   before: men %d v %d (hp %d, zombies %d), aboard vehicles %d, squads %s, vehicles %d, ruins %d, score %s, supply %s, structures %d, wave %d, %s" % before.slice(0, 13))
		print("SAVETEST   after:  men %d v %d (hp %d, zombies %d), aboard vehicles %d, squads %s, vehicles %d, ruins %d, score %s, supply %s, structures %d, wave %d, %s" % after.slice(0, 13))
		print("SAVETEST   vehicles before: %s\nSAVETEST   vehicles after:  %s" % [before[13], after[13]])
		print("SAVETEST   one man: %s -> %s | battle running again: %s (mode %s)" % [named, found, G.started and not G.over, G.mode])
		end_game(1)
		await _wait(1.0)
	get_tree().quit()

# --walltest: the Ministry's walls. Grenades against an inside wall and against the outside one: what
# comes down, and whether the outside still stands.
func _wall_test() -> void:
	await _wait(0.5)
	start_game({"map": "office", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(1.0)
	var W = G.world
	var inner = null
	var outer = null
	var n_in = 0
	var n_out = 0
	for c in W.static_cols:
		if not c.alive or c.hi.y - c.lo.y < 2.0 or c.lo.y > 0.5:
			continue
		var thin = minf(c.hi.x - c.lo.x, c.hi.z - c.lo.z)
		if thin > 0.5:
			continue
		if c.dest:
			n_in += 1
			if inner == null and absf((c.lo.x + c.hi.x) * 0.5) < 30.0:
				inner = c
		else:
			n_out += 1
			if outer == null:
				outer = c
	print("WALLTEST ground-floor wall pieces: %d can be destroyed (inside), %d cannot (outside and stairwells)" % [n_in, n_out])
	for pr in [["inside", inner], ["outside", outer]]:
		var c = pr[1]
		if c == null:
			print("WALLTEST no %s wall found" % pr[0])
			continue
		var p = Vector3((c.lo.x + c.hi.x) * 0.5, 1.0, (c.lo.z + c.hi.z) * 0.5)
		var alive0 = W.static_cols.filter(func(x): return x.alive).size()
		var hits = 0
		while c.alive and hits < 6:
			hits += 1
			Combat.explode(p + Vector3(0.4, 0, 0.4), null, 1.0)
			await _wait(0.4)
		print("WALLTEST %s wall at (%.0f, %.0f), %.0f hp: %s after %d grenade-sized blasts; pieces down in all %d" % [pr[0], p.x, p.z, c.hp if "hp" in c else -1.0, "DOWN" if not c.alive else "still standing", hits, alive0 - W.static_cols.filter(func(x): return x.alive).size()])
	get_tree().quit()

# --restest: a campaign battle with a second company in reserve and the company commander on the field:
# the reserve comes up, what it loses is taken off it, the commander can fall, and the turn report is made.
func _res_test() -> void:
	await _wait(0.5)
	seed(4)
	var out = []
	Campaign.new_campaign()
	var D = Campaign.data
	var a0 = Campaign.army_at(0, 0)
	var a1 = Campaign.army_at(1, 0)
	Campaign.move(a0, 1)
	a1["moved"] = false
	a0["moved"] = false
	out.append("commanders: %s | %s" % [Campaign.co_text(a0).substr(0, 70), Campaign.co_text(a1).substr(0, 70)])
	var res_before = a0["men"].size() if Campaign.army_at(1, 0) == a1 else a1["men"].size()
	var top = Campaign.army_at(1, 0)
	var other = a0 if top == a1 else a1
	res_before = other["men"].size()
	Campaign.move(top, 3)
	out.append("odds with a company in reserve: %.2f (%s)" % [Campaign.odds()[0], Campaign.odds()[1]])
	Campaign.start_battle("command")
	await _wait(4.0)
	out.append("battle on %s: reserves planned %d, commander on the field: %s" % [G.map_id, Campaign.reserves.size(), str(G.soldiers.filter(func(x): return x.has_meta("co")).map(func(x): return x.sname))])
	var n_before = G.soldiers.filter(func(x): return x.team == 0 and x.state != "dead").size()
	for r in Campaign.reserves:
		r["at"] = G.sim_time + 1.0
	await _wait(3.0)
	var rs = G.soldiers.filter(func(x): return x.has_meta("reserve") and x.team == 0)
	out.append("reserve arrived: %d men (ours on the field %d -> %d), first is '%s' a %s" % [rs.size(), n_before, G.soldiers.filter(func(x): return x.team == 0 and x.state != "dead").size(), rs[0].sname if not rs.is_empty() else "-", rs[0].cls if not rs.is_empty() else "-"])
	# two of the reserve and the commander are killed
	for k in range(mini(2, rs.size())):
		rs[k].hp = 0.0
		Combat.kill(rs[k], null, false)
	for cs in G.soldiers:
		if cs.has_meta("co"):
			cs.hp = 0.0
			Combat.kill(cs, null, false)
	await _wait(1.0)
	end_game(0)
	await _wait(3.5)
	out.append("after the battle: reserve company %d -> %d men | top company's commander now: %s" % [res_before, other["men"].size(), Campaign.co_text(top).substr(0, 80)])
	for l in D["log"].slice(0, 8):
		out.append("   log: " + str(l).substr(0, 110))
	var lines = Campaign.end_turn()
	var guard = 0
	while Campaign.pending_battle() != null and guard < 3:
		guard += 1
		Campaign.auto_resolve()
	var rep = D.get("report")
	if rep != null:
		out.append("turn report for turn %d: Bravo's moves %d, fell %d (%s), gained %s, lost %s, war chest %d -> %d, dispatches %d" % [int(rep["turn"]), rep["bravo"].size(), int(rep["fallen"]), ", ".join(rep["names"]).substr(0, 60), str(rep["gained"]), str(rep["lost"]), int(rep["funds"][0]), int(rep["funds"][1]), rep["other"].size()])
	else:
		out.append("turn report: none made")
	for l in out:
		print("RESTEST ", l)
	if _arg("pic", "") != "":
		G.ui.visible = true
		G.ui._show_campaign()
		await _wait(0.5)
		await _snap(_arg("pic", ""), "camp_report")
		if rep != null:
			rep["seen"] = true
		Campaign.selected = Campaign.data["armies"].filter(func(x): return x["team"] == 0)[0]["id"]
		G.ui._show_campaign()
		await _wait(0.5)
		await _snap(_arg("pic", ""), "camp_commander")
	get_tree().quit()

# --hordeshot=DIR: pictures of the horde chooser, the Armoury with its new cards, and the menu once a
# battle is over.
func _horde_shot(dir: String) -> void:
	await _wait(1.0)
	G.settings["horde_best"] = {"town": 12}
	G.ui.show_menu()
	G.ui._show_horde()
	await _wait(0.6)
	await _snap(dir, "horde_choose")
	G.ui.horde_panel.visible = false
	stop_attract()
	G.ui.title.visible = false
	start_game({"map": "town", "mode": "horde", "size": 10, "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
	await _wait(1.5)
	Support.points[0] = 64
	G.ui.tab = "armoury"
	G.ui.tool = "h:rebuild"
	G.ui._render_tools()
	G.pc.free_pos = G.world.capture + Vector3(-18, 30, 22)
	await _look(G.world.capture + Vector3(-18, 30, 22), G.world.capture)
	await _wait(1.0)
	await _snap(dir, "horde_armoury")
	G.over = true
	G.win_team = 0
	G.ui.show_menu()
	await _wait(0.6)
	await _snap(dir, "horde_over_menu")
	get_tree().quit()

# --hordeplay --map=town|office --diff=0|1|2 --waves=10 --secs=1800 [--buy=0] [--size=10]: a zombie
# battle left to play itself (the men board up, buy and fall back on their own; nobody gives an order),
# to the end of the given wave or until they're overrun. A line at the end of every wave and a result.
func _horde_play() -> void:
	await _wait(0.5)
	var mp = _arg("map", "town")
	var di = int(_arg("diff", "1"))
	var waves = int(_arg("waves", "10"))
	var secs = float(_arg("secs", "1800"))
	seed(int(_arg("seed", "7")))
	G.settings["horde_diff"] = di
	Modes.auto_buy = _arg("buy", "1") != "0"
	Modes.auto_board = true
	start_game({"map": mp, "mode": "horde", "size": int(_arg("size", "10")), "limit": 9999, "reinforce": true, "armor": "none", "teams": 2})
	await _wait(1.0)
	var tag = "HORDEPLAY %s/%s%s" % [mp, Modes.DIFF_NAMES[di].to_lower(), "" if Modes.auto_buy else "/no buying"]
	var last_wave = 0
	var kills0 = 0
	var t0 = G.sim_time
	var lowest = 99
	var ff0 = 0
	while G.sim_time - t0 < secs and not G.over:
		await _wait(1.0)
		var men = G.soldiers.filter(func(s): return s.team == 0 and not s.zombie and s.state != "dead").size()
		lowest = mini(lowest, men)
		# --zdump=SECS: where each of the dead is at that moment and what it is doing (then stop)
		var zd = float(_arg("zdump", "0"))
		if zd > 0.0 and G.sim_time - t0 >= zd:
			var mm = G.soldiers.filter(func(s): return s.team == 0 and not s.zombie and s.state == "alive")
			var mmid = Vector3.ZERO
			for m in mm:
				mmid += m.pos / maxf(1.0, mm.size())
			print("%s ZDUMP at %.0f s: wave %d, still to come %d, quiet for %.0f s | men %d round (%.0f, %.0f), in building %s" % [tag, G.sim_time - t0, Modes.horde_wave, Modes.horde_left, Modes.quiet_t, mm.size(), mmid.x, mmid.z, str(mm.map(func(m): return Doors.building_at(m.pos)))])
			for z in G.soldiers:
				if z.zombie and z.state != "dead":
					var near = 1e9
					for m in mm:
						near = minf(near, G.dist2d(m.pos, z.pos))
					print("  %s %s at (%.0f, %.1f, %.0f) %.0f m from the nearest man | speed %.1f | in building %d | far %s frozen %s | feeding %s | route %s | target %s | task %s" % [z.ztype, z.state, z.pos.x, z.pos.y, z.pos.z, near, Vector2(z.vel.x, z.vel.z).length(), Doors.building_at(z.pos), str(z._lod_far()), str(z.lod_frozen), str(z.zfeed_t > 0.0), str(z.route != null), str(z.target != null and is_instance_valid(z.target)), str(z.task)])
			break
		if Modes.horde_wave != last_wave:
			if last_wave > 0:
				var st = [0, 0, 0, 0]
				if Levels.on:
					for s in G.soldiers:
						if s.team == 0 and s.state == "alive":
							st[Levels.level_of(s.pos) if Levels.inside(s.pos, 0.0) else 3] += 1
				print("%s: wave %d beaten at %.1f min | men %d (fewest %d) | points %d | kills %d (+%d) | boarded %d windows %d doors, planks torn %d | up a floor %d times, back down %d | bought %s | stragglers dropped %d%s%s" % [tag, last_wave, (G.sim_time - t0) / 60.0, men, lowest, Support.points[0],
					int(Stats.teams[0]["kills"]), int(Stats.teams[0]["kills"]) - kills0, Modes.boarded_n, Modes.doors_n, Modes.torn_n, Modes.ups, Modes.downs, str(Modes.bought), Modes.stragglers,
					(" | floors: ground %d, first %d, second %d, outside %d" % st) if Levels.on else "",
					(" | slams %d, rocks %d, brood %d" % [Modes.slams, Modes.throws, Modes.brood_n]) if last_wave % 5 == 0 else ""])
				print("%s:   so far: over the top %d, through the boards %d | grabbed %d: threw it off %d, hauled clear %d, borne down %d | legs shot off %d | over a low wall when stuck %d | sent to an upstairs window %d | sent to a place by the stairs %d | fed on a man %d, men who got up again %d, bodies shot through the head first %d (%d by a man making sure) | shoves %d | stairs barred %d times, %d barricades torn down | friendly fire %s" % [tag, Modes.piled, Modes.reached, Modes.grabs, Modes.shoved, Modes.pulled, Modes.dragged, Modes.legs_off, Modes.walls_over, Modes.duties, Modes.lobby_sent, Modes.feeds, Modes.turned_n, Modes.put_down, Modes.made_sure, Combat.shove_n, Modes.bars_n, Modes.bars_torn, str(Stats.tk_log)])
				kills0 = int(Stats.teams[0]["kills"])
				lowest = men
			last_wave = Modes.horde_wave
			if last_wave > waves:
				break
	var men2 = G.soldiers.filter(func(s): return s.team == 0 and not s.zombie and s.state != "dead").size()
	var how = "stopped after wave %d with %d men" % [last_wave - 1, men2]
	if G.over and men2 == 0:
		how = "OVERRUN in wave %d" % last_wave
	elif G.over:
		how = "WON: wave %d beaten with %d men" % [Modes.horde_wave, men2]
	elif G.sim_time - t0 >= secs:
		how = "out of time in wave %d with %d men and %d of the dead on the field" % [last_wave, men2, G.soldiers.filter(func(s): return s.zombie and s.state != "dead").size()]
	print("%s men lost to: %s | the last twelve (minute, what, where): %s" % [tag, str(Modes.lost_to), str(Modes.lost_log.slice(maxi(0, Modes.lost_log.size() - 12)))])
	print("%s RESULT: %s | %.1f min | kills %d | friendly-fire kills %d | points left %d | bought %s | friendly fire: %s" % [tag, how, (G.sim_time - t0) / 60.0, int(Stats.teams[0]["kills"]),
		int(Stats.teams[0]["teamkills"]), Support.points[0], str(Modes.bought), str(Stats.tk_log)])
	get_tree().quit()

# --uptest: a house with an upstairs in the town, held against the dead. Men on the ground floor with
# the dead let in among them: do the men go up to the windows above, and do the dead follow them up?
func _up_test() -> void:
	await _wait(0.5)
	seed(5)
	var out = []
	start_game({"map": _arg("map", "town"), "mode": "horde", "size": 8, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(1.5)
	Modes.horde_t = 99999.0
	Modes.auto_board = false
	Modes.auto_buy = false
	var W = G.world
	var T = null
	for t in W.towers:
		if not t.get("ladder", false) and W.tower_ok(t) and t["cps"].size() >= 2:
			T = t
			break
	if T == null:
		print("UPTEST no house with an upstairs on this map (%d towers)" % W.towers.size())
		get_tree().quit()
		return
	var mid = Vector3(T["x"], W.ground_y(T["x"], T["z"]), T["z"])
	out.append("a house with an upstairs at (%.0f, %.0f), %.0f x %.0f m, %d places at the upper windows, floor %.1f m up" % [T["x"], T["z"], T["w"], T["d"], T["cps"].size(), float(T.get("floor_y", 0.0)) - mid.y])
	var men = G.soldiers.filter(func(s): return s.team == 0 and s.state == "alive")
	var inside = func(p: Vector3) -> bool:
		return absf(p.x - T["x"]) < T["w"] / 2.0 and absf(p.z - T["z"]) < T["d"] / 2.0
	var n_in = 0
	for m in men:
		for k in range(20):
			var q = mid + Vector3(randf_range(-0.5, 0.5) * (T["w"] - 2.0), 0, randf_range(-0.5, 0.5) * (T["d"] - 2.0))
			if not W.solid_at(q.x, q.z, 0.3, q.y) and not W.astar.is_point_solid(W.nav_cell(q.x, q.z)):
				m.move_to(q)
				m.order = {"mode": "hold", "point": q, "tag": "cover"}
				n_in += 1
				break
	await _wait(2.0)
	var zs = []
	for i in range(6):
		for k in range(20):
			var q2 = mid + Vector3(randf_range(-0.5, 0.5) * (T["w"] - 2.0), 0, randf_range(-0.5, 0.5) * (T["d"] - 2.0))
			if not W.solid_at(q2.x, q2.z, 0.3, q2.y) and not W.astar.is_point_solid(W.nav_cell(q2.x, q2.z)):
				var z = Modes.spawn_zombie("walker", q2.x, q2.z)
				z.hp = 3000.0
				zs.append(z)
				break
	var up_of = func(list) -> int:
		return list.filter(func(s): return is_instance_valid(s) and s.state != "dead" and inside.call(s.pos) and s.pos.y - W.ground_y(s.pos.x, s.pos.z) > 1.5).size()
	var log = []
	var first_up = -1.0
	var first_z_up = -1.0
	for i in range(45):
		await _wait(1.0)
		var mu = up_of.call(men)
		var zu = up_of.call(zs)
		if mu > 0 and first_up < 0.0:
			first_up = i + 1.0
		if zu > 0 and first_z_up < 0.0:
			first_z_up = i + 1.0
		if i % 5 == 4:
			log.append("%ds: men upstairs %d, downstairs %d, outside %d, dead or down %d | the dead upstairs %d" % [i + 1, mu,
				men.filter(func(s): return is_instance_valid(s) and s.state == "alive" and inside.call(s.pos) and s.pos.y - W.ground_y(s.pos.x, s.pos.z) <= 1.5).size(),
				men.filter(func(s): return is_instance_valid(s) and s.state == "alive" and not inside.call(s.pos)).size(), men.filter(func(s): return not is_instance_valid(s) or s.state != "alive").size(), zu])
	out.append("%d men put on its ground floor, then 6 of the dead (unkillable for the test) among them: %s" % [n_in, " | ".join(log)])
	out.append("the dead started up the stairs %d times" % Modes.upstairs_n)
	out.append("first man upstairs after %s | first of the dead upstairs after %s | went up without being told %d times" % [("%.0f s" % first_up) if first_up >= 0.0 else "never in 45 s", ("%.0f s" % first_z_up) if first_z_up >= 0.0 else "never in 45 s", Modes.ups])
	# ...and back down: the living moved 30 m off down the street, do the dead upstairs come down after them?
	var zu0 = up_of.call(zs)
	var k5 = 0
	for m in men:
		if is_instance_valid(m) and m.state != "dead":
			var q5: Vector3 = _free_spot(mid + Vector3(30.0 + (k5 % 3) * 1.5, 0, (k5 / 3) * 1.5))
			m.move_to(Vector3(q5.x, W.ground_y(q5.x, q5.z), q5.z))
			m.order = {"mode": "move", "point": m.pos}
			m.route = null
			m.tower = null
			k5 += 1
	var dlog = []
	for i in range(40):
		await _wait(1.0)
		if i % 10 == 9:
			dlog.append("%ds: %d" % [i + 1, up_of.call(zs)])
	out.append("the living moved 30 m down the street with %d of the dead upstairs: still upstairs after %s" % [zu0, ", ".join(dlog)])
	for l in out:
		print("UPTEST ", l)
	get_tree().quit()

# --soundcheck: the sounds of boarding up, of planks torn off, and of the big ones, measured (nobody
# can listen to them here): how long each is and how loud, and what reaches the master output when
# each is played ten metres from the camera. Run without --fixed-fps so it plays in real time.
func _sound_check() -> void:
	await _wait(1.0)
	stop_attract()
	G.ui.title.visible = false
	start_game({"map": "field", "mode": "horde", "size": 2, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(1.5)
	Modes.horde_t = 99999.0
	G.builder = true
	var cam = get_viewport().get_camera_3d()
	var at: Vector3 = cam.global_position + (-cam.global_transform.basis.z) * 10.0
	at.y = G.world.ground_y(at.x, at.z)
	for pr in [["hammer", G.audio.s_hammer], ["plank torn", G.audio.s_tear], ["slam", G.audio.s_slam], ["roar (snarl)", G.audio.s_snarl], ["groan", G.audio.s_groans[0]]]:
		var d: PackedByteArray = pr[1].data
		var pkv = 0.0
		var acc2 = 0.0
		var nn = d.size() / 2
		for i in range(nn):
			var x = d.decode_s16(i * 2) / 32000.0
			pkv = maxf(pkv, absf(x))
			acc2 += x * x
		print("SOUNDCHECK sample %-13s %.2f s long, peak %.2f, rms %.3f" % [pr[0], float(nn) / pr[1].mix_rate, pkv, sqrt(acc2 / maxf(nn, 1))])
	var quiet = -200.0
	for i in range(30):
		await get_tree().process_frame
		quiet = maxf(quiet, maxf(AudioServer.get_bus_peak_volume_left_db(0, 0), AudioServer.get_bus_peak_volume_right_db(0, 0)))
	print("SOUNDCHECK with nothing played the master output peaks at %.1f dB" % quiet)
	var plays = [["a hammer blow", func(): G.audio.hammer(at)], ["a plank torn off", func(): G.audio.tear(at)], ["the Goliath's stamp", func(): G.audio.slam(at)],
		["a thrown rock landing", func(): G.audio.slam(at, 0.0)], ["one of the big ones roaring", func(): G.audio.roar(at)], ["a brute's groan", func(): G.audio.groan(at, "brute")]]
	for pl in plays:
		await _wait(0.8)
		pl[1].call()
		var pk = -200.0
		for i in range(40):
			await get_tree().process_frame
			pk = maxf(pk, maxf(AudioServer.get_bus_peak_volume_left_db(0, 0), AudioServer.get_bus_peak_volume_right_db(0, 0)))
		print("SOUNDCHECK %s, 10 m from the camera: master output peaks at %.1f dB" % [pl[0], pk])
	get_tree().quit()

# --bosstest: the three big ones. Which comes with which tenth wave, how big each is built, and what
# each does to six men who are told not to shoot: the Goliath's stamp, the Hurler's rocks, the Brood
# mother's young. Then a save and a load with one of them on the field.
func _boss_test() -> void:
	await _wait(0.5)
	seed(9)
	var out = []
	start_game({"map": "field", "mode": "horde", "size": 6, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(1.5)
	Modes.horde_t = 99999.0
	Modes.auto_board = false
	Modes.auto_buy = false
	var sched = []
	for w in [5, 10, 15, 20, 25, 30]:
		var k = Modes.boss_slot(w)
		sched.append("wave %d: %d x %s" % [w, 1 + k / 3, Modes.ZOMBIES[Modes.BOSS_ORDER[k % 3]]["name"]])
	out.append("who comes when: " + ", ".join(sched))
	var c = _free_spot(G.world.capture + Vector3(30.0, 0, 30.0))
	var men = G.soldiers.filter(func(s): return s.team == 0 and s.state == "alive")
	for kind in ["boss", "hurler", "mother"]:
		for z in G.soldiers.duplicate():
			if z.zombie and z.state != "dead":
				z.hp = 0.0
				Combat.kill(z, null, false)
		Modes.slams = 0
		Modes.throws = 0
		Modes.brood_n = 0
		var i = 0
		for m in men:
			if m.state == "dead":
				continue
			m.hp = 100.0
			m.bleed = 0.0
			if m.state != "alive":
				m.start_getup()
			m.set_meta("hold_fire", 1)
			m.mag = 0
			m.reserve = 0
			m.grenades = 0
			m.move_to(Vector3(c.x + (i % 3 - 1) * 2.0, G.world.ground_y(c.x, c.z), c.z + (i / 3) * 2.0))
			i += 1
		G.builder = true
		await _wait(0.5)
		var z2 = Modes.spawn_zombie(kind, c.x, c.z - (9.0 if kind == "boss" else 24.0))
		var hp0 = 0.0
		for m in men:
			if m.state != "dead":
				hp0 += m.hp
		var alive0 = men.filter(func(m): return m.state != "dead").size()
		var head = z2.parts[2].global_position.y - z2.pos.y
		var box: Vector3 = z2.parts[1].get_child(0).shape.size
		# (the men are patched up twice a second so that they last the 25 s: what's counted is what was done to them)
		var lost = 0.0
		var down = 0
		for step in range(50):
			await _wait(0.5)
			for m in men:
				if m.state == "dead":
					continue
				lost += maxf(0.0, 100.0 - m.hp)
				if m.state != "alive" and step % 4 == 0:
					down += 1
				m.hp = 100.0
				m.bleed = 0.0
		out.append("%s (%d hp, head %.2f m up, chest %.2f m wide) against %d men who stand and don't shoot, 25 s: stamps %d, rocks thrown %d, young dropped %d | damage done to the men %d hp, %d killed outright, knocked off their feet %d times | young alive now %d" % [
			z2.sname, int(z2.get_meta("hp0")), head, box.x, alive0, Modes.slams, Modes.throws, Modes.brood_n, int(lost), alive0 - men.filter(func(m): return m.state != "dead").size(), down,
			G.soldiers.filter(func(o): return o.zombie and o.state != "dead" and o.has_meta("brood")).size()])
		G.builder = false
	out.append("save with the Brood mother on the field: " + Scenario.save_battle(5, "boss test"))
	out.append("load: " + Scenario.load_battle(false, 5))
	await _wait(1.5)
	var bz = G.soldiers.filter(func(o): return o.zombie and o.has_meta("boss"))
	out.append("after loading: %d of the big ones, %s, head %.2f m up, status line '%s'" % [bz.size(), bz[0].sname if not bz.is_empty() else "-", (bz[0].parts[2].global_position.y - bz[0].pos.y) if not bz.is_empty() else 0.0, Modes.status_text()])
	if not bz.is_empty():
		var q = bz[0]
		out.append("  (it is: state %s, kind %s, lying %s, size %.2f, pose head %.2f m up, far %s, held %s, vault %s)" % [q.state, q.ztype, str(q.prone), q.size_k, q._J(1).y - q.pos.y, str(q._lod_far()), str(q.zhold != null), str(q.vault != null)])
	Scenario.delete_slot(5)
	for l in out:
		print("BOSSTEST ", l)
	get_tree().quit()

# --slotshot=DIR: the list of saved battles on the title screen, and the save panel in a battle
func _slot_shot(dir: String) -> void:
	await _wait(1.0)
	stop_attract()
	G.ui.title.visible = false
	for i in range(1, Scenario.SLOTS + 1):
		Scenario.delete_slot(i)
	start_game({"map": "town", "mode": "horde", "size": 8, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(2.0)
	Modes.horde_wave = 4
	Scenario.save_battle(1, "")
	Scenario.save_battle(3, "Holding the bakery")
	G.ui.show_menu()
	await _wait(0.3)
	G.ui._show_slots(true)
	await _wait(0.5)
	await _snap(dir, "slots_save")
	G.ui.slots_panel.visible = false
	quit_to_title()
	await _wait(1.0)
	G.ui._show_slots(false)
	await _wait(0.6)
	await _snap(dir, "slots_load")
	for i in range(1, Scenario.SLOTS + 1):
		Scenario.delete_slot(i)
	get_tree().quit()

# --slottest: the five named quick-battle slots
func _slot_test() -> void:
	await _wait(0.5)
	var out = []
	for i in range(1, Scenario.SLOTS + 1):
		Scenario.delete_slot(i)
	start_game({"map": "field", "mode": "capture", "size": 6, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(3.0)
	out.append("save to 3: " + Scenario.save_battle(3, "Bridge fight, try two"))
	out.append("save to 1 with no name: " + Scenario.save_battle(1, ""))
	out.append("used slots: %s" % str(Scenario.used_slots()))
	for e in Scenario.slot_list():
		out.append("   slot %d: %s" % [e["slot"], ("'%s' — %s" % [e["name"], e["text"]]) if e["text"] != "" else "empty"])
	var men0 = G.soldiers.size()
	await _wait(5.0)
	out.append("load 3: " + Scenario.load_battle(false, 3))
	await _wait(1.0)
	out.append("men when saved %d, after loading %d | clock %.0f s" % [men0, G.soldiers.size(), G.game_time])
	Scenario.delete_slot(3)
	out.append("slot 3 cleared: used slots now %s | load 3: %s" % [str(Scenario.used_slots()), Scenario.load_battle(false, 3)])
	Scenario.delete_slot(1)
	for l in out:
		print("SLOTTEST ", l)
	get_tree().quit()

# --bossshot=DIR: the three big ones side by side with an ordinary one of the dead and a soldier for scale
func _boss_shot(dir: String) -> void:
	await _wait(1.0)
	stop_attract()
	G.ui.title.visible = false
	seed(3)
	start_game({"map": "field", "mode": "horde", "size": 4, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(1.5)
	Modes.horde_t = 99999.0
	Modes.auto_board = false
	Modes.auto_buy = false
	G.builder = true
	var c = _free_spot(G.world.capture + Vector3(30.0, 0, 30.0))
	var man = G.soldiers.filter(func(s): return s.team == 0)[0]
	man.move_to(Vector3(c.x - 4.6, G.world.ground_y(c.x - 4.6, c.z), c.z))
	man.face(0.0)
	var kinds = ["walker", "brute", "boss", "hurler", "mother"]
	var made = []
	for i in range(kinds.size()):
		var z = Modes.spawn_zombie(kinds[i], c.x - 2.6 + i * 1.9, c.z)
		z.face(0.0)
		z.think = 9999.0
		z.target = null
		made.append(z)
	G.ui.dock.visible = false
	await _wait(0.5)
	for z in made:
		z.face(0.0)
	var eye = Vector3(c.x + 0.6, c.y + 1.9, c.z + 9.0)
	G.pc.free_pos = eye
	await _look(eye, c + Vector3(0.6, 1.25, 0))
	await _wait(6.0)                 # (the opening message has gone by then)
	for z in made:
		z.face(0.0)
	await _look(eye, c + Vector3(0.6, 1.25, 0))
	await _wait(0.2)
	await _snap(dir, "bosses")
	var out = []
	for z in made:
		out.append("%s: head %.2f m up, %d hp" % [z.sname, z.parts[2].global_position.y - z.pos.y, int(z.hp)])
	print("BOSSSHOT ", " | ".join(out), " | a soldier's head: %.2f m up" % (man.parts[2].global_position.y - man.pos.y))
	get_tree().quit()

# A quiet field with one soldier standing in it, for looking at the dead
func _zed_stage() -> Array:
	await _wait(1.0)
	stop_attract()
	G.ui.title.visible = false
	seed(3)
	start_game({"map": "field", "mode": "horde", "size": 4, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(1.5)
	Modes.horde_t = 99999.0
	Modes.auto_board = false
	Modes.auto_buy = false
	G.builder = true
	G.ui.dock.visible = false
	var c = _free_spot(G.world.capture + Vector3(30.0, 0, 30.0))
	var men = G.soldiers.filter(func(s): return s.team == 0)
	for i in range(men.size()):
		men[i].move_to(Vector3(c.x + 60.0 + i * 2.0, G.world.ground_y(c.x + 60.0 + i * 2.0, c.z), c.z))
	return [c, men[0]]

func _zed_hold(z, yaw: float) -> void:
	z.face(yaw)
	z.think = 9999.0
	z.target = null

# --zedshot=DIR: the dead close up (two rows of ordinary ones and one of each kind), four moments of
# them walking seen from the side, and each kind of attack at three moments: drawn back, striking, struck
func _zed_shot(dir: String) -> void:
	var st = await _zed_stage()
	var c: Vector3 = st[0]
	var man = st[1]
	if _arg("only", "") == "atk":
		await _wait(6.5)
		await _zed_atk(dir, c)
		get_tree().quit()
		return
	var rows = []
	for r in range(2):
		var row = []
		for i in range(7):
			var z = Modes.spawn_zombie("walker", c.x - 2.7 + i * 0.9, c.z - r * 14.0)
			_zed_hold(z, 0.0)
			row.append(z)
		rows.append(row)
	var kinds = ["walker", "runner", "spitter", "bloater", "crawler", "brute"]
	var kz = []
	for i in range(kinds.size()):
		var z = Modes.spawn_zombie(kinds[i], c.x - 3.0 + i * 1.2, c.z - 28.0)
		_zed_hold(z, 0.0)
		kz.append(z)
	await _wait(6.5)                 # (the opening message has gone by then)
	G.ui.dock.visible = false
	for r in range(2):
		for z in rows[r]:
			_zed_hold(z, 0.0)
		var at = Vector3(c.x, c.y + 1.12, c.z - r * 14.0)
		await _look(at + Vector3(0, 0.35, 4.3), at)
		await _wait(0.3)
		G.ui.dock.visible = false
		await get_tree().process_frame
		await _snap(dir, "zed_line%d" % (r + 1))
		# and three of the faces
		at = Vector3(c.x - 0.9 + r * 0.9, c.y + 1.56, c.z - r * 14.0 + 0.15)
		await _look(at + Vector3(0.25, -0.05, 1.25), at)
		await _wait(0.3)
		G.ui.dock.visible = false
		await get_tree().process_frame
		await _snap(dir, "zed_face%d" % (r + 1))
	for z in kz:
		_zed_hold(z, 0.0)
	var at2 = Vector3(c.x, c.y + 1.0, c.z - 28.0)
	await _look(at2 + Vector3(0, 0.5, 5.4), at2)
	await _wait(0.3)
	G.ui.dock.visible = false
	await get_tree().process_frame
	await _snap(dir, "zed_kinds")
	if _arg("only", "") == "look":
		get_tree().quit()
		return
	# ---- walking: the first row set off towards a man well off to one side
	for z in rows[1] + kz:
		z.move_to(Vector3(c.x - 80.0, c.y, c.z - 40.0))
	man.move_to(Vector3(c.x + 45.0, G.world.ground_y(c.x + 45.0, c.z), c.z))
	for z in rows[0]:
		z.face(PI / 2.0)
		z.think = 0.0
	await _wait(2.5)
	for k in range(4):
		var mid = Vector3.ZERO
		for z in rows[0]:
			mid += z.pos
		mid /= rows[0].size()
		await _look(Vector3(mid.x + 0.6, c.y + 1.25, mid.z + 6.2), Vector3(mid.x + 0.6, c.y + 0.95, mid.z))
		G.ui.dock.visible = false
		await get_tree().process_frame
		await _snap(dir, "zed_walk%d" % (k + 1))
		await _wait(0.22)
	for z in rows[0]:
		_zed_hold(z, 0.0)
		z.move_to(Vector3(c.x - 80.0, c.y, c.z - 44.0))
	await _zed_atk(dir, c)
	get_tree().quit()

# the attacks, a hit, a leg gone and the grip, for --zedshot
func _zed_atk(dir: String, c: Vector3) -> void:
	# ---- attacking: one at a time, slowed down, against a man who is kept alive and on his feet
	var mp = Vector3(c.x + 1.0, c.y, c.z + 20.0)
	var spare = G.soldiers.filter(func(s): return s.team == 0 and not s.zombie)
	var man = spare[0]
	var ti = 0
	var todo = [["walker", 0, "grab"], ["walker", 1, "swipe"], ["brute", 3, "smash"], ["runner", 0, "runner"]]
	for td in todo:
		# (a fresh man for each: the last one may be on his back)
		man.move_to(Vector3(c.x + 60.0, G.world.ground_y(c.x + 60.0, c.z + 30.0 + ti), c.z + 30.0 + ti))
		man = spare[ti % spare.size()]
		ti += 1
		man.move_to(Vector3(mp.x, G.world.ground_y(mp.x, mp.z), mp.z))
		man.face(-PI / 2.0)
		man.hp = 100.0
		await _wait(0.4)
		var z = Modes.spawn_zombie(td[0], mp.x - 3.2, mp.z)
		z.face(PI / 2.0)
		z.think = 0.0
		z.melee_t = 0.0
		# (so that the attack it is about to make is the one wanted)
		if td[0] != "brute":
			z.atk_n = (int(td[1]) - z.id - 1) % 3 + 3
		G.ui.dock.visible = false
		await _look(Vector3(mp.x + 0.9, c.y + 1.75, mp.z + 3.3), Vector3(mp.x - 0.9, c.y + 1.05, mp.z))
		var t0 = Time.get_ticks_msec()
		while z.lunge_t <= 0.0 and Time.get_ticks_msec() - t0 < 20000:
			man.hp = 100.0
			await get_tree().physics_frame
		# (one tick to a picture from here, however slowly the pictures are drawn)
		Engine.max_physics_steps_per_frame = 1
		var marks = [0.33, 0.15, 0.03]
		var got = 0
		t0 = Time.get_ticks_msec()
		while got < 3 and Time.get_ticks_msec() - t0 < 150000:
			man.hp = 100.0
			if z.lunge_t <= marks[got]:
				print("ZEDSHOT   ", td[2], " t=%.2f gap %.2f m, speed %.1f, hands above shoulders: want %.2f/%.2f, are %.2f/%.2f; ahead of chest: %.2f/%.2f" % [z.lunge_t, G.dist2d(z.pos, man.pos), Vector2(z.vel.x, z.vel.z).length(), z.P[5].y - z.P[3].y, z.P[8].y - z.P[6].y, z.parts[4].global_position.y - z.P[3].y, z.parts[6].global_position.y - z.P[6].y, G.flat(z.parts[4].global_position - z.parts[1].global_position).dot(z.lunge_dir), G.flat(z.parts[6].global_position - z.parts[1].global_position).dot(z.lunge_dir)])
				G.ui.dock.visible = false
				await get_tree().process_frame
				await _snap(dir, "zed_atk_%s%d" % [td[2], got + 1])
				got += 1
			await get_tree().physics_frame
		Engine.max_physics_steps_per_frame = 8
		print("ZEDSHOT ", td[2], ": kind ", z.atk_kind, ", frames ", got)
		_zed_hold(z, 0.0)
		z.move_to(Vector3(c.x - 80.0, c.y, c.z - 50.0))
		man.hp = 100.0
		if man.state != "alive":
			await _wait(3.0)
		await _wait(0.3)
	# ---- hit, a leg gone, and a man in its grip
	man.move_to(Vector3(c.x + 60.0, G.world.ground_y(c.x + 60.0, c.z + 40.0), c.z + 40.0))
	man = spare[ti % spare.size()]
	man.move_to(Vector3(mp.x, G.world.ground_y(mp.x, mp.z), mp.z))
	man.face(-PI / 2.0)
	man.hp = 100.0
	var zf = Modes.spawn_zombie("walker", mp.x - 7.0, mp.z)
	zf.face(PI / 2.0)
	zf.think = 0.0
	await _look(Vector3(mp.x - 3.2, c.y + 1.6, mp.z + 3.4), Vector3(mp.x - 4.6, c.y + 1.05, mp.z))
	await _wait(0.9)
	Engine.max_physics_steps_per_frame = 1
	zf.zflinch(Vector3(-1, 0, 0), 5)
	for k in range(8):
		await get_tree().physics_frame
	G.ui.dock.visible = false
	await _look(Vector3(zf.pos.x + 1.6, c.y + 1.6, mp.z + 3.2), Vector3(zf.pos.x, c.y + 1.05, mp.z))
	await _snap(dir, "zed_hit")
	Engine.max_physics_steps_per_frame = 8
	Modes.lose_leg(zf, 0)
	await _wait(3.2)
	G.ui.dock.visible = false
	await _look(Vector3(zf.pos.x + 1.4, c.y + 1.3, zf.pos.z + 2.8), Vector3(zf.pos.x, c.y + 0.4, zf.pos.z))
	await _snap(dir, "zed_legless")
	_zed_hold(zf, 0.0)
	zf.move_to(Vector3(c.x - 80.0, c.y, c.z - 56.0))
	# (the grip: one after another until one of them takes hold)
	var held = false
	for tries in range(6):
		var zg = Modes.spawn_zombie("walker", mp.x - 2.6, mp.z)
		zg.face(PI / 2.0)
		zg.think = 0.0
		zg.atk_n = (0 - zg.id - 1) % 3 + 3
		var t1 = G.sim_time
		while G.sim_time - t1 < 6.0 and man.grab_t <= 0.0:
			man.hp = 100.0
			await get_tree().physics_frame
		if man.grab_t > 0.0:
			Engine.max_physics_steps_per_frame = 1
			for k in range(22):
				await get_tree().physics_frame
			G.ui.dock.visible = false
			await _look(Vector3(man.pos.x + 0.4, c.y + 1.7, man.pos.z + 3.0), Vector3(man.pos.x - 0.5, c.y + 1.1, man.pos.z))
			await _snap(dir, "zed_grip")
			Engine.max_physics_steps_per_frame = 8
			held = true
		_zed_hold(zg, 0.0)
		zg.move_to(Vector3(c.x - 80.0, c.y, c.z - 60.0 - tries))
		if held:
			break
		man.hp = 100.0
		await _wait(2.5)
	print("ZEDSHOT grip pictured: ", held)

# --yardtest [--map=town|office --n=30 --secs=80]: men who may not shoot (and can't be hurt) where the
# battle puts them, and a pack of the dead from the edge of the map. Every ten seconds: how many of
# the dead have not moved a metre since the last look and aren't within reach of a man; at the end,
# what each of those is standing against.
func _yard_test() -> void:
	await _wait(1.0)
	stop_attract()
	G.ui.title.visible = false
	seed(int(_arg("seed", "4")))
	start_game({"map": _arg("map", "office"), "mode": "horde", "size": 8, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(4.0)
	Modes.horde_t = 99999.0
	Modes.auto_board = false
	Modes.auto_buy = false
	G.builder = true
	Modes.horde_side = 1
	var n0 = G.soldiers.size()
	Modes._spawn_pack(int(_arg("n", "30")))
	var zs = G.soldiers.slice(n0).filter(func(z): return z.zombie)
	var men = G.soldiers.filter(func(m): return m.team == 0 and not m.zombie)
	var last = {}
	for z in zs:
		last[z.id] = z.pos
	var out = []
	var stuck = []
	var t0 = G.sim_time
	var secs = float(_arg("secs", "80"))
	var mark = 10.0
	while G.sim_time - t0 < secs:
		await get_tree().physics_frame
		for m in men:
			if m.state != "dead":
				m.hp = 100.0
		if G.sim_time - t0 >= mark:
			mark += 10.0
			stuck = []
			var reach = 0
			for z in zs:
				if z.state == "dead":
					continue
				var near_man = men.any(func(m): return m.state != "dead" and G.dist2d(m.pos, z.pos) < 3.0 and absf(m.pos.y - z.pos.y) < 2.0)
				if near_man:
					reach += 1
				elif G.dist2d(z.pos, last[z.id]) < 1.0:
					stuck.append(z)
				last[z.id] = z.pos
			out.append("%ds: %d stuck, %d at a man" % [int(G.sim_time - t0), stuck.size(), reach])
	print("YARDTEST ", _arg("map", "office"), ", ", zs.size(), " of the dead: ", " | ".join(out), " | over a low wall when stuck: ", Modes.walls_over)
	var W = G.world
	for z in stuck.slice(0, 8):
		var what = "nothing"
		for c in W.cols_in_rect(z.pos.x - 0.8, z.pos.z - 0.8, z.pos.x + 0.8, z.pos.z + 0.8):
			if c.alive and c.hi.y > z.pos.y + 0.3 and c.lo.y < z.pos.y + 1.5:
				what = "a piece %.1f x %.1f m, %.2f m high, %s%s" % [c.hi.x - c.lo.x, c.hi.z - c.lo.z, c.hi.y - c.gy, "can be climbed" if W.vaultable(c) else "can't be climbed", ", boarded" if c.has_meta("board") else ""]
				break
		print("YARDTEST   stuck at (%.0f, %.1f, %.0f) %s: against %s | %.0f m from %s | following a path %s, a route %s, at a breach %s, speed wanted %.1f" % [z.pos.x, z.pos.y, z.pos.z, z.ztype, what, G.dist2d(z.pos, z.target.pos) if z.target != null else -1.0, z.target.sname if z.target != null else "nobody", str(z.move_target != null), str(z.route != null), str(z.has_meta("breach")), z.want.length()])
	get_tree().quit()

# --zwalltest: a low wall of sandbags sixty metres long, a man who may not shoot six metres behind it, and
# twelve of the dead starting close to it forty metres along, so that their line to him runs nearly along it: how long until the first is over,
# how many are over after twenty seconds, and how many are left leaning on it.
func _zwall_test() -> void:
	await _wait(1.0)
	stop_attract()
	G.ui.title.visible = false
	seed(9)
	start_game({"map": "field", "mode": "horde", "size": 4, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(1.5)
	Modes.horde_t = 99999.0
	Modes.auto_board = false
	Modes.auto_buy = false
	G.builder = true
	var c = _free_spot(G.world.capture + Vector3(40.0, 0, 40.0))
	G.world.build_now(func():
		for i in range(16):
			G.world.sandbags(c.x - 48.0 + i * 4.0, c.z, 4.0, true))
	var men = G.soldiers.filter(func(s): return s.team == 0 and not s.zombie)
	for i in range(men.size()):
		men[i].move_to(Vector3(c.x + 70.0 + i * 2.0, G.world.ground_y(c.x + 70.0, c.z), c.z + 60.0))
	var man = men[0]
	man.move_to(Vector3(c.x, G.world.ground_y(c.x, c.z + 6.0), c.z + 6.0))
	var zs = []
	for i in range(12):
		var z = Modes.spawn_zombie("walker", c.x - 38.0 + (i % 6) * 1.4, c.z - 5.0 - (i / 6) * 2.0)
		zs.append(z)
	var first = -1.0
	var t0 = G.sim_time
	var over = 0
	while G.sim_time - t0 < 20.0:
		await get_tree().physics_frame
		man.hp = 100.0
		over = zs.filter(func(z): return z.pos.z > c.z + 0.5).size()
		if over > 0 and first < 0.0:
			first = G.sim_time - t0
	var leaning = zs.filter(func(z): return z.pos.z <= c.z + 0.5 and absf(z.pos.z - c.z) < 1.6).size()
	print("WALLTEST twelve of the dead at a low wall, their line to the man running nearly along it: the first over after %.1f s | over after 20 s: %d of 12 | still against it: %d | went over square after getting nowhere: %d" % [first, over, leaning, Modes.walls_over])
	get_tree().quit()

# --menushot=DIR: the battle setup screen with the zombie mode chosen and with the sandbox chosen, and the
# dock in a zombie battle (its two tabs)
# --textshot=DIR: the "Text and buttons size" setting, in a 1920x1080 window: the battle setup at the
# normal size and the largest, and the commander's order strip at the largest.
func _text_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var wsz = _arg("win", "1920x1080").split("x")
	get_window().size = Vector2i(int(wsz[0]), int(wsz[1]))
	await _wait(1.0)
	stop_attract()
	if _arg("all", "") != "":
		# every screen at the given size: the menu, the setup, the settings, the commander, a soldier, the result
		var ts = float(_arg("all", "1.5"))
		if _arg("room", "") != "":
			var rm = _arg("room", "").split("x")
			room_min = Vector2(float(rm[0]), float(rm[1]))
		G.settings["text_scale"] = ts
		_fit_ui()
		await _wait(0.5)
		print("TEXTSHOT window %s, size %.1f: ui scale %.2f, room %s" % [str(get_window().size), ts, get_window().content_scale_factor, str((Vector2(get_window().size) / get_window().content_scale_factor).round())])
		await _snap(dir, "a_menu")
		G.ui._show_settings()
		await _wait(0.5)
		await _snap(dir, "b_settings")
		G.ui.settings_panel.visible = false
		G.ui.show_menu()
		G.ui._open_setup()
		await _wait(0.5)
		await _snap(dir, "c_setup")
		G.ui.title.visible = false
		start_game({"map": "town", "mode": "commander", "size": 8, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
		await _wait(2.0)
		G.pc.set_rts(true)
		var mine = G.soldiers.filter(func(s): return s.team == 0 and s.state == "alive")
		G.pc.selection = mine.slice(0, 6)
		await _wait(1.0)
		await _snap(dir, "d_commander")
		var dk = G.ui.dock
		print("TEXTSHOT dock offsets %.0f..%.0f anchors %.2f..%.2f, view %s" % [dk.offset_left, dk.offset_right, dk.anchor_left, dk.anchor_right, str(G.ui.get_viewport().get_visible_rect().size)])
		print("TEXTSHOT dock size %s scale %.2f min %s | cards min %s, %d cards | head: %s" % [str(dk.size.round()), dk.scale.x, str(dk.get_combined_minimum_size().round()), str(G.ui.dock_cards.get_combined_minimum_size().round()), G.ui.dock_cards.get_child_count(), str(G.ui.dock_tabs.get_parent().get_children().map(func(c): return "%s %s %s" % [c.get_class(), str(c.get_combined_minimum_size().round()), c.visible]))])
		G.pc.set_rts(false)
		G.pc.possess(mine[0])
		await _wait(1.0)
		await _snap(dir, "e_soldier")
		G.pc.leave_soldier()
		G.ui.show_win(0)
		await _wait(0.5)
		await _snap(dir, "f_result")
		G.settings["text_scale"] = 1.0
		get_tree().quit()
		return
	for ts in [1.0, 1.5]:
		G.settings["text_scale"] = ts
		_fit_ui()
		G.ui._open_setup()
		await _wait(0.5)
		await _snap(dir, "setup_%d" % int(ts * 10))
		print("TEXTSHOT size %.1f: window %s, ui scale %.2f, setup panel %s" % [ts, str(get_window().size), get_window().content_scale_factor, str(G.ui.setup.size.round()) if "setup" in G.ui and G.ui.setup is Control else "?"])
	G.ui.title.visible = false
	start_game({"map": "town", "mode": "commander", "size": 8, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(2.0)
	G.pc.set_rts(true)
	await _wait(1.0)
	await _snap(dir, "commander_15")
	G.settings["text_scale"] = 1.0
	get_tree().quit()

func _menu_shot(dir: String) -> void:
	await _wait(1.0)
	stop_attract()
	G.ui._open_setup()
	await _wait(0.4)
	G.ui.opt_mode.select(G.ui.MODE_IDS.find("horde"))
	G.ui._show_mode_info()
	await _wait(0.4)
	await _snap(dir, "setup_horde")
	var maps = []
	for i in range(G.ui.opt_map.item_count):
		maps.append(G.ui.opt_map.get_item_text(i))
	var sizes = []
	for i in range(G.ui.opt_size.item_count):
		sizes.append(G.ui.opt_size.get_item_text(i))
	print("MENUSHOT zombie mode: maps offered ", maps, " | survivors ", sizes, " | enemy commander row shown: ", G.ui.opt_style_m.get_parent().visible, " | 'The dead' row shown: ", G.ui.opt_hdiff.get_parent().visible)
	G.ui.opt_mode.select(G.ui.MODE_IDS.find("sandbox"))
	G.ui._show_mode_info()
	await _wait(0.4)
	await _snap(dir, "setup_sandbox")
	print("MENUSHOT sandbox: maps offered ", G.ui.opt_map.item_count, " | sizes ", G.ui.opt_size.item_count, " | enemy commander row shown: ", G.ui.opt_style_m.get_parent().visible)
	G.ui.opt_mode.select(G.ui.MODE_IDS.find("horde"))
	G.ui._show_mode_info()
	await _wait(0.3)
	await _snap(dir, "setup_horde")
	print("MENUSHOT records line: ", G.ui.horde_rec.text, " | waves option shown: ", G.ui.opt_hlen.get_parent().visible)
	G.ui._show_horde()
	await _wait(0.4)
	await _snap(dir, "chooser")
	G.ui.horde_panel.visible = false
	G.ui.opt_mode.select(G.ui.MODE_IDS.find("hive"))
	G.ui._show_mode_info()
	await _wait(0.3)
	await _snap(dir, "setup_hive")
	G.ui._show_hive()
	await _wait(0.4)
	await _snap(dir, "play_the_horde")
	G.ui.hive_panel.visible = false
	G.ui._show_sounds()
	await _wait(0.4)
	await _snap(dir, "sounds")
	G.ui.sounds_panel.visible = false
	G.ui.title.visible = false
	start_game({"map": "town", "mode": "horde", "size": 8, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(7.0)
	G.ui._render_tools()
	await _wait(0.3)
	await _snap(dir, "dock_orders")
	G.ui.tab = "armoury"
	G.ui._render_tools()
	await _wait(0.3)
	await _snap(dir, "dock_supplies")
	print("MENUSHOT dock tabs: ", G.ui._tabs().map(func(t): return t[1]), " | orders: ", G.ui._cards("command").map(func(c): return c[1]), " | supplies: ", G.ui._cards("armoury").map(func(c): return c[1]))
	get_tree().quit()

# --reacttest: (1) ten riflemen and thirty of the dead walking at them from 70 m: how often a hit makes
# one flinch, how many lose a leg and crawl on, and how they die (head, body, limb). (2) Eight men who
# may not shoot with eight of the dead among them: grabs, and how each ends.
# --hivetest --kind=attack|defend [--map=town --diff=1 --secs=1500 --seed=7 --pic=DIR]: the horde played
# by a plain bot, to see that the mode runs and how it comes out. The bot spends its biomass as it gets
# it (walkers mostly, brutes and armoured when it can, a giant when it has saved for one); attacking, it
# gathers the horde short of the building until there are 25 and then lets them go, again and again.
func _hive_test() -> void:
	await _wait(0.5)
	stop_attract()
	G.ui.title.visible = false
	G.ui.menu.visible = false
	var kind = _arg("kind", "attack")
	G.settings["horde_diff"] = int(_arg("diff", "1"))
	seed(int(_arg("seed", "7")))
	Hive.start(kind, _arg("map", "town" if kind == "attack" else "office"))
	var secs = float(_arg("secs", "1500"))
	var pic = _arg("pic", "")
	var tag = "HIVETEST %s/%s" % [kind, G.map_id]
	var t = 0.0
	var next_log = 60.0
	var massing = kind == "attack"
	var c: Vector3 = G.world.capture
	var gather = Hive.hive_p + (c - Hive.hive_p).normalized() * 12.0
	if massing:
		Hive.rally(gather, true)
	var bought = {}
	var shots = 0
	print("%s start: %d soldiers, hive at (%.0f, %.0f), %.0f m from the middle | %s" % [tag, G.alive_count(0), Hive.hive_p.x, Hive.hive_p.z, G.dist2d(Hive.hive_p, c), Hive.status()])
	if "--climb" in G.user_args():
		# the soldiers alone: with none of the dead about, does a party get to the heart and how long does it take to hurt it?
		for i in range(18):
			Hive.queue = []
			Hive.bio = -1e6
			Hive.free_t = 1e9
			Hive.wave_t = 1e9
			for z in G.soldiers.duplicate():
				if z.zombie and z.state != "dead" and not z.has_meta("hive"):
					z.hp = 0.0
					Combat.kill(z, null, false)
			await _wait(10.0)
			var mm1 = G.soldiers.filter(func(m): return m.team == 0 and not m.zombie and m.state == "alive")
			var rows = []
			for m in mm1:
				rows.append("%s f%s %.0f m from his place (dy %.1f) task %s sees %s route %s" % [m.wid, str(Levels.storey_of(m.pos)) if Levels.inside(m.pos, 0.0) else "out", G.dist2d(m.pos, m.order["point"]) if m.order != null else -1.0, (m.order["point"].y - m.pos.y) if m.order != null else 0.0, str(m.task), str(m.vis_t != null), str(m.route != null)])
			print("%s CLIMB %3d s: heart %d%% | %s" % [tag, (i + 1) * 10, int(100.0 * Hive.heart.hp / float(Hive.heart.get_meta("hp0"))) if Hive.heart != null and is_instance_valid(Hive.heart) else 0, " || ".join(rows)])
		get_tree().quit()
		return
	if "--claw" in G.user_args():
		# being one of the dead yourself: take one over, with a soldier put in front of it, and claw
		await _wait(8.0)
		var zz = G.soldiers.filter(func(z): return z.zombie and z.state == "alive" and not z.has_meta("boss"))
		var mm0 = G.soldiers.filter(func(m): return m.team == 0 and not m.zombie and m.state == "alive")
		if zz.is_empty() or mm0.is_empty():
			print("%s claw: nothing to try it with (dead up %d, men %d)" % [tag, zz.size(), mm0.size()])
		else:
			var z0 = zz[0]
			var m0 = mm0[0]
			G.builder = true
			var zp: Vector3 = _free_spot(Hive.hive_p + Vector3(0, 0, 14.0))
			z0.move_to(Vector3(zp.x, G.world.ground_y(zp.x, zp.z), zp.z))
			m0.move_to(Vector3(zp.x, G.world.ground_y(zp.x, zp.z + 1.3), zp.z + 1.3))
			G.pc.possess(z0)
			G.pc.cam_yaw = 0.0
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			var hp0: float = m0.hp
			var zp0: Vector3 = z0.pos
			var held0 = false
			for i in range(10):
				G.pc.mouse_down = true
				G.pc.cam_yaw = 0.0
				await _wait(0.4)
				held0 = held0 or (is_instance_valid(m0) and m0.grab_t > 0.0)
			G.pc.mouse_down = false
			print("%s claw: took over a %s (is the player: %s) and clawed for four seconds at a soldier 1.3 m in front | his hp %d -> %d, state %s, taken hold of %s | the status line reads: %s" % [tag, z0.ztype, str(z0.is_player), int(hp0), int(m0.hp) if is_instance_valid(m0) else -1, m0.state if is_instance_valid(m0) else "gone", str(held0), G.ui.p_ammo.text])
			# and walking: W held for two seconds
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			G.pc.leave_soldier()
			G.builder = false
		get_tree().quit()
		return
	while t < secs and not G.over:
		await _wait(2.0)
		t += 2.0
		# spend
		var giants = G.soldiers.filter(func(z): return z.zombie and z.state != "dead" and z.has_meta("boss") and not z.has_meta("hive")).size()
		var want = "walker"
		var r = randf()
		if Hive.bio >= 70.0 and giants == 0 and t > 200.0:
			want = ["boss", "hurler", "mother"][randi() % 3]
		elif r < 0.2:
			want = "brute"
		elif r < 0.4:
			want = "armored"
		elif r < 0.55:
			want = "runner"
		elif r < 0.65:
			want = "spitter"
		# (with --grow: one growth in three purchases, the cheapest step going, when there's the biomass)
		var grew = false
		if "--grow" in G.user_args() and randf() < 0.33:
			var gbest = ""
			var gc = 99999
			for g in Hive.GROWTHS:
				var c1 = Hive.grow_cost(g)
				if c1 >= 0 and c1 < gc:
					gc = c1
					gbest = g
			if gbest != "" and Hive.bio >= gc:
				Hive.grow(gbest)
				bought["grow:" + gbest] = int(bought.get("grow:" + gbest, 0)) + 1
				grew = true
		if not grew and Hive.can(want) and not Hive.buy(want).begins_with("Not") and not Hive.buy("").begins_with("x"):
			bought[want] = int(bought.get(want, 0)) + 1
		if kind == "attack":
			if massing and Hive.up() >= 24:
				massing = false
				Hive.hunt()
			elif not massing and Hive.up() < 8:
				massing = true
				Hive.rally(gather, true)
		if pic != "" and shots < 3 and t >= [14.0, 40.0, 70.0][shots]:
			shots += 1
			G.pc.free_pos = Hive.hive_p + Vector3(0, 30.0, 34.0) if shots == 1 else c + (Hive.hive_p - c).normalized() * 30.0 + Vector3(0, 40.0, 0)
			var look2: Vector3 = Hive.hive_p if shots == 1 else c
			var dv2 = look2 - G.pc.free_pos
			G.pc.free_yaw = atan2(dv2.x, dv2.z)
			G.pc.free_pitch = atan2(dv2.y, Vector2(dv2.x, dv2.z).length())
			await _wait(0.6)
			await _snap(pic, "hive_%s_%d" % [kind, shots])
		if "--dbg" in G.user_args() and int(t) % 10 == 0:
			var mm = G.soldiers.filter(func(m): return m.team == 0 and not m.zombie and m.state != "dead")
			var inb = mm.filter(func(m): return Doors.building_at(m.pos) >= 0).size()
			var see = mm.filter(func(m): return m.vis_t != null).size()
			var zs = G.soldiers.filter(func(z): return z.zombie and z.state != "dead")
			var near = zs.filter(func(z): return G.dist2d(z.pos, c) < 30.0).size()
			var states = {}
			for m in mm:
				states[m.state] = int(states.get(m.state, 0)) + 1
			if Levels.on:
				var mf = {}
				var zf = {}
				for m in mm:
					var kf = ("f%d" % Levels.storey_of(m.pos)) if Levels.inside(m.pos, 0.0) else "out"
					mf[kf] = int(mf.get(kf, 0)) + 1
				for z in zs:
					var kz = ("f%d" % Levels.storey_of(z.pos)) if Levels.inside(z.pos, 0.0) else "out"
					zf[kz] = int(zf.get(kz, 0)) + 1
				var gap = 1e9
				for m in mm:
					for z in zs:
						if not z.has_meta("hive"):
							gap = minf(gap, m.pos.distance_to(z.pos))
				var tags = {}
				for m in mm:
					var tg = str(m.order.get("tag", "?")) if m.order != null else "none"
					tags[tg] = int(tags.get(tg, 0)) + 1
				print("%s DBG %3.0f s floors: men %s orders %s | dead %s (waiting on the order: %s) | nearest man to one of the dead %.0f m | lost so far %d" % [tag, t, str(mf), str(tags), str(zf), str(Hive.order != null and Hive.order["hold"]), gap, Hive.lost])
			print("%s DBG %3.0f s: men %d (indoors %d, see an enemy %d, states %s, shots fired so far %d) | dead up %d, within 30 m of the middle %d | order %s | boarded %d+%d" % [tag, t, mm.size(), inb, see, str(states), int(Stats.teams[0].get("shots", 0)), zs.size(), near, str(Hive.order != null), Modes.boarded_n, Modes.doors_n])
		if t >= next_log:
			next_log += 60.0
			print("%s %2.0f min: %s | spawned %d, lost %d, soldiers killed %d | bought %s" % [tag, t / 60.0, Hive.status(), Hive.spawned, Hive.lost, Hive.men_killed, str(bought)])
	print("%s RESULT: %s after %.1f min | %s | spawned %d, lost %d, soldiers killed %d of %d | bought %s | men lost to %s" % [tag, ("over: the %s won" % ("horde" if G.win_team == 1 else "living")) if G.over else "still going", t / 60.0, Hive.status(), Hive.spawned, Hive.lost, Hive.men_killed, Hive.men0, str(bought), str(Modes.lost_to)])
	get_tree().quit()

# --zlessontest [--pic=DIR]: the zombie lesson played through by doing what each step asks
func _zlesson_test() -> void:
	await _wait(0.5)
	stop_attract()
	G.ui.title.visible = false
	G.ui.menu.visible = false
	ZLesson.start(_arg("kind", "town"))
	var pic = _arg("pic", "")
	if pic != "":
		# (pictures only: the first card, then straight to the one that takes hold of you)
		await _wait(1.5)
		await _snap(pic, "zlesson_1")
		for i in range(4):
			ZLesson._next()
		var pm = G.soldiers.filter(func(m): return m.team == 0 and not m.zombie and m.state == "alive")
		G.pc.possess(pm[0])
		var tp = 0.0
		while tp < 60.0 and pm[0].grab_t <= 0.0:
			await get_tree().physics_frame
			tp += 1.0 / 60.0
		await _wait(0.5)
		await _snap(pic, "zlesson_held")
		print("ZLESSONTEST pictures: held after %.1f s" % tp)
		get_tree().quit()
		return
	var times = []
	var last = -1
	var t = 0.0
	var men0 = G.alive_count(0)
	var acted = -1
	var held_seen = false
	var wr = 0
	while t < 420.0 and ZLesson.on:
		await _wait(0.25)
		t += 0.25
		if ZLesson.step_i != last:
			last = ZLesson.step_i
			times.append("%d at %.0fs" % [last + 1, t])
			if pic != "" and last in [0, 3, 4]:
				await _wait(1.2 if last != 3 else 9.0)
				await _snap(pic, "zlesson_%d" % (last + 1))
		if ZLesson.kind == "hive":
			# (the horde's: each card's one thing, done the way the cards would do it)
			if acted < ZLesson.step_i and ZLesson.t_step > 2.0:
				acted = ZLesson.step_i
				var c0: Vector3 = G.world.capture
				var away: Vector3 = Hive.hive_p + (c0 - Hive.hive_p).normalized() * 25.0
				match ZLesson.step_i:
					0:
						G.ui._card_clicked("zs:walker")
					1:
						G.ui.message(Hive.rally(away, true))
					2:
						G.ui._card_clicked("z:hunt")
					3:
						G.ui._card_clicked("zg:feed")
					4:
						G.ui.message(Hive.dig(Hive.hive_p + (c0 - Hive.hive_p).normalized() * 40.0))
					5:
						var zz = G.soldiers.filter(func(z): return z.zombie and z.state == "alive" and not z.has_meta("hive"))
						if not zz.is_empty():
							G.pc.possess(zz[0])
					6:
						if pic != "":
							await _snap(pic, "hlesson_end")
						ZLesson.stop()
			if pic != "" and ZLesson.step_i == 0 and ZLesson.t_step < 1.0 and acted < 0:
				await _wait(1.0)
				await _snap(pic, "hlesson_1")
			continue
		if ZLesson.kind == "office":
			# (the Ministry's: the one thing it asks for is Up a floor, on its second card)
			if ZLesson.step_i == 1 and acted < 1 and ZLesson.t_step > 6.0:
				acted = 1
				G.ui.message(Modes.shop("keep", Vector3.ZERO))
			if ZLesson.step_i == 3 and ZLesson.t_step > 2.0:
				ZLesson.stop()
			continue
		match ZLesson.step_i:
			0:
				if acted < 0 and ZLesson.t_step > 2.0:
					acted = 0
					G.ui.message(Modes.shop("keep", Vector3.ZERO))
			2:
				if acted < 2 and ZLesson.t_step > 2.0:
					acted = 2
					G.ui.message(Modes.shop("man", Vector3.ZERO))
			4:
				if acted < 4 and ZLesson.t_step > 2.0:
					acted = 4
					var men = G.soldiers.filter(func(m): return m.team == 0 and not m.zombie and m.state == "alive")
					if not men.is_empty():
						G.pc.possess(men[0])
				var pl = G.player
				if "--dbg" in G.user_args() and int(t * 4) % 16 == 0:
					var zs = ZLesson.d.get("zeds", [])
					print("ZLDBG t %.0f player %s state %s is_player %s inside %d | zeds %d %s" % [t, str(pl.pos.snapped(Vector3(0.1, 0.1, 0.1))) if pl != null and is_instance_valid(pl) else "-", pl.state if pl != null and is_instance_valid(pl) else "-", str(pl.is_player) if pl != null and is_instance_valid(pl) else "-", Doors.building_at(pl.pos) if pl != null and is_instance_valid(pl) else -9, zs.size(), str(zs.map(func(z): return [z.state, int(z.hp), snappedf(G.dist2d(z.pos, pl.pos), 0.1), z.zfeed_t > 0.0, z.target == pl, "tgt", (z.target.id if z.target != null and is_instance_valid(z.target) else -1), "pl", pl.id, "melee", snappedf(z.melee_t, 0.1), "lunge", snappedf(z.lunge_t, 0.1), "atk", z.atk_kind, "blocked", G.blocked(z.pos + Vector3(0, 1.0, 0), pl.pos + Vector3(0, 1.0, 0)), "zb", Doors.building_at(z.pos), "dy", snappedf(z.pos.y - pl.pos.y, 0.1), "spare", z.spare] if is_instance_valid(z) and pl != null and is_instance_valid(pl) else "gone"))])
				if pl != null and is_instance_valid(pl) and pl.grab_t > 0.0:
					if not held_seen and pic != "":
						await _snap(pic, "zlesson_held")
					held_seen = true
					wr += 1
					Modes.player_wrench(pl)
			5:
				if ZLesson.t_step > 2.0:
					if pic != "":
						await _snap(pic, "zlesson_6")
					ZLesson.stop()
	if ZLesson.kind == "hive":
		var r0 = Hive.relief_t
		await _wait(4.0)
		print("ZLESSONTEST horde: steps reached %s | packs bought %d, grown %s, pits %d, playing one of the dead %s | relief column %.0f s off, %.0f s later %.0f s off (moving: %s) | %s" % [str(times), Hive.bought_n, str(Hive.grown), Hive.pits.size(), str(G.player != null and is_instance_valid(G.player) and G.player.zombie), r0, 4.0, Hive.relief_t, str(Hive.relief_t < r0), Hive.status()])
		get_tree().quit()
		return
	var ht = Modes.horde_t
	var w0 = Modes.horde_wave
	for i in range(11):
		await _wait(2.0)
		if "--dbg" in G.user_args():
			print("ZLDBG after: horde_t %.1f wave %d left %d dead about %d | sim %.1f" % [Modes.horde_t, Modes.horde_wave, Modes.horde_left, G.soldiers.filter(func(z): return z.zombie and z.state != "dead").size(), G.sim_time])
	print("ZLESSONTEST steps reached: %s | men %d -> %d | boarded %d windows %d doors | the dead took hold of the player: %s, thrown off %d times | lesson over after %.0f s, first wave %.0f s off then | 22 s later: wave %d (was %d), %d of the dead about, %d still to come" % [", ".join(times), men0, G.alive_count(0), Modes.boarded_n, Modes.doors_n, str(held_seen), Modes.p_free, t, ht, Modes.horde_wave, w0, G.soldiers.filter(func(z): return z.zombie and z.state != "dead").size(), Modes.horde_left])
	get_tree().quit()

func _react_test() -> void:
	await _wait(1.0)
	stop_attract()
	G.ui.title.visible = false
	seed(5)
	start_game({"map": "field", "mode": "horde", "size": 10, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(1.5)
	Modes.horde_t = 99999.0
	Modes.auto_board = false
	Modes.auto_buy = false
	var men = G.soldiers.filter(func(s): return s.team == 0 and not s.zombie)
	var c: Vector3 = men[0].pos
	var zs = []
	for i in range(30):
		var z = Modes.spawn_zombie("walker", c.x + 70.0 + (i % 6) * 2.0, c.z - 12.0 + (i / 6) * 5.0)
		zs.append(z)
	var crawl_kills = 0
	var t0 = G.sim_time
	while G.sim_time - t0 < 45.0 and zs.any(func(z): return is_instance_valid(z) and z.state != "dead"):
		await get_tree().physics_frame
		for m in men:
			if m.state != "dead":
				m.hp = maxf(m.hp, 60.0)
	for z in zs:
		if is_instance_valid(z) and z.state == "dead" and z.has_meta("legless"):
			crawl_kills += 1
	var deadn = zs.filter(func(z): return not is_instance_valid(z) or z.state == "dead").size()
	print("REACTTEST shot at: 30 of the dead from 70 m against %d rifles, %.0f s: %d put down | hits that made one flinch %d | legs shot off %d (of which %d were finished off crawling) | put down through the head %d, the body %d, a limb %d" % [men.size(), G.sim_time - t0, deadn, Modes.flinches, Modes.legs_off, crawl_kills, Modes.zdeaths[0], Modes.zdeaths[1], Modes.zdeaths[2]])
	# ---- the grip
	for z in G.soldiers.duplicate():
		if z.zombie and z.state != "dead":
			z.hp = 0.0
			Combat.kill(z, null, false)
	await _wait(1.0)
	G.builder = true
	men = G.soldiers.filter(func(s): return s.team == 0 and not s.zombie and s.state == "alive")
	var use = men.slice(0, 8)
	var p0 = _free_spot(G.world.capture + Vector3(30.0, 0, 30.0))
	for i in range(use.size()):
		var q = Vector3(p0.x + (i % 4) * 5.0, 0, p0.z + (i / 4) * 5.0)
		use[i].move_to(Vector3(q.x, G.world.ground_y(q.x, q.z), q.z))
		use[i].hp = 100.0
	for m in men:
		if not (m in use):
			m.move_to(Vector3(p0.x - 80.0, G.world.ground_y(p0.x - 80.0, p0.z), p0.z))
	for i in range(use.size()):
		Modes.spawn_zombie("walker", use[i].pos.x + 2.2, use[i].pos.z)
	var hurt = 0.0
	t0 = G.sim_time
	while G.sim_time - t0 < 30.0:
		await get_tree().physics_frame
		for m in use:
			if m.state != "dead" and m.hp < 50.0:
				hurt += 100.0 - m.hp
				m.hp = 100.0
	print("REACTTEST grabbed: 8 men who may not shoot, one of the dead each, 30 s: taken hold of %d times | threw it off %d | hauled clear by another man %d | borne to the ground %d | still held at the end %d" % [Modes.grabs, Modes.shoved, Modes.pulled, Modes.dragged, use.filter(func(m): return m.grab_t > 0.0).size()])
	# ---- two together: the same, the men in pairs two and a half metres apart, one of the dead to a pair
	for z in G.soldiers.duplicate():
		if z.zombie and z.state != "dead":
			z.hp = 0.0
			Combat.kill(z, null, false)
	await _wait(1.0)
	var g0 = [Modes.grabs, Modes.shoved, Modes.pulled, Modes.dragged]
	Modes.test_rescue = true
	use = use.filter(func(m): return m.state != "dead")
	for i in range(use.size()):
		var q2 = Vector3(p0.x + (i / 2) * 9.0 + (i % 2) * 2.5, 0, p0.z + 30.0)
		use[i].move_to(Vector3(q2.x, G.world.ground_y(q2.x, q2.z), q2.z))
		use[i].hp = 100.0
	for i in range(use.size() / 2):
		Modes.spawn_zombie("walker", use[i * 2].pos.x, use[i * 2].pos.z + 2.4)
	t0 = G.sim_time
	while G.sim_time - t0 < 30.0:
		await get_tree().physics_frame
		for m in use:
			if m.state != "dead" and m.hp < 50.0:
				m.hp = 100.0
	print("REACTTEST in pairs: %d men two and a half metres apart, one of the dead to a pair, 30 s: taken hold of %d times | threw it off himself %d | hauled clear by the other man %d | borne to the ground %d" % [use.size(), Modes.grabs - g0[0], Modes.shoved - g0[1], Modes.pulled - g0[2], Modes.dragged - g0[3]])
	Modes.test_rescue = false
	# ---- the player in its grip: once wrenching at it three times, once doing nothing
	var pm = use[0]
	pm.is_player = true
	var outc = []
	for trial in range(2):
		for z in G.soldiers.duplicate():
			if z.zombie and z.state != "dead":
				z.hp = 0.0
				Combat.kill(z, null, false)
		await _wait(0.5)
		pm.hp = 100.0
		if pm.state != "alive":
			await _wait(3.0)
		var zz = Modes.spawn_zombie("walker", pm.pos.x, pm.pos.z + 1.2)
		zz.atk_kind = 0
		var ok = false
		for tries in range(40):
			if Modes._grab(zz, pm):
				ok = true
				break
		var hp0 = pm.hp
		var n = 0
		var t1 = G.sim_time
		while pm.grab_t > 0.0 and G.sim_time - t1 < 4.0:
			await get_tree().physics_frame
			Modes.player_grab_tick(pm)
			n += 1
			if trial == 0 and n % 20 == 0:
				Modes.player_wrench(pm)
		outc.append("%s: held %s, free after %.1f s, hurt %.0f, on his feet %s, the thing on its feet %s" % ["wrenching three times" if trial == 0 else "doing nothing", str(ok), G.sim_time - t1, hp0 - pm.hp, str(pm.state == "alive"), str(zz.state == "alive")])
	pm.is_player = false
	print("REACTTEST the player gripped: ", " | ".join(outc))
	# ---- killed by the dead: fed on, and up again
	for z in G.soldiers.duplicate():
		if z.zombie and z.state != "dead":
			z.hp = 0.0
			Combat.kill(z, null, false)
	await _wait(1.0)
	var vic = G.soldiers.filter(func(m): return m.team == 0 and not m.zombie and m.state == "alive").slice(0, 4)
	for i in range(vic.size()):
		var q3 = Vector3(p0.x + i * 10.0, 0, p0.z + 60.0)
		vic[i].move_to(Vector3(q3.x, G.world.ground_y(q3.x, q3.z), q3.z))
		vic[i].hp = 12.0
		Modes.spawn_zombie("walker", q3.x + 2.0, q3.z)
	var f0 = Modes.feeds
	var r0 = Modes.turned_n
	var fed_max = 0
	t0 = G.sim_time
	var dead_at = -1.0
	var first_up = -1.0
	while G.sim_time - t0 < 50.0:
		await get_tree().physics_frame
		fed_max = maxi(fed_max, G.soldiers.filter(func(z): return z.zombie and z.zfeed_t > 0.0).size())
		if dead_at < 0.0 and vic.all(func(m): return not is_instance_valid(m) or m.state == "dead"):
			dead_at = G.sim_time - t0
		if first_up < 0.0 and Modes.turned_n > r0:
			first_up = G.sim_time - t0
	print("REACTTEST killed by the dead: %d men, all dead after %.0f s | one of the dead went down over a man %d times (most at once: %d) | men who got up again: %d, the first %.0f s in | the dead on the field at the end: %d" % [vic.size(), dead_at, Modes.feeds - f0, fed_max, Modes.turned_n - r0, first_up, G.soldiers.filter(func(z): return z.zombie and z.state != "dead").size()])
	# ---- making sure: three bodies that will rise, each with a man who has nothing to shoot at 3.5 m off
	Modes.rising = []
	for z in G.soldiers.duplicate():
		if z.zombie and z.state != "dead":
			z.hp = 0.0
			Combat.kill(z, null, false)
	await _wait(1.0)
	var live = G.soldiers.filter(func(m): return m.team == 0 and not m.zombie and m.state == "alive")
	var pairs3 = mini(3, live.size() / 2)
	var ms0 = Modes.made_sure
	var tn0 = Modes.turned_n
	var guards = []
	var bodies = []
	for i in range(pairs3):
		var q4: Vector3 = _free_spot(Vector3(p0.x + i * 12.0, 0, p0.z + 60.0))
		var v4 = live[i * 2]
		var g4 = live[i * 2 + 1]
		v4.move_to(Vector3(q4.x, G.world.ground_y(q4.x, q4.z), q4.z))
		var q5: Vector3 = _free_spot(q4 + Vector3(3.5, 0, 0))
		g4.move_to(Vector3(q5.x, G.world.ground_y(q5.x, q5.z), q5.z))
		g4.order = {"mode": "move", "point": g4.pos}
		guards.append(g4)
		bodies.append(v4)
	await _wait(0.5)
	for v4 in bodies:
		v4.hp = 0.0
		Combat.kill(v4, null, false)
		v4.set_meta("will_rise", true)
		Modes.rising.append({"s": v4, "t": G.sim_time + 18.0})
	await _wait(6.0)
	var why4 = []
	for i in range(pairs3):
		var g4 = guards[i]
		var b4 = bodies[i]
		if is_instance_valid(g4) and is_instance_valid(b4):
			var hp4: Vector3 = b4.parts[2].global_position
			why4.append("state %s, sees an enemy %s, %.1f m off, dead within 7 m %s, line blocked %s, still to rise %s" % [g4.state, str(g4.vis_t != null), G.dist2d(g4.pos, hp4), str(Modes._zombie_within(g4.pos, 7.0)), str(G.blocked(g4.head_pos(), hp4 + Vector3(0, 0.1, 0))), str(b4.has_meta("will_rise"))])
	await _wait(16.0)
	print("REACTTEST making sure: %d bodies with a man 3.5 m off: shot through the head by him %d, got up %d | six seconds in: %s" % [pairs3, Modes.made_sure - ms0, Modes.turned_n - tn0, " || ".join(why4)])
	# ---- the order: three bitten bodies, the men 25 m off and told to make sure
	Modes.rising = []
	var was_b = G.builder
	G.builder = false          # (the men were held still for the parts before this one)
	for i in range(6):
		spawn_soldier(0, p0.x + i * 2.0, p0.z + 55.0, "rifle")
	await _wait(0.5)
	var live5 = G.soldiers.filter(func(m): return m.team == 0 and not m.zombie and m.state == "alive")
	var nb = mini(2, live5.size() / 3)
	var os0 = Modes.made_sure
	var tn5 = Modes.turned_n
	for i in range(nb):
		var q6: Vector3 = _free_spot(Vector3(p0.x + i * 10.0, 0, p0.z + 30.0))
		var v6 = live5[i]
		v6.move_to(Vector3(q6.x, G.world.ground_y(q6.x, q6.z), q6.z))
	await _wait(0.4)
	for i in range(nb):
		live5[i].hp = 0.0
		Combat.kill(live5[i], null, false)
		Modes._killed_by_dead(live5[i], null, true)
	var k6 = 0
	for m in live5.slice(nb):
		if is_instance_valid(m) and m.state == "alive":
			var q7: Vector3 = _free_spot(Vector3(p0.x + k6 * 2.0, 0, p0.z + 55.0))
			m.move_to(Vector3(q7.x, G.world.ground_y(q7.x, q7.z), q7.z))
			m.order = {"mode": "move", "point": m.pos}
			k6 += 1
	await _wait(1.0)
	var said6 = Modes.make_sure([])
	var marks6 = Modes.rising.filter(func(r): return r.get("mark") != null and is_instance_valid(r["mark"])).size()
	await _wait(24.0)
	if "--dbg" in G.user_args():
		for r in Modes.rising:
			var sm = r.get("man")
			print("ORDERDBG body %s rise in %.0f s | man %s" % [str(r["s"].parts[1].global_position.snapped(Vector3(0.1, 0.1, 0.1))), float(r["t"]) - G.sim_time, ("%s at %s, %.1f m off, order %s, task %s, blocked %s" % [sm.state, str(sm.pos.snapped(Vector3(0.1, 0.1, 0.1))), G.dist2d(sm.pos, r["s"].parts[2].global_position), str(sm.order), str(sm.task), str(G.blocked(sm.head_pos(), r["s"].parts[2].global_position + Vector3(0, 0.1, 0)))]) if sm != null and is_instance_valid(sm) else "none"])
	G.builder = was_b
	print("REACTTEST the order: %d bitten bodies (marked: %d), the men 25 m off | \"%s\" | shot through the head in the next 24 s: %d, got up %d" % [nb, marks6, said6, Modes.made_sure - os0, Modes.turned_n - tn5])
	get_tree().quit()

# --zedwalk: do their feet stay put? Twelve of the dead walk at a man for ten seconds; for each foot, how
# far it moved along the ground while it was on the ground, against how far the body went.
func _zed_walk() -> void:
	var st = await _zed_stage()
	var c: Vector3 = st[0]
	var man = st[1]
	man.move_to(Vector3(c.x + 50.0, G.world.ground_y(c.x + 50.0, c.z), c.z))
	var zs = []
	var kind = _arg("kind", "")
	var far_cam = _arg("far", "0") == "1"
	var camz = 70.0 if far_cam else 8.0
	for i in range(12 if kind == "" else 3):
		var z = Modes.spawn_zombie(("walker" if i < 10 else "runner") if kind == "" else kind, c.x - (i % 4) * (1.6 if kind == "" else 5.0), c.z - 3.0 + (i / 4) * 3.0)
		z.face(PI / 2.0)
		zs.append(z)
	G.pc.free_pos = c + Vector3(8.0, 3.0, camz)
	await _look(c + Vector3(8.0, 3.0, camz), c + Vector3(8.0, 1.0, 0.0))
	await _wait(2.0)
	# every foot's place, every tick; then "on the ground" is within 2.5 cm of the lowest it ever was
	var rec = {}
	for z in zs:
		rec[z.id] = [[], [], []]
	var far = 0
	for n in range(600):
		await get_tree().physics_frame
		G.pc.free_pos = Vector3(zs[0].pos.x, c.y + 3.0, c.z + camz)
		man.hp = 100.0
		for z in zs:
			if z.state != "alive" or z.lunge_t > 0.0 or z.pos.distance_to(man.pos) < 6.0:
				continue
			if n == 300 and z._lod_far():
				far += 1
			var fa: Vector3 = z._J(11)
			var fb: Vector3 = z._J(14)
			rec[z.id][0].append(fa - Vector3(0, G.world.ground_y(fa.x, fa.z), 0))
			rec[z.id][1].append(fb - Vector3(0, G.world.ground_y(fb.x, fb.z), 0))
			rec[z.id][2].append(z.pos)
	var out = []
	for kind2 in (["walker", "runner"] if kind == "" else ["brute"]):
		var slide = 0.0
		var went = 0.0
		var air = 0
		var ticks = 0
		var steps = 0
		for z in zs:
			if z.ztype != kind2:
				continue
			var r = rec[z.id]
			var m = r[2].size()
			if m < 60:
				continue
			var lo = [9.0, 9.0]
			for f in range(2):
				for q in r[f]:
					lo[f] = minf(lo[f], q.y)
			for i in range(1, m):
				var up = 0
				for f in range(2):
					var down = r[f][i].y < lo[f] + 0.025
					var was = r[f][i - 1].y < lo[f] + 0.025
					if down and was:
						slide += Vector2(r[f][i].x - r[f][i - 1].x, r[f][i].z - r[f][i - 1].z).length()
					if down and not was:
						steps += 1
					if not down:
						up += 1
				if up == 2:
					air += 1
				ticks += 1
				went += Vector2(r[2][i].x - r[2][i - 1].x, r[2][i].z - r[2][i - 1].z).length()
		out.append("%ss: went %.1f m at %.2f m/s, feet slid %.1f m while down (%.0f%% of the way), %d footfalls (%.2f m each), both feet up %.1f%% of the time" % [kind2 if kind == "" else kind, went, went * 60.0 / maxf(ticks, 1), slide, 100.0 * slide / maxf(went, 0.01), steps, went / maxf(steps, 1), 100.0 * air / maxf(ticks, 1)])
	print("ZEDWALK ", " | ".join(out), " | only posed (far from the camera): ", far, " of ", zs.size())
	get_tree().quit()

# --navtest: the route grid under the old rule (a cell shut when any part of it is near a wall) and the
# new (when its middle is). For each map: how much open floor inside buildings can't be walked to from
# outside, in how many buildings, and how often men following a path got stuck in the same battle.
func _nav_test() -> void:
	await _wait(0.5)
	var maps = _arg("maps", "town,city,factory,trenches,front,valley,beach,office").split(",")
	var secs = float(_arg("secs", "45"))
	for mp in maps:
		var line = []
		for rule in [false, true]:
			G.nav_mid = rule
			seed(21)
			start_game({"map": mp, "mode": "capture", "size": 14, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
			await _wait(1.0)
			var W = G.world
			# every cell that can be walked to from the first team's start
			var st = W._nearest_free(W.nav_cell(G.soldiers[0].pos.x, G.soldiers[0].pos.z))
			var seen = PackedByteArray()
			seen.resize(W.NW * W.NH)
			var q = [st]
			seen[st.y * W.NW + st.x] = 1
			while not q.is_empty():
				var c: Vector2i = q.pop_back()
				for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var n2: Vector2i = c + dv
					if n2.x < 0 or n2.y < 0 or n2.x >= W.NW or n2.y >= W.NH or seen[n2.y * W.NW + n2.x] == 1 or W.astar.is_point_solid(n2):
						continue
					seen[n2.y * W.NW + n2.x] = 1
					q.append(n2)
			var cut = 0
			var open_in = 0
			var bad_b = 0
			for b in W.buildings:
				if float(b["w"]) > 60.0:
					continue
				var c0 = W.nav_cell(b["x"] - b["w"] / 2.0 + 0.6, b["z"] - b["d"] / 2.0 + 0.6)
				var c1 = W.nav_cell(b["x"] + b["w"] / 2.0 - 0.6, b["z"] + b["d"] / 2.0 - 0.6)
				var mine = 0
				for iz in range(c0.y, c1.y + 1):
					for ix in range(c0.x, c1.x + 1):
						if ix < 0 or iz < 0 or ix >= W.NW or iz >= W.NH or W.astar.is_point_solid(Vector2i(ix, iz)):
							continue
						open_in += 1
						if seen[iz * W.NW + ix] == 0:
							mine += 1
				cut += mine
				if mine >= 4:
					bad_b += 1
			AI.stuck_events = 0
			AI.stuck_hard = 0
			await _wait(secs)
			line.append("%s: %d of %d open cells inside %d buildings can't be reached (%d buildings with a room cut off) | stuck for a second %d times, three times running %d, in %.0f s with %d men" % [
				"new rule" if rule else "old rule", cut, open_in, W.buildings.size(), bad_b, AI.stuck_events, AI.stuck_hard, secs, G.soldiers.size()])
		print("NAVTEST %s | %s" % [mp, " || ".join(line)])
	G.nav_mid = false
	print("NAVTEST done")
	get_tree().quit()

# --brutestage: one brute, one sandbag wall, nobody shooting. Staged to be watched (in a browser too:
# add ?args=--brutestage to the page's address). The brute is put down twenty metres from a sandbag
# wall with one unarmed man standing well behind it; it walks at him, puts its weight through the wall
# and carries on. Then the wall is built again and another brute comes, six times over, so there is
# time to look. What happened each time is printed (BRUTESTAGE lines; in a browser, in the console).
func _brute_stage() -> void:
	await _wait(0.5)
	stop_attract()
	G.ui.title.visible = false
	seed(3)
	start_game({"map": "field", "mode": "horde", "size": 4, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(1.5)
	Modes.horde_t = 99999.0
	Modes.auto_board = false
	var c = G.world.capture
	var wp = _free_spot(c + Vector3(30.0, 0, 30.0))
	# the men are sent well away and told to hold their fire; one stands behind the wall as the bait
	var men = G.soldiers.filter(func(s): return s.team == 0 and s.state == "alive")
	var bait = men[0]
	for m in men:
		m.set_meta("hold_fire", 1)
		m.mag = 0
		m.reserve = 0
		m.grenades = 0
		if m != bait:
			m.move_to(_free_spot(c + Vector3(-70.0, 0, -50.0)))
	G.builder = true                  # (nobody moves: the bait stays where he's put)
	bait.move_to(Vector3(wp.x, G.world.ground_y(wp.x, wp.z + 12.0), wp.z + 12.0))
	var eye = wp + Vector3(9.0, 4.5, 2.0)
	await _look(eye, wp + Vector3(0, 0.8, -1.0))
	for round_i in range(6):
		var st = Build.place("sandbags", 0, wp, Vector3(0, 0, -1), true, false)
		await _wait(1.0)
		var cols0 = st["cols"].filter(func(x): return x.alive).size() if st != null else 0
		var bp = Vector3(wp.x, 0, wp.z - 20.0)
		Soldier.zombie_next = "brute"
		var z = spawn_soldier(1, bp.x, bp.z, "pistol")
		Soldier.zombie_next = ""
		Modes.make_zombie(z, "brute")
		z.target = bait
		var smashed0 = Modes.smashed
		var t_wall = -1.0
		var t_past = -1.0
		for i in range(120):
			await _wait(0.25)
			await _look(eye, wp + Vector3(0, 0.8, -1.0))
			if t_wall < 0.0 and Modes.smashed > smashed0:
				t_wall = (i + 1) * 0.25
			if t_past < 0.0 and z.pos.z > wp.z + 1.5:
				t_past = (i + 1) * 0.25
				break
		print("BRUTESTAGE %d: a sandbag wall of %d pieces, a brute 20 m off | %s | pieces standing after: %d | %s" % [round_i + 1, cols0,
			("it put its weight through the wall %.1f s after setting off" % t_wall) if t_wall >= 0.0 else "the wall was NOT smashed",
			st["cols"].filter(func(x): return x.alive).size() if st != null else 0,
			("past the wall after %.1f s" % t_past) if t_past >= 0.0 else "it did not get past in 30 s (it is %.1f m short)" % (wp.z - z.pos.z)])
		await _wait(1.5)
		z.hp = 0.0
		Combat.kill(z, null, false)
		if st != null:
			for cc in st["cols"]:
				if cc.alive:
					G.world.destroy_col(cc)
		bait.hp = 100.0
		if bait.state != "alive":
			break
		await _wait(1.0)
	print("BRUTESTAGE done")
	if DisplayServer.get_name() == "headless":
		get_tree().quit()

# --fortshot=DIR: the horde chooser with its difficulty row, men boarding up the keep, the keep shut
# with the dead at the planks, and the giant of the tenth wave
func _fort_shot(dir: String) -> void:
	await _wait(1.0)
	G.settings["horde_best"] = {"town": 12, "town/hard": 6, "office": 4}
	G.settings["horde_diff"] = 2
	G.ui.show_menu()
	G.ui._show_horde()
	await _wait(0.6)
	await _snap(dir, "fort_choose")
	G.settings["horde_diff"] = 1
	G.ui.horde_panel.visible = false
	stop_attract()
	G.ui.title.visible = false
	seed(11)
	start_game({"map": "town", "mode": "horde", "size": 12, "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
	await _wait(1.5)
	Modes.horde_t = 9999.0
	var kb = Modes.keep()
	var b = G.world.buildings[kb]
	var kp = Vector3(b["x"], G.world.ground_y(b["x"], b["z"]), b["z"])
	Support.points[0] = 0
	Modes.fall_back()
	for i in range(50):
		await _wait(0.5)
		if Modes.all_in():
			break
	Support.points[0] = 30
	G.ui.tab = "armoury"
	G.ui._render_tools()
	var eye = kp + Vector3(9.0, 7.5, -11.0)
	G.pc.free_pos = eye
	await _look(eye, kp + Vector3(0, 1.2, 0))
	await _wait(2.6)
	await _snap(dir, "fort_boarding")
	for i in range(30):
		await _wait(0.5)
		if Modes.sealed(kb):
			break
	await _wait(1.0)
	Modes.auto_board = false
	for i in range(10):
		var a = -0.6 + 1.2 * i / 9.0
		var q = _free_spot(kp + Vector3(sin(a) * 4.0, 0, -(b["d"] * 0.5 + 2.5 + (i % 3) * 0.8)))
		Soldier.zombie_next = ["walker", "walker", "runner", "armored"][i % 4]
		var z = spawn_soldier(1, q.x, q.z, "pistol")
		Modes.make_zombie(z, Soldier.zombie_next)
		Soldier.zombie_next = ""
		z.hp = 3000.0
	await _wait(5.0)
	await _snap(dir, "fort_shut")
	# the giant
	for z in G.soldiers.duplicate():
		if z.zombie and z.state != "dead":
			z.hp = 0.0
			Combat.kill(z, null, false)
	G.builder = true
	var gp = _free_spot(kp + Vector3(2.0, 0, -(b["d"] * 0.5 + 9.0)))
	var kinds = ["brute", "boss", "walker"]
	for i in range(3):
		Soldier.zombie_next = "brute" if kinds[i] == "boss" else kinds[i]
		var z2 = spawn_soldier(1, gp.x + (i - 1) * 1.6, gp.z, "pistol")
		Soldier.zombie_next = ""
		Modes.make_zombie(z2, kinds[i])
		z2.face(0.0)
	G.ui.dock.visible = false
	await _wait(0.4)
	var eye2 = Vector3(gp.x + 0.6, gp.y + 1.3, gp.z + 3.4)
	G.pc.free_pos = eye2
	await _look(eye2, gp + Vector3(0, 1.0, 0.4))
	await _wait(0.2)
	await _snap(dir, "fort_giant")
	get_tree().quit()

# --campsave: a campaign battle saved part-way and carried on. A company in reserve and the commander on
# the field; two roster men fall before the save and the reserve comes up; after loading, every man has
# his place in the campaign again, the reserve isn't sent twice, and the dead of before the save are
# still counted when the battle ends.
func _camp_save_test() -> void:
	await _wait(0.5)
	seed(4)
	var out = []
	Campaign.new_campaign()
	var a0 = Campaign.army_at(0, 0)
	var a1 = Campaign.army_at(1, 0)
	Campaign.move(a0, 1)
	a1["moved"] = false
	a0["moved"] = false
	var top = Campaign.army_at(1, 0)
	var other = a0 if top == a1 else a1
	Campaign.move(top, 3)
	var men0 = top["men"].size()
	var res0 = other["men"].size()
	Campaign.start_battle("command")
	await _wait(4.0)
	Prep.finish()
	for r in Campaign.reserves:
		if r["team"] == 0:
			r["at"] = G.sim_time + 1.0
	await _wait(3.0)
	# two of the roster and one of the reserve fall before the save
	var ro = G.soldiers.filter(func(x): return x.team == 0 and x.state == "alive" and x.has_meta("roster"))
	var names = []
	for k in range(mini(2, ro.size())):
		names.append(ro[k].sname)
		ro[k].hp = 0.0
		Combat.kill(ro[k], null, false)
	var rs = G.soldiers.filter(func(x): return x.team == 0 and x.state == "alive" and x.has_meta("reserve"))
	if not rs.is_empty():
		rs[0].hp = 0.0
		Combat.kill(rs[0], null, false)
	await _wait(1.0)
	var count = func() -> Array:
		var a = [0, 0, 0, 0, 0]
		for x in G.soldiers:
			if x.state == "dead":
				continue
			if x.team == 0:
				a[0] += 1
				if x.has_meta("roster"):
					a[1] += 1
				if x.has_meta("reserve"):
					a[2] += 1
				if x.has_meta("co"):
					a[3] += 1
			else:
				a[4] += 1
		return a
	# three of the roster are riding in a lorry that is on a run of its own (so the lorry isn't kept)
	var riders = G.soldiers.filter(func(x): return x.team == 0 and x.state == "alive" and x.has_meta("roster") and x.vehicle == null).slice(0, 3)
	var lorry = null
	if riders.size() == 3:
		var lp: Vector3 = _free_spot(riders[0].pos + Vector3(6, 0, 0))
		lorry = spawn_vehicle("truck", 0, lp, 0.0, false)
		for k in range(3):
			riders[k].mount(lorry, 1 + k)
		lorry.mission = {"kind": "test"}
	var c_before: Array = count.call()
	var t_run = G.sim_time - Campaign.t_start
	var pend = Campaign.reserves.filter(func(r): return not r["done"]).size()
	out.append("before the save: ours %d (roster %d, reserve %d, commander %d), theirs %d | fallen so far %d | reserves still to come %d | %.0f s in | ruins %d" % [c_before[0], c_before[1], c_before[2], c_before[3], c_before[4],
		Campaign.fallen_log.size(), pend, t_run, G.world.static_cols.filter(func(c): return not c.alive and c.dest).size()])
	out.append("save: " + Scenario.save_battle() + (" | with %d men riding in a lorry on a run" % G.soldiers.filter(func(x): return x.vehicle == lorry and lorry != null).size()))
	if lorry != null:
		lorry.mission = null
	out.append("offered on the campaign screen: %s | on the title: '%s'" % [str(Scenario.campaign_save_ok()), Scenario.save_text(true)])
	# away to the title, then back
	quit_to_title()
	await _wait(1.0)
	out.append("at the title: campaign battle active %s, difficulty setting back to '%s'" % [str(Campaign.active), str(G.settings.get("difficulty"))])
	out.append("load: " + Scenario.load_battle(true))
	await _wait(0.2)
	var c_after: Array = count.call()
	out.append("after loading:   ours %d (roster %d, reserve %d, commander %d), theirs %d | fallen so far %d | reserves still to come %d | %.0f s in | ruins %d | campaign battle active %s, region %d" % [c_after[0], c_after[1], c_after[2], c_after[3], c_after[4],
		Campaign.fallen_log.size(), Campaign.reserves.filter(func(r): return not r["done"]).size(), G.sim_time - Campaign.t_start, G.world.static_cols.filter(func(c): return not c.alive and c.dest).size(), str(Campaign.active), Campaign.current])
	out.append("same men: %s" % str(c_before == c_after))
	await _wait(6.0)
	var c_later: Array = count.call()
	out.append("six seconds on: reserve men on the field %d (not sent a second time: %s)" % [c_later[2], str(c_later[2] <= c_after[2])])
	# six reinforcements come up, and five more of the roster fall: the company is made up again from
	# the reinforcements who lived
	for k in range(6):
		base_spawn(0)
	await _wait(0.5)
	var ro2 = G.soldiers.filter(func(x): return x.team == 0 and x.state == "alive" and x.has_meta("roster"))
	for k in range(mini(5, ro2.size())):
		ro2[k].hp = 0.0
		Combat.kill(ro2[k], null, false)
	# two of the reinforcements are riding in the back of a jeep when it ends: they still count
	var foot = G.soldiers.filter(func(x): return x.team == 0 and x.state == "alive" and x.vehicle == null and not x.has_meta("roster") and not x.has_meta("reserve") and not x.has_meta("co"))
	var jeep = spawn_vehicle("jeep", 0, _free_spot(G.world.rally_point(0) + Vector3(5, 0, 5)), 0.0, false)
	var in_back = 0
	for k in range(mini(2, foot.size())):
		for seat in range(1, jeep.seats.size()):
			if jeep.seats[seat] == null:
				foot[k].mount(jeep, seat)
				in_back += 1
				break
	var c_end: Array = count.call()
	out.append("riding in the back of a jeep at the end: %d" % in_back)
	out.append("before the end: ours %d (roster %d, reserve %d, commander %d), not of the roster or reserve %d | fallen so far %d" % [c_end[0], c_end[1], c_end[2], c_end[3], c_end[0] - c_end[1] - c_end[2] - c_end[3], Campaign.fallen_log.size()])
	# the battle is won: the two who fell before the save are still dead
	for x in G.soldiers:
		if x.team == 1 and x.state != "dead":
			x.hp = 0.0
			Combat.kill(x, null, false)
	await _wait(1.0)
	end_game(0)
	await _wait(3.5)
	# (a recruit who happens to be given a dead man's name doesn't count: he has no battles behind him)
	var still = top["men"].filter(func(m): return int(m["battles"]) > 0 and names.any(func(nm): return nm.ends_with(str(m["name"])))).size()
	out.append("the two who fell first: %s | the roll now: %s" % [str(names), str(top["men"].map(func(m): return "%s(%d)" % [m["name"], int(m["battles"])]))])
	out.append("after the battle: company %d -> %d men (the two who fell before the save still on the roll: %d) | reserve company %d -> %d | saved battle still offered: %s" % [men0, top["men"].size(), still, res0, other["men"].size(), str(Scenario.campaign_save_ok())])
	for l in Campaign.data["log"].slice(0, 5):
		out.append("   log: " + str(l).substr(0, 120))
	# a stale save: a new campaign battle saved, then settled on paper
	var lines = Campaign.end_turn()
	for l in out:
		print("CAMPSAVE ", l)
	get_tree().quit()

# --forttest: the survivors board up the house they hold by themselves (windows, then doors once all
# are in), the dead tear the boards down to get in, men who join a shut house are found inside it, a
# rebuilt house gets its roof back, the giant of the tenth wave, the three difficulties, a bloater's
# burst, and what a save keeps of all that.
# --bugtest [--pic=DIR]: a battle, a deliberate script error (the red counter should come up), F8, a
# note, Save; then the file is opened again and what's in it printed.
func _bug_test() -> void:
	await _wait(0.5)
	stop_attract()
	G.ui.title.visible = false
	start_game({"map": "town", "mode": "horde", "size": 8, "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
	await _wait(8.0)
	var e0 = BugBox.script_err_n
	_bug_test_error()
	await _wait(0.5)
	print("BUGTEST script errors caught: %d (was %d) | the red counter showing: %s, saying '%s'" % [BugBox.script_err_n, e0, str(G.ui.bug.light.visible), G.ui.bug.light.text])
	var pic = _arg("pic", "")
	if pic != "":
		await _snap(pic, "bug_light")
	G.ui.bug.open()
	await _wait(0.3)
	G.ui.bug.note_edit.text = "test: the dead walked through the wall of the keep"
	if pic != "":
		await _snap(pic, "bug_box")
	G.ui.bug.save()
	await _wait(0.5)
	print("BUGTEST status: %s" % G.ui.bug.status.text)
	var path = G.ui.bug.status.text.get_slice("Saved as ", 1).get_slice(".zip", 0) + ".zip"
	var zr = ZIPReader.new()
	if zr.open(path) == OK:
		for f in zr.get_files():
			var b = zr.read_file(f)
			print("BUGTEST in the file: %s, %d bytes" % [f, b.size()])
			if f == "report.txt":
				var txt = b.get_string_from_utf8()
				var ls = txt.split("\n")
				for l in ls.slice(0, 22):
					print("   | " + l.substr(0, 200))
				print("   | ... (%d lines) ... last lines:" % ls.size())
				for l in ls.slice(maxi(0, ls.size() - 6)):
					print("   | " + l.substr(0, 200))
			if f == "battle.save":
				var d = bytes_to_var(b)
				print("BUGTEST the battle in it: map %s, %d men, loads as a battle: %s" % [str(d.get("map")), d["men"].size(), str(d.get("battle", false))])
		zr.close()
	else:
		print("BUGTEST the file couldn't be opened: ", path)
	print("BUGTEST done")
	get_tree().quit()

func _bug_test_error() -> void:
	var a = []
	var b = a[3]
	print(b)

# --monkey [--mins=4] [--seed=1] [--quiet]: a monkey at the controls. It starts battles of every kind (and
# the lessons, the hive, the map editor, the menus), and for a minute or so in each it does whatever comes
# to hand, two to five things a second: clicks a random button it can see, presses a random key the game
# uses, clicks or right-clicks or drags somewhere on the screen, rolls the mouse wheel, picks from a list.
# Every action goes in the black box, so each error it finds comes with the last things it did before it.
# The last line is "MONKEY RESULT: PASS" or "FAIL" (any script error, 50 or more engine errors, or anyone
# with no proper position or under the ground), and the game quits with code 1 on a fail.
const MONKEY_STARTS = [
	["battle", "town", "capture"], ["battle", "city", "destroy"], ["battle", "field", "sandbox"],
	["battle", "valley", "commander"], ["battle", "forest", "capture"], ["battle", "river", "capture"],
	["horde", "town", ""], ["horde", "office", ""], ["horde", "factory", ""], ["horde", "city", ""],
	["hive", "town", "attack"], ["hive", "office", "attack"], ["hive", "office", "defend"], ["hive", "city", "attack"],
	["lesson", "town", ""], ["lesson", "office", ""], ["lesson", "hive", ""],
	["menus", "", ""], ["editor", "", ""],
]
var monkey_n = 0

func _monkey_test() -> void:
	await _wait(0.5)
	var rng = RandomNumberGenerator.new()
	rng.seed = int(_arg("seed", "1"))
	seed(rng.seed)
	var mins = float(_arg("mins", "4"))
	var quiet = "--quiet" in G.user_args()
	var t_end = Time.get_ticks_msec() + int(mins * 60000.0)
	var e_start = BugBox.script_err_n
	var ee_start = BugBox.err_n
	var fatal = {}
	var found = {}
	var err_where = []
	var err_keys = {}
	var starts = 0
	while Time.get_ticks_msec() < t_end:
		var st = MONKEY_STARTS[rng.randi() % MONKEY_STARTS.size()]
		starts += 1
		var e0 = BugBox.err_n
		BugBox.note("monkey", "-- start: %s" % str(st))
		_monkey_start(st, rng)
		await _wait(1.0)
		Watch.reset()
		var secs = rng.randf_range(30.0, 75.0)
		var t = 0.0
		while t < secs and Time.get_ticks_msec() < t_end:
			var dt = rng.randf_range(0.2, 0.5)
			await _wait(dt)
			t += dt
			_monkey_act(rng)
			# (only the first time each different error turns up)
			var new_err = BugBox.err_n > e0 and not BugBox.errors.is_empty() and not err_keys.has(str(BugBox.errors[mini(BugBox.errors.size() - 1, e0)][1]).get_slice(" <- ", 0))
			if BugBox.err_n > e0 and not new_err:
				e0 = BugBox.err_n
			if new_err and err_where.size() < 12:
				err_keys[str(BugBox.errors[mini(BugBox.errors.size() - 1, e0)][1]).get_slice(" <- ", 0)] = true
				# (an error: what it was, and the last few things the monkey did before it)
				var last = []
				for l in BugBox.lines:
					if str(l[1]) == "monkey" or str(l[1]) == "card" or str(l[1]) == "order":
						last.append(str(l[2]))
				err_where.append([str(st), BugBox.errors[mini(BugBox.errors.size() - 1, e0)][1] if not BugBox.errors.is_empty() else "?", last.slice(maxi(0, last.size() - 6))])
				e0 = BugBox.err_n
		for k in Watch.counts:
			found[k] = int(found.get(k, 0)) + int(Watch.counts[k])
			if k in Watch.FATAL:
				fatal[k] = int(fatal.get(k, 0)) + int(Watch.counts[k])
		if not quiet:
			print("MONKEY %-30s %3.0f s, %d actions so far | errors %d | watchdogs: %s" % [str(st), t, monkey_n, BugBox.script_err_n - e_start, Watch.summary()])
		# out to the title screen again, sometimes by the menu and sometimes straight
		if G.started:
			if Hive.on != "":
				Hive.stop()
			if ZLesson.on:
				ZLesson.stop(false)
			quit_to_title()
		await _wait(0.5)
	var errs = BugBox.script_err_n - e_start
	# the errors, each different one once
	var seen = {}
	for e in BugBox.errors:
		var key = str(e[1]).get_slice(" <- ", 0)
		if not seen.has(key):
			seen[key] = 0
		seen[key] += 1
	for k in seen:
		print("MONKEY error x%d: %s" % [seen[k], k.substr(0, 300)])
	for w in err_where:
		print("MONKEY   in %s: %s" % [w[0], str(w[1]).substr(0, 600)])
		print("MONKEY      after: %s" % " ; ".join(w[2]))
	var fl = []
	for k in found:
		fl.append("%s %d" % [k, found[k]])
	print("MONKEY totals: %d starts, %d actions, %d script errors, %d errors in all (%d different) | watchdogs: %s" % [starts, monkey_n, errs, BugBox.err_n - ee_start, seen.size(), ", ".join(fl) if not fl.is_empty() else "nothing"])
	var bad = []
	if errs > 0:
		bad.append("%d script errors" % errs)
	# (an engine error repeated every frame is a bug as much as a script error; one or two odd ones aren't
	# counted, as the engine has a few of its own on a headless machine)
	if BugBox.err_n - ee_start - errs >= 50:
		bad.append("%d engine errors" % (BugBox.err_n - ee_start - errs))
	for k in fatal:
		bad.append("%s %d" % [k, fatal[k]])
	print("MONKEY speech: %s" % str(G.audio.speech.stats))
	print("MONKEY RESULT: %s" % ("PASS" if bad.is_empty() else "FAIL: " + ", ".join(bad)))
	get_tree().quit(0 if bad.is_empty() else 1)

func _monkey_start(st: Array, rng: RandomNumberGenerator) -> void:
	stop_attract()
	G.ui.title.visible = false
	match st[0]:
		"battle":
			start_game({"map": st[1], "mode": st[2], "size": rng.randi_range(8, 30), "limit": 99999, "reinforce": rng.randf() < 0.5, "armor": ["none", "light", "heavy"][rng.randi() % 3], "teams": 2})
		"horde":
			G.settings["horde_diff"] = rng.randi() % 3
			start_game({"map": st[1], "mode": "horde", "size": rng.randi_range(6, 14), "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
		"hive":
			Hive.start(st[2], st[1])
		"lesson":
			ZLesson.start(st[1])
		"menus":
			G.ui.title.visible = true
			start_attract()
		"editor":
			G.ui.title.visible = true
			for b in G.ui.title.find_children("*", "Button", true, false):
				if b.is_visible_in_tree() and str(b.text).contains("Map editor"):
					b.pressed.emit()
					break

func _monkey_act(rng: RandomNumberGenerator) -> void:
	monkey_n += 1
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var r = rng.randf()
	if r < 0.35:
		# a button it can see
		var bs = []
		for b in get_tree().root.find_children("*", "BaseButton", true, false):
			if not b.is_visible_in_tree() or b.disabled:
				continue
			var tx = str(b.get("text")) if b.get("text") != null else ""
			# (not the ones that end the game or leave the computer, and not the bug report)
			if tx.contains("Quit game") or tx.contains("Exit") or tx.contains("Save the report") or tx.contains("bug report") or tx.contains("http") or tx.contains("Website"):
				continue
			var gr: Rect2 = b.get_global_rect()
			if gr.size.x < 2 or not Rect2(Vector2.ZERO, vs).encloses(gr.grow(-1.0)):
				continue
			bs.append(b)
		if bs.is_empty():
			return
		var b2 = bs[rng.randi() % bs.size()]
		var at = b2.get_global_rect().get_center()
		BugBox.note("monkey", "clicked the button '%s' (%s) at (%.0f, %.0f)" % [str(b2.get("text")).replace("\n", " ").substr(0, 40) if b2.get("text") != null else "", b2.name, at.x, at.y])
		if b2 is OptionButton and b2.item_count > 0:
			b2.select(rng.randi() % b2.item_count)
			b2.item_selected.emit(b2.selected)
		else:
			_monkey_click(at, MOUSE_BUTTON_LEFT)
	elif r < 0.6:
		# a key the game uses
		var a = Keys.ACTIONS[rng.randi() % Keys.ACTIONS.size()]
		var kc: int = a[2]
		if kc == KEY_F8 or kc == KEY_ESCAPE and rng.randf() < 0.7:
			return
		BugBox.note("monkey", "pressed %s (%s)" % [OS.get_keycode_string(kc), a[1]])
		var ev = InputEventKey.new()
		ev.keycode = kc
		ev.physical_keycode = kc
		ev.pressed = true
		Input.parse_input_event(ev)
		var ev2 = ev.duplicate()
		ev2.pressed = false
		Input.parse_input_event(ev2)
	elif r < 0.85:
		var p = Vector2(rng.randf_range(0.02, 0.98) * vs.x, rng.randf_range(0.02, 0.98) * vs.y)
		var btn = MOUSE_BUTTON_LEFT if rng.randf() < 0.5 else MOUSE_BUTTON_RIGHT
		BugBox.note("monkey", "%s-clicked the screen at (%.0f, %.0f)" % ["left" if btn == MOUSE_BUTTON_LEFT else "right", p.x, p.y])
		_monkey_click(p, btn)
	elif r < 0.93:
		# a drag (a box round some men, or the camera)
		var p0 = Vector2(rng.randf_range(0.1, 0.9) * vs.x, rng.randf_range(0.1, 0.9) * vs.y)
		var p1 = p0 + Vector2(rng.randf_range(-200, 200), rng.randf_range(-150, 150))
		BugBox.note("monkey", "dragged from (%.0f, %.0f) to (%.0f, %.0f)" % [p0.x, p0.y, p1.x, p1.y])
		var dn = InputEventMouseButton.new()
		dn.button_index = MOUSE_BUTTON_LEFT
		dn.position = p0
		dn.global_position = p0
		dn.pressed = true
		Input.parse_input_event(dn)
		var mv = InputEventMouseMotion.new()
		mv.position = p1
		mv.global_position = p1
		mv.relative = p1 - p0
		mv.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(mv)
		var up = dn.duplicate()
		up.position = p1
		up.global_position = p1
		up.pressed = false
		Input.parse_input_event(up)
	else:
		var p = Vector2(rng.randf_range(0.1, 0.9) * vs.x, rng.randf_range(0.1, 0.9) * vs.y)
		var wb = MOUSE_BUTTON_WHEEL_UP if rng.randf() < 0.5 else MOUSE_BUTTON_WHEEL_DOWN
		BugBox.note("monkey", "rolled the wheel %s at (%.0f, %.0f)" % ["up" if wb == MOUSE_BUTTON_WHEEL_UP else "down", p.x, p.y])
		for i in range(rng.randi_range(1, 4)):
			_monkey_click(p, wb)

func _monkey_click(p: Vector2, btn: int) -> void:
	var mv = InputEventMouseMotion.new()
	mv.position = p
	mv.global_position = p
	Input.parse_input_event(mv)
	var dn = InputEventMouseButton.new()
	dn.button_index = btn
	dn.position = p
	dn.global_position = p
	dn.pressed = true
	Input.parse_input_event(dn)
	var up = dn.duplicate()
	up.pressed = false
	Input.parse_input_event(up)

# --soak [--secs=100] [--only=N]: a run of short battles across the maps and modes, nobody giving orders,
# with the watchdogs on. Each prints what it found; the last line is "SOAK RESULT: PASS" or "FAIL"
# (and the game quits with code 1 on a fail). It fails on any error in the game's scripts, and on any
# man or one of the dead with no proper position or under the ground. The build isn't published when
# it fails.
const SOAK = [
	["town", "capture", 30, "armor light, trucks"],
	["city", "capture", 30, "armor heavy"],
	["field", "destroy", 24, ""],
	["forest", "sandbox", 24, ""],
	["town", "horde", 10, "horde"],
	["office", "horde", 10, "horde"],
	["factory", "horde", 10, "horde"],
	["town", "hive", 0, "attack"],
	["office", "hive", 0, "defend"],
	["valley", "commander", 20, ""],
]

func _soak_test() -> void:
	await _wait(0.5)
	stop_attract()
	G.ui.title.visible = false
	var secs = float(_arg("secs", "100"))
	var only = int(_arg("only", "-1"))
	var fails = []
	var tot = {}
	var e_all0 = BugBox.script_err_n
	for i in range(SOAK.size()):
		if only >= 0 and i != only:
			continue
		var sk = SOAK[i]
		seed(1000 + i)
		var e0 = BugBox.script_err_n
		var t0 = Time.get_ticks_msec()
		if sk[1] == "hive":
			Hive.start(sk[3], sk[0])
			await _wait(1.0)
			Hive.hunt()
		else:
			G.settings["horde_diff"] = 1
			var o = {"map": sk[0], "mode": sk[1], "size": sk[2], "limit": 99999, "reinforce": true, "armor": "heavy" if sk[3].contains("heavy") else ("light" if sk[3].contains("light") else "none"), "teams": 2}
			if sk[3].contains("trucks"):
				o["reinf_mode"] = "truck"
			start_game(o)
		Watch.reset()
		var t = 0.0
		var alive_min = 9999
		while t < secs and G.started and not G.over:
			await _wait(5.0)
			t += 5.0
			if sk[1] == "hive" and int(t) % 30 == 0:
				Hive.hunt()
				for k in ["walker", "runner", "walker", "crawler"]:
					if Hive.can(k):
						Hive.buy(k)
			alive_min = mini(alive_min, G.soldiers.filter(func(m): return not m.zombie and m.state == "alive").size())
		var errs = BugBox.script_err_n - e0
		for k in Watch.counts:
			tot[k] = int(tot.get(k, 0)) + int(Watch.counts[k])
		var bad = []
		if errs > 0:
			bad.append("%d script errors" % errs)
		for k in Watch.FATAL:
			if int(Watch.counts.get(k, 0)) > 0:
				bad.append("%s %d" % [k, int(Watch.counts[k])])
		print("SOAK %-7s %-9s %3.0f s of battle in %4.0f s%s | watchdogs: %s%s" % [sk[0], sk[1] if sk[1] != "hive" else "hive " + sk[3], t, (Time.get_ticks_msec() - t0) / 1000.0, " (it ended)" if G.over else "", Watch.summary(), (" | FAIL: " + ", ".join(bad)) if not bad.is_empty() else ""])
		for k in Watch.examples:
			for e in Watch.examples[k].slice(0, 2):
				print("     %s: %s" % [k, e])
		if errs > 0:
			for e in BugBox.errors.slice(maxi(0, BugBox.errors.size() - mini(errs, 5))):
				print("     %s" % str(e[1]))
		if not bad.is_empty():
			fails.append("%s %s: %s" % [sk[0], sk[1], ", ".join(bad)])
		if Hive.on != "":
			Hive.stop()
	var tl = []
	for k in Watch.KINDS:
		if int(tot.get(k, 0)) > 0:
			tl.append("%s %d" % [k, int(tot[k])])
	print("SOAK totals: script errors %d | watchdogs: %s" % [BugBox.script_err_n - e_all0, ", ".join(tl) if not tl.is_empty() else "nothing"])
	print("SOAK RESULT: %s" % ("PASS" if fails.is_empty() else "FAIL: " + " | ".join(fails)))
	get_tree().quit(0 if fails.is_empty() else 1)

# --bartest [--n=14] [--kind=walker] [--nobar] [--pic=DIR] [--diff=2]: the Ministry, ten men sent up to the first
# floor; once they're up, a pack of the dead is put at the foot of the stairs. Do the stairs get barred,
# how long does it hold, and how many men are left a minute and a half later?
func _bar_test() -> void:
	await _wait(0.5)
	stop_attract()
	G.ui.title.visible = false
	seed(int(_arg("seed", "3")))
	G.settings["horde_diff"] = int(_arg("diff", "2"))
	start_game({"map": "office", "mode": "horde", "size": 10, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(1.5)
	Modes.horde_t = 99999.0
	Modes.auto_board = false
	Modes.auto_buy = false
	if "--probe" in G.user_args():
		for i in range(Levels.stairs.size()):
			var st = Levels.stairs[i]
			var sp = Modes._bar_spot(st)
			var front: Vector3 = sp["p"] - sp["d"] * 0.9 + Vector3(0, 1.2, 0)
			var seen = 0
			var tried = 0
			var best = []
			for t in range(400):
				var q = Levels.spot_on(int(st["k"]) + 1, st["b"], 14.0)
				tried += 1
				if not G.blocked(q + Vector3(0, 1.45, 0), front):
					seen += 1
					if best.size() < 4:
						best.append("(%.1f,%.1f) %.1f m" % [q.x, q.z, G.dist2d(q, sp["p"])])
			print("PROBE flight %d (k %d) head %s top step %s dir %s: spots within 14 m that see the top step %d of %d %s" % [i, st["k"], str(st["b"]), str(sp["p"]), str(sp["d"]), seen, tried, str(best)])
		get_tree().quit()
		return
	var men = G.soldiers.filter(func(m): return m.team == 0 and not m.zombie and m.state == "alive")
	print("BARTEST %d men | %s" % [men.size(), Modes._fall_back_floor(1)])
	var t_up = -1.0
	for i in range(120):
		await _wait(0.5)
		if not Modes.bars.is_empty() and t_up < 0.0:
			t_up = (i + 1) * 0.5
		var all_up = men.filter(func(m): return is_instance_valid(m) and m.state == "alive" and Levels.storey_of(m.pos) < 1).is_empty()
		if Modes.bar_wait.is_empty() and all_up and i > 10:
			break
	var on1 = men.filter(func(m): return is_instance_valid(m) and m.state == "alive" and Levels.storey_of(m.pos) >= 1).size()
	print("BARTEST barricades up: %d of %d flights after %s | men on the first floor %d" % [Modes.bars.size(), Levels.stairs.filter(func(st): return int(st["k"]) == 0).size(), ("%.1f s" % t_up) if t_up >= 0.0 else "never", on1])
	var pic = _arg("pic", "")
	var n = int(_arg("n", "14"))
	var made = []
	for st in Levels.stairs:
		if int(st["k"]) != 0:
			continue
		for j in range(n / 2):
			var p = Levels.spot_on(0, st["a"], 4.0)
			var z = Modes.spawn_zombie(_arg("kind", "walker"), p.x, p.z)
			if z != null:
				made.append(z)
	var hp0 = {}
	for c in Modes.bars.values():
		hp0[c] = c.hp
	var first_through = -1.0
	for i in range(180):
		await _wait(0.5)
		if first_through < 0.0:
			for z in made:
				if is_instance_valid(z) and z.state != "dead" and Levels.storey_of(z.pos) >= 1:
					first_through = (i + 1) * 0.5
					break
		if i == 20 and pic != "":
			var bc = Modes.bars.values()[0] if not Modes.bars.is_empty() else null
			var at: Vector3 = ((bc.lo + bc.hi) * 0.5) if bc != null else Levels.stairs[0]["b"]
			Levels.view = 1
			var eye = at + Vector3(4.0, 7.0, 5.0)
			G.pc.free_pos = eye
			await _look(eye, at)
			await _wait(0.6)
			await _snap(pic, "stairbar")
		if i % 20 == 19:
			var alive = men.filter(func(m): return is_instance_valid(m) and m.state == "alive").size()
			var dead_up = made.filter(func(z): return is_instance_valid(z) and z.state != "dead").size()
			var bh = []
			for c in Modes.bars.values():
				bh.append("%d%%" % int(100.0 * maxf(c.hp, 0.0) / float(hp0.get(c, 3000.0))) if c.alive else "down")
			var near_bar = 0
			for z in made:
				if is_instance_valid(z) and z.state != "dead":
					for c in Modes.bars.values():
						if G.dist2d(z.pos, (c.lo + c.hi) * 0.5) < 2.5 and absf(z.pos.y - c.lo.y) < 2.5:
							near_bar += 1
							break
			if "--dbg" in G.user_args():
				for z in made:
					if is_instance_valid(z) and z.state != "dead":
						for c in Modes.bars.values():
							var cc = (c.lo + c.hi) * 0.5
							if G.dist2d(z.pos, cc) < 2.5 and absf(z.pos.y - c.lo.y) < 2.5:
								print("   BARTEST z%d at %.1f m from bar (y %.2f, bar %.2f-%.2f) | route %s | target y %.2f d %.1f | tear_t %.1f now %.1f | move_target %s | vault %s" % [z.id, G.dist2d(z.pos, cc), z.pos.y, c.lo.y, c.hi.y, ("i=%d/%d nav=%s" % [z.route["i"], z.route["pts"].size(), str(z.route["nav"])]) if z.route != null else "none", z.target.pos.y if z.target != null and is_instance_valid(z.target) else -1.0, G.dist2d(z.pos, z.target.pos) if z.target != null and is_instance_valid(z.target) else -1.0, float(z.get_meta("tear_t", 0.0)), G.sim_time, str(z.move_target), str(z.vault != null)])
								break
			if "--dbg2" in G.user_args():
				for m in men:
					if not is_instance_valid(m) or m.state != "alive":
						continue
					var nz = null
					var nd = 1e9
					for z in made:
						if is_instance_valid(z) and z.state != "dead" and m.pos.distance_to(z.pos) < nd:
							nd = m.pos.distance_to(z.pos)
							nz = z
					if nz == null:
						continue
					var gtxt = "none"
					if m.order != null:
						gtxt = str(m.order.get("tag", ""))
						if m.order.has("guard"):
							var gsp = Modes._bar_spot(Levels.stairs[int(m.order["guard"])])
							var gfr: Vector3 = gsp["p"] - gsp["d"] * 0.9 + Vector3(0, 1.2, 0)
							gtxt += " guard %d, %.1f m from his spot, sees the top step %s" % [int(m.order["guard"]), G.dist2d(m.pos, m.order["point"]), str(not G.blocked(m.pos + Vector3(0, 1.45, 0), gfr))]
							gtxt += " | fired %.1f s ago, ammo %d/%d, state %s task %s ready %s" % [G.sim_time - m.fired_t, m.mag, m.reserve, str(m.state), str(m.task), str(m.ready_)]
						print("   BARTEST man %d y %.2f at %.1f m from the nearest of the dead (y %.2f): clear line %s | his target %s | order %s" % [m.id, m.pos.y, nd, nz.pos.y, str(not G.blocked(m.pos + Vector3(0, 1.45, 0), nz.chest())), str(m.target.id) if m.target != null and is_instance_valid(m.target) else "none", gtxt])
			print("BARTEST       %d of the dead at a barricade, %d on the ground floor, %d upstairs" % [near_bar, made.filter(func(z): return is_instance_valid(z) and z.state != "dead" and Levels.storey_of(z.pos) == 0).size(), made.filter(func(z): return is_instance_valid(z) and z.state != "dead" and Levels.storey_of(z.pos) >= 1).size()])
			print("BARTEST %3.0f s: men on their feet %d | the dead still up %d of %d | barricades %s | first one through %s" % [(i + 1) * 0.5, alive, dead_up, made.size(), str(bh), ("%.0f s" % first_through) if first_through >= 0.0 else "none yet"])
	print("BARTEST done")
	get_tree().quit()

# --keeptest [--map=town] [--size=16] [--seed=11] [--pic=DIR]: call everyone to the keep and see where they
# end up: how many in each house, how close together, how many at a window looking out.
func _keep_test() -> void:
	await _wait(0.5)
	stop_attract()
	G.ui.title.visible = false
	var pic = _arg("pic", "")
	for size in _arg("size", "16").split(","):
		seed(int(_arg("seed", "11")))
		start_game({"map": _arg("map", "town"), "mode": "horde", "size": int(size), "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
		await _wait(1.5)
		Modes.horde_t = 9999.0
		Modes.auto_board = false
		var kb = Modes.keep()
		if kb < 0:
			print("KEEPTEST %s: no keep on this map" % _arg("map", "town"))
			continue
		var b = G.world.buildings[kb]
		var kp = Modes.keep_pos()
		var said = Modes.fall_back()
		var t_in = -1.0
		for i in range(80):
			await _wait(0.5)
			if Modes.all_in():
				t_in = (i + 1) * 0.5
				break
		await _wait(4.0)
		var men = G.soldiers.filter(func(m): return m.team == 0 and not m.zombie and m.state == "alive")
		var by = {}
		var tight = 0
		var at_place = 0
		var closest = 99.0
		for m in men:
			var at = Doors.building_at(m.pos)
			by[at] = int(by.get(at, 0)) + 1
			var nn = 99.0
			for o in men:
				if o != m:
					nn = minf(nn, G.dist2d(o.pos, m.pos))
			closest = minf(closest, nn)
			if nn < 1.0:
				tight += 1
			if m.order != null and m.order.get("point") != null and G.dist2d(m.pos, m.order["point"]) < 1.5:
				at_place += 1
		var rows = []
		for h in by:
			if h < 0:
				rows.append("outside %d" % by[h])
			else:
				var hb = G.world.buildings[h]
				var upn = G.soldiers.filter(func(m2): return m2.team == 0 and not m2.zombie and m2.state == "alive" and Doors.building_at(m2.pos) == h and m2.pos.y - G.world.ground_y(m2.pos.x, m2.pos.z) > 1.5).size()
				rows.append("(%d of them upstairs, %d posts up there) " % [upn, Modes.house_ups(h).size() + upn])
				rows[rows.size() - 1] = rows[rows.size() - 1] + "%s %.0f x %.0f m: %d men (room %d, places %d)" % ["the keep" if h == kb else "house %.0f m off" % G.dist2d(Vector3(hb["x"], 0, hb["z"]), kp), hb["w"], hb["d"], by[h], Modes.house_room(h, Modes.house_places(h).size()), Modes.house_places(h).size()]
		print("KEEPTEST %s, %d men: \"%s\" | everyone indoors after %s | %s | at his place %d of %d | within a metre of another man %d, closest pair %.1f m" % [_arg("map", "town"), men.size(), said, ("%.1f s" % t_in) if t_in >= 0.0 else "more than 40 s", " | ".join(rows), at_place, men.size(), tight, closest])
		for m in men:
			if m.order != null and m.order.get("point") != null and (G.dist2d(m.pos, m.order["point"]) >= 1.5 or Doors.building_at(m.pos) < 0):
				print("   KEEPTEST not at his place: man %d at (%.1f, %.1f) in building %d, %.1f m from his place (%.1f, %.1f) in building %d (ordered into %s) | task %s | move_target %s | cover %s | sees one %s" % [m.id, m.pos.x, m.pos.z, Doors.building_at(m.pos), G.dist2d(m.pos, m.order["point"]), m.order["point"].x, m.order["point"].z, Doors.building_at(m.order["point"]), str(m.order.get("in")), str(m.task), str(m.move_target), str(m.cover != null), str(m.has_seen and G.sim_time - m.seen_t < 4.0)])
		# pressed again: nobody changes house
		var before = {}
		for m in men:
			before[m] = Doors.building_at(m.pos)
		Modes.fall_back()
		await _wait(6.0)
		var moved = 0
		for m in men:
			if is_instance_valid(m) and Doors.building_at(m.pos) != before[m]:
				moved += 1
		print("KEEPTEST %s, %d men: called in a second time, %d changed house" % [_arg("map", "town"), men.size(), moved])
		if pic != "":
			var eye = kp + Vector3(5.0, 17.0, 11.0)
			G.pc.free_pos = eye
			await _look(eye, kp)
			await _wait(1.0)
			await _snap(pic, "keep_%s" % size)
	print("KEEPTEST done")
	get_tree().quit()

func _fort_test() -> void:
	await _wait(0.5)
	seed(11)
	var out = []
	var W = G.world
	# the three difficulties, wave one
	for di in [0, 1, 2]:
		G.settings["horde_diff"] = di
		start_game({"map": "town", "mode": "horde", "size": 10, "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
		Modes.horde_t = 0.0
		await _wait(1.0)
		Soldier.zombie_next = "walker"
		var wz = spawn_soldier(1, G.world.capture.x + 80.0, G.world.capture.z, "pistol")
		Soldier.zombie_next = ""
		Modes.make_zombie(wz, "walker")
		var pay = 0
		for i in range(400):
			pay += Modes.kill_pay(wz)
		out.append("%s: wave 1 is %d of them | a walker has %d hp and moves at %.2f of its usual pace | 400 walker kills pay %d points | record kept under '%s'" % [
			Modes.DIFF_NAMES[di], Modes.horde_left + G.soldiers.filter(func(x): return x.zombie and x != wz).size(), int(wz.hp), [0.95, 1.0, 1.06][di], pay, Modes.rec_key("town")])
	G.settings["horde_diff"] = 1
	seed(11)
	start_game({"map": "town", "mode": "horde", "size": 12, "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
	await _wait(1.5)
	W = G.world
	Modes.horde_t = 9999.0          # (no wave till the test says so)
	var kb = Modes.keep()
	var b = W.buildings[kb]
	var kp = Vector3(b["x"], W.ground_y(b["x"], b["z"]), b["z"])
	var all_f = Modes._fort_list()
	var wins = all_f.filter(func(f): return f["b"] == kb and f["kind"] == "win").size()
	var drs = all_f.filter(func(f): return f["b"] == kb and f["kind"] == "door").size()
	out.append("the keep: %.0f x %.0f m, %d ground-floor windows and %d doors | %d men | points %d" % [b["w"], b["d"], wins, drs, G.alive_count(0), Support.points[0]])
	Support.points[0] = 0
	Modes.fall_back()
	var t_in = -1.0
	for i in range(60):
		await _wait(0.5)
		if Modes.all_in():
			t_in = (i + 1) * 0.5
			break
	out.append("ordered to the keep: everyone inside after %s | with no points: %d boarded, %d at work" % [("%.1f s" % t_in) if t_in >= 0.0 else "more than 30 s", Modes.boarded_n + Modes.doors_n, Modes.jobs.size()])
	for s in G.soldiers:
		if s.team == 0 and s.state != "dead" and Doors.building_at(s.pos) != kb:
			out.append("   not inside: man %d %s at (%.1f, %.1f), %.1f m from the middle of the keep | order %s -> %s | task %s | move_target %s | in cover %s" % [s.id, s.state, s.pos.x, s.pos.z, G.dist2d(s.pos, kp),
				str(s.order.get("tag", s.order.get("mode"))) if s.order != null else "none", str(s.order.get("point")) if s.order != null else "-", str(s.task), str(s.move_target), str(s.cover != null)])
	Support.points[0] = 40
	var log = []
	for i in range(16):
		await _wait(5.0)
		log.append("%ds: %dw %dd, %d at work, %d pts" % [(i + 1) * 5, Modes.boarded_n, Modes.doors_n, Modes.jobs.size(), Support.points[0]])
		if Modes.sealed(kb) and Modes.boarded_n >= wins:
			break
	out.append("with 40 points: " + " | ".join(log))
	for f in Modes.forts:
		if f["b"] == kb and not Modes.fort_boarded(f):
			out.append("   left unboarded: a %s at (%.1f, %.1f) | wall standing %s | somewhere to stand %s | skipped till %.0f (now %.0f) | how jobs ended %s" % [f["kind"], f["c"].x, f["c"].z, str(Modes._fort_ok(f)), str(Modes._stand(f)), float(f.get("skip_t", 0.0)), G.sim_time, str(Modes.job_ends)])
	out.append("the keep shut (every door boarded): %s | points spent %d for %d windows and %d doors | card reads '%s'" % [str(Modes.sealed(kb)), 40 - Support.points[0], Modes.boarded_n, Modes.doors_n, Modes.shop_name("board")])
	# men who join now are found inside
	var n0 = G.soldiers.size()
	Modes.new_men(3)
	await _wait(0.3)
	var inside_new = 0
	for i in range(n0, G.soldiers.size()):
		if Doors.building_at(G.soldiers[i].pos) == kb:
			inside_new += 1
	out.append("three men join a shut house: %d of %d found inside it" % [inside_new, G.soldiers.size() - n0])
	# a save keeps the boards, and a supply drop that's waiting
	Modes.make_drop(kp + Vector3(40.0, 0, 20.0), 61.0, false)
	var boards0 = W.cols.filter(func(c): return c.alive and c.has_meta("board")).size()
	out.append("save: " + Scenario.save_battle())
	out.append("load: " + Scenario.load_battle())
	await _wait(2.0)
	W = G.world
	Modes.horde_t = 9999.0
	kb = Modes.keep()
	b = W.buildings[kb]
	kp = Vector3(b["x"], W.ground_y(b["x"], b["z"]), b["z"])
	out.append("after loading: boarded openings %d -> %d | the keep shut: %s | supply drops waiting: %d (%.0f s left) | points %d" % [boards0, W.cols.filter(func(c): return c.alive and c.has_meta("board")).size(),
		str(Modes.sealed(kb)), Modes.drops.size(), Modes.drops[0]["t"] if not Modes.drops.is_empty() else 0.0, Support.points[0]])
	Modes.clear_drops()
	# the dead against a shut house: do they get in?
	Modes.auto_board = false
	var zs = []
	for i in range(14):
		var a = TAU * i / 14.0
		var q = _free_spot(kp + Vector3(cos(a), 0, sin(a)) * (maxf(b["w"], b["d"]) * 0.5 + 9.0))
		Soldier.zombie_next = "walker"
		var z = spawn_soldier(1, q.x, q.z, "pistol")
		Soldier.zombie_next = ""
		Modes.make_zombie(z, "walker")
		z.hp = 4000.0               # (so the test is of the boards, not of the shooting)
		zs.append(z)
	var first_in = -1.0
	# (well inside: a stride clear of the walls. One pressed against a window from outside is not "in".)
	var well_in = func(z) -> bool:
		return is_instance_valid(z) and z.state != "dead" and absf(z.pos.x - b["x"]) < b["w"] / 2.0 - 0.9 and absf(z.pos.z - b["z"]) < b["d"] / 2.0 - 0.9
	if _arg("dbg", "") != "":
		print("FORTDBG the keep is x %.1f..%.1f, z %.1f..%.1f" % [b["x"] - b["w"] / 2.0, b["x"] + b["w"] / 2.0, b["z"] - b["d"] / 2.0, b["z"] + b["d"] / 2.0])
	for i in range(90):
		await _wait(1.0)
		var inn = zs.filter(well_in).size()
		if _arg("dbg", "") != "" and i < 12:
			print("FORTDBG %ds: planks alive %s | torn by the dead %d | last blast %.1f s ago power %.2f | inside %s" % [i + 1,
				str(Modes.forts.filter(func(f): return f["b"] == kb).map(func(f): return "%s %d/%d" % [f["kind"], f["cols"].filter(func(c): return c.alive).size(), f["cols"].size()])),
				Modes.torn_n, G.sim_time - float(Combat.last_boom["t"]), float(Combat.last_boom["pow"]),
				str(zs.filter(well_in).map(func(z): return "(%.1f,%.1f) %s" % [z.pos.x, z.pos.z, z.state]))])
		if inn > 0 and first_in < 0.0:
			first_in = i + 1.0
		if inn >= 4:
			break
	out.append("14 of the dead put round the shut house (unkillable for the test): planks torn down %d | first one inside after %s | %d inside when the test stopped | boarded openings left %d of %d" % [
		Modes.torn_n, ("%.0f s" % first_in) if first_in >= 0.0 else "never in 90 s", zs.filter(well_in).size(),
		Modes.forts.filter(func(f): return f["b"] == kb and Modes.fort_boarded(f)).size(), wins + drs])
	for z in zs:
		if is_instance_valid(z) and z.state != "dead":
			z.hp = 0.0
			Combat.kill(z, null, false)
	# a house knocked flat and put back: is the roof on it?
	var hb = null
	for bb in W.buildings:
		var has_roof = false
		for c in W.roof_cols:
			if c.alive and c.has_meta("bld") and is_same(c.get_meta("bld"), bb):
				has_roof = true
		if has_roof and not is_same(bb, b):
			hb = bb
			break
	if hb != null:
		var hp2 = Vector3(hb["x"], 0, hb["z"])
		for s in G.soldiers:
			if s.state != "dead" and G.dist2d(s.pos, hp2) < 14.0:
				s.move_to(kp)
		var down = 0
		for c in W.static_cols.duplicate():
			if c.alive and c.dest and c.has_meta("bld") and is_same(c.get_meta("bld"), hb) and not c.has_meta("furn") and not c.has_meta("roof") and c.lo.y - c.gy < 0.5 and down < 60:
				W.destroy_col(c)
				down += 1
		await _wait(0.5)
		var roofs0 = W.roof_cols.filter(func(c): return c.alive and c.has_meta("bld") and is_same(c.get_meta("bld"), hb)).size()
		Support.points[0] = 100
		var msgs = []
		for i in range(3):
			msgs.append(Modes.shop("rebuild", hp2))
		await _wait(0.5)
		var roofs1 = W.roof_cols.filter(func(c): return c.alive and c.has_meta("bld") and is_same(c.get_meta("bld"), hb)).size()
		out.append("a house with a pitched roof: %d wall pieces knocked down, roof standing after that: %d | rebuilt: %s | roof on it now: %d | half a second later still: %d" % [
			down, roofs0, " / ".join(msgs), roofs1, W.roof_cols.filter(func(c): return c.alive and c.has_meta("bld") and is_same(c.get_meta("bld"), hb)).size()])
	else:
		out.append("no house with a pitched roof on this map")
	# a bloater bursts a stride and a half from a man in the open
	var op = _free_spot(kp + Vector3(0, 0, maxf(b["w"], b["d"]) * 0.5 + 16.0))
	Soldier.zombie_next = "bloater"
	var bz = spawn_soldier(1, op.x, op.z, "pistol")
	Soldier.zombie_next = ""
	Modes.make_zombie(bz, "bloater")
	var vm = spawn_soldier(0, op.x + 1.5, op.z, "rifle")
	Soldier.zombie_next = "walker"
	var z2 = spawn_soldier(1, op.x - 1.5, op.z, "pistol")
	Soldier.zombie_next = ""
	Modes.make_zombie(z2, "walker")
	await _wait(0.3)
	vm.hp = 100.0
	var zhp = z2.hp
	bz.hp = 0.0
	Combat.kill(bz, null, false)
	await _wait(0.6)
	out.append("a bloater bursts 1.5 m from a man: he goes from 100 to %d hp (%s) | one of the dead the same distance the other side: %d -> %d" % [int(vm.hp), vm.state, int(zhp), int(z2.hp)])
	# the tenth wave
	for z in G.soldiers.duplicate():
		if z.zombie and z.state != "dead":
			z.hp = 0.0
			Combat.kill(z, null, false)
	Modes.horde_wave = 9
	Modes.horde_left = 0
	Modes.horde_t = 0.0
	await _wait(6.0)
	var bs = Modes.boss
	if bs != null and is_instance_valid(bs):
		# (nothing is to be bought while the reward is being counted: it used to read "+-2 points", the
		# thirty for the giant less five men bought in the same moment)
		Modes.auto_buy = false
		Modes.auto_board = false
		var pts0 = Support.points[0]
		var shooter = G.soldiers.filter(func(x): return x.team == 0 and x.state == "alive")[0]
		var hp_b = bs.hp
		out.append("wave 10: %d coming, a giant among them: '%s', %d hp (a brute at wave 10 has %d), status line '%s'" % [Modes.horde_left + G.soldiers.filter(func(x): return x.zombie and x.state != "dead").size(),
			bs.sname, int(hp_b), int(430.0 + 10 * 25.0), Modes.status_text()])
		out.append("a save writes it down as '%s'" % str(Scenario.capture_battle()["men"].filter(func(m): return str(m["zk"]) == "boss").size()) + " giant")
		bs.hp = 0.0
		Combat.kill(bs, shooter, false)
		await _wait(0.2)
		out.append("the giant killed: +%d points | still tracked: %s" % [Support.points[0] - pts0, str(Modes.boss != null)])
	else:
		out.append("wave 10: NO giant came (wave %d, left %d)" % [Modes.horde_wave, Modes.horde_left])
	for l in out:
		print("FORTTEST ", l)
	get_tree().quit()

# --mintest: the Ministry held against the dead. The route to a man on a stair landing, the ground
# floor boarded up by the men in it, falling back a floor at a run, and going up without being told
# when the floor is overrun.
# --lobbytest: the Ministry with no wave coming. Do the men take up their places round the foot of the
# stairs, how far from it are they, can each see it, and which way is he facing?
func _lobby_test() -> void:
	await _wait(0.5)
	seed(4)
	start_game({"map": "office", "mode": "horde", "size": 10, "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
	await _wait(2.0)
	Modes.horde_t = 9999.0
	Modes.auto_board = false
	for tt in [20.0, 20.0]:
		await _wait(tt)
		Modes.horde_t = 9999.0
		var men = G.soldiers.filter(func(m): return m.team == 0 and not m.zombie and m.state == "alive")
		var at = 0
		var see = 0
		var out_f = 0
		var dsum = 0.0
		var have = 0
		for m in men:
			var li = int(m.get_meta("lobby_i", -1))
			if li < 0 or li >= Modes.lobby_spots.size():
				continue
			have += 1
			var sp = Modes.lobby_spots[li]
			if G.dist2d(m.pos, sp["p"]) < 1.5:
				at += 1
				dsum += G.dist2d(m.pos, Modes.lobby_p)
				if not G.blocked(m.head_pos(), Modes.lobby_p + Vector3(0, 1.2, 0)):
					see += 1
				if absf(G.wrap_a(m.aim_yaw - float(sp["face"]))) < 1.05:
					out_f += 1
		print("LOBBYTEST %.0f s in: places found %d round the stair foot at (%.0f, %.0f) | men %d, given a place %d, standing at it %d (on average %.1f m from the foot of the stairs) | of those: can see the stair foot %d, facing outwards %d | sent %d times" % [G.sim_time, Modes.lobby_spots.size(), Modes.lobby_p.x if Modes.lobby_p != null else 0.0, Modes.lobby_p.z if Modes.lobby_p != null else 0.0, men.size(), have, at, dsum / maxf(1.0, at), see, out_f, Modes.lobby_sent])
	get_tree().quit()

func _ministry_test() -> void:
	await _wait(0.5)
	seed(4)
	var out = []
	start_game({"map": "office", "mode": "horde", "size": 12, "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
	await _wait(2.0)
	Modes.horde_t = 9999.0
	Modes.auto_board = false
	var W = G.world
	# routes: from the middle of the ground floor to each stair head and landing above
	var mid0 = Vector3(Levels.rect.position.x + Levels.rect.size.x * 0.5, Levels.gy, Levels.rect.position.y + Levels.rect.size.y * 0.5)
	var ok_r = 0
	var bad = []
	for st in Levels.stairs:
		var to: Vector3 = st["b"]
		var pth = Levels.path(mid0, to)
		var endp: Vector3 = pth[pth.size() - 1] if not pth.is_empty() else mid0
		if G.dist2d(endp, to) < 0.8 and absf(endp.y - to.y) < 0.5:
			ok_r += 1
		else:
			bad.append("(%.0f,%.0f) storey %d: ends %.1f m short" % [to.x, to.z, int(st["k"]) + 1, endp.distance_to(to)])
	out.append("routes from the middle of the ground floor to the head of every flight of stairs: %d of %d arrive%s" % [ok_r, Levels.stairs.size(), "" if bad.is_empty() else " | " + "; ".join(bad)])
	for k in range(1, Levels.n):
		var g: AStarGrid2D = Levels.grids[k]
		var start = Levels._nearest(g, Levels.cell(mid0.x, mid0.z))
		var seen = {start: true}
		var q = [start]
		var open_n = 0
		while not q.is_empty():
			var c: Vector2i = q.pop_back()
			for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n2: Vector2i = c + dv
				if n2.x < 0 or n2.y < 0 or n2.x >= Levels.GW or n2.y >= Levels.GH or seen.has(n2) or g.is_point_solid(n2):
					continue
				seen[n2] = true
				q.append(n2)
		for yy in range(Levels.GH):
			for xx in range(Levels.GW):
				if not g.is_point_solid(Vector2i(xx, yy)):
					open_n += 1
		out.append("%s: %d of %d open cells can be reached from the corridor (%d cut off)" % [Levels.names[k].to_lower(), seen.size(), open_n, open_n - seen.size()])
	# everyone is inside by now?
	var t_in = -1.0
	for i in range(80):
		await _wait(0.5)
		if G.soldiers.filter(func(s): return s.team == 0 and s.state == "alive" and not Levels.inside(s.pos, 0.0)).is_empty():
			t_in = 2.0 + (i + 1) * 0.5
			break
	out.append("everyone inside after %s | %d men" % [("%.0f s" % t_in) if t_in >= 0.0 else "more than 42 s", G.alive_count(0)])
	# one of the dead and a man on a landing: does it get to him?
	var lst = Levels.stairs.filter(func(st): return int(st["k"]) == 0)[0]
	var man = G.soldiers.filter(func(s): return s.team == 0 and s.state == "alive")[0]
	man.move_to(lst["b"])
	man.order = {"mode": "hold", "point": lst["b"], "tag": "cover"}
	man.set_meta("hold_fire", 1)
	man.mag = 0
	man.reserve = 0
	var zp = Levels.spot_on(0, mid0, 3.0)
	Soldier.zombie_next = "walker"
	var z = spawn_soldier(1, zp.x, zp.z, "pistol")
	Soldier.zombie_next = ""
	Modes.make_zombie(z, "walker")
	z.hp = 4000.0
	z.target = man
	var reach_t = -1.0
	var d0 = z.pos.distance_to(man.pos)
	G.builder = true                 # (the man stands where he was put)
	for i in range(120):
		await _wait(0.5)
		z.target = man
		z.think = 0.6
		if _arg("dbg", "") != "" and i % 6 == 0:
			print("MINDBG %.0fs z at (%.1f, %.1f, %.1f) lvl %d | man at (%.1f, %.1f, %.1f) | move_target %s | path %d/%d next %s | route %s | bad_t %.0f now %.0f | want %.2f vel %.2f | breach %s" % [i * 0.5, z.pos.x, z.pos.y, z.pos.z, Levels.level_of(z.pos),
				man.pos.x, man.pos.y, man.pos.z, str(z.move_target), z.path_i, z.path.size(), str(z.path[z.path_i]) if z.path_i < z.path.size() else "-", str(z.route != null), z.bad_t, G.sim_time, z.want.length(), z.vel.length(), str(z.has_meta("breach"))])
		if not is_instance_valid(man) or man.state == "dead" or z.pos.distance_to(man.pos) < 1.8:
			reach_t = (i + 1) * 0.5
			break
	out.append("one of the dead in the middle of the ground floor, a man on the landing at the head of the stairs %.0f m away: %s" % [d0,
		("it reached him in %.1f s" % reach_t) if reach_t >= 0.0 else ("it did NOT reach him in 60 s (it is at storey %d, %.1f m off)" % [Levels.level_of(z.pos), z.pos.distance_to(man.pos)])])
	G.builder = false
	z.hp = 0.0
	Combat.kill(z, null, false)
	if is_instance_valid(man) and man.state != "dead":
		man.order = null
		man.remove_meta("hold_fire")
		man.reserve = man.W["mag"] * man.W["mags"]
	# the ground floor boarded up
	var outs = Modes._fort_list().filter(func(f): return f["b"] == Levels.bi)
	Modes.auto_board = true
	Support.points[0] = 60
	var log = []
	for i in range(12):
		await _wait(5.0)
		log.append("%ds: %dw %dd, %d at work, %d pts" % [(i + 1) * 5, Modes.boarded_n, Modes.doors_n, Modes.jobs.size(), Support.points[0]])
		if _arg("dbg", "") != "":
			for j in Modes.jobs:
				var jm = j["s"]
				print("MINDBG job: man %d at (%.1f,%.1f,%.1f) %.1f m from his spot (%.1f,%.1f,%.1f), %.1f s on it, worked %.1f | task %s | move_target %s | path %d/%d | want %.2f vel %.2f" % [jm.id, jm.pos.x, jm.pos.y, jm.pos.z, G.dist2d(jm.pos, j["p"]), j["p"].x, j["p"].y, j["p"].z,
					G.sim_time - float(j["t0"]), float(j["w"]), str(jm.task), str(jm.move_target), jm.path_i, jm.path.size(), jm.want.length(), jm.vel.length()])
	out.append("how the boarding jobs ended: %s" % str(Modes.job_ends))
	out.append("ground floor: %d windows and %d doorways to board | with 60 points: %s" % [outs.filter(func(f): return f["kind"] == "win").size(), outs.filter(func(f): return f["kind"] == "door").size(), " | ".join(log)])
	Modes.auto_board = false
	# overrun: the dead inside on the ground floor
	var storeys = func():
		var c = [0, 0, 0, 0]
		for s in G.soldiers:
			if s.team == 0 and s.state == "alive":
				c[Levels.level_of(s.pos) if Levels.inside(s.pos, 0.0) else 3] += 1
		return "ground %d, first %d, second %d, outside %d" % [c[0], c[1], c[2], c[3]]
	out.append("before: men %s" % storeys.call())
	for i in range(16):
		var q2 = Levels.spot_on(0, mid0 + Vector3(randf_range(-30, 30), 0, 0), 2.0)
		Soldier.zombie_next = "walker"
		var z3 = spawn_soldier(1, q2.x, q2.z, "pistol")
		Soldier.zombie_next = ""
		Modes.make_zombie(z3, "walker")
		z3.hp = 4000.0
	var men0 = G.alive_count(0)
	var up_log = []
	var t_all = -1.0
	var was_in = {}
	var left_how = []
	for i in range(30):
		# (who leaves the building, and how: looked at four times a second)
		for sub in range(8):
			await _wait(0.25)
			for s in G.soldiers:
				if s.team != 0 or s.state == "dead" or s.zombie:
					continue
				var inn = Levels.inside(s.pos, 0.0)
				if was_in.get(s.id, true) and not inn and left_how.size() < 8:
					left_how.append("%.1fs man %d %s at (%.1f, %.1f, %.1f), storey %d: %s | task %s | order %s | speed %.1f" % [i * 2.0 + sub * 0.25, s.id, s.state, s.pos.x, s.pos.y - Levels.gy, s.pos.z, Levels.level_of(s.pos),
						"vaulting" if s.vault != null else ("on a route" if s.route != null else ("thrown or fallen" if s.state != "alive" else "walking")), str(s.task), str(s.order.get("tag", s.order.get("mode"))) if s.order != null else "none", s.vel.length()])
				was_in[s.id] = inn
		var on0 = G.soldiers.filter(func(s): return s.team == 0 and s.state == "alive" and Levels.inside(s.pos, 0.0) and Levels.level_of(s.pos) == 0).size()
		if _arg("dbg", "") != "" and i % 3 == 1:
			for s in G.soldiers:
				if s.team == 0 and s.state != "dead":
					print("MINDBG up %ds: man %d %s at (%.1f,%.1f,%.1f) hp %d | order %s -> %s | task %s | move_target %s | path %d/%d | want %.2f vel %.2f | nearest dead %.1f m" % [(i + 1) * 2, s.id, s.state, s.pos.x, s.pos.y, s.pos.z, int(s.hp),
						str(s.order.get("tag", s.order.get("mode"))) if s.order != null else "none", str(s.order.get("point")) if s.order != null else "-", str(s.task), str(s.move_target), s.path_i, s.path.size(), s.want.length(), s.vel.length(),
						G.soldiers.filter(func(o): return o.zombie and o.state != "dead").map(func(o): return o.pos.distance_to(s.pos)).min()])
		if i % 3 == 2:
			up_log.append("%ds: %s (went up unasked %d times)" % [(i + 1) * 2, storeys.call(), Modes.ups])
		if on0 == 0 and t_all < 0.0 and Modes.ups > 0:
			t_all = (i + 1) * 2.0
	out.append("16 of the dead (unkillable for the test) put on the ground floor among them: " + " | ".join(up_log))
	out.append("men who left the building, and how: %s" % ("none" if left_how.is_empty() else " || ".join(left_how)))
	# the wave over: do they come back down?
	for z9 in G.soldiers.duplicate():
		if z9.zombie and z9.state != "dead":
			z9.hp = 0.0
			Combat.kill(z9, null, false)
	# (six fresh men join the survivors where they are, so that there's somebody to send)
	Modes.new_men(6)
	await _wait(0.5)
	var top_mid = Vector3(mid0.x, Levels.floor_y(Levels.n - 1), mid0.z)
	for m8 in G.soldiers:
		if m8.team == 0 and m8.state == "alive" and not Levels.inside(m8.pos, 0.0):
			m8.move_to(Levels.spot_on(Levels.n - 1, top_mid + Vector3(randf_range(-20, 20), 0, 0), 4.0))
	await _wait(1.0)
	var before_down = storeys.call()
	var sent = Modes._back_down()
	var dl = []
	for i in range(6):
		await _wait(5.0)
		dl.append("%ds: %s" % [(i + 1) * 5, storeys.call()])
		if _arg("dbg", "") != "" and i < 3:
			for m9 in G.soldiers:
				if m9.team == 0 and m9.state == "alive" and Levels.level_of(m9.pos) == 2 and m9.order != null and m9.id % 2 == 0:
					print("MINDBG pos man %d at (%.1f, %.1f, %.1f) | path %s | bad_spot %s bad_t %.0f now %.0f | stuck_n %d | need_path %s | decide_t %.1f | fresh path: %s" % [m9.id, m9.pos.x, m9.pos.y, m9.pos.z, str(m9.path).substr(0, 160), str(m9.bad_spot), m9.bad_t, G.sim_time, m9.stuck_n, str(m9.need_path), m9.decide_t,
						str(Levels.path(m9.pos, m9.order["point"])).substr(0, 260) if m9.order != null and m9.order.get("point") != null else "-"])
			for m9 in G.soldiers:
				if m9.team == 0 and m9.state != "dead":
					print("MINDBG down %ds: man %d %s storey %d hp %d | order %s -> %s | task %s | move_target %s | path %d/%d | vel %.1f | cover %s" % [(i + 1) * 5, m9.id, m9.state, Levels.level_of(m9.pos), int(m9.hp),
						str(m9.order.get("tag", m9.order.get("mode"))) if m9.order != null else "none", str(m9.order.get("point")) if m9.order != null else "-", str(m9.task), str(m9.move_target), m9.path_i, m9.path.size(), m9.vel.length(), str(m9.cover != null)])
	out.append("the dead cleared away and the men sent back down (%d of them; before: %s): %s" % [sent, before_down, " | ".join(dl)])
	out.append("men %d -> %d | the last living man off the ground floor after %s | went up without being told %d times" % [men0, G.alive_count(0), ("%.0f s" % t_all) if t_all >= 0.0 else "never in 60 s", Modes.ups])
	for l in out:
		print("MINTEST ", l)
	get_tree().quit()

# --hordex: the additions to the zombie battles. Walls knocked down and rebuilt (and kept in a save),
# remnants of squads closing up, the waves going on past ten with a record kept, five men bought at
# once, what men say, and the Ministry held a floor at a time.
func _horde_x_test() -> void:
	await _wait(0.5)
	seed(6)
	var out = []
	start_game({"map": "town", "mode": "horde", "size": 10, "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
	await _wait(2.0)
	var W = G.world
	# knock down the walls of the keep
	var kb = W.buildings[Modes.keep()]
	var kp = Vector3(kb["x"], 0, kb["z"])
	var down = 0
	for c in W.static_cols.duplicate():
		if c.alive and c.dest and c.has_meta("bld") and is_same(c.get_meta("bld"), kb) and not c.has_meta("furn") and down < 40:
			W.destroy_col(c)
			down += 1
	await _wait(0.5)
	var ruins0 = Scenario.capture_battle()["ruins"].size()
	Support.points[0] = 100
	var msg = Modes.shop("rebuild", kp)
	var ruins1 = Scenario.capture_battle()["ruins"].size()
	out.append("rebuild: knocked down %d pieces of the keep (fallen count %d) | '%s' | ruins in a save %d -> %d | points left %d | fallen count now %d" % [down, 0, msg, ruins0, ruins1, Support.points[0], int(kb["fallen"])])
	var again = Modes.shop("rebuild", kp)
	out.append("rebuild again with nothing down: '%s'" % again)
	# a rebuilt piece can be knocked down and rebuilt again
	var rb = W.static_cols.filter(func(c): return c.has_meta("rebuilt") and c.get_meta("rebuilt").alive)
	if not rb.is_empty():
		W.destroy_col(rb[0].get_meta("rebuilt"))
		out.append("one rebuilt piece knocked down again: '%s'" % Modes.shop("rebuild", kp))
	# a bloater bursts against a wall: the wall stands, the man beside it is hurt
	var wall = null
	for c in W.static_cols:
		if c.alive and c.dest and c.has_meta("bld") and not c.has_meta("furn") and c.lo.y - c.gy < 0.5 and c.hi.y - c.lo.y > 1.5:
			wall = c
			break
	if wall != null:
		var wp: Vector3 = (wall.lo + wall.hi) * 0.5
		var out_p = _free_spot(Vector3(wp.x + 1.6, 0, wp.z + 1.6))
		Soldier.zombie_next = "bloater"
		var bz = spawn_soldier(1, out_p.x, out_p.z, "pistol")
		Soldier.zombie_next = ""
		Modes.make_zombie(bz, "bloater")
		var victim = spawn_soldier(0, out_p.x + 1.5, out_p.z, "rifle")
		var hp0 = victim.hp
		var standing0 = W.static_cols.filter(func(c): return c.alive).size()
		var whp0 = wall.hp
		bz.hp = 0.0
		Combat.kill(bz, null, false)
		await _wait(1.0)
		out.append("bloater bursts 2 m from a wall: pieces of the map standing %d -> %d, that wall's strength %.0f -> %.0f, the man beside it %.0f -> %.0f hp (%s)" % [standing0, W.static_cols.filter(func(c): return c.alive).size(), whp0, wall.hp, hp0, victim.hp, victim.state])
	# five at once
	var men0 = G.alive_count(0)
	var p0 = Support.points[0]
	out.append("five extra men: '%s' | men %d -> %d | points %d -> %d" % [Modes.shop("men5", kp), men0, G.alive_count(0), p0, Support.points[0]])
	# remnants close up
	var mine = G.soldiers.filter(func(x): return x.team == 0 and x.state == "alive")
	for k in range(mine.size()):
		if k % 3 != 0:
			mine[k].hp = 0.0
			Combat.kill(mine[k], null, false)
	await _wait(0.5)
	var sq = func() -> Array:
		var a = []
		for q in G.squads:
			if q["team"] == 0:
				var n = q["members"].filter(func(m): return is_instance_valid(m) and m.state != "dead").size()
				if n > 0:
					a.append(n)
		return a
	var sq0: Array = sq.call()
	var mv = Modes._regroup()
	out.append("closing up: squads %s -> %s (%d men moved)" % [str(sq0), str(sq.call()), mv])
	# past the tenth wave
	Modes.horde_wave = 10
	Modes.horde_left = 0
	for z in G.soldiers:
		if z.zombie and z.state != "dead":
			z.hp = 0.0
			Combat.kill(z, null, false)
	Modes.horde_endless = true
	Modes.horde_t = 0.5
	await _wait(2.0)
	out.append("endless: wave now %d, battle over %s, status '%s' | best on record for this map %d (records are not kept from tests)" % [Modes.horde_wave, str(G.over), Modes.status_text(), Modes.horde_best("town")])
	out.append("lines: '%s' | '%s' | '%s' | '%s'" % [Modes.horde_say("Suppressing fire, now!"), Modes.horde_say("Bounding, go!"), Modes.horde_say("Contact south, 15m!"), Modes.horde_say("Reloading!")])
	for l in out:
		print("HORDEX ", l)
	# ---- the Ministry
	out = []
	start_game({"map": "office", "mode": "horde", "size": 12, "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
	var storeys = func() -> String:
		var a = {}
		for x in G.soldiers:
			if x.team == 0 and x.state == "alive":
				var k = Levels.storey_of(x.pos) if Levels.inside(x.pos, 0.0) else -1
				a[k] = a.get(k, 0) + 1
		var ks = a.keys()
		ks.sort()
		return ", ".join(ks.map(func(k): return "%s %d" % ["outside" if k < 0 else Levels.names[k].to_lower(), a[k]]))
	if _arg("grid", "") != "":
		# the floor plan of each upper storey as the route-finder has it: which open cells can be reached
		# from the middle of the main corridor ('.'), and which can't ('?')
		await _wait(2.0)
		for k in range(1, Levels.n):
			var g: AStarGrid2D = Levels.grids[k]
			var start = Levels._nearest(g, Levels.cell(Levels.rect.position.x + Levels.rect.size.x * 0.5, Levels.rect.position.y + Levels.rect.size.y * 0.5))
			var seen = {start: true}
			var q = [start]
			while not q.is_empty():
				var c: Vector2i = q.pop_back()
				for dv in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var n2: Vector2i = c + dv
					if n2.x < 0 or n2.y < 0 or n2.x >= Levels.GW or n2.y >= Levels.GH or seen.has(n2) or g.is_point_solid(n2):
						continue
					seen[n2] = true
					q.append(n2)
			var cut = 0
			var heads = {}
			var feet = {}
			for st in Levels.stairs:
				if int(st["k"]) == k - 1:
					heads[Levels.cell(st["b"].x, st["b"].z)] = true
				if int(st["k"]) == k:
					feet[Levels.cell(st["a"].x, st["a"].z)] = true
			print("HORDEX grid of storey %d (%d x %d cells of %.1f m), start %s; H a stair head, F a stair foot, # solid, . reachable, ? open but cut off" % [k, Levels.GW, Levels.GH, Levels.CS, str(start)])
			for yy in range(0, Levels.GH):
				var row = ""
				for xx in range(0, Levels.GW, 1):
					var c2 = Vector2i(xx, yy)
					if heads.has(c2):
						row += "H"
					elif feet.has(c2):
						row += "F"
					elif g.is_point_solid(c2):
						row += "#"
					elif seen.has(c2):
						row += "."
					else:
						row += "?"
						cut += 1
				if yy % 1 == 0:
					print("HORDEX " + row)
			print("HORDEX storey %d: %d open cells cut off from the corridor" % [k, cut])
		get_tree().quit()
		return
	await _wait(25.0)
	out.append("25 s in: men %s | order card is '%s'" % [storeys.call(), Modes.shop_name("keep")])
	out.append("order: " + Modes.fall_back())
	await _wait(30.0)
	out.append("30 s after the order: men %s" % storeys.call())
	out.append("order: " + Modes.fall_back())
	await _wait(30.0)
	out.append("30 s after that: men %s" % storeys.call())
	out.append("order: " + Modes.fall_back())
	# do the dead get up to them, and does a wave end?
	var t = 0.0
	var beaten = -1.0
	var w0 = Modes.horde_wave
	var zmax = -1
	var bites_up = 0
	while t < 240.0:
		await _wait(5.0)
		t += 5.0
		for z in G.soldiers:
			if z.zombie and z.state != "dead" and Levels.inside(z.pos, 0.0):
				zmax = maxi(zmax, Levels.storey_of(z.pos))
		if Modes.horde_wave > maxi(w0, 2) and beaten < 0.0:
			beaten = t
			break
	out.append("highest storey any of the dead reached: %d | crawlers that got to their feet: %d | stragglers that dropped: %d" % [zmax, Modes.risen_n, Modes.stragglers])
	var zup = 0
	var zin = {}
	for z in G.soldiers:
		if z.zombie and z.state != "dead":
			zup += 1
			var k = Levels.storey_of(z.pos) if Levels.inside(z.pos, 0.0) else -1
			zin[k] = zin.get(k, 0) + 1
	for z in G.soldiers:
		if z.zombie and z.state != "dead":
			var tg = z.target
			out.append("   left: %s %s at (%.0f, %.1f, %.0f) storey %d, speed %.1f, target %s at (%.0f, %.1f, %.0f), path %d from %d, move_target %s, bad_t in %.0f s, prone %s, vault %s" % [z.ztype, z.state, z.pos.x, z.pos.y, z.pos.z,
				Levels.storey_of(z.pos), z.zspeed, tg.sname if tg != null and is_instance_valid(tg) else "none", tg.pos.x if tg != null and is_instance_valid(tg) else 0.0, tg.pos.y if tg != null and is_instance_valid(tg) else 0.0,
				tg.pos.z if tg != null and is_instance_valid(tg) else 0.0, z.path.size(), z.path_i, str(z.move_target), z.bad_t - G.sim_time, str(z.prone_t), str(z.vault != null)])
	if _arg("dbg", "") != "":
		out.append("   stairs: " + str(Levels.stairs.map(func(st): return "%d: (%.0f,%.0f)->(%.0f,%.0f)" % [st["k"], st["a"].x, st["a"].z, st["b"].x, st["b"].z])))
		var shown = 0
		for z in G.soldiers:
			if z.zombie and z.state != "dead" and Levels.inside(z.pos, 0.0) and Levels.storey_of(z.pos) >= 1 and z.target != null and is_instance_valid(z.target) and shown < 4:
				shown += 1
				var k = Levels.storey_of(z.pos)
				var g: AStarGrid2D = Levels.grids[k]
				var a = Levels._nearest(g, Levels.cell(z.pos.x, z.pos.z))
				var b = Levels._nearest(g, Levels.cell(z.target.pos.x, z.target.pos.z))
				out.append("   path check: zombie cell %s (solid %s) -> target cell %s (solid %s, target's own cell solid %s): whole path %d cells, partial %d cells | Levels.path %s" % [str(a), str(g.is_point_solid(a)), str(b), str(g.is_point_solid(b)),
					str(g.is_point_solid(Levels.cell(z.target.pos.x, z.target.pos.z))), g.get_id_path(a, b, false).size(), g.get_id_path(a, b, true).size(), str(Levels.path(z.pos, z.target.pos).slice(0, 4))])
	if _arg("dbg", "") != "":
		for z in G.soldiers:
			if z.zombie and z.state != "dead" and Levels.inside(z.pos, 0.0) and Levels.storey_of(z.pos) >= 1 and z.target != null and is_instance_valid(z.target) and Levels.storey_of(z.target.pos) == Levels.storey_of(z.pos):
				var k = Levels.storey_of(z.pos)
				var g: AStarGrid2D = Levels.grids[k]
				var zc = Levels.cell(z.pos.x, z.pos.z)
				var tc = Levels.cell(z.target.pos.x, z.target.pos.z)
				var x0 = mini(zc.x, tc.x) - 14
				var x1 = maxi(zc.x, tc.x) + 14
				var y0 = mini(zc.y, tc.y) - 14
				var y1 = maxi(zc.y, tc.y) + 14
				var dcell = {}
				for dd in Doors.doors:
					if dd["alive"] and absf(dd["c"].y - (Levels.floor_y(k) + 1.1)) < 1.6:
						dcell[Levels.cell(dd["c"].x, dd["c"].z)] = "o" if dd["goal"] > 0.0 else "D"
				out.append("   storey %d, cells x %d..%d (west to east), rows z %d..%d: Z the zombie, T his target, # solid, D a closed door, o an open one" % [k, x0, x1, y0, y1])
				for yy in range(y0, y1 + 1):
					var row = ""
					for xx in range(x0, x1 + 1):
						var c = Vector2i(xx, yy)
						if c == zc:
							row += "Z"
						elif c == tc:
							row += "T"
						elif dcell.has(c):
							row += dcell[c]
						elif xx < 0 or yy < 0 or xx >= Levels.GW or yy >= Levels.GH or g.is_point_solid(c):
							row += "#"
						else:
							row += "."
					out.append("   " + row)
				break
	out.append("wave %d reached after %s s more | men %s | the dead up %d by storey %s | grenades held back for friends %d | killed by their own side %d of %d dead" % [Modes.horde_wave, ("%.0f" % beaten) if beaten >= 0.0 else "none in 240",
		storeys.call(), zup, str(zin), Combat.held_n, int(Stats.teams[0]["teamkills"]), int(Stats.teams[0]["deaths"])])
	for l in out:
		print("HORDEX ", l)
	get_tree().quit()

# --stacktest: several companies in one region of the campaign. A region held by two has to be won
# twice; one of ours beaten where another still stands doesn't lose the ground; and there's a limit.
func _stack_test() -> void:
	await _wait(0.3)
	seed(3)
	var out = []
	Campaign.new_campaign()
	var D = Campaign.data
	var a0 = Campaign.army_at(0, 0)
	var a1 = Campaign.army_at(1, 0)
	var a2 = Campaign.army_at(2, 0)
	var b3 = Campaign.army_at(3, 1)
	var b7 = Campaign.army_at(7, 1)
	var b4 = Campaign.army_at(4, 1)
	# two of Bravo's in the Valley Road region
	b7["region"] = 3
	out.append("Bravo has %d companies at %s (%s %d, %s %d); strongest first: %s" % [Campaign.armies_at(3, 1).size(), Campaign.REGIONS[3]["name"], b3["name"], b3["str"], b7["name"], b7["str"], Campaign.army_at(3, 1)["name"]])
	var res = Campaign.move(a1, 3)
	var b = Campaign.pending_battle()
	out.append("our %s attacks: %s, against %s" % [a1["name"], res, Campaign.army(b["foe"])["name"] if b != null else "-"])
	var lines = Campaign._outcome(b, 0, a1, Campaign.army(b["foe"]))
	out.append("  won: owner of the region %d (1 = still Bravo's), our company back at region %d, Bravo companies left there %d | %s" % [D["owner"][3], a1["region"], Campaign.armies_at(3, 1).size(), str(lines[0])])
	Campaign.move(a2, 3)
	b = Campaign.pending_battle()
	lines = Campaign._outcome(b, 0, a2, Campaign.army(b["foe"]))
	out.append("  second attack won: owner %d (0 = ours), our company now at region %d, Bravo companies left there %d | %s" % [D["owner"][3], a2["region"], Campaign.armies_at(3, 1).size(), str(lines[0])])
	# two of ours at region 1, attacked and the first of them beaten
	a1["moved"] = false
	a0["moved"] = false
	out.append("our %s can join %s at region 1: %s" % [a0["name"], a1["name"], Campaign.can_move(a0, 1)])
	Campaign.move(a0, 1)
	var top = Campaign.army_at(1, 0)
	D["battle"] = {"region": 1, "attacker": 1, "army": top["id"], "foe": b4["id"], "from": 4, "stage": 1, "obj": ""}
	lines = Campaign._outcome(D["battle"], 1, top, b4)
	out.append("Bravo attacks region 1 (two of ours) and beats %s: owner %d (0 = still ours), ours left there %d, the beaten one now at region %d, Bravo's company back at region %d | %s" % [top["name"], D["owner"][1], Campaign.armies_at(1, 0).size(), top["region"] if top in D["armies"] else -1, b4["region"], str(lines[0])])
	# the limit
	for k in range(3):
		if Campaign.armies_at(0, 0).size() < Campaign.STACK:
			Campaign._add_army(0, 0, 6)
	var extra = Campaign._add_army(0, 2, 6)
	extra["moved"] = false
	D["funds"][0] = 99
	out.append("HQ with %d companies: a fourth can move in %s; raising another: '%s'" % [Campaign.armies_at(0, 0).size(), Campaign.can_move(extra, 0), Campaign.can_raise(0)])
	# changing mode: the row of tools belongs to the new battle at once, and a second battle in the
	# Ministry doesn't leave a second set of floor buttons
	var seen = []
	for md in [["town", "commander"], ["town", "sandbox"], ["town", "horde"], ["office", "capture"], ["office", "capture"]]:
		start_game({"map": md[0], "mode": md[1], "size": 6, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
		await _wait(1.0)
		var names = []
		for c in G.ui.dock_tabs.get_children():
			if not c.is_queued_for_deletion() and c is Button:
				names.append(c.text)
		seen.append("%s/%s: tab '%s', tabs %s, floor buttons %d" % [md[0], md[1], G.ui.tab, str(names), G.ui.floor_view.panel.get_child_count() - 1])
		end_game(0)
		await _wait(0.5)
	for l in seen:
		out.append(l)
	for l in out:
		print("STACKTEST ", l)
	get_tree().quit()

# --audtest: how loud the game really is. A small battle watched from where the camera starts, with
# the level on the master bus read every frame: the loudest moment and how much of the time anything
# at all is coming out.
func _aud_test() -> void:
	await _wait(0.5)
	var secs = float(_arg("secs", "30"))
	if _arg("menu", "") == "1":
		var w0 = Time.get_ticks_msec()
		while (G.audio.horde_player == null or G.audio.menu_player == null) and Time.get_ticks_msec() - w0 < 20000:
			await get_tree().process_frame
		print("AUDTEST every sound built %d ms after the title came up" % (Time.get_ticks_msec() - w0))
		# the title screen: is its tune playing, and how loud
		var m0 = Time.get_ticks_msec()
		var mpk = -200.0
		while Time.get_ticks_msec() - m0 < secs * 1000.0:
			await get_tree().process_frame
			mpk = maxf(mpk, maxf(AudioServer.get_bus_peak_volume_left_db(0, 0), AudioServer.get_bus_peak_volume_right_db(0, 0)))
		print("AUDTEST voices built: sounds in the pack %d, grunts %d pains %d screams %d, reload %s pin %s door %s steps %s/%s stings %s/%s horde loop %s" % [G.audio.pack.size(), G.audio.s_grunts.size(), G.audio.s_pains.size(), G.audio.s_screams.size(),
			G.audio.s_reload != null, G.audio.s_pin != null, G.audio.s_door != null, G.audio.s_step_road != null, G.audio.s_step_floor != null, G.audio.s_win != null, G.audio.s_lose != null, G.audio.s_horde != null])
		for pr in [["rifle", G.audio.snd("gun_rifle")], ["blast", G.audio.snd("boom")], ["grunt", G.audio.s_grunts[0]], ["pain", G.audio.s_pains[0]], ["scream", G.audio.s_screams[1]], ["reload", G.audio.s_reload], ["pin", G.audio.s_pin], ["door", G.audio.s_door], ["step road", G.audio.s_step_road], ["step floor", G.audio.s_step_floor], ["win", G.audio.s_win], ["lose", G.audio.s_lose], ["horde", G.audio.s_horde], ["rifle", G.audio.s_guns["rifle"]]]:
			if not (pr[1] is AudioStreamWAV):
				print("AUDTEST   %-10s (Ogg Vorbis, %.1f s)" % [pr[0], pr[1].get_length()])
				continue
			var d: PackedByteArray = pr[1].data
			var pkv = 0.0
			var acc2 = 0.0
			var clip = 0
			var nn = d.size() / 2
			for i in range(nn):
				var x = d.decode_s16(i * 2) / 32000.0
				pkv = maxf(pkv, absf(x))
				acc2 += x * x
				if absf(x) > 0.98:
					clip += 1
			print("AUDTEST   %-10s %.2f s  peak %.2f  rms %.3f  clipped %.1f%%" % [pr[0], float(nn) / pr[1].mix_rate, pkv, sqrt(acc2 / maxf(nn, 1)), 100.0 * clip / maxf(nn, 1)])
		print("AUDTEST title tune: volume %.1f dB, restarts %d" % [G.audio.menu_player.volume_db, G.audio.loop_restarts])
		print("AUDTEST title screen: tune built %s, playing %s, fade %.2f, master peak %.1f dB, started %s attract %s" % [G.audio.menu_player != null, G.audio.menu_player != null and G.audio.menu_player.playing, G.audio.menu_k, mpk, G.started, G.attract])
		get_tree().quit()
		return
	G.pc.force_free = true
	start_game({"map": _arg("map", "town"), "mode": _arg("mode", "sandbox"), "size": int(_arg("size", "1")), "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	if _arg("high", "") == "1":
		# (looking down on the middle of the town from 70 m up, as when commanding)
		await _look(G.world.capture + Vector3(-25, 70, 0), G.world.capture)
	var t0 = G.sim_time
	var pk = -200.0
	var n = 0
	var loud = 0
	var acc = 0.0
	var wpk = -200.0
	var wb = AudioServer.get_bus_index("World")
	var fol = null
	while G.sim_time - t0 < secs:
		await get_tree().process_frame
		# (--follow=1: the camera kept a few metres off one of side 0's men, as a player watching them would)
		if _arg("follow", "") == "1" and Engine.get_process_frames() % 20 == 0:
			if fol == null or not is_instance_valid(fol) or fol.state != "alive":
				fol = null
				for s0 in G.soldiers:
					if s0.team == 0 and s0.state == "alive" and not s0.zombie:
						fol = s0
						break
			if fol != null:
				var fr: Vector3 = fol.pos + Vector3(-6, 5, -6)
				var dd: Vector3 = fol.pos + Vector3(0, 1, 0) - fr
				G.pc.free_pos = fr
				G.pc.free_yaw = atan2(dd.x, dd.z)
				G.pc.free_pitch = atan2(dd.y, Vector2(dd.x, dd.z).length())
				if Engine.get_process_frames() % 600 == 0:
					var calm = 0
					var nearn = 0
					for s1 in G.soldiers:
						if s1.state == "alive" and not s1.zombie and G.audio.cam_dist(s1.pos) < 28.0:
							nearn += 1
							if G.audio.speech._calm(s1):
								calm += 1
					print("AUDTEST   t %d: near %d, calm %d, last shot %.0f s ago, talk next in %.0f s" % [int(G.sim_time - t0), nearn, calm, G.audio._clock() - G.audio.last_shot, G.audio.speech.talk_next - G.audio._clock()])
		if _arg("hot", "") != "":
			G.audio.heat = 2.0 if fmod(G.sim_time - t0, 40.0) < 25.0 else 0.0      # (a fight that flares and dies down)
		var l = maxf(AudioServer.get_bus_peak_volume_left_db(0, 0), AudioServer.get_bus_peak_volume_right_db(0, 0))
		pk = maxf(pk, l)
		if wb >= 0:
			wpk = maxf(wpk, AudioServer.get_bus_peak_volume_left_db(wb, 0))
		n += 1
		acc += db_to_linear(l)
		if l > -30.0:
			loud += 1
	if not G.audio.mixes.is_empty():
		print("AUDTEST battle music: playing %s (calm, tense, hot) at %s dB, current %d, switches %d, intensity %.2f" % [str(G.audio.mixes.map(func(m): return m.playing)), str(G.audio.mixes.map(func(m): return snappedf(m.volume_db, 0.1))), G.audio.mix_cur, G.audio.mix_switches, G.audio.intensity])
	print("AUDTEST loop restarts %d, title tune playing %s" % [G.audio.loop_restarts, G.audio.menu_player != null and G.audio.menu_player.playing])
	print("AUDTEST speech: %s | lines not in the pack: %s" % [str(G.audio.speech.stats), str(G.audio.speech.missed)])
	print("AUDTEST helmets knocked off %d, rounds glanced off one %d" % [Soldier.helmets_off, Combat.glanced])
	print("AUDTEST loops started part-way through and put back to the top at their end: %d" % G.audio.loop_wraps)
	print("AUDTEST driver %s, playback type %s, frames %d: master peak %.1f dB, mean level %.4f (%.1f dB), frames above -30 dB %d%%, world bus peak %.1f dB, music setting %.2f, volume %.2f" % [
		AudioServer.get_driver_name(), str(ProjectSettings.get_setting("audio/general/default_playback_type", "?")), n, pk, acc / maxf(n, 1), linear_to_db(maxf(acc / maxf(n, 1), 0.00001)), int(100.0 * loud / maxf(n, 1)), wpk, G.settings["music"], G.settings["volume"]])
	get_tree().quit()

# --meleeshot=DIR: pictures and numbers for close-quarters work: a man throwing (grenade in his hand),
# a man with a wall in front of him refusing to throw, a shove at a zombie, the militia's vehicles next
# to the army's, and a supply lorry's driver shut in his cab
func _melee_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	G.ui.visible = false
	G.pc.force_free = true
	await _wait(0.3)
	G.factions = ["army", "militia"]
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(0.5)
	var out = []
	var p0: Vector3 = G.main._free_spot(Vector3(0, 0, 60))
	# 1. a throw
	var a = spawn_soldier(0, p0.x, p0.z, "rifle")
	a.order = {"mode": "hold", "point": a.pos}
	a.set_meta("frozen_ai", true)
	a.body_yaw = 0.0
	a.aim_yaw = 0.0
	a.grenades = 3
	a.smokes = 2
	await _wait(1.2)
	var g0 = a.grenades
	Combat.throw_grenade(a, a.pos + Vector3(0, 0, 22), "frag")
	out.append("throw started: pending %s, throw_t %.2f" % [a.has_meta("throw_pending"), a.throw_t])
	var hp: Vector3 = a.pos + Vector3(0, 1.4, 0)
	await _wait(0.1)
	var tf = Vector3(sin(a.body_yaw), 0, cos(a.body_yaw))
	var tr = Vector3(tf.z, 0, -tf.x)
	await _look(hp + tf * 1.9 + tr * 1.5 + Vector3(0, 0.3, 0), hp)
	# (the picture machine runs at a frame a second, so each stage of the throw is set by hand)
	for k in range(8):
		a.throw_t = 1.2
		await get_tree().physics_frame
	await _snap(dir, "throw_1_pin")
	for k in range(8):          # (held there a few frames so the arm has time to get to it)
		a.throw_t = 0.78
		await get_tree().physics_frame
	out.append("  grenade in hand shown: %s (throw_t %.2f)" % [a.nade_mesh != null and a.nade_mesh.visible, a.throw_t])
	await _snap(dir, "throw_2_back")
	await _wait(0.25)
	await _snap(dir, "throw_3_over")
	await _wait(0.6)
	out.append("  after: grenades %d -> %d, in hand shown %s" % [g0, a.grenades, a.nade_mesh != null and a.nade_mesh.visible])
	await _wait(3.5)
	# 2. a wall right in front of him: no throw
	G.world.add_box(a.pos.x, 0.0, a.pos.z + 1.0, 3.0, 2.6, 0.3, Color(0.5, 0.5, 0.48), {})
	await _wait(0.3)
	a.nade_cd = 0.0
	var g1 = a.grenades
	Combat.throw_grenade(a, a.pos + Vector3(0, 0, 22), "frag")
	await _wait(1.6)
	out.append("wall 1 m in front: throw started %s, grenades %d -> %d" % [a.throw_t > 0.0 or a.grenades != g1, g1, a.grenades])
	# 3. a shove at a zombie
	var b = spawn_soldier(0, p0.x + 8.0, p0.z, "rifle")
	b.set_meta("frozen_ai", true)
	b.body_yaw = 0.0
	b.aim_yaw = 0.0
	for m in [a, b]:          # (nobody shoots it: the shove alone is being measured)
		m.mag = 0
		m.reserve = 0
		m.grenades = 0
	var z = spawn_soldier(1, p0.x + 8.0, p0.z + 1.2, "rifle")
	Modes.make_zombie(z)
	z.set_meta("frozen_ai", true)
	await _wait(1.0)
	z.pos = b.pos + Vector3(0, 0, 1.15)
	b.body_yaw = 0.0
	b.aim_yaw = 0.0
	z.body_yaw = PI
	await get_tree().physics_frame
	var zh = z.hp
	var zp: Vector3 = z.pos
	Combat.shove(b, z)
	var zh1 = z.hp
	var bh: Vector3 = b.pos + Vector3(0, 1.25, 0.55)
	await _look(bh + Vector3(2.6, 0.3, 0.0), bh)
	b.throw_t = 0.22
	await get_tree().process_frame
	await _snap(dir, "shove")
	var far = 0.0
	for k in range(40):
		await get_tree().physics_frame
		far = maxf(far, G.dist2d(z.pos, zp))
	out.append("shove: zombie hp %.0f -> %.0f from the one blow, sent back up to %.1f m in the next 40 ticks (%s)" % [zh, zh1, far, z.state])
	# 4. the militia's vehicles beside the army's
	var vp: Vector3 = G.main._free_spot(Vector3(-40, 0, 20))
	var kinds = [["tank", 0], ["oldtank", 1], ["armoredcar", 0], ["gunbus", 1]]
	for i in range(kinds.size()):
		spawn_vehicle(kinds[i][0], kinds[i][1], Vector3(vp.x + i * 7.5, 0, vp.z), PI * 0.75, false)
	await _wait(1.5)
	var mid = Vector3(vp.x + 11.0, 1.2, vp.z)
	await _look(mid + Vector3(-3.0, 8.5, -17.0), mid)
	await _snap(dir, "militia_vehicles")
	await _look(Vector3(vp.x + 7.5, 1.5, vp.z) + Vector3(-7.0, 3.2, -8.0), Vector3(vp.x + 5.0, 1.4, vp.z))
	await _snap(dir, "militia_tank")
	# 5. a fleet lorry: its driver
	var lv = spawn_vehicle("supplytruck", 0, G.main._free_spot(Vector3(0, 0, 30)), 0.0, true)
	await _wait(1.5)
	Logistics.fleet[0].append(lv)
	lv.set_meta("fleet", true)
	# the lorry on a run whose stop has the enemy at it: it turns round
	var drop: Vector3 = lv.pos + Vector3(-70, 0, 0)
	lv.mission = {"type": "supply", "fleet": true, "drop": drop, "exit": lv.pos + Vector3(70, 0, 0), "stage": 0, "wait": 0.0, "site": null, "pts": 0}
	Logistics._turn_back(0, lv)
	var st_clear = lv.mission["stage"]
	var raider = spawn_soldier(1, drop.x - 12.0, drop.z + 5.0, "rifle")
	raider.order = {"mode": "hold", "point": raider.pos}
	await _wait(0.3)
	Logistics._turn_back(0, lv)
	out.append("lorry on a run: stage %d with its stop clear, stage %d with an enemy 13 m from the stop (2 = heading home); a stop counts as under attack: %s" % [st_clear, lv.mission["stage"] if lv.mission != null else -1, Logistics._hot(0, drop, 60.0)])
	raider.hp = 0.0
	Combat.kill(raider, null, false)
	lv.mission = null
	var d = lv.driver()
	if d != null:
		d._hide_inside()
		var dh = d.hp
		# rifle and machine-gun fire into the cab from the side, then a shell close by
		var foe = spawn_soldier(1, lv.pos.x + 14.0, lv.pos.z + 1.5, "lmg")
		foe.order = {"mode": "hold", "point": foe.pos}
		for k in range(40):
			var from: Vector3 = foe.pos + Vector3(0, 1.4, 0)
			var to: Vector3 = d.parts[1].global_position + Vector3(randf_range(-0.2, 0.2), randf_range(-0.2, 0.2), randf_range(-0.2, 0.2))
			Combat.fire_weapon(foe, from, (to - from).normalized(), 0.0)
		await _wait(2.0)
		out.append("lorry: driver hidden %s, layer %d, hp %.0f -> %.0f after 40 machine-gun rounds aimed at his seat; lorry hp %.0f/%.0f, wrecked %s" % [d.hidden_in_vehicle, d.parts[0].collision_layer, dh, d.hp, lv.hp, lv.spec["hp"], lv.dead])
	else:
		out.append("lorry: no driver spawned")
	for l in out:
		print("MELEESHOT ", l)
	get_tree().quit()

# --warfight: the three ways into a campaign battle really start one, and each ends back on the map:
# an attack fought as a soldier, a defence commanded from above (with free defences), the Ministry stage
func _war_fight() -> void:
	await _wait(0.5)
	seed(6)
	var out = []
	Campaign.new_campaign()
	var a1 = Campaign.army_at(1, 0)
	Campaign.move(a1, 3)
	Campaign.start_battle("soldier")
	await _wait(8.0)
	out.append("attack as a soldier: map %s mode %s, in a man %s (%s), objective '%s'" % [G.map_id, G.mode, G.player != null, G.player.sname if G.player != null else "-", Campaign.objective_text().substr(0, 30)])
	end_game(0)
	await _wait(3.5)
	out.append("  after: Valley Road owner %d, battle pending %s, headline %s" % [Campaign.data["owner"][3], Campaign.pending_battle() != null, Campaign.data["headline"]["head"]])
	# a defence
	var mine = Campaign.army_at(3, 0)
	var foe = Campaign.army_at(6, 1) if Campaign.army_at(6, 1) != null else Campaign.data["armies"].filter(func(x): return x["team"] == 1)[0]
	if mine != null:
		Campaign.data["battle"] = {"region": 3, "attacker": 1, "army": mine["id"], "foe": foe["id"], "from": foe["region"], "stage": 1, "obj": ""}
		Campaign._pick_objective()
		Campaign.start_battle("command")
		await _wait(3.0)
		var free0 = Campaign.free_left()
		var took = Campaign.take_free("sandbags")
		out.append("defence from above: mode %s, free defences [%s], took one %s, now [%s], player in a man %s" % [G.mode, free0, took, Campaign.free_left(), G.player != null])
		end_game(0)
		await _wait(3.5)
		out.append("  after: held owner %d, turn %d, plan %d" % [Campaign.data["owner"][3], Campaign.data["turn"], Campaign.data["plan"].size()])
	# the Ministry
	var us = Campaign.data["armies"].filter(func(x): return x["team"] == 0)[0]
	var guard = Campaign.army_at(11, 1)
	Campaign.data["battle"] = {"region": 11, "attacker": 0, "army": us["id"], "foe": guard["id"], "from": us["region"], "stage": 1, "obj": "swift"}
	Campaign.auto_resolve()
	var b2 = Campaign.pending_battle()
	if b2 == null or int(b2.get("stage", 1)) != 2:
		# (lost the city on paper: set the second stage up by hand so the Ministry start is still tested)
		Campaign.data["battle"] = {"region": 11, "attacker": 0, "army": us["id"], "foe": guard["id"], "from": us["region"], "stage": 2, "obj": "light"}
	Campaign.start_battle("command")
	await _wait(6.0)
	out.append("the Ministry: map %s mode %s, men %d v %d, storeys %s" % [G.map_id, G.mode, G.alive_count(0), G.alive_count(1), Levels.on])
	end_game(0)
	await _wait(3.5)
	out.append("  after: Capital owner %d, campaign over %d, headline %s" % [Campaign.data["owner"][11], Campaign.over(), Campaign.data["headline"]["head"]])
	for l in out:
		print("WARFIGHT ", l)
	get_tree().quit()

# --warshot=DIR: pictures of the campaign screen (a turn with a question and Bravo's plan, a battle waiting
# to be fought, the roll of the fallen)
func _war_shot(dir: String) -> void:
	await _wait(0.5)
	seed(4)
	G.ui.visible = true
	G.ui.title.visible = false
	if _arg("islands", "") != "":
		# (--islands=1: the new-campaign chooser, then the Islands map on Hard with headquarters free to move)
		Campaign.new_campaign()
		G.ui.camp_new = true
		G.ui._show_campaign()
		await _wait(0.6)
		await _snap(dir, "camp_new")
		G.ui.camp_new = false
		Campaign.new_campaign(false, true, "hard", false)
		Campaign.selected = Campaign.armies_at(12, 0)[0]["id"]
		G.ui._show_campaign()
		await _wait(0.6)
		await _snap(dir, "camp_islands")
		get_tree().quit()
		return
	Campaign.new_campaign(_arg("short", "") != "")
	var a1 = Campaign.army_at(1, 0)
	Campaign.data["choice"] = {"kind": "volunteers", "army": a1["id"], "default": 1, "text": "Lads from Old Town want to join up.",
		"opts": ["Take them into the %s (+5 riflemen)" % a1["name"], "Send them to the workshops (+6 to the war chest)"]}
	Campaign.selected = a1["id"]
	G.ui._show_campaign()
	await _wait(0.6)
	await _snap(dir, "camp_turn")
	Campaign.choose(0)
	Campaign.selected = -1
	Campaign.move(a1, 3)
	G.ui._show_campaign()
	await _wait(0.6)
	await _snap(dir, "camp_battle")
	Campaign.auto_resolve()
	Campaign.end_turn()
	while Campaign.pending_battle() != null:
		Campaign.auto_resolve()
	G.ui.camp_fallen = true
	G.ui._show_campaign()
	await _wait(0.6)
	await _snap(dir, "camp_fallen")
	get_tree().quit()

# --warptest --turns= --short=1 --seed=: plays the campaign map on paper (every battle auto-resolved, moves
# and answers picked at random) and checks nothing is left in a state it shouldn't be
func _war_test() -> void:
	await _wait(0.3)
	seed(int(_arg("seed", "3")))
	var D
	var bad = []
	var battles = 0
	var choices = 0
	var plans = 0
	var called_off = 0
	var finale = 0
	var turns = int(_arg("turns", "40"))
	var stack_max = [0, 0]
	var stacked = [0, 0]
	var held_on = 0
	Campaign.new_campaign(_arg("short", "") != "", _arg("islands", "") != "", _arg("diff", "normal"), _arg("iron", "1") != "0", _arg("winter", "") != "")
	for turn in range(turns):
		D = Campaign.data
		if Campaign.over() >= 0:
			break
		plans += D["plan"].size()
		if D.get("choice") != null:
			choices += 1
			Campaign.choose(randi() % 2)
		for a in D["armies"].duplicate():
			if a["team"] != 0 or a["moved"] or not (a in D["armies"]):
				continue
			var opts = Campaign.neighbours(a["region"]).filter(func(j): return Campaign.can_move(a, j))
			# (--strong=1: our armies are kept at full strength and always push east, to reach the Capital)
			if _arg("strong", "") != "":
				var more = []
				for k in range(Campaign.MAX_STR - a["men"].size()):
					more.append("rifleman")
				Campaign.add_men(a, more, 2)
				opts.sort_custom(func(x, y): return Campaign.REGIONS[x]["p"].x > Campaign.REGIONS[y]["p"].x)
				opts = opts.slice(0, 1)
			# (somebody always stays to hold our own HQ: now that companies can share a region, a player who
			# sends every one of them forward together leaves the door open behind him)
			if a["region"] == Campaign.HQ[0] and Campaign.armies_at(Campaign.HQ[0], 0).size() <= 1:
				continue
			if opts.is_empty() or (randf() < 0.25 and _arg("strong", "") == ""):
				continue
			# buy something now and then
			if randf() < 0.5:
				for pk in ["rifle", "mg", "jeep", "tank"]:
					if Campaign.can_buy(a, pk) == "":
						Campaign.buy(a, pk)
						break
			var res = Campaign.move(a, opts[randi() % opts.size()])
			var guard = 0
			while Campaign.pending_battle() != null and guard < 3:
				guard += 1
				battles += 1
				if int(Campaign.pending_battle().get("stage", 1)) == 2:
					finale += 1
				if Campaign.objective_text() == "" or Campaign.battle_text() == "" or Campaign.odds().size() != 2:
					bad.append("battle with no text at turn %d" % turn)
				Campaign.auto_resolve()
			if Campaign.over() >= 0:
				break
		if Campaign.over() >= 0:
			break
		var lines = Campaign.end_turn()
		for l in lines + D["log"].slice(maxi(0, D["log"].size() - 6)):
			if str(l).find("calls off") >= 0:
				called_off += 1
			if str(l).find("still holds") >= 0:
				held_on += 1
		var guard2 = 0
		while Campaign.pending_battle() != null and guard2 < 3:
			guard2 += 1
			battles += 1
			Campaign.auto_resolve()
		# what must always be true
		D = Campaign.data
		for a in D["armies"]:
			if a["str"] != a["men"].size() or a["str"] <= 0 and a["team"] == 0:
				bad.append("army %s strength %d but %d men" % [a["name"], a["str"], a["men"].size()])
			if D["owner"][a["region"]] != a["team"]:
				bad.append("army %s (team %d) stands on ground held by %d at turn %d" % [a["name"], a["team"], D["owner"][a["region"]], turn])
			if a["veh"].size() > Campaign.MAX_VEH + 1 or a["men"].size() > Campaign.MAX_STR:
				bad.append("army %s over strength" % a["name"])
		for i in range(D["owner"].size()):
			var here = D["armies"].filter(func(x): return x["region"] == i)
			var sides = {}
			for ha in here:
				sides[ha["team"]] = sides.get(ha["team"], 0) + 1
			if sides.size() > 1:
				bad.append("both sides' armies in %s at turn %d" % [Campaign.REGIONS[i]["name"], turn])
			for tk in sides:
				stack_max[tk] = maxi(stack_max[tk], sides[tk])
				if sides[tk] > 1:
					stacked[tk] += 1
				if sides[tk] > Campaign.STACK:
					bad.append("%d armies of one side in %s at turn %d" % [sides[tk], Campaign.REGIONS[i]["name"], turn])
			if D["map"] == "islands" and not (i in Campaign.ISLAND_REGIONS) and D["owner"][i] != -1:
				bad.append("a region off the islands is in play at turn %d" % turn)
			if D["short"] and not (i in Campaign.SHORT_REGIONS) and D["owner"][i] != -1:
				bad.append("region %d out of play but owned" % i)
		if D["funds"][0] < 0 or D["funds"][1] < 0:
			bad.append("war chest below nothing at turn %d" % turn)
		if not D["headline"].has("head") or str(D["headline"]["head"]) == "":
			bad.append("no headline at turn %d" % turn)
	D = Campaign.data
	print("CAMPTEST %s: ended turn %d, result %d | %d battles (%d at the Ministry), %d questions, %d planned moves seen, %d called off | regions %d:%d | armies %d:%d | fallen %d | last headline: %s" % [
		str(D["map"]) + "/" + str(D["diff"]) + ("/iron" if D["iron"] else "/hq can move"), D["turn"], Campaign.over(), battles, finale, choices, plans, called_off, D["owner"].count(0), D["owner"].count(1),
		D["armies"].filter(func(x): return x["team"] == 0).size(), D["armies"].filter(func(x): return x["team"] == 1).size(), D["fallen"].size(), str(D["headline"]["head"])])
	print("CAMPTEST stacking: most companies in one region ours %d, Bravo's %d | region-turns with a stack ours %d, Bravo's %d | 'still holds' lines seen %d" % [stack_max[0], stack_max[1], stacked[0], stacked[1], held_on])
	print("CAMPTEST trouble: %s" % (str(bad.slice(0, 6)) if not bad.is_empty() else "none"))
	get_tree().quit()

func _blind_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	seed(int(_arg("seed", "11")))
	start_game({"map": _arg("map", "office"), "mode": _arg("mode", "capture"), "size": int(_arg("size", "16")), "limit": 999, "reinforce": true, "armor": _arg("armor", "none"), "reinf_mode": "truck", "teams": 2})
	var secs = float(_arg("secs", "150"))
	var blind = 0.0
	var idle = 0.0
	var seen_s = 0.0
	var why_blind = {}
	var why_idle = {}
	var rng_ = float(_arg("range", "15"))
	var t = 0.0
	while t < secs:
		await _wait(0.25)
		t += 0.25
		for s in G.soldiers:
			if s.state != "alive" or s.zombie or s.vehicle != null or s.broken:
				continue
			var eye: Vector3 = s.head_pos()
			var near = null
			for o in G.soldiers:
				if o.team == s.team or o.state != "alive" or o.vehicle != null:
					continue
				if o.pos.distance_squared_to(s.pos) > rng_ * rng_:
					continue
				if not G.blocked(eye, o.chest(), true):
					near = o
					break
			if near == null:
				s.set_meta("bt_blind", 0.0)
				s.set_meta("bt_idle", 0.0)
				continue
			seen_s += 0.25
			var key = "%s/%s%s%s" % [str(s.task), str(s.order.get("mode", "-")) if s.order != null else "-", "/cover" if s.in_cover else "", "/moving" if s.move_target != null else ""]
			if s.vis_t == null:
				var b: float = s.get_meta("bt_blind", 0.0) + 0.25
				s.set_meta("bt_blind", b)
				if b > 1.0:
					blind += 0.25
					why_blind[key] = why_blind.get(key, 0.0) + 0.25
			else:
				s.set_meta("bt_blind", 0.0)
				if G.sim_time - s.fired_t > 3.0 and s.reload_t <= 0.0:
					var i2: float = s.get_meta("bt_idle", 0.0) + 0.25
					s.set_meta("bt_idle", i2)
					if i2 > 1.0:
						idle += 0.25
						var k2 = key + ("/blocked" if s.gun_blocked else "") + ("/noammo" if s.mag <= 0 else "") + ("/cls:" + s.cls if s.cls in ["medic", "sapper", "engineer"] else "")
						why_idle[k2] = why_idle.get(k2, 0.0) + 0.25
				else:
					s.set_meta("bt_idle", 0.0)
	var kb = why_blind.keys()
	kb.sort_custom(func(a, b): return why_blind[a] > why_blind[b])
	var ki = why_idle.keys()
	ki.sort_custom(func(a, b): return why_idle[a] > why_idle[b])
	print("BLINDTEST %s: %.0f man-seconds with an enemy in plain view within %.0fm | not noticed %.1f | noticed but not firing %.1f" % [_arg("map", "office"), seen_s, rng_, blind, idle])
	print("BLINDTEST not noticed while: %s" % str(kb.slice(0, 8).map(func(k): return "%s %.1f" % [k, why_blind[k]])))
	print("BLINDTEST not firing while: %s" % str(ki.slice(0, 10).map(func(k): return "%s %.1f" % [k, why_idle[k]])))
	get_tree().quit()

# --perfrun --map= --size= --secs= --mode= --armor= [--no3d=1]: a big AI battle, and where each tick's time goes.
# --no3d=1 draws nothing of the battle: for timing the game's own work in a browser that draws in software
# --sbtips[=DIR]: Start a battle with its four tips, doing each thing in turn; with DIR, pictures of the tips
func _sbtips_test(dir: String) -> void:
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	await _wait(1.0)
	G.settings["sbtips_done"] = false
	SandboxTips.start(true)
	var log = []
	await _wait(2.5)
	log.append("start: tip %d" % (SandboxTips.i + 1))
	if dir != "":
		await _snap(dir, "tip1")
	G.pc.free_pos += Vector3(20, 0, 0)
	await _wait(5.0)
	log.append("moved the camera: tip %d" % (SandboxTips.i + 1))
	SandboxTips.used_tool("s1")
	await _wait(3.0)
	log.append("dropped men: tip %d" % (SandboxTips.i + 1))
	if dir != "":
		await _snap(dir, "tip3")
	for s in G.soldiers:
		if s.state == "alive" and not s.zombie and s.vehicle == null:
			G.pc.possess(s)
			break
	await _wait(0.2)
	var took = G.player != null
	await _wait(8.8)
	log.append("took one over (%s, still him %s): tip %d" % [took, G.player != null, SandboxTips.i + 1])
	if dir != "":
		await _snap(dir, "tip4")
	await _wait(11.0)
	log.append("end: showing %s, remembered as seen %s" % [SandboxTips.on, G.settings.get("sbtips_done", false)])
	print("SBTIPS ", " | ".join(log))
	var ok = log[0].ends_with("tip 1") and log[1].ends_with("tip 2") and log[2].ends_with("tip 3") and log[3].ends_with("tip 4") and not SandboxTips.on and G.settings.get("sbtips_done", false)
	print("SBTIPS RESULT: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit()

# --voicetest: the voices added after the first lot, each made to happen on purpose: Charlie's and
# Delta's men in their own voices, two men talking in the quiet (and stopping at a shot), the sergeant
# answering a squad picked and an order, men cheering a tank brewed up, a squad routing, the winners
# cheering, the announcer's subtitle and the battle dipping under him
func _voice_test() -> void:
	await _wait(0.5)
	var sp = G.audio.speech
	var out = []
	var bad = 0
	G.pc.force_free = true
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 4})
	await _wait(1.0)
	for k in sp.stats.keys():
		sp.stats[k] = 0
	out.append("styles in the pack: %s" % str(sp.styles.keys()))
	# 1. a man of each side: whose voice
	var vo = {}
	for t in range(4):
		# (far apart, in the four corners, and held still: they're only here to be listened to)
		var q: Vector3 = _free_spot(Vector3(-170 if t % 2 == 0 else 170, 0, -170 if t < 2 else 170))
		var m = spawn_soldier(t, q.x, q.z, "rifle")
		m.set_meta("frozen_ai", true)
		m.order = {"mode": "hold", "point": m.pos}
		for s in G.soldiers:
			if s.team == t and not s.zombie:
				vo[t] = "%s/%s" % [sp.vstyle(s), sp.voice_of(s)]
				break
	out.append("voices by side: %s" % str(vo))
	if not (str(vo.get(2, "")).begins_with("charlie/") and str(vo.get(3, "")).begins_with("delta/") and str(vo.get(0, "")).begins_with("alpha/") and str(vo.get(1, "")).begins_with("bravo/")):
		bad += 1
		out.append("  FAIL: Charlie and Delta should have their own voices")
	# (every one of Charlie's and Delta's voices has the lines Alpha's and Bravo's have)
	for pr in [["jacob", "maurice"], ["vane", "danny"], ["jase", "paisley"], ["peter", "jamie"]]:
		var miss = 0
		for k in sp.lines.get(pr[0], {}).keys():
			if not str(k).begins_with("R|") and not sp.has(pr[1], k):
				miss += 1
		out.append("  %s has %d lines, %s is missing %d of them" % [pr[0], sp.lines.get(pr[0], {}).size(), pr[1], miss])
		if miss > 3:
			bad += 1
	# everyone else away out of the way: a quiet corner with two of Charlie's men
	for s in G.soldiers.duplicate():
		s.pos = Vector3(s.pos.x + 400.0 * (1 if s.pos.x >= 0 else -1), s.pos.y, s.pos.z)
		s.set_meta("frozen_ai", true)
	var p0: Vector3 = _free_spot(Vector3(0, 0, 0))
	var a = spawn_soldier(2, p0.x, p0.z, "rifle")
	var b = spawn_soldier(2, p0.x + 2.0, p0.z + 0.5, "rifle")
	# (ids: one of each voice)
	if a.id % 2 == b.id % 2:
		b = spawn_soldier(2, p0.x + 2.0, p0.z + 1.0, "rifle")
	if a.id % 2 == 1:
		var x = a
		a = b
		b = x
	for s in [a, b]:
		s.set_meta("frozen_ai", true)
		s.order = {"mode": "hold", "point": s.pos}
	await _look(p0 + Vector3(-6, 5, -6), p0)
	await _wait(1.0)
	# 2. talk in the quiet
	G.audio.last_shot = -99.0
	sp.talk_next = 0.0
	var w0 = G.sim_time
	while sp.stats["talk"] == 0 and G.sim_time - w0 < 8.0:
		await _wait(0.25)
	out.append("talk: started %d (calm a %s b %s, ids %d %d)" % [sp.stats["talk"], sp._calm(a), sp._calm(b), a.id, b.id])
	if sp.stats["talk"] == 0:
		bad += 1
		out.append("  FAIL: two calm men side by side never talked")
	else:
		var said_b = false
		var w1 = G.sim_time
		while G.sim_time - w1 < 8.0 and not sp.talk.is_empty():
			if int(sp.talk.get("step", 0)) == 1:
				said_b = true
			await _wait(0.1)
			if sp.talk.is_empty() and not said_b:
				out.append("  (stopped: shot heard %.1f s ago, calm a %s b %s, vis %s %s, supp %.2f %.2f, seen %s %.1f)" % [G.audio._clock() - G.audio.last_shot, sp._calm(a), sp._calm(b), a.vis_t, b.vis_t, a.supp, b.supp, a.has_seen, G.sim_time - a.seen_t])
		out.append("  the answer came: %s; bubbles up %d" % [said_b, G.fx.callouts.size()])
		if not said_b:
			bad += 1
		# again, and a shot cuts it off
		sp.talk_next = 0.0
		var w2 = G.sim_time
		while sp.talk.is_empty() and G.sim_time - w2 < 6.0:
			await _wait(0.25)
		await _wait(0.4)
		var was = not sp.talk.is_empty()
		G.audio.shot(p0 + Vector3(20, 1, 0), G.WEAPONS["rifle"])
		await _wait(0.3)
		out.append("  a second exchange started %s, and after a shot nearby: still talking %s, cut %d" % [was, not sp.talk.is_empty(), sp.stats["talk_cut"]])
		if was and not sp.talk.is_empty():
			bad += 1
			out.append("  FAIL: they kept talking through a shot")
	# 3. the sergeant answering
	G.pc.selection = [a, b]
	G.pc.ack_ms = -99999
	G.pc.ack("move")
	await _wait(0.6)
	var r1 = sp.stats["reply"]
	G.pc._sel_reply(3)
	await _wait(0.6)
	out.append("sergeant: answered an order %d, a squad picked %d (playing %s)" % [r1, sp.stats["reply"] - r1, sp.cmd_player.playing])
	if r1 < 1 or sp.stats["reply"] < 2:
		bad += 1
		out.append("  FAIL: no answer")
	# 4. a tank of theirs brewed up in front of them
	var tk = spawn_vehicle("tank", 1, p0 + Vector3(25, 0, 0), 0.0, false)
	await _wait(0.5)
	tk.destroy(null)
	await _wait(1.5)
	out.append("cheers at a tank: %d" % sp.stats["cheer"])
	if sp.stats["cheer"] < 1:
		bad += 1
	# 5. a squad breaking
	var c = spawn_soldier(2, p0.x + 1.0, p0.z - 1.5, "rifle")
	c.set_meta("frozen_ai", true)
	for s in [a, b, c]:
		s.broken = true
	sp.on_break(c)
	out.append("a rout: %d" % sp.stats["rout"])
	if sp.stats["rout"] < 1:
		bad += 1
	for s in [a, b, c]:
		s.broken = false
	# 6. the announcer: a subtitle, and the battle dipping under him
	G.settings["subtitles"] = true
	sp.ann_cd.clear()
	sp.ann_next = 0.0
	sp.announce("tank", 2, 0.0)
	await _wait(0.6)
	var wbi = AudioServer.get_bus_index("World")
	out.append("announcer: playing %s, subtitle %s \"%s\", duck %.1f dB, world bus %.1f dB" % [sp.ann_player.playing, G.ui.sub.visible, G.ui.sub.text, G.audio.duck, AudioServer.get_bus_volume_db(wbi) if wbi >= 0 else G.audio.world_trim])
	if not G.ui.sub.visible or G.ui.sub.text == "" or G.audio.duck > -3.0:
		bad += 1
		out.append("  FAIL: no subtitle or no dip")
	await _wait(4.0)
	out.append("  after: subtitle %s, duck %.1f dB" % [G.ui.sub.visible, G.audio.duck])
	if G.audio.duck < -1.0:
		bad += 1
	# 7. Charlie wins
	sp.on_end(2)
	out.append("victory cheer: %d" % sp.stats["victory"])
	if sp.stats["victory"] < 1:
		bad += 1
	out.append("crowd sounds in the pack: %s" % str(["cheer0", "cheer3", "victory0", "victory2", "rout0", "rout2"].map(func(n): return G.audio.pack.has(n))))
	for n in ["cheer0", "cheer3", "victory0", "victory2", "rout0", "rout2"]:
		if not G.audio.pack.has(n):
			bad += 1
	out.append("stats %s" % str(sp.stats))
	for l in out:
		print("VOICETEST " + l)
	print("VOICETEST RESULT: %s (%d problems)" % ["PASS" if bad == 0 else "FAIL", bad])
	get_tree().quit()

# --moveprobe [--map=valley --mode=capture --secs=90 --ai=1]: what the men of each side are doing in the
# first minute or two of a battle, every 15 s: how far they've come from their spawn, how fast they're
# going, how many are on the move and what they're doing (task), and how far the flags are.
func _move_probe() -> void:
	await _wait(0.5)
	if _arg("ai", "1") == "1":
		G.settings["ai_side"] = true
	AI.MARCH = _arg("march", "1") == "1"
	FORWARD_START = _arg("fwd", "1") == "1"
	stop_attract()
	G.ui.title.visible = false
	start_game({"map": _arg("map", "valley"), "mode": _arg("mode", "capture"), "size": 10, "limit": 100, "reinforce": true, "armor": "heavy", "reinf_mode": "truck", "teams": 2})
	var t0 = G.sim_time
	var last = {}
	for s in G.soldiers:
		last[s] = s.pos
	print("MOVEPROBE %s/%s: spawns %s %s, flags %s, ai runs [%s, %s]" % [_arg("map", "valley"), _arg("mode", "capture"), str(G.world.spawn[0].round()), str(G.world.spawn[1].round()), str(Obj.points.map(func(p): return Vector2(p["p"].x, p["p"].z).round())), G.ai_runs(0), G.ai_runs(1)])
	while G.sim_time - t0 < float(_arg("secs", "90")):
		await _wait(15.0)
		for team in [0, 1]:
			var men = G.soldiers.filter(func(s): return s.team == team and s.state == "alive" and s.vehicle == null)
			var tasks = {}
			var moving = 0
			var adv = 0.0
			var spd = 0.0
			var mt_null = 0
			var whys = {}
			for s in men:
				tasks[str(s.task)] = int(tasks.get(str(s.task), 0)) + 1
				if s.vel.length() > 0.5:
					moving += 1
				if s.move_target == null:
					mt_null += 1
				adv += G.dist2d(s.pos, G.world.spawn[team])
				spd += G.dist2d(s.pos, last.get(s, s.pos)) / 15.0
				last[s] = s.pos
				if s.task == "hold" and s.order == null:
					var ob: Vector3 = AI.objective_for(s)
					var cm = s.squad.get("cmd") if s.squad != null else null
					var nf = 1e9
					for p in Obj.points:
						nf = minf(nf, G.dist2d(p["p"], s.pos))
					var tag = "obj %.0fm, flag %.0fm, cmd %s, mode-target %s" % [G.dist2d(ob, s.pos), nf, (str(cm["job"]) + (" aim" if cm.has("aim") else "")) if cm != null and G.sim_time <= cm["t"] + 10.0 else "none", Modes.target_for(s) != null]
					whys[tag] = int(whys.get(tag, 0)) + 1
				elif s.task == "hold":
					var ok = ("no order " + str(s.get_meta("hold_ln", 0))) if s.order == null else (str(s.order.get("mode", "?")) + "/" + str(s.order.get("tag", "")) + ("/arrived" if s.order.has("arrived") else "") + ("/%.0fm" % G.dist2d(s.pos, s.order["point"]) if s.order.get("point") != null else ""))
					whys[ok] = int(whys.get(ok, 0)) + 1
			var n = maxf(1.0, men.size())
			if team == 0:
				print("MOVEPROBE t%3.0f shots so far %d" % [G.sim_time - t0, Stats.teams[0]["shots"] + Stats.teams[1]["shots"]])
			print("MOVEPROBE t%3.0f side %d: %d men, %.0f m from spawn on average, %.1f m/s, %d moving, %d with nowhere to go | tasks %s | flags %s | holding because %s" % [G.sim_time - t0, team, men.size(), adv / n, spd / n, moving, mt_null, str(tasks), str(Obj.points.map(func(p): return p["owner"])), str(whys)])
	get_tree().quit()

# --mgtest: one gun against one man of the other side standing in the open (told to hold his fire, kept
# alive), on the open field, at 30, 60 and 100 m: a machine-gun nest, a jeep's gun, an infantry MG and a
# rifleman. Rounds fired and hits in 10 s each.
func _mg_test() -> void:
	await _wait(0.5)
	stop_attract()
	G.ui.title.visible = false
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(1.0)
	for s in G.soldiers.duplicate():
		s.hp = 0.0
		Combat.kill(s, null, false)
	for v in G.vehicles.duplicate():
		v.destroy(null) if v.has_method("destroy") else null
	await _wait(2.0)
	AI.shot_log = []
	Stats.hit_log = []
	var base: Vector3 = _free_spot(G.world.capture + Vector3(-40, 0, 0))
	for what in ["nest", "jeep", "lmg", "rifle"]:
		for r in [30.0, 60.0, 100.0]:
			var tp: Vector3 = _free_spot(base + Vector3(r, 0, 0))
			var man = spawn_soldier(0, tp.x, tp.z, "rifle")
			man.set_meta("hold_fire", 1)
			var gun = null
			var shooter = null
			if what in ["nest", "jeep"]:
				gun = spawn_vehicle(what, 1, base, PI * 0.5, true)
			else:
				shooter = spawn_soldier(1, base.x, base.z, what)
			var s0 = AI.shot_log.size()
			var h0 = Stats.hit_log.size()
			var t0 = G.sim_time
			while G.sim_time - t0 < 10.0:
				await _wait(0.25)
				if is_instance_valid(man):
					man.hp = 100.0
					man.supp = 0.0
			var hits = Stats.hit_log.slice(h0).filter(func(h): return h[0] == 1).size()
			print("MGTEST %-6s at %3.0f m: %4d rounds, %3d hits (%.0f%%) | target %s, %.0f m off now" % [what, r, AI.shot_log.size() - s0, hits, 100.0 * hits / maxf(1.0, AI.shot_log.size() - s0), man.state if is_instance_valid(man) else "gone", G.dist2d(man.pos, base) if is_instance_valid(man) else -1.0])
			for o in [man, shooter]:
				if o != null and is_instance_valid(o):
					o.hp = 0.0
					Combat.kill(o, null, false)
			if gun != null and is_instance_valid(gun):
				for c in gun.seats:
					if c != null and is_instance_valid(c):
						c.hp = 0.0
						Combat.kill(c, null, false)
				gun.queue_free() if not gun.has_method("remove") else gun.remove()
			await _wait(1.0)
	get_tree().quit()

# --rangetest [--map=valley --mode=frontline --secs=120]: how far off the men are when they fire, and
# when they hit: every AI shot by side, gun and range (and whether at a man in sight or at a spot), and
# every hit by the range it was made at.
func _range_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	stop_attract()
	G.ui.title.visible = false
	AI.shot_log = []
	Stats.hit_log = []
	Tactics.STORM_FAR = _arg("storm", "1") == "1"
	start_game({"map": _arg("map", "valley"), "mode": _arg("mode", "frontline"), "size": int(_arg("size", "2")), "limit": 999999, "reinforce": true, "armor": _arg("armor", "normal"), "teams": 2})
	if _arg("calls", "") == "1":
		# (what the automatic test does: armour called in by both sides)
		await _wait(12.0)
		for t in range(2):
			Support.points[t] = 200
		Support.call_in(0, "gunship", G.world.capture)
		Support.call_in(1, "armoredcar", G.world.capture)
		Support.call_in(1, "halftrack", G.world.capture)
		Support.call_in(0, "motorbike", G.world.capture)
	var secs = float(_arg("secs", "120"))
	var t0 = G.sim_time
	var first = -1.0
	while G.sim_time - t0 < secs:
		await _wait(1.0)
		if first < 0.0 and not AI.shot_log.is_empty():
			first = G.sim_time - t0
	var bands = [0.0, 30.0, 60.0, 100.0, 150.0, 250.0, 9999.0]
	var bn = func(d): 
		for i in range(bands.size() - 1):
			if d < bands[i + 1]:
				return i
		return bands.size() - 2
	print("RANGETEST %s/%s %.0f s: first shot at %.0f s, %d AI shots, %d hits" % [_arg("map", "valley"), _arg("mode", "frontline"), secs, first, AI.shot_log.size(), Stats.hit_log.size()])
	for team in [0, 1]:
		var guns = {}
		for sh in AI.shot_log:
			if sh[0] != team:
				continue
			var k = "%s/%s" % [sh[1], sh[4]]
			if not guns.has(k):
				guns[k] = [0, 0, 0, 0, 0, 0]
			guns[k][bn.call(sh[2])] += 1
		var hits = {}
		for h in Stats.hit_log:
			if h[0] != team:
				continue
			if not hits.has(h[1]):
				hits[h[1]] = [0, 0, 0, 0, 0, 0]
			hits[h[1]][bn.call(h[2])] += 1
		print("RANGETEST side %d shots by gun/how, ranges <30 30-60 60-100 100-150 150-250 250+:" % team)
		var ks = guns.keys()
		ks.sort_custom(func(a, b): return guns[a].reduce(func(x, y): return x + y) > guns[b].reduce(func(x, y): return x + y))
		for k in ks:
			print("RANGETEST   %-22s %s" % [k, str(guns[k])])
		for k in hits:
			print("RANGETEST   hits %-16s %s" % [k, str(hits[k])])
	print("RANGETEST squad events %s | tactics %s | dead %d v %d" % [str(Squad.events), str(Tactics.events), Stats.teams[0].get("deaths", -1), Stats.teams[1].get("deaths", -1)])
	print("RANGETEST friendly fire %s | %s" % [str(Stats.teams.map(func(x): return int(x["teamkills"]))), "; ".join(Stats.tk_log.slice(-10))])
	get_tree().quit()

# --walktest [--map= --mode= --rounds=3]: the player test's "walk as the soldier", for every man of side 0
# on his feet in turn, a few times through a battle: take him over, hold W for 2.5 s facing the way the
# camera comes up, and how far he goes. Anyone who goes less than 2 m is printed with what might be
# holding him (a wall ahead, his stance, a wound, a building, a ladder, what he was doing).
func _walk_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	stop_attract()
	G.ui.title.visible = false
	seed(int(_arg("seed", "5")))
	start_game({"map": _arg("map", "town"), "mode": _arg("mode", "capture"), "size": 2, "limit": 999999, "reinforce": true, "armor": "normal", "teams": 2})
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _arg("case", "") == "help":
		# a man helping a wounded mate along, taken over
		var hp0: Vector3 = _free_spot(G.world.rally_point(0) + Vector3(0, 0, 12))
		var wd = spawn_soldier(0, hp0.x, hp0.z, "rifle")
		var hl = spawn_soldier(0, hp0.x + 3.0, hp0.z, "rifle")
		await _wait(0.5)
		wd.set_meta("leg_wound", true)
		wd.remove_meta("help_ask_t")
		var tries_h = 0
		while hl.task != "help_walk" and tries_h < 40:
			AI._help_walk(wd)
			tries_h += 1
			await _wait(0.25)
		print("WALKTEST help: helper task %s after %d tries" % [str(hl.task), tries_h])
		await _wait(2.0)
		G.pc.possess(hl)
		await _wait(0.5)
		var p0h = hl.pos
		_pt_key(KEY_W, true)
		for k in range(10):
			await _wait(0.25)
			print("WALKTEST   %.2f s: moved %.1f m, want %s vel %s task %s metas %s" % [k * 0.25, G.dist2d(hl.pos, p0h), str(hl.want.round()), str(hl.vel.round()), str(hl.task), str(hl.get_meta_list())])
		_pt_key(KEY_W, false)
		get_tree().quit()
		return
	var tries = 0
	var stuck = 0
	for r in range(int(_arg("rounds", "3"))):
		await _wait(20.0)
		var men = G.soldiers.filter(func(s): return s.team == 0 and s.state == "alive" and s.vehicle == null)
		for u in men:
			if not is_instance_valid(u) or u.state != "alive" or u.vehicle != null:
				continue
			var before = {"task": str(u.task), "prone": u.prone, "crouch": u.crouch, "cover": u.cover != null, "in_bld": Doors.building_at(u.pos) >= 0, "ladder": u.get("ladder") != null if "ladder" in u else false, "supp": u.supp, "leg": u.has_meta("leg_wound"), "carry": u.carrying != null, "drag": u.dragging != null, "grab": u.grab_t}
			G.pc.possess(u)
			await _wait(0.6)
			if G.player != u:
				continue
			var p0 = u.pos
			var at = u.pos + Vector3(0, 0.9, 0)
			var fwd = Vector3(sin(G.pc.cam_yaw), 0, cos(G.pc.cam_yaw))
			var wall = G.ray(at, at + fwd * 2.0, G.L_WORLD)
			_pt_key(KEY_W, true)
			await _wait(2.5)
			_pt_key(KEY_W, false)
			var d = G.dist2d(u.pos, p0)
			tries += 1
			if d < 2.0:
				stuck += 1
				# (and turned round, the other way: can he walk at all?)
				G.pc.cam_yaw += PI
				var p1 = u.pos
				_pt_key(KEY_W, true)
				await _wait(2.5)
				_pt_key(KEY_W, false)
				print("WALKTEST   turned round he went %.1f m" % G.dist2d(u.pos, p1))
				print("WALKTEST %.1f m: %s %s at (%.0f, %.1f up, %.0f) ground below %.1f | wall ahead %s | state %s prone %s/%s crouch %.1f | before %s | now want %s vel %s" % [d, u.cls, u.sname, u.pos.x, u.pos.y, u.pos.z, G.world.ground_y(u.pos.x, u.pos.z),
					"%.1f m" % at.distance_to(wall.position) if not wall.is_empty() else "no", u.state, u.prone, u.p_prone, u.crouch, str(before), str(u.want.round()), str(u.vel.round())])
			if is_instance_valid(u) and G.player == u:
				G.pc.leave_soldier()
			await _wait(0.3)
	print("WALKTEST RESULT: %d of %d walked less than 2 m" % [stuck, tries])
	get_tree().quit()

# --ceasetest: a battle ended part way (as if won): in the 20 s after, how many shots, grenades, shells and
# fire missions, how far the men walk, and do the medics still treat the wounded. Then "Keep fighting":
# does the shooting start again.
func _cease_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	stop_attract()
	G.ui.title.visible = false
	start_game({"map": _arg("map", "town"), "mode": "capture", "size": int(_arg("size", "3")), "limit": 999999, "reinforce": true, "armor": "normal", "teams": 2})
	await _wait(float(_arg("after", "35")))
	var shots0 = Stats.teams[0]["shots"] + Stats.teams[1]["shots"]
	var b0 = int(Combat.last_boom["t"] * 1000.0)
	print("CEASETEST before: %d shots in %.0f s, alive %d" % [shots0, G.sim_time, G.soldiers.filter(func(s): return s.state == "alive").size()])
	end_game(0)
	await _wait(1.0)
	var shots1 = Stats.teams[0]["shots"] + Stats.teams[1]["shots"]
	var pos0 = {}
	for s in G.soldiers:
		if s.state == "alive" and s.vehicle == null:
			pos0[s] = s.pos
	var booms = 0
	var treated = 0
	var lb = Combat.last_boom["t"]
	var hurt0 = G.soldiers.filter(func(s): return s.state in ["wounded", "down"]).size()
	for k in range(20):
		await _wait(1.0)
		if Combat.last_boom["t"] != lb:
			booms += 1
			lb = Combat.last_boom["t"]
		treated += G.soldiers.filter(func(s): return s.state == "alive" and s.task == "medic").size()
	var shots2 = Stats.teams[0]["shots"] + Stats.teams[1]["shots"]
	var walked = 0.0
	var walkers = 0
	for s in pos0:
		if is_instance_valid(s) and s.state == "alive":
			var d = G.dist2d(s.pos, pos0[s])
			if d > 3.0 and s.cls != "medic":
				walkers += 1
				print("CEASETEST   moved %.0f m: %s %s, task %s, broken %s, order %s, why %s" % [d, s.cls, s.state, str(s.task), s.broken, str(s.order), str(s.get_meta("go_why", ""))])
			walked = maxf(walked, d if s.cls != "medic" else 0.0)
	var causes = {}
	for rb in Combat.recent_booms:
		if float(rb[0]) > G.sim_time - 21.0:
			causes[str(rb[2])] = int(causes.get(str(rb[2]), 0)) + 1
	print("CEASETEST   what went off after: %s" % str(causes))
	print("CEASETEST cease-fire %s: %d shots in the 20 s after (and %d in the second it began), %d seconds with a new explosion, wounded %d, medic-seconds at work %d, men (not medics) who moved more than 3 m %d of %d, furthest %.0f m" % [G.ceasefire, shots2 - shots1, shots1 - shots0, booms, hurt0, treated, walkers, pos0.size(), walked])
	# Keep fighting
	G.mode = "sandbox"
	G.over = false
	G.ceasefire = false
	await _wait(20.0)
	var shots3 = Stats.teams[0]["shots"] + Stats.teams[1]["shots"]
	print("CEASETEST after Keep fighting: %d shots in 20 s" % (shots3 - shots2))
	var ok = shots2 - shots1 <= 2 and booms <= 2 and shots3 - shots2 > 10 and walkers <= 2
	print("CEASETEST RESULT: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit()

# --linesample [--mins=3] [--out=FILE]: which of the men's shouts have no recording. Several kinds of battle
# left to run with the words over heads off (so every shout goes to the voices, however far off), and at
# the end each line said with no recording, by side, with how often: written to FILE as JSON.
func _line_sample() -> void:
	await _wait(0.5)
	var mins = float(_arg("mins", "3"))
	var out = _arg("out", "/tmp/linesample.json")
	G.settings["ai_side"] = true
	G.settings["callouts"] = false
	stop_attract()
	G.ui.title.visible = false
	var sp = G.audio.speech
	var said = {}
	var L = [{"map": "town", "mode": "capture"}, {"map": "field", "mode": "capture", "teams": 4 if _arg("fac", "") == "" else 2}, {"map": "valley", "mode": "assault"},
		{"map": "city", "mode": "destroy", "armor": "heavy"}, {"map": "town", "mode": "horde"}, {"map": "river", "mode": "frontline"},
		{"map": "factory", "mode": "siege"}, {"map": "office", "mode": "capture"}, {"map": "forest", "mode": "general", "night": true}]
	for b in L:
		var o = {"map": b["map"], "mode": b["mode"], "size": 1, "limit": 999999, "reinforce": true, "armor": b.get("armor", "normal"), "teams": b.get("teams", 2),
			"factions": (_arg("fac", "army,army") + ",army,army").split(",")}
		if b.get("night", false):
			G.time_over = "night"
		start_game(o)
		var t0 = G.sim_time
		var n0 = sp.stats["shouts"]
		while G.sim_time - t0 < mins * 60.0 and not G.over:
			await _wait(1.0)
		G.time_over = ""
		print("LINESAMPLE %s/%s: %d shouts, %d with no recording so far (%d different)" % [b["map"], b["mode"], sp.stats["shouts"] - n0, sp.stats["no_line"], sp.missed.size()])
	var f = FileAccess.open(out, FileAccess.WRITE)
	f.store_string(JSON.stringify(sp.missed, " "))
	f.close()
	print("LINESAMPLE done: %d shouts, %d spoken or too far, %d with no recording, %d different lines -> %s" % [sp.stats["shouts"], sp.stats["shouts"] - sp.stats["no_line"], sp.stats["no_line"], sp.missed.size(), out])
	get_tree().quit()

# --voicetest2: the second lot. Your officer's orders before the sergeant's answer; held orders and GO;
# pilots on the net; a tank crew talking; a taunt shouted across and answered; the tutorial narrated; the
# recorded engines, an aircraft, a fire, rain and the trees.
func _voice_test2() -> void:
	await _wait(0.5)
	var sp = G.audio.speech
	var out = []
	var bad = 0
	stop_attract()
	G.ui.title.visible = false
	G.pc.force_free = true
	start_game({"map": "forest", "mode": "commander", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(1.0)
	for k in sp.stats.keys():
		sp.stats[k] = 0
	out.append("pilots %s, officers %s" % [str(sp.pilots), str(sp.officers)])
	var p0: Vector3 = _free_spot(G.world.rally_point(0) + Vector3(0, 0, 10))
	var men = []
	AI.batch_begin()
	for i in range(4):
		men.append(spawn_soldier(0, p0.x + i * 1.5, p0.z, "rifle"))
	AI.batch_end()
	await _look(p0 + Vector3(-8, 6, -8), p0)
	await _wait(0.5)
	# 1. an order: officer, then sergeant
	G.pc.set_rts(true)
	G.pc.selection = men.duplicate()
	for s in men:
		s.order = {"mode": "move", "point": p0 + Vector3(20, 0, 0)}
	G.pc.ack_ms = -99999
	G.pc.ack("move")
	var q0 = sp.cmd_q.size()
	await _wait(3.5)
	out.append("an order: %d lines queued (officer's number %d), officer %d, sergeant %d" % [q0, G.pc._sel_number(), sp.stats["officer"], sp.stats["reply"]])
	if sp.stats["officer"] < 1 or sp.stats["reply"] < 1 or q0 < 3:
		bad += 1
		out.append("  FAIL: expected the officer's two lines and the sergeant's answer")
	# 2. held orders and GO
	G.pc.plan_mode = true
	for s in men:
		s.order = {"mode": "move", "point": p0 + Vector3(0, 0, 25)}
	G.pc.ack_ms = -99999
	G.pc.ack("move")
	var waiting = men.filter(func(s): return s.order != null and s.order.get("tag", "") == "wait").size()
	out.append("held: %d men waiting, %d held orders, %d markers" % [waiting, G.pc.held.size(), G.pc.held_marks.size()])
	G.pc.go_all()
	var going = men.filter(func(s): return s.order != null and s.order.get("mode", "") == "move" and G.dist2d(s.order["point"], p0 + Vector3(0, 0, 25)) < 1.0).size()
	out.append("  after GO: %d men on their way, held now %d" % [going, G.pc.held.size()])
	if waiting != 4 or going != 4 or not G.pc.held.is_empty():
		bad += 1
		out.append("  FAIL: held orders")
	G.pc.plan_mode = false
	await _wait(2.5)
	# 3. a pilot on the net
	var c0 = sp.stats["pilot"]
	sp.chat_next = 0.0
	sp.pilot(0, "in")
	await _wait(3.0)
	out.append("pilot lines: %d (chat on %s)" % [sp.stats["pilot"] - c0, sp.chat_on()])
	if sp.stats["pilot"] - c0 < 1:
		bad += 1
	# 5. a taunt across: one of ours who knows where they are, one of theirs there
	var a = men[0]
	for s in men:
		s.set_meta("frozen_ai", true)
		AI.stop_move(s)
	G.pc.set_rts(false)
	await _look(a.pos + Vector3(-6, 4, -6), a.pos)
	var e_at: Vector3 = _free_spot(a.pos + Vector3(0, 0, 60))
	var foe = spawn_soldier(1, e_at.x, e_at.z, "rifle")
	foe.set_meta("frozen_ai", true)
	a.has_seen = true
	a.seen_t = G.sim_time
	a.last_seen = foe.pos
	a.vis_t = null
	a.supp = 0.0
	G.audio.last_shot = -99.0
	sp.taunt_next = 0.0
	sp.talk.clear()
	var w0 = G.sim_time
	# (25 s, not 12: the answer comes a second or so after the shout has finished, and a chat between the
	# men nearby holds the taunt back until it's over. And no shots anywhere meanwhile: a shot heard between
	# the taunt and the answer cuts the answer, as it should in a battle, and the AI commander's men
	# elsewhere on the map fired now and then. It failed one run in three with the machine busy)
	var t1 = -1.0
	var cf0 = G.ceasefire
	G.ceasefire = true
	while sp.stats["taunt"] < 2 and G.sim_time - w0 < 25.0:
		if t1 < 0.0 and sp.stats["taunt"] >= 1:
			t1 = G.sim_time - w0
		a.vis_t = null
		a.has_seen = true
		a.seen_t = G.sim_time
		a.last_seen = foe.pos
		G.audio.last_shot = -99.0
		await get_tree().process_frame
	G.ceasefire = cf0
	out.append("taunts: %d (a shout and the answer; %.0f m off, ear %.0f m; the shout at %.1f s, the answer by %.1f s; answers cut by a shot %d, answerer gone %d)" % [sp.stats["taunt"], G.dist2d(a.pos, foe.pos), G.audio.cam_dist(a.pos), t1, G.sim_time - w0, int(sp.stats.get("taunt_cut_shot", 0)), int(sp.stats.get("taunt_cut_gone", 0))])
	if sp.stats["taunt"] < 2:
		out.append("  why: talk_on %s talk %d next %.1f now %.1f shot %.1f state %s player %s veh %s broken %s vis %s supp %.2f seen %s/%.1f dl %.0f take %s/%s q %s" % [sp.talk_on(), sp.talk.size(), sp.taunt_next, sp._clock(), G.audio.last_shot, a.state, a.is_player, a.vehicle, a.broken, a.vis_t, a.supp, a.has_seen, G.sim_time - a.seen_t, G.dist2d(a.last_seen, a.pos), sp._take(sp.voice_of(a), "X|t"), sp._take(sp.voice_of(foe), "X|r"), str(sp.taunt_q)])
	if sp.stats["taunt"] < 2:
		bad += 1
	# 4. a tank crew
	var tk = spawn_vehicle("tank", 0, _free_spot(p0 + Vector3(6, 0, 6)), 0.0, true)
	await _wait(1.0)
	sp.crew_next = 0.0
	var c1 = sp.stats["crew"]
	sp.crew(tk, "K|tank", "K|ident", true)
	var w1 = G.sim_time
	while sp.stats["crew"] - c1 < 2 and G.sim_time - w1 < 9.0:
		await _wait(0.25)
	out.append("tank crew lines: %d (voices %s)" % [sp.stats["crew"] - c1, str(sp._crew_voices(tk))])
	if sp.stats["crew"] - c1 < 2:
		bad += 1
	# 6. the narrator
	sp.narrate(2)
	await _wait(0.3)
	out.append("narrated: %d, playing %s" % [sp.stats["narrated"], sp.ann_player.playing])
	if sp.stats["narrated"] < 1:
		bad += 1
	# 7. engines, an aircraft, a fire, rain, the trees
	G.pc.set_rts(true)
	await _wait(0.5)
	var ep: Vector3 = G.audio.ear_pos
	var jp = spawn_vehicle("jeep", 0, _free_spot(ep + Vector3(-6, 0, 4)), 0.0, true)
	G.audio.air_engine(12345, p0 + Vector3(0, 60, 0), "heli")
	G.fx.flame_puff(ep + Vector3(3, 0.5, 3), Vector3.UP, 0.5)
	Weather.kind = "rain"
	for k in range(30):
		G.audio.air_engine(12345, p0 + Vector3(k * 2.0, 60, 0), "heli")
		if k % 5 == 0:
			G.fx.flame_puff(ep + Vector3(3, 0.5, 3), Vector3.UP, 0.5)
		await _wait(0.1)
	await _wait(2.5)
	Weather.kind = "clear"
	# night: the crickets, and the dog (made to bark now)
	G.time_over = "night"
	G.audio.dog_t = 0.0
	await _wait(3.0)
	G.time_over = ""
	var L = G.audio.stats_loops
	out.append("loops: engines %d, aircraft %d, fires %d, rain %.2f, trees %.2f (%d trees near), night %.2f, dogs %d" % [L["ground"], L["air"], L["fire"], L["rain"], L["forest"], G.audio.trees_near, L["night"], L["dogs"]])
	if L["ground"] < 1 or L["air"] < 1 or L["fire"] < 1 or L["rain"] < 0.5 or L["night"] < 0.3 or L["dogs"] < 1:
		bad += 1
		out.append("  FAIL: a loop didn't play")
	out.append("pack: %s" % str(["eng_tank", "eng_heli", "eng_plane", "amb_rain", "amb_night", "amb_forest", "amb_dog", "fire"].map(func(n): return G.audio.pack.has(n))))
	for n in ["eng_tank", "eng_truck", "eng_jeep", "eng_bike", "eng_heli", "eng_plane", "amb_rain", "amb_night", "amb_forest", "amb_dog", "fire"]:
		if not G.audio.pack.has(n):
			bad += 1
	out.append("stats %s" % str(sp.stats))
	for l in out:
		print("VOICETEST2 " + l)
	print("VOICETEST2 RESULT: %s (%d problems)" % ["PASS" if bad == 0 else "FAIL", bad])
	get_tree().quit()

# --helmettest: a man's helmet knocked off and landing a couple of metres away: does he (or a mate) go
# and put it back on, and does one of the other side's men leave it alone
func _helmet_test() -> void:
	await _wait(0.5)
	G.pc.force_free = true
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(1.0)
	var p0: Vector3 = _free_spot(Vector3(0, 0, 0))
	var a = spawn_soldier(0, p0.x, p0.z, "rifle")
	var q: Vector3 = _free_spot(Vector3(0, 0, 200))
	var e = spawn_soldier(1, q.x, q.z, "rifle")
	for s in [a, e]:
		s.order = {"mode": "hold", "point": s.pos}
	await _wait(1.5)
	var hb = Helmets.bare(a)
	a.drop_helmet(Vector3(0.8, 0.5, 0.0), 4.0, true)
	await _wait(0.2)
	var out = ["before: bare %s; after the knock: bare %s, loose %d" % [hb, Helmets.bare(a), Helmets.loose.size()]]
	var w0 = G.sim_time
	var went = false
	var tl = 0.0
	while G.sim_time - w0 < 20.0 and Helmets.bare(a):
		if a.has_meta("helm_go"):
			went = true
		await _wait(0.1)
		if G.sim_time - tl > 1.0 and not Helmets.loose.is_empty() and is_instance_valid(Helmets.loose[0]):
			tl = G.sim_time
			var rb = Helmets.loose[0]
			print("HELMETTEST   t %.1f him %s helmet %s (frozen %s) going %s move_target %s task %s" % [G.sim_time - w0, str(a.pos.snapped(Vector3.ONE * 0.1)), str(rb.global_position.snapped(Vector3.ONE * 0.1)), rb.freeze, a.has_meta("helm_go"), str(a.move_target), str(a.task)])
	var rb_left = Helmets.loose.size()
	if rb_left > 0 and is_instance_valid(Helmets.loose[0]):
		var rb = Helmets.loose[0]
		out.append("(the helmet: %.1f m off, %.1f m up from his feet, moving %.2f, team %s; him: calm %s state %s task %s vis %s supp %.2f busy %s hand %s)" % [G.dist2d(rb.global_position, a.pos), rb.global_position.y - a.pos.y, rb.linear_velocity.length(), str(rb.get_meta("helm_team", -1)), Helmets._calm(a), a.state, str(a.task), a.vis_t, a.supp, ClassAI.busy(a), a.hand_t])
	out.append("last given up: %s" % Helmets.why)
	out.append("went for it %s; back on his head %s after %.1f s; helmets put back %d; loose now %d; the enemy bare %s" % [went, not Helmets.bare(a), G.sim_time - w0, Soldier.helmets_on, rb_left, Helmets.bare(e)])
	var bits = 0
	for ch in a.parts[2].get_children():
		if ch.has_meta("helmet"):
			bits += 1
	out.append("helmet pieces on his head: %d, hands free %s, task %s" % [bits, a.hand_t == null, str(a.task)])
	var ok = went and not Helmets.bare(a) and rb_left == 0 and bits >= 3 and a.hand_t == null
	for l in out:
		print("HELMETTEST " + l)
	print("HELMETTEST RESULT: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit()

# --treetest: shells on a tree with men lying round it (burst in the branches: splinters come down on
# them, the tree loses limbs) against the same shells on open ground beside men behind a low wall
func _tree_test() -> void:
	await _wait(0.5)
	G.pc.force_free = true
	start_game({"map": _arg("map", "field"), "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(1.0)
	var tree = null
	for c in G.world.cols:
		if c.alive and c.has_meta("tree") and c.has_meta("crown0") and not c.has_meta("dead_tree") and absf(c.lo.x) < 200.0 and absf(c.lo.z) < 200.0:
			tree = c
			break
	if tree == null:
		print("TREETEST no tree on this map")
		print("TREETEST RESULT: FAIL")
		get_tree().quit()
		return
	var tp = Vector3((tree.lo.x + tree.hi.x) * 0.5, tree.lo.y, (tree.lo.z + tree.hi.z) * 0.5)
	var crown = tree.vis.size() - int(tree.get_meta("crown0"))
	var men = []
	for k in range(8):
		var a = k * TAU / 8.0
		var q = tp + Vector3(cos(a), 0, sin(a)) * (6.0 + (k % 2) * 3.0)
		var m = spawn_soldier(0, q.x, q.z, "rifle")
		m.set_meta("frozen_ai", true)
		m.order = {"mode": "hold", "point": m.pos}
		m.prone = true
		men.append(m)
	await _look(tp + Vector3(-20, 14, -20), tp + Vector3(0, 3, 0))
	await _wait(1.5)
	var hp0 = 0.0
	for m in men:
		hp0 += m.hp
	for k in range(3):
		Combat.shell_at(tp + Vector3(0.8, 0, 0.5), 0.0, 0.3 + k * 1.5, null, 1.35, 1)
	await _wait(5.5)
	var hp1 = 0.0
	var dead = 0
	for m in men:
		if not is_instance_valid(m) or m.state == "dead":
			dead += 1
		else:
			hp1 += m.hp
	var out = []
	out.append("tree %.1f m tall, crown pieces %d: bursts %d, limbs off it %d, still standing %s" % [float(tree.get_meta("tree")), crown, Combat.tree_bursts, int(tree.get_meta("stripped", 0)), tree.alive])
	out.append("eight men lying 6-9 m round it: splinter hits %d, dead %d, health lost by the rest %.0f of %.0f" % [Combat.splinter_hits, dead, hp0 - hp1 - dead * 100.0, hp0])
	var ok = Combat.tree_bursts >= 3 and int(tree.get_meta("stripped", 0)) >= 2 and Combat.splinter_hits >= 2
	for l in out:
		print("TREETEST " + l)
	print("TREETEST RESULT: %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit()

# --razetest: destroy-their-base on the city, nobody about but six of side 1's men 30 m from side 0's HQ:
# do they set about it (they used to stand there; only commander battles had men raze an HQ)
func _raze_test() -> void:
	await _wait(0.5)
	stop_attract()
	G.ui.title.visible = false
	start_game({"map": _arg("map", "city"), "mode": "destroy", "size": 0, "limit": G.default_limit("destroy"), "reinforce": false, "armor": "none", "teams": 2})
	await _wait(1.0)
	var h = Build.hq(0)
	if h == null:
		print("RAZETEST no HQ")
		get_tree().quit()
		return
	var to = G.flat(Vector3.ZERO - h["p"]).normalized()
	var men = []
	for k in range(6):
		var q: Vector3 = _free_spot(h["p"] + to * 30.0 + Vector3(to.z, 0, -to.x) * (k - 2.5) * 2.0)
		var m = spawn_soldier(1, q.x, q.z, "rifle" if k > 0 else "smg")
		m.satchels = 1 if k == 0 else 0
		men.append(m)
	var hq0 = Obj._hq_left(0)
	var sum0 = 0.0
	for c in h["cols"]:
		sum0 += c.hp
	for k in range(6):
		await _wait(10.0)
		var razing = men.filter(func(m): return is_instance_valid(m) and m.task == "raze").size()
		var hps = h["cols"].filter(func(c): return c.alive).map(func(c): return int(c.hp))
		print("RAZETEST %d s: HQ %d%% left, %d men razing, its parts' hp %s, satchels left %d" % [(k + 1) * 10, Obj._hq_left(0), razing, str(hps), men[0].satchels if is_instance_valid(men[0]) else -1])
	var sum1 = 0.0
	for c in h["cols"]:
		sum1 += maxf(c.hp, 0.0) if c.alive else 0.0
	print("RAZETEST RESULT: %s (HQ %d%% -> %d%%, its parts' strength %d%% left)" % ["PASS" if sum1 < sum0 * 0.8 else "FAIL", hq0, Obj._hq_left(0), int(100.0 * sum1 / sum0)])
	get_tree().quit()

# --hqwatch [--map=city] [--mins=8]: a destroy-their-base battle as the matrix plays it, watched every 20 s:
# each side's plan (forming up, assaulting), men up, how close the nearest of them has got to the enemy
# HQ, and how much of each HQ is left. (The matrix's three minutes on the city never scratched either HQ.)
func _hq_watch_test() -> void:
	await _wait(0.5)
	stop_attract()
	G.ui.title.visible = false
	seed(int(_arg("seed", "1040")))
	start_game({"map": _arg("map", "city"), "mode": "destroy", "size": int(_arg("size", "20")), "limit": G.default_limit("destroy"), "reinforce": true, "reinf_mode": "truck", "armor": "light", "teams": 2})
	await _wait(1.0)
	var mins = float(_arg("mins", "8"))
	var first_hit = -1.0
	var hq0 = [Obj._hq_left(0), Obj._hq_left(1)]
	var hqp = []
	for t in range(2):
		var h = Build.hq(t)
		hqp.append(h["p"] if h != null else Vector3.ZERO)
	print("HQWATCH HQs at %s and %s, %d m apart; map %s" % [str(hqp[0].snapped(Vector3.ONE)), str(hqp[1].snapped(Vector3.ONE)), int(G.dist2d(hqp[0], hqp[1])), str(G.world.bounds)])
	var t0 = G.sim_time
	while G.sim_time - t0 < mins * 60.0 and not G.over:
		await _wait(20.0)
		var line = "HQWATCH %3d s:" % int(G.sim_time - t0)
		for t in range(2):
			var up = 0
			var near = 1e9
			var o = 1 - t
			for s in G.soldiers:
				if s.team == t and s.state == "alive" and not s.zombie:
					up += 1
					near = minf(near, G.dist2d(s.pos, hqp[o]))
			var pl = Commander.plans[t] if t < Commander.plans.size() else null
			line += "  side %d: %s, %d up, nearest %d m from their HQ, our HQ %d%%" % [t, "-" if pl == null else str(pl.get("phase", "?")), up, int(near), Obj._hq_left(t)]
		print(line)
		if first_hit < 0.0 and (Obj._hq_left(0) < hq0[0] or Obj._hq_left(1) < hq0[1]):
			first_hit = G.sim_time - t0
	print("HQWATCH first damage to an HQ at %s; over %s; shells %s" % ["never" if first_hit < 0.0 else "%d s" % int(first_hit), G.over, str(G.bal.get("boom: artillery", 0))])
	get_tree().quit()

# --titlepanels: everything that opens from the title screen, opened with the battle behind it running:
# none of it may come up see-through. (While that battle plays the rest of the HUD is made see-through,
# and seven of the title's own panels were too, the zombie horde setup among them.)
func _title_panels_test() -> void:
	await _wait(2.0)
	if not G.attract:
		start_attract()
	await _wait(2.0)
	var bad = []
	for e in [["_show_horde", []], ["_show_hive", []], ["_show_record", []], ["_show_news", []], ["_show_playtest", []],
			["_show_settings", []], ["_show_sounds", []], ["_show_daily", []], ["_show_slots", [false]], ["_show_scenario", []],
			["_show_teams", []], ["_show_campaign", []]]:
		if not G.ui.has_method(e[0]):
			continue
		var before = G.ui.root.get_children()
		G.ui.callv(e[0], e[1])
		await _wait(0.4)
		var see = []
		for c in G.ui.root.get_children():
			if c is PanelContainer and c.visible and c.modulate.a < 0.5 and not (c in before):
				see.append(c.get_index())
		print("TITLEPANELS %s: %s" % [e[0], "see-through" if not see.is_empty() else "fine"])
		if not see.is_empty():
			bad.append(e[0])
	print("TITLEPANELS RESULT: %s (battle behind the title running: %s)" % ["PASS" if bad.is_empty() and G.attract else "FAIL: " + ", ".join(bad), G.attract])
	get_tree().quit()

func _perf_run() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	if _arg("no3d", "0") == "1":
		get_viewport().disable_3d = true
	seed(7)
	Soldier.PERF = true
	start_game({"map": _arg("map", "town"), "mode": _arg("mode", "commander"), "size": int(_arg("size", "40")), "limit": 999, "reinforce": true, "armor": _arg("armor", "light"), "reinf_mode": "truck", "teams": 2,
		"factions": (_arg("fac", "army,army") + ",army,army").split(",")})
	G.pc.free_pos = Vector3(0, 60, 0)
	await _wait(float(_arg("warm", "40")))
	var rounds = int(_arg("rounds", "3"))
	var tot = 0
	var small = 0
	var ranged = 0
	var cnt = 0
	for s in G.soldiers:
		if s.state != "alive":
			continue
		cnt += 1
		var nodes = []
		for b in s.parts:
			nodes.append_array(b.find_children("*", "GeometryInstance3D", true, false))
		if s.gun_node != null:
			nodes.append_array(s.gun_node.find_children("*", "GeometryInstance3D", true, false))
		for g in nodes:
			tot += 1
			if g.visibility_range_end > 0.0:
				ranged += 1
			var ab: AABB = g.get_aabb()
			var sc: Vector3 = g.scale
			if maxf(ab.size.x * sc.x, maxf(ab.size.y * sc.y, ab.size.z * sc.z)) < 0.17:
				small += 1
	var drawn_far = 0
	var nfar = 0
	for s in G.soldiers:
		if s.state == "alive" and s.detail_hidden:
			nfar += 1
			for b in s.parts:
				for g in b.find_children("*", "GeometryInstance3D", true, false):
					if g.visible and g.visibility_range_end <= 0.0:
						drawn_far += 1
			if s.gun_node != null:
				for g in s.gun_node.find_children("*", "GeometryInstance3D", true, false):
					if g.visible and g.visibility_range_end <= 0.0:
						drawn_far += 1
	print("PERF meshes per man %.1f, of which small (under 17 cm) %.1f, already hidden at range %.1f | far-off men: %d, pieces drawn each %.1f" % [tot / maxf(cnt, 1.0), small / maxf(cnt, 1.0), ranged / maxf(cnt, 1.0), nfar, drawn_far / maxf(nfar, 1.0)])
	for k in range(rounds):
		tick_us = 0
		tick_n = 0
		prof = [0, 0]
		prof2 = [0, 0, 0, 0, 0, 0]
		Soldier.pf = [0, 0, 0, 0]
		Soldier.pfx = [0, 0]
		AI.pf = {}
		G.hp = {}
		# (how the time divides: physics steps run, pictures drawn and wall-clock seconds over the window)
		if "--nophys" in G.user_args():
			PhysicsServer3D.set_active(false)      # (an experiment: what a step costs with the physics engine itself switched off)
		var pf0 = Engine.get_physics_frames()
		var df0 = Engine.get_process_frames()
		var w0 = Time.get_ticks_msec()
		var phys_sum = 0.0
		var phys_n = 0
		var secs_w = float(_arg("secs", "20"))
		var tw0 = G.sim_time
		var near_cam = "--near" in G.user_args()
		# (experiments: the camera turned to the sky so nothing of the battle is drawn; the whole HUD hidden)
		var look_away = "--lookaway" in G.user_args()
		if "--nohud" in G.user_args():
			G.ui.root.visible = false
		var sim_n = 0
		var sim_k = 0
		# (--hudab: every other round with the HUD hidden, so what it costs is measured in one sitting on
		# one machine: from one visit to the next a browser's timing has differed by a factor of two)
		if "--hudab" in G.user_args():
			G.ui.root.visible = k % 2 == 0
			print("PERF %d: the HUD is %s for this round" % [k, "showing" if k % 2 == 0 else "hidden"])
		var cv_sum = 0
		var cv_obj = 0
		var v3_sum = 0
		var sh_sum = 0
		for hide in _arg("hide", "").split(",", false):
			var hn = G.ui.get(hide)
			if hn != null and hn is CanvasItem:
				hn.visible = false
				hn.set_process(false)
				print("PERF hidden: ", hide)
		var overview = "--overview" in G.user_args()
		while G.sim_time - tw0 < secs_w:
			await get_tree().process_frame
			# (the commander view over the middle of the fighting, as a player watching it would have it)
			if overview:
				var oc = Vector3.ZERO
				var on = 0
				for m in G.soldiers:
					if m.state == "alive":
						oc += m.pos
						on += 1
				if on > 0:
					G.pc.rts_focus = oc / on
					G.pc.rcam_focus = oc / on
					G.pc.rts_dist = float(_arg("odist", "110"))
					G.pc.rcam_dist = float(_arg("odist", "110"))
			if look_away:
				G.pc.free_pitch = 1.35
			if near_cam:
				# (the camera down among them, where most of the living are inside the simulated distance)
				var cmid = Vector3.ZERO
				var ncn = 0
				for m in G.soldiers:
					if m.state == "alive":
						cmid += m.pos
						ncn += 1
				if ncn > 0:
					cmid /= ncn
					G.pc.free_pos = cmid + Vector3(0, 8.0, 10.0)
					var cam3 = get_viewport().get_camera_3d()
					if cam3 != null:
						cam3.global_position = cmid + Vector3(0, 8.0, 10.0)
				sim_k += 1
				for m in G.soldiers:
					if m.state == "alive" and not m.lod_frozen:
						sim_n += 1
			phys_sum += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			phys_n += 1
			cv_sum += get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			cv_obj += get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_CANVAS, Viewport.RENDER_INFO_OBJECTS_IN_FRAME)
			v3_sum += get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
			sh_sum += get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var wall = (Time.get_ticks_msec() - w0) / 1000.0
		var steps = Engine.get_physics_frames() - pf0
		var drawn = Engine.get_process_frames() - df0
		print("PERF %d clock: %.1f s of battle took %.1f s (%.0f%% of full speed) | %d pictures drawn (%.1f a second, %.0f ms each) | %.2f physics steps to a picture, %.1f ms a step on average | so about %.0f ms of each picture is physics and %.0f ms the drawing and the rest | draw calls %d" % [k, secs_w, wall, 100.0 * secs_w / maxf(wall, 0.01), drawn, drawn / maxf(wall, 0.01), 1000.0 * wall / maxf(drawn, 1),
			float(steps) / maxf(drawn, 1), phys_sum / maxf(phys_n, 1), float(steps) / maxf(drawn, 1) * phys_sum / maxf(phys_n, 1), 1000.0 * wall / maxf(drawn, 1) - float(steps) / maxf(drawn, 1) * phys_sum / maxf(phys_n, 1), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
		if _arg("pic", "") != "":
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(_arg("pic", "") + "/perf_%d.png" % k)
		var hpl = ""
		var hpk = G.hp.keys()
		hpk.sort_custom(func(a, b): return G.hp[a] > G.hp[b])
		for hk in hpk:
			hpl += "%s %.2f  " % [hk, G.hp[hk] / 1000.0 / maxf(drawn, 1)]
		print("PERF %d each picture, outside the steps (ms): %s" % [k, hpl])
		if "--cvdump" in G.user_args():
			var cvrows = []
			for ch in G.ui.root.get_children():
				if not (ch is CanvasItem) or not ch.is_visible_in_tree():
					continue
				var cvn = 1
				for d in ch.find_children("*", "CanvasItem", true, false):
					if d.is_visible_in_tree():
						cvn += 1
				cvrows.append([cvn, "%s (%s)" % [ch.name, ch.get_class()]])
			cvrows.sort_custom(func(a, b): return a[0] > b[0])
			print("PERF canvas items showing, by part of the HUD: ", cvrows.slice(0, 14))
			var cvoth = []
			for ch in get_tree().root.get_children():
				cvoth.append("%s %d" % [ch.name, ch.find_children("*", "CanvasItem", true, false).filter(func(d): return d.is_visible_in_tree()).size()])
			print("PERF canvas items by root child: ", cvoth)
		print("PERF %d draw calls a picture: HUD %.0f (for %.0f things), the battle %.0f, its shadows %.0f" % [k, cv_sum / maxf(phys_n, 1), cv_obj / maxf(phys_n, 1), v3_sum / maxf(phys_n, 1), sh_sum / maxf(phys_n, 1)])
		if near_cam:
			print("PERF %d near: the living fully simulated at any moment, on average: %.1f" % [k, float(sim_n) / maxf(sim_k, 1)])
		var n = maxi(tick_n, 1)
		var frozen = 0
		var alive = 0
		for s in G.soldiers:
			if s.lod_frozen:
				frozen += 1
			if s.state == "alive":
				alive += 1
		var onscr = 0
		var farn = 0
		var godot_says = 0
		var cam5 = get_viewport().get_camera_3d()
		for m in G.soldiers:
			if m.state == "alive" and m.lod_frozen:
				farn += 1
				if _on_screen(m.pos):
					onscr += 1
				if cam5 != null and cam5.is_position_in_frustum(m.pos + Vector3(0, 1, 0)):
					godot_says += 1
		print("PERF %d Godot's own frustum test: %d on the screen | viewport %s" % [k, godot_says, str(get_viewport().get_visible_rect().size)])
		var cam4 = get_viewport().get_camera_3d()
		print("PERF %d on the screen: %d of %d far-off men | camera at %s looking %s" % [k, onscr, farn, str(cam4.global_position.round()) if cam4 != null else "-", str((-cam4.global_transform.basis.z).snapped(Vector3(0.01, 0.01, 0.01))) if cam4 != null else "-"])
		print("PERF %d other: before thinking %.2f ms, between thinking and posing (moving, colliding) %.2f ms" % [k, Soldier.pfx[0] / 1000.0 / n, Soldier.pfx[1] / 1000.0 / n])
		print("PERF %d: men %d (alive %d, far %d) vehicles %d | tick %.2f ms = vehicles %.2f + soldiers %.2f (think %.2f, pose %.2f, body %.2f, glide %.2f, other %.2f) + combat %.2f + effects %.2f + squads %.2f + support/fog %.2f + commander %.2f" % [k, G.soldiers.size(), alive, frozen, G.vehicles.size(),
			tick_us / 1000.0 / n, prof[0] / 1000.0 / n, prof[1] / 1000.0 / n, Soldier.pf[0] / 1000.0 / n, Soldier.pf[1] / 1000.0 / n, Soldier.pf[2] / 1000.0 / n,
			Soldier.pf[3] / 1000.0 / n, (prof[1] - Soldier.pf[0] - Soldier.pf[1] - Soldier.pf[2] - Soldier.pf[3]) / 1000.0 / n,
			prof2[0] / 1000.0 / n, prof2[1] / 1000.0 / n, prof2[2] / 1000.0 / n, prof2[3] / 1000.0 / n, prof2[4] / 1000.0 / n])
		var keys = AI.pf.keys()
		keys.sort_custom(func(a, b): return AI.pf[a] > AI.pf[b])
		var line = ""
		for kk in keys.slice(0, 14):
			line += "%s %.2f  " % [kk, AI.pf[kk] / 1000.0 / n]
		print("PERF %d think: %s" % [k, line])
		print("PERF %d speech: %s | helmets knocked off %d, rounds glanced off one %d" % [k, str(G.audio.speech.stats), Soldier.helmets_off, Combat.glanced])
		print("PERF %d speech missed: %s" % [k, str(G.audio.speech.missed)])
		var ds: Array = G.audio.speech.dists.duplicate()
		ds.sort()
		print("PERF %d speech distances: %s" % [k, str(ds.slice(0, 200, 5))])
		var zc = 0
		for zs in G.soldiers:
			if zs.zombie and zs.state != "dead":
				zc += 1
		var kinds = {}
		for co in get_tree().root.find_children("*", "CollisionObject3D", true, false):
			var kn = co.get_class()
			kinds[kn] = kinds.get(kn, 0) + 1
		print("PERF %d bodies in the scene: %s" % [k, str(kinds)])
		print("PERF %d rate: %d ticks a second now, at most %d steps to a picture, step average %.1f ms" % [k, Engine.physics_ticks_per_second, Engine.max_physics_steps_per_frame, step_avg])
		print("PERF %d engine: whole physics frame %.1f ms | active bodies %d, pairs %d, islands %d | zombies up %d" % [k, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT), zc])
	get_tree().quit()

# somewhere out in the open, with nothing built within r of it
func _open_spot(r: float) -> Vector3:
	var b: Rect2 = G.world.bounds
	for i in range(200):
		var x = randf_range(b.position.x + 20.0, b.end.x - 20.0)
		var z = randf_range(b.position.y + 20.0, b.end.y - 20.0)
		if G.world.cols_in_rect(x - r, z - r, x + r, z + r).is_empty() and not G.world.in_water(x, z):
			return Vector3(x, G.world.ground_y(x, z), z)
	return _free_spot(Vector3.ZERO)

# --polishshot=DIR: pictures of the new looks: a shell landing (flash, ring, clods left lying), rain on a
# town street, breath on a cold morning, mud, dressings and soot on three men, and the office block's rooms
func _polish_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	var what = _arg("what", "all")
	if what == "all" or what == "blast":
		G.settings["weather"] = "clear"
		apply_time()
		await _wait(0.3)
		start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
		await _wait(0.5)
		var bp = _open_spot(14.0)
		await _look(bp + Vector3(9, 4.5, 9), bp + Vector3(0, 0.8, 0))
		Combat.explode(bp, null, 1.4)
		for i in range(3):
			await get_tree().physics_frame
		await _snap(dir, "blast_0")
		for i in range(7):
			await get_tree().physics_frame
		await _snap(dir, "blast_1")
		await _wait(0.5)
		await _snap(dir, "blast_2")
		await _wait(4.0)
		await _look(bp + Vector3(5, 3.2, 5), bp)
		await _snap(dir, "blast_after")
		print("POLISHSHOT clods flying %d, slots used %d" % [G.fx.clod_fly.size(), G.fx.clod_i])
	if what == "all" or what == "wear":
		if not G.started:
			start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
			await _wait(0.5)
		var wp = _open_spot(8.0)
		var men = []
		for i in range(3):
			var m = spawn_soldier(0, wp.x + i * 1.1, wp.z, "rifle")
			m.order = {"mode": "hold", "point": m.pos}
			m.body_yaw = 0.0
			m.aim_yaw = 0.0
			men.append(m)
		await _wait(1.0)
		men[0].mud = 1.0
		Wear.mud_tick(men[0], 0.01)
		print("POLISHSHOT mud stage %d, shin has %d pieces; man 0 at x %.1f, man 2 at x %.1f" % [men[0].mud_stage, men[0].parts[8].get_child_count(), men[0].pos.x, men[2].pos.x])
		men[1].wound_part = 5
		Wear.dress(men[1])
		men[1].wound_part = 2
		Wear.dress(men[1])
		men[1].wound_part = 9
		Wear.dress(men[1])
		Wear.soot(men[2])
		for m in men:
			m.aim_yaw = 0.0
			m.body_yaw = 0.0
		await _look(men[1].pos + Vector3(0.0, 1.2, 3.0), men[1].pos + Vector3(0, 0.9, 0))
		await _wait(0.3)
		await _snap(dir, "wear")
	if what == "all" or what == "rain":
		G.settings["weather"] = "rain"
		start_game({"map": "town", "mode": "sandbox", "size": 6, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
		await _wait(2.5)
		var rd = G.world.roads[0]
		var rc = Vector3((rd[0] + rd[1]) * 0.5, 0, (rd[2] + rd[3]) * 0.5)
		rc.y = G.world.ground_y(rc.x, rc.z)
		var along = Vector3(1, 0, 0) if (rd[1] - rd[0]) > (rd[3] - rd[2]) else Vector3(0, 0, 1)
		await _look(rc - along * 14.0 + Vector3(0, 2.4, 0) + Vector3(along.z, 0, along.x) * 2.0, rc + along * 10.0)
		await _wait(0.6)
		await _snap(dir, "rain_street")
		await _look(rc + Vector3(-30, 45, 30), rc)
		await _wait(0.4)
		await _snap(dir, "rain_above")
		print("POLISHSHOT rain: %d puddles, %d roads" % [Weather.puddles.size(), G.world.roads.size()])
	if what == "all" or what == "cold":
		G.settings["weather"] = "cold"
		start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
		await _wait(0.5)
		var cp2 = _open_spot(8.0)
		var cm = []
		for i in range(4):
			var m = spawn_soldier(0, cp2.x + i * 1.2, cp2.z, "rifle")
			m.order = {"mode": "hold", "point": m.pos}
			cm.append(m)
		for m in cm:
			m.aim_yaw = 0.6
			m.body_yaw = 0.6
		await _look(cm[1].pos + Vector3(2.2, 2.6, 2.2), cm[1].pos + Vector3(0.6, 1.2, 0))
		for i in range(40):
			await get_tree().physics_frame
			if Weather.puffs.filter(func(p): return p[0] < p[1] and p[0] > 0.3).size() >= 3:
				break
		await _snap(dir, "cold_breath")
		print("POLISHSHOT cold: puffs live %d" % Weather.puffs.filter(func(p): return p[0] < p[1]).size())
	if what == "wall":
		# a man hard up against a wall with his rifle blocked: where does the rifle go?
		G.settings["weather"] = "clear"
		start_game({"map": "town", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
		await _wait(0.5)
		var wc = null
		for c in G.world.cols:
			if c.alive and c.hi.y - c.lo.y > 2.4 and c.hi.x - c.lo.x > 2.0 and c.hi.z - c.lo.z < 0.8 and absf(c.lo.y - c.gy) < 0.3:
				var mid = Vector3((c.lo.x + c.hi.x) * 0.5, c.gy, c.hi.z + 0.55)
				if not G.world.inside_any(mid.x, mid.z, 0.3) and G.world.cols_in_rect(mid.x - 1.5, mid.z + 0.4, mid.x + 1.5, mid.z + 3.5).is_empty():
					wc = c
					break
		if wc != null:
			var sp0 = Vector3((wc.lo.x + wc.hi.x) * 0.5, wc.gy, wc.hi.z + 0.55)
			var m = spawn_soldier(0, sp0.x, sp0.z, "rifle")
			m.order = {"mode": "hold", "point": sp0}
			var hold = func():
				m.pos = Vector3(sp0.x, m.pos.y, sp0.z)
				m.vel = Vector3.ZERO
				m.want = Vector3.ZERO
				m.move_target = null
				m.aim_yaw = PI
				m.body_yaw = PI
				m.aim_pitch = 0.0
				m.ready_ = true
				m.gun_blocked = true
				m.clip_n = 0
			for shot_i in range(2):
				await _look(sp0 + (Vector3(2.4, 1.5, 1.2) if shot_i == 0 else Vector3(0.0, 1.7, 2.6)), sp0 + Vector3(0, 1.25, 0))
				for i in range(40):
					hold.call()
					await get_tree().physics_frame
				hold.call()
				await _snap(dir, "wall_side" if shot_i == 0 else "wall_back")
			var hd: Vector3 = m.parts[2].global_position
			var gp: Vector3 = m.gun_node.global_position
			var gdir: Vector3 = -m.gun_node.global_transform.basis.z
			print("POLISHSHOT wall: blocked %s, rifle axis passes %.2f m from the middle of his head" % [str(m.gun_blocked), (hd - gp).cross(gdir.normalized()).length()])
		else:
			print("POLISHSHOT wall: no wall found")
	if what == "far":
		G.settings["weather"] = "clear"
		G.settings["ai_side"] = true
		seed(5)
		start_game({"map": "town", "mode": "sandbox", "size": 40, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
		await _wait(3.0)
		var cen = Vector3.ZERO
		var nn = 0
		for m in G.soldiers:
			if m.team == 0 and m.state == "alive" and not m.hidden_in_vehicle:
				cen += m.pos
				nn += 1
		cen /= maxf(nn, 1.0)
		await _look(cen + Vector3(34, 46, 34), cen)
		await _wait(0.5)
		var hid = 0
		for m in G.soldiers:
			if m.detail_hidden:
				hid += 1
		await _snap(dir, "far_lean")
		for m in G.soldiers:
			m._far_detail(false)
		await get_tree().process_frame
		await _snap(dir, "far_full")
		print("POLISHSHOT far: %d men, %d drawn with the small pieces left off" % [G.soldiers.size(), hid])
	if what == "all" or what == "office":
		G.settings["weather"] = "clear"
		start_game({"map": "office", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
		await _wait(1.0)
		G.ui.floor_view.pick(1)
		await _look(Vector3(-46, 30, 16), Vector3(-30, 3.6, 2))
		await _wait(0.4)
		await _snap(dir, "office_floor1")
		G.ui.floor_view.pick(0)
		await _look(Vector3(20, 17, 30), Vector3(14, 0, 8))
		await _wait(0.4)
		await _snap(dir, "office_floor0")
		# inside a back office looking at the window wall, and down the corridor
		G.ui.floor_view.pick(-1)
		await _look(Vector3(-40.0, 1.7, 13.2), Vector3(-36.0, 1.0, 21.5))
		await _wait(0.4)
		await _snap(dir, "office_room")
		await _look(Vector3(-44.0, 1.7, 0.0), Vector3(-20.0, 1.2, 0.0))
		await _wait(0.4)
		await _snap(dir, "office_corridor")
		# a shot fired in a room: the flash on the walls
		G.fx.muzzle(Vector3(-39.0, 1.4, 17.0), true)
		await _look(Vector3(-41.5, 1.7, 13.2), Vector3(-37.0, 1.2, 20.0))
		await get_tree().process_frame
		await _snap(dir, "office_flash")
	get_tree().quit()

# --camtest: the commander view: does a jump glide instead of cutting, does the spot under the pointer stay
# under it when you zoom, and does a second click on a squad card take the view to the squad
func _cam_test() -> void:
	await _wait(0.5)
	start_game({"map": "field", "mode": "commander", "size": 1, "limit": 60, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(2.0)
	var pc = G.pc
	var f0: Vector3 = pc.rts_focus
	pc.rts_focus = f0 + Vector3(40, 0, 0)
	var steps = 0
	var first = 0.0
	var prev: Vector3 = pc.free_pos
	for i in range(90):
		await get_tree().process_frame
		var mv = pc.free_pos.distance_to(prev)
		if i == 0:
			first = mv
		if mv > 0.02:
			steps += 1
		prev = pc.free_pos
	print("CAMTEST jump of 40m: first frame moved %.1fm, kept moving for %d frames, ended %.2fm from where it was sent" % [first, steps, G.dist2d(pc.rcam_focus, pc.rts_focus)])
	var vp = get_viewport().get_visible_rect().size
	var scr = Vector2(vp.x * 0.78, vp.y * 0.3)
	var g0 = pc._ground_at(scr)
	var d0: float = pc.rts_dist
	for k in range(4):
		var ev = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_WHEEL_UP
		ev.pressed = true
		ev.position = scr
		pc._unhandled_input(ev)
		for i in range(8):
			await get_tree().process_frame
	for i in range(90):
		await get_tree().process_frame
	var g1 = pc._ground_at(scr)
	if g0 != null and g1 != null:
		print("CAMTEST zoom %.0fm -> %.0fm at a point off to one side: the ground under the pointer moved %.1fm (the middle of the view moved %.1fm)" % [d0, pc.rts_dist, G.dist2d(g0, g1), G.dist2d(f0 + Vector3(40, 0, 0), pc.rts_focus)])
	else:
		print("CAMTEST zoom: no ground under the pointer (%s, %s)" % [str(g0), str(g1)])
	var qs = pc.my_squads()
	if qs.size() >= 2:
		var before: Vector3 = pc.rts_focus
		pc.select_squad(1, 0)
		await get_tree().process_frame
		var moved1 = G.dist2d(before, pc.rts_focus)
		pc.select_squad(1, 1)
		var c = Vector3.ZERO
		for m in pc.selection:
			c += m.pos
		c /= maxf(1.0, pc.selection.size())
		print("CAMTEST squad card: one click moved the view %.1fm (selected %d men), a second click sent it to %.1fm from the squad" % [moved1, pc.selection.size(), G.dist2d(pc.rts_focus, c)])
	pc.cycle_contact()
	get_tree().quit()

# --vaultshot=DIR|-: one man sent over a sandbag wall, then up a ladder (on a map that has one): the biggest
# jump any joint makes in a single frame relative to where he stands (a snap between poses shows as a big
# one), and pictures of each
func _vault_shot(dir: String) -> void:
	var shots = dir != "-"
	if shots:
		DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	await _wait(0.3)
	start_game({"map": _arg("map", "town"), "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(0.5)
	var p0 = G.main._free_spot(Vector3(0, 0, 0))
	G.world.sandbags(p0.x, p0.z + 2.5, 24.0, true, 1.0)
	G.world.update_nav_area(p0.x - 13.0, p0.z, p0.x + 13.0, p0.z + 5.0)
	var s = spawn_soldier(0, p0.x, p0.z, "rifle")
	s.order = {"mode": "hold", "point": s.pos}
	await _wait(1.0)
	var worst = 0.0
	var went = false
	var prev: Array = []
	for i in range(15):
		prev.append(s.P[i] - s.pos)
	var n = 0
	for i in range(200):
		if i == 0:
			var goal = p0 + Vector3(0, 0, 6.0)
			s.order = {"mode": "move", "point": goal}
			AI.go_to(s, goal, 3.0)
		await get_tree().physics_frame
		if s.vault != null:
			went = true
			n += 1
			if shots and n % 7 == 3:
				await _look(s.pos + Vector3(2.6, 1.2, 0.0), s.pos + Vector3(0, 0.8, 0))
				await _snap(dir, "vault_%d" % (n / 7))
		if went and n < 76:
			for k in range(15):
				var cur: Vector3 = s.P[k] - s.pos
				worst = maxf(worst, cur.distance_to(prev[k]))
				if cur.distance_to(prev[k]) > 0.1 and _arg("dbg", "0") == "1":
					print("VJ i%d joint %d jump %.2f vault=%s t=%.2f plant_ok=%s" % [i, k, cur.distance_to(prev[k]), str(s.vault != null), s.vault["t"] if s.vault != null else 9.0, str(s.foot_ok)])
		for k in range(15):
			prev[k] = s.P[k] - s.pos
		if went and s.vault == null:
			n += 1
			if shots and n % 7 == 3 and n < 80:
				await _look(s.pos + Vector3(2.6, 1.2, 0.0), s.pos + Vector3(0, 0.8, 0))
				await _snap(dir, "land_%d" % (n / 7))
	print("VAULTSHOT wall: went over %s, biggest joint jump in one frame %.3fm, state %s" % [str(went), worst, s.state])
	var lads = G.world.towers.filter(func(T): return T.get("ladder", false))
	if lads.is_empty():
		print("VAULTSHOT ladder: none on this map")
		get_tree().quit()
		return
	var T = lads[0]
	var lo: Vector3 = T["stair_bottom"]
	var c = spawn_soldier(0, lo.x, lo.z, "rifle")
	c.body_yaw = atan2(T["n"].x, T["n"].z) + 1.2
	await _wait(0.6)
	c.start_climb(T, true)
	worst = 0.0
	for k in range(15):
		prev[k] = c.P[k] - c.pos
	n = 0
	while c.climb != null and n < 400:
		await get_tree().physics_frame
		n += 1
		for k in range(15):
			var cur: Vector3 = c.P[k] - c.pos
			worst = maxf(worst, cur.distance_to(prev[k]))
			if cur.distance_to(prev[k]) > 0.1 and _arg("dbg", "0") == "1":
				print("LJ n%d joint %d jump %.2f t=%.3f" % [n, k, cur.distance_to(prev[k]), c.climb["t"] if c.climb != null else 9.0])
			prev[k] = cur
		if shots and n % 20 == 5:
			var nn: Vector3 = T["n"]
			await _look(c.pos + nn * 3.0 + Vector3(-nn.z, 0, nn.x) * 2.0 + Vector3(0, 1.4, 0), c.pos + Vector3(0, 0.9, 0))
			await _snap(dir, "ladder_%d" % (n / 20))
	print("VAULTSHOT ladder: %d frames, biggest joint jump in one frame %.3fm, state %s" % [n, worst, c.state])
	get_tree().quit()

# --lanetest: lorries sent both ways along the same road: which side do they pass on, how close, how long
func _lane_test() -> void:
	await _wait(0.5)
	start_game({"map": _arg("map", "town"), "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(0.5)
	var rd = G.world.roads[0]
	var zc = (rd[2] + rd[3]) * 0.5
	var vs = []
	for i in range(int(_arg("n", "3"))):
		var a = spawn_vehicle("truck", 0, Vector3(-70.0 - i * 14.0, 0, zc), PI / 2.0)
		var b = spawn_vehicle("truck", 0, Vector3(70.0 + i * 14.0, 0, zc), -PI / 2.0)
		a.cmd = Vector3(80.0 - i * 12.0, 0, zc)
		b.cmd = Vector3(-80.0 + i * 12.0, 0, zc)
		vs.append([a, 1.0])
		vs.append([b, -1.0])
	await _wait(1.5)
	var v0 = vs[1][0]
	var W = G.world
	var roadw = []
	for x in range(-60, 61, 12):
		var c = W.vnav_cell(float(x), zc)
		roadw.append("%s%.1f" % ["#" if W.vastar.is_point_solid(c) else "", W.vastar.get_point_weight_scale(c)])
	print("LANE path of first lorry (at %.0f,%.0f, goal %s, why=%s): %s | road weights %s" % [v0.pos.x, v0.pos.z, str(v0.goal), v0.why, str(v0.path.map(func(q): return "%.0f,%.0f" % [q.x, q.z])), str(roadw)])
	var min_d = 1e9
	var right_n = 0
	var cross_n = 0
	var done_t = -1.0
	var crossed = {}
	for t in range(60 * 8):
		await _wait(0.125)
		var arrived = 0
		for e in vs:
			var v = e[0]
			if v.cmd == null or G.dist2d(v.cmd, v.pos) < 14.0:
				arrived += 1
			# which side of the road it's on as it goes through the middle stretch
			if absf(v.pos.x) < 6.0 and not crossed.has(v):
				crossed[v] = true
				cross_n += 1
				print("LANE cross dir=%+d z_off=%.1f t=%.0f spd=%.1f" % [int(e[1]), v.pos.z - zc, G.sim_time, v.speed])
				if _arg("laneshot", "") != "" and cross_n == 3:
					DirAccess.make_dir_recursive_absolute(_arg("laneshot", ""))
					await _look(Vector3(0, 46, zc + 16.0), Vector3(0, 0, zc))
					await _wait(0.1)
					await _snap(_arg("laneshot", ""), "lorries_keep_right")
				if (v.pos.z - zc) * e[1] < -0.3:
					right_n += 1
			for e2 in vs:
				if e2[0] != v and e2[1] != e[1] and absf(v.speed) > 2.0 and absf(e2[0].speed) > 2.0:
					min_d = minf(min_d, G.dist2d(v.pos, e2[0].pos))
		if arrived == vs.size() and done_t < 0.0:
			done_t = G.sim_time
			break
	print("LANETEST road z=%.1f..%.1f lorries=%d crossed=%d on_right=%d closest_pass=%.1fm all_arrived=%s stuck=%s" % [rd[2], rd[3], vs.size(), cross_n, right_n, min_d, ("%.0fs" % done_t) if done_t > 0.0 else "no", StuckLog.summary()])
	get_tree().quit()

# --tankshot=DIR: a tank and a squad sent into the city together: do they go in as one?
func _tank_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	G.settings["ai_side"] = true
	seed(5)
	await _wait(0.3)
	start_game({"map": "city", "mode": "capture", "size": 3, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(0.5)
	var sp: Vector3 = G.world.spawn[0]
	var toward = G.flat(G.world.capture - sp).normalized()
	var tp = _free_spot(sp + toward * 22.0)
	var tank = spawn_vehicle("tank", 0, tp, atan2(toward.x, toward.z))
	var men = []
	for i in range(5):
		var q = _free_spot(sp + toward * 2.0 + Vector3(toward.z, 0, -toward.x) * (i - 2) * 1.5)
		men.append(spawn_soldier(0, q.x, q.z, "rifle"))
	var shot = 0
	for t in range(int(_arg("secs", "90")) / 2):
		await _wait(2.0)
		if not is_instance_valid(tank) or tank.dead:
			break
		var ds = []
		var behind = 0
		for m in men:
			if is_instance_valid(m) and m.state == "alive":
				ds.append(int(G.dist2d(m.pos, tank.pos)))
				if G.flat(m.pos - tank.pos).dot(tank.forward()) < 0.0:
					behind += 1
		var with_q = 0
		for q in G.squads:
			if q.get("tank") == tank and G.sim_time < q.get("tank_t", 0.0):
				with_q += 1
		print("TANKSHOT t%d spd=%.1f why=%s goal_d=%.0f wait=%s pace=%s squads_with=%d men_d=%s behind=%d" % [int(G.sim_time), tank.speed, tank.why, G.dist2d(tank.goal, tank.pos), str(G.sim_time < float(tank.get_meta("inf_wait", 0.0))), str(G.sim_time < float(tank.get_meta("inf_pace", 0.0))), with_q, str(ds), behind])
		ds.sort()
		if dir != "-" and shot < 2 and with_q > 0 and ds.size() >= 2 and ds[1] < 14 and absf(tank.speed) > 1.0:
			await _look(tank.pos + Vector3(-10, 16, 12), tank.pos)
			await _wait(0.2)
			await _snap(dir, "tank_with_infantry_%d" % shot)
			shot += 1
	get_tree().quit()

# --tanktest: a city battle with armour: when a squad is going in with a tank, how close they keep to it
func _tank_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	seed(11)
	start_game({"map": _arg("map", "city"), "mode": _arg("mode", "frontline"), "size": 12, "limit": 999, "reinforce": true, "armor": "heavy", "reinf_mode": "truck", "teams": 2})
	for t in range(int(_arg("secs", "200")) / 5):
		await _wait(5.0)
		for q in G.squads:
			var tk = q.get("tank")
			if tk == null or not is_instance_valid(tk) or tk.dead or G.sim_time > q.get("tank_t", 0.0):
				continue
			var ds = []
			for m in q["members"]:
				if is_instance_valid(m) and m.state == "alive" and m.vehicle == null:
					ds.append(int(G.dist2d(m.pos, tk.pos)))
			print("TANKTEST t%d %s T%d spd=%.1f wait=%s pace=%s waited=%.0f men_d=%s contact=%s" % [int(G.sim_time), tk.kind, tk.team, tk.speed, str(G.sim_time < float(tk.get_meta("inf_wait", 0.0))), str(G.sim_time < float(tk.get_meta("inf_pace", 0.0))), float(tk.get_meta("inf_waited", 0.0)), str(ds), str(G.sim_time - Squad.leader_of(q).seen_t < 8.0 if Squad.leader_of(q) != null else false)])
	print("TANKTEST events ", Tactics.events.get("tank_inf", 0))
	print("TANKTEST shells: AP %d, HE %d, rounds swapped %d" % [int(Tactics.events.get("ap_shot", 0)), int(Tactics.events.get("he_shot", 0)), int(Tactics.events.get("ammo_swap", 0))])
	get_tree().quit()

# --wintest [--seed=N]: the playtest's last battle on its own (the enemy killed as he comes, our men to take
# the flags), printing what our men are doing every 20 s
func _win_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	seed(int(_arg("seed", "1")))
	start_game({"map": "field", "mode": "capture", "size": 6, "limit": 4, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(3.0)
	var t_end = 0.0
	while not G.over and t_end < 300.0:
		for e in G.soldiers.duplicate():
			if e.team == 1 and e.state != "dead":
				Combat.kill(e, null, false)
		await _wait(2.0)
		t_end += 2.0
		if int(t_end) % 20 == 0:
			var tasks = {}
			for s in G.soldiers:
				if s.team == 0 and s.state != "dead":
					var k = "%s/%s" % [str(s.task), str(s.order.get("mode", "-")) if s.order is Dictionary else "-"]
					tasks[k] = int(tasks.get(k, 0)) + 1
			print("WINTEST t%d score %s tasks %s" % [int(t_end), str(G.score) if "score" in G else "?", str(tasks)])
	print("WINTEST over %s winner %d after %.0f s" % [str(G.over), int(G.win_team), t_end])
	get_tree().quit()

# --recrewtest [--map=M]: a battle with armour; after 40 s every crewed vehicle of side 0 has its tracks
# knocked off under fire and the crew bail out, then the other side is taken off the field: do the
# crews go back, patch them up and drive on?
func _recrew_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	seed(int(_arg("seed", "7")))
	start_game({"map": _arg("map", "field"), "mode": "sandbox", "size": 14, "limit": 999, "reinforce": false, "armor": "heavy", "teams": 2})
	await _wait(40.0)
	var vs = []
	for v in G.vehicles:
		if is_instance_valid(v) and not v.dead and v.team == 0 and v.driver() != null and not v.spec.get("static", false) and not v.spec.get("air", false):
			v.tracks_broken = true
			v.tyres = 4
			v.heavy_t = G.sim_time
			v._bail_check()
			if v.bailed:
				vs.append(v)
	print("RECREW bailed %d vehicles" % vs.size())
	var crews = {}
	for v in vs:
		crews[v] = v.get_meta("bail_crew", []).duplicate()
	for s0 in G.soldiers.duplicate():
		if s0.team != 0:
			s0.queue_free()
			G.soldiers.erase(s0)
	for t in range(8):
		await _wait(10.0)
		var line = []
		for v in vs:
			if is_instance_valid(v):
				var cr = 0
				for c in v.get_meta("bail_crew", []):
					if is_instance_valid(c) and c.task == "recrew":
						cr += 1
				var own = 0
				for c in v.seats:
					if c != null and c in v.get_meta("bail_crew", crews[v]):
						own += 1
				line.append("%s %s, %d crew on the way, driver %s, %d of the old crew aboard, tracks %s" % [v.kind, "bailed" if v.bailed else "running", cr, str(v.driver() != null), own, "off" if v.tracks_broken else "on"])
		print("RECREW t%d %s | back in %d of %d sent" % [int(G.sim_time), "; ".join(line), int(Tactics.events.get("recrew", 0)), int(Tactics.events.get("recrew_go", 0))])
	get_tree().quit()

# --roomshot=DIR: a squad in the office block's ground-floor corridor, an enemy in one of the offices:
# the stack on the door, the entry, the room afterwards
func _room_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	await _wait(0.3)
	start_game({"map": "office", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(0.5)
	var men = []
	for i in range(4):
		var s = spawn_soldier(0, -34.0 + i * 1.2, 0.3 * (1 if i % 2 == 0 else -1), "rifle")
		s.grenades = 2
		men.append(s)
	var q = men[0].squad
	for s in men:
		if s.squad != q:
			if s.squad != null:
				s.squad["members"].erase(s)
			s.squad = q
			q["members"].append(s)
	var foe = spawn_soldier(1, -46.0, 8.0, "rifle")
	foe.order = {"mode": "hold", "point": foe.pos}
	# they've heard him in there
	for s in men:
		AI.add_intel(s, foe, foe.pos, 0.2, false)
	G.ui.floor_view.pick(0)
	await _look(Vector3(-40, 15, -9), Vector3(-44, 0, 4))
	var seen = {}
	for t in range(160):
		await _wait(0.25)
		for s in men:
			if is_instance_valid(foe) and foe.state == "alive":
				AI.add_intel(s, foe, foe.pos, 0.2, false)
		var st = q.get("room")
		var stage = st["stage"] if st != null else "-"
		if not seen.has(stage):
			seen[stage] = true
			print("ROOMSHOT t%.1f stage=%s foe=%s stacks=%d clears=%d" % [G.sim_time, stage, foe.state if is_instance_valid(foe) else "gone", Tactics.events.get("room_stack", 0), Tactics.events.get("room_clear", 0)])
		if stage == "stack" and not seen.has("s_shot"):
			var near = 0
			for s in men:
				if G.dist2d(s.pos, st["door"]["c"]) < 3.0:
					near += 1
			if near >= 2:
				seen["s_shot"] = true
				await _snap(dir, "room_stack")
		if stage == "inside" and not seen.has("i_shot") and G.sim_time > st["t"] - 1.0:
			seen["i_shot"] = true
			await _snap(dir, "room_entry")
		if stage == "-" and seen.has("inside") and not seen.has("d_shot"):
			seen["d_shot"] = true
			await _wait(0.6)
			await _snap(dir, "room_clear")
			break
	print("ROOMSHOT end foe=%s stacks=%d clears=%d" % [foe.state if is_instance_valid(foe) else "gone", Tactics.events.get("room_stack", 0), Tactics.events.get("room_clear", 0)])
	get_tree().quit()

# --hqshot=DIR: your HQ from above with its roof on, then lifted off
func _hq_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	await _wait(0.3)
	start_game({"map": "field", "mode": "commander", "size": 8, "limit": 999, "reinforce": true, "armor": "light", "reinf_mode": "truck", "teams": 2, "factions": (_arg("fac", "army,army") + ",army").split(",")})
	await _wait(4.0)
	var hq = Build.hq(0)
	var p: Vector3 = hq["p"]
	G.pc.rts_focus = p
	G.pc.rts_dist = 22.0
	await _wait(0.6)
	await _snap(dir, "hq_roof")
	G.pc._hq_cut(hq)
	await _wait(0.3)
	await _snap(dir, "hq_inside")
	get_tree().quit()

# --floorshot=DIR: the office block from above with each floor shown in turn, and a few views inside
func _floor_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	G.settings["ai_side"] = true
	seed(3)
	await _wait(0.3)
	start_game({"map": "office", "mode": _arg("mode", "capture"), "size": 12, "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
	await _wait(float(_arg("wait", "45")))
	G.ui.floor_view.pick(-1)
	await _look(Vector3(-30, 62, 34), Vector3(-6, 0, 0))
	await _wait(0.4)
	await _snap(dir, "office_whole")
	for k in range(Levels.n):
		G.ui.floor_view.pick(k)
		await _wait(0.4)
		await _snap(dir, "office_floor%d" % k)
	G.ui.floor_view.pick(1)
	await _look(Vector3(-46, 30, 16), Vector3(-30, 3.6, 2))
	await _wait(0.4)
	await _snap(dir, "office_floor1_close")
	G.ui.floor_view.pick(2)
	await _look(Vector3(-4, 26, 18), Vector3(4, 7.2, 4))
	await _wait(0.4)
	await _snap(dir, "office_floor2_close")
	G.ui.floor_view.pick(-1)
	await _look(Vector3(-110, 20, -50), Vector3(0, 4, 0))
	await _wait(0.4)
	await _snap(dir, "office_outside")
	get_tree().quit()

# --stuckrun --battles=N --secs=S --maps=a,b --mode=m: play AI battles back to back and count what got stuck, and why
func _stuck_run() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	var maps = _arg("maps", "field,town,office,valley").split(",")
	StuckLog.reset()
	var total = {}
	for i in range(int(_arg("battles", "4"))):
		seed(100 + i)
		var m = maps[i % maps.size()]
		start_game({"map": m, "mode": _arg("mode", "commander"), "size": int(_arg("size", "12")), "limit": 999, "reinforce": true, "armor": _arg("armor", "light"), "reinf_mode": "truck", "teams": 2})
		StuckLog.reset()
		AI.stuck_events = 0
		AI.stuck_hard = 0
		var blocked = 0.0
		var moving = 0.0
		var spots = {}
		var tt = 0.0
		while tt < float(_arg("secs", "240")):
			await _wait(0.5)
			tt += 0.5
			for s in G.soldiers:
				if s.state != "alive" or s.vehicle != null or s.is_player or s.move_target == null:
					continue
				if s.want.length() > 0.8:
					moving += 0.5
					if Vector2(s.vel.x, s.vel.z).length() < 0.3 and s.vault == null and s.scramble == null:
						blocked += 0.5
						var key = "%d,%d" % [int(s.pos.x / 4.0), int(s.pos.z / 4.0)]
						spots[key] = spots.get(key, 0.0) + 0.5
		var sk = spots.keys()
		sk.sort_custom(func(a, b): return spots[a] > spots[b])
		print("BLOCKED battle %d %s: %.0f of %.0f man-seconds of walking spent pushing and not moving (%.1f%%), stuck %d, stuck hard %d | worst spots %s" % [i, m, blocked, moving, 100.0 * blocked / maxf(1.0, moving), AI.stuck_events, AI.stuck_hard,
			" ".join(sk.slice(0, 5).map(func(k): return "(%d,%d)=%.0fs" % [int(k.split(",")[0]) * 4, int(k.split(",")[1]) * 4, spots[k]]))])
		total["blocked"] = total.get("blocked", 0) + int(blocked)
		total["walking"] = total.get("walking", 0) + int(moving)
		print("PLAN %s styles=%s phases=%s" % [str(Commander.events), str(Commander.style), str(Commander.plans.map(func(p): return (p["phase"] + "/" + p["res"]) if p != null else "-"))])
		print("STUCKRUN battle %d %s: %s | trail=%d tank_inf=%d rooms=%d/%d" % [i, m, StuckLog.summary(), Squad.events.get("trail", 0), Tactics.events.get("tank_inf", 0), Tactics.events.get("room_clear", 0), Tactics.events.get("room_stack", 0)])
		for k in StuckLog.counts:
			total[k] = total.get(k, 0) + StuckLog.counts[k]
	var keys = total.keys()
	keys.sort_custom(func(a, b): return total[a] > total[b])
	print("STUCKRUN total: ", " ".join(keys.map(func(k): return "%s=%d" % [k, total[k]])))
	get_tree().quit()

# --wandertest: men who keep walking and get nowhere (or walk with nowhere to go): what they're up to
func _wander_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	seed(int(_arg("seed", "6")))
	start_game({"map": _arg("map", "field"), "mode": _arg("mode", "commander"), "size": int(_arg("size", "12")), "limit": 999, "reinforce": true, "armor": "light", "reinf_mode": "truck", "teams": 2})
	await _wait(0.5)
	var hist = {}
	var told = {}
	var n = 0
	for k in range(int(_arg("secs", "240")) / 2):
		await _wait(2.0)
		for s in G.soldiers:
			if s.state != "alive" or s.vehicle != null or s.is_player:
				continue
			var id = s.get_instance_id()
			var h: Array = hist.get(id, [])
			h.append([s.pos, s.vel.length()])
			if h.size() > 10:
				h.pop_front()
			hist[id] = h
			if h.size() < 10 or told.has(id):
				continue
			var walked = 0.0
			var moving_n = 0
			for e in h:
				walked += e[1] * 2.0
				if e[1] > 0.6:
					moving_n += 1
			var net = G.dist2d(h[0][0], h[h.size() - 1][0])
			if moving_n >= 8 and net < 4.0 and walked > 14.0:
				told[id] = true
				n += 1
				var fwd = Vector3(sin(s.body_yaw), 0, cos(s.body_yaw))
				var side = absf(G.flat(s.vel).normalized().dot(fwd)) if s.vel.length() > 0.3 else -1.0
				print("WANDER t%d T%d %s at (%.0f,%.0f) task=%s order=%s mt=%s path=%d/%d unstick=%.1f slide=%.1f stuck=%d wedge=%d cover=%s in_cover=%s ready=%s fwd_dot=%.2f flee=%s scramble=%s vis=%s" % [int(G.sim_time), s.team, s.cls, s.pos.x, s.pos.z,
					str(s.task), str(s.order.get("mode", "") if s.order != null else "-"), str(s.move_target), s.path_i, s.path.size(), s.unstick_t, s.slide_t, s.stuck_n, s.wedge_n,
					str(s.cover != null), str(s.in_cover), str(s.ready_), side, str(s.flee != null), str(s.scramble != null), str(s.vis_t != null)])
	print("WANDER total ", n)
	get_tree().quit()

# --levelbattle: an AI battle in the office block: who's on which floor, who holds the flags
func _level_battle() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	seed(int(_arg("seed", "4")))
	start_game({"map": "office", "mode": _arg("mode", "capture"), "size": int(_arg("size", "12")), "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
	await _wait(0.5)
	var stuck = {}
	for t in range(int(_arg("secs", "300")) / 10):
		await _wait(10.0)
		var c = [[0, 0, 0, 0], [0, 0, 0, 0]]
		var still = 0
		for s in G.soldiers:
			if s.state != "alive" or s.team > 1:
				continue
			var k = Levels.level_of(s.pos) if Levels.inside(s.pos) else 3
			c[s.team][k] += 1
			var key = s.get_instance_id()
			if stuck.has(key) and stuck[key].distance_to(s.pos) < 0.5 and s.move_target != null:
				still += 1
			stuck[key] = s.pos
		var flags = []
		for pt in Obj.points:
			flags.append("%s:%d" % [pt["name"], pt["owner"]])
		print("LB t%d A[g,1,2,out]=%s B=%s flags=%s stuck_moving=%d rooms=%d doors=%d stacks=%d clears=%d" % [int(G.sim_time), str(c[0]), str(c[1]), " ".join(flags), still, Rooms.list.size(), Rooms.raw_doors.size(), Tactics.events.get("room_stack", 0), Tactics.events.get("room_clear", 0)])
	get_tree().quit()

# --leveltest: the office block's floors, stairs and paths, then men sent to every floor
func _level_test() -> void:
	await _wait(0.5)
	start_game({"map": "office", "mode": _arg("mode", "capture"), "size": int(_arg("size", "8")), "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(0.5)
	print("LEVELS on=", Levels.on, " grids=", Levels.grids.size(), " stairs=", Levels.stairs.size(), " bi=", Levels.bi)
	for k in range(1, Levels.n):
		var g: AStarGrid2D = Levels.grids[k]
		var free = 0
		for iz in range(Levels.GH):
			for ix in range(Levels.GW):
				if not g.is_point_solid(Vector2i(ix, iz)):
					free += 1
		print("LEVEL ", k, " free cells ", free, " of ", Levels.GW * Levels.GH)
	for st in Levels.stairs:
		print("STAIR k=", st["k"], " a=", st["a"], " walk_a=", Levels.walkable(st["k"], st["a"]), " b=", st["b"], " walk_b=", Levels.walkable(st["k"] + 1, st["b"]))
	var cps = [0, 0, 0]
	for cp in G.world.cover:
		if Levels.inside(cp.p):
			cps[cp.lv] += 1
	print("COVER per floor ", cps)
	for pt in Obj.points:
		var pth = Levels.path(G.world.spawn[0], pt["p"])
		var lvls = []
		for q in pth:
			lvls.append(Levels.level_of(q))
		print("PATH to ", pt["name"], " lv", pt.get("lv", 0), " pts=", pth.size(), " levels=", lvls)
	# men sent to each floor: where do they get to?
	var men = []
	var goals = []
	for k in range(Levels.n):
		for j in range(2):
			var s = spawn_soldier(0, -60.0, -4.0 + j * 2.0 + k * 4.0, "rifle")
			var goal = Levels.spot_on(k, Vector3(20.0 - k * 10.0, 0, 8.0 * (1 if j == 0 else -1)), 3.0)
			s.order = {"mode": "move", "point": goal}
			AI.route_to(s, goal, 3.0)
			men.append(s)
			goals.append(goal)
	for t in range(int(_arg("secs", "70"))):
		await _wait(1.0)
		if _arg("trace", "") != "" and t % 3 == 0:
			var ti = int(_arg("trace", "0"))
			var tm = men[ti]
			print("TR t%d (%.1f,%.1f,%.1f) lv%d tgt=%s path_i=%d/%d task=%s stuck=%d wedge=%d" % [t, tm.pos.x, tm.pos.y, tm.pos.z, Levels.level_of(tm.pos), str(tm.move_target), tm.path_i, tm.path.size(), str(tm.task), tm.stuck_n, tm.wedge_n])
		for i in range(men.size()):
			var s = men[i]
			if s.order != null and s.move_target == null and G.dist2d(s.pos, goals[i]) > 2.0:
				AI.route_to(s, goals[i], 3.0)
	for i in range(men.size()):
		var s = men[i]
		print("MAN ", i, " goal lv", Levels.level_of(goals[i]), " at lv", Levels.level_of(s.pos), " y=%.1f d=%.1f state=%s" % [s.pos.y, G.dist2d(s.pos, goals[i]), s.state])
	get_tree().quit()

func _vstuck() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	seed(int(_arg("seed", "5")))
	start_game({"map": _arg("map", "town"), "mode": _arg("mode", "commander"), "size": 12, "limit": 999, "reinforce": true, "armor": _arg("armor", "light"), "reinf_mode": "truck", "teams": 2})
	await _wait(0.5)
	var hist = {}
	var episodes = 0
	var seen = {}
	for k in range(int(_arg("n", "60"))):
		await _wait(5.0)
		for v in G.vehicles:
			if v.dead or v.spec.get("air", false) or v.spec.get("static", false) or v.driver() == null:
				continue
			var id = v.get_instance_id()
			var h: Array = hist.get(id, [])
			h.append(v.pos)
			if h.size() > 4:
				h.pop_front()
			hist[id] = h
			var wants = v.why in ["drive", "convoy"]
			if h.size() == 4 and h[0].distance_to(h[3]) < 3.0 and wants:
				var key = "%d_%d" % [id, int(v.pos.x / 5.0) * 1000 + int(v.pos.z / 5.0)]
				if seen.has(key):
					continue
				seen[key] = true
				episodes += 1
				var near = []
				for o in G.vehicles:
					if o != v and G.dist2d(o.pos, v.pos) < 10.0:
						near.append("%s%s(%.0fm)" % [o.kind, "X" if o.dead else "", G.dist2d(o.pos, v.pos)])
				var b: Rect2 = G.world.bounds
				var edge = minf(minf(v.pos.x - b.position.x, b.end.x - v.pos.x), minf(v.pos.z - b.position.y, b.end.y - v.pos.z))
				print("VSTUCK t%d %s T%d at (%.0f,%.0f) why=%s mis=%s stage=%s cmd=%s goal_d=%.0f edge=%.0f inside=%s road=%s near=%s stuck_n=%d det=%s" % [
					int(G.sim_time), v.kind, v.team, v.pos.x, v.pos.z, v.why, str(v.mission.get("type", "") if v.mission != null else "-"),
					str(v.mission.get("stage", -1) if v.mission != null else -1), str(v.cmd != null), G.dist2d(v.goal, v.pos),
					edge, str(G.world.inside_any(v.pos.x, v.pos.z, 1.0)), str(G.world.on_road(v.pos.x, v.pos.z)), ",".join(near), v.stuck_n, str(v.detour != null)] + " thr=%s yield=%.1f rev=%.1f fw=%.1f spd=%.2f hold=%s friends_front=%d" % [str(v._drive_cache), v.yield_t, v.reverse_t, v.get_meta("fw_t", 0.0), v.speed, v.hold_mode,
					G.soldiers.filter(func(sx): return sx.team == v.team and sx.state == "alive" and sx.vehicle == null and G.dist2d(sx.pos, v.pos + v.forward() * 4.0) < 4.0).size()])
	var circ = []
	for v in G.vehicles:
		if v.has_meta("circled"):
			circ.append("%s x%d (now %.0f m from its goal)" % [v.kind, int(v.get_meta("circled")), G.dist2d(v.goal, v.pos)])
	print("VSTUCK circling caught: ", ", ".join(circ) if not circ.is_empty() else "none")
	print("VSTUCK episodes ", episodes, " vehicles ", G.vehicles.size())
	get_tree().quit()

# --spot --map=river --at=95,20[;x,z...]: what's at a spot - ground, water, bridges, what's solid above
func _spot_probe() -> void:
	await _wait(0.5)
	start_game({"map": _arg("map", "river"), "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(0.5)
	for xz in _arg("at", "95,20").split(";"):
		var x = float(xz.split(",")[0])
		var z = float(xz.split(",")[1])
		var gy = G.world.ground_y(x, z)
		var hit = G.ray(Vector3(x, 40, z), Vector3(x, -20, z), G.L_WORLD)
		print("SPOT (%.0f,%.0f): ground %.2f, water level %.2f, in water %s, near water %s, walk nav solid %s, first thing from above at %s (%s)" % [x, z, gy, G.world.water_level(x, z), str(G.world.in_water(x, z)), str(G.world.near_water(x, z, 2.0)), str(G.world.astar.is_point_solid(G.world.nav_cell(x, z))), "%.2f" % hit.position.y if not hit.is_empty() else "-", str(hit.collider) if not hit.is_empty() else "-"])
		for b in G.world.bridges:
			if x > b[0] - 3 and x < b[1] + 3 and z > b[2] - 3 and z < b[3] + 3:
				print("SPOT    on a bridge %s alive %s" % [str(b.slice(0, 5)), str(b[5].alive)])
	get_tree().quit()

# --cptest [--map --mode --secs=240]: the command truck through a battle: every two seconds where it is,
# where it wants to be and what it's doing; any spell of 20 s or more not parked and not getting nearer
# is printed in full
func _cp_test() -> void:
	await _wait(0.5)
	seed(int(_arg("seed", "5")))
	G.settings["ai_side"] = _arg("aiside", "1") == "1"
	start_game({"map": _arg("map", "forest"), "mode": _arg("mode", "commander"), "size": int(_arg("size", "16")), "limit": 999, "reinforce": true, "armor": "light", "reinf_mode": "truck", "teams": 2})
	await _wait(1.0)
	var secs = float(_arg("secs", "240"))
	var t = 0.0
	var trace = {}
	var bad = 0
	var spells = 0
	while t < secs:
		await _wait(2.0)
		t += 2.0
		for v in G.vehicles:
			if v.kind not in _arg("kind", "radar").split(",") or v.dead or v.driver() == null:
				continue
			var id = v.get_instance_id()
			var tr: Array = trace.get(id, [])
			var want = VehExt.radar_spot(v) if v.kind == "radar" and v.mission == null and v.cmd == null else (v.cmd if v.cmd != null else v.goal)
			var d = G.dist2d(want, v.pos)
			var dep = v.get_meta("deployed", false)
			var hp: Array = v.get_meta("cp_hist", [])
			hp.append(v.pos)
			if hp.size() > 10:
				hp.pop_front()
			v.set_meta("cp_hist", hp)
			var wh: Array = v.get_meta("cp_why", [])
			wh.append(v.why == "drive" and d > 8.0)
			if wh.size() > 10:
				wh.pop_front()
			v.set_meta("cp_why", wh)
			var still = hp.size() == 10 and hp[0].distance_to(hp[9]) < 4.0 and not wh.has(false)
			tr.append("t%.0f (%.0f,%.0f) want (%.0f,%.0f) %.0f m why %s spd %.1f thr %s cmd %s det %s park %s dep %s %s" % [t, v.pos.x, v.pos.z, want.x, want.z, d, v.why, v.speed, str(v._drive_cache), str(v.cmd != null), str(v.detour != null), str(v.has_meta("parked_at")), str(dep), str(v.get_meta("arc_dbg", "")).substr(0, 160)])
			trace[id] = tr
			# a spell: not deployed, more than 6 m off, for 20 s
			var n = 0
			if v.kind == "radar":
				for k in range(tr.size() - 1, -1, -1):
					if "dep false" in tr[k] and not " 0 m why" in tr[k]:
						n += 1
					else:
						break
			elif still and not v.has_meta("cp_said"):
				n = 10
				v.set_meta("cp_said", true)
				var rails = "rails %s gap %.1f wait %.1f static %s off_t %.0f | mission %s | ahead: " % [str(v._on_rails()), v.rail_gap, v.rail_wait, str(v.rail_static), v.rail_off_t - G.sim_time, ("%s stage %s" % [str(v.mission.get("type", "")), str(v.mission.get("stage", ""))]) if v.mission != null else "-"]
				for o in G.vehicles:
					if o != v and G.dist2d(o.pos, v.pos) < 14.0:
						rails += "%s%s %.0f m spd %.1f why %s; " % [o.kind, " (wreck)" if o.dead else "", G.dist2d(o.pos, v.pos), o.speed, o.why]
				tr.append("     " + rails)
			elif not still:
				v.remove_meta("cp_said")
			if n == 10:
				spells += 1
				print("CPTEST T%d %s not set up / not moving for 20 s:" % [v.team, v.kind])
				for line in tr.slice(-12):
					print("CPTEST    " + line)
		bad = spells
	print("CPTEST RESULT: %d spells of 20 s or more on the move without setting up" % bad)
	get_tree().quit()

# --boattest [--n=4]: landing craft called in on the beach one after another: does each come in and put
# its men ashore, and how long does it take
func _boat_test() -> void:
	await _wait(0.5)
	start_game({"map": "beach", "mode": "assault", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(1.0)
	var ok = 0
	var n = int(_arg("n", "4"))
	for k in range(n):
		Reinforce.boat(0, 6)
		var v = null
		for o in G.vehicles:
			if o.spec.get("boat", false) and not o.dead and o.mission != null and o.mission.get("stage", -1) == 0:
				v = o
		var t = 0.0
		var landed = -1.0
		var p0: Vector3 = v.pos
		while t < 90.0 and v != null and is_instance_valid(v):
			await _wait(0.5)
			t += 0.5
			if v.mission == null or v.mission.get("stage", 0) >= 1:
				landed = t
				break
		var ashore = 0
		for s2 in G.soldiers:
			if s2.team == 0 and s2.state == "alive" and s2.vehicle == null and G.world.bounds.has_point(Vector2(s2.pos.x, s2.pos.z)) and not G.world.in_water(s2.pos.x, s2.pos.z):
				ashore += 1
		print("BOAT %d: from (%.0f,%.0f) %s, now at (%.0f,%.0f), %d men ashore in all" % [k, p0.x, p0.z, ("landed after %.0f s" % landed) if landed >= 0.0 else "NEVER LANDED", v.pos.x, v.pos.z, ashore])
		if landed >= 0.0:
			ok += 1
		await _wait(8.0)
	print("BOAT RESULT: %d of %d landed" % [ok, n])
	get_tree().quit()

# the middlemost spot with nothing a vehicle would have to steer round within r of it
var _open_c = null
func _open_ground(r: float) -> Vector3:
	if _open_c != null:
		return _open_c
	var b: Rect2 = G.world.bounds
	var mid = b.get_center()
	var best = Vector3(mid.x, 0, mid.y)
	var bd = 1e9
	for ix in range(int(b.position.x + r), int(b.end.x - r), 6):
		for iz in range(int(b.position.y + r), int(b.end.y - r), 6):
			var d = Vector2(ix, iz).distance_to(mid)
			if d >= bd:
				continue
			var clear = true
			for dx in range(-int(r), int(r) + 1, 2):
				for dz in range(-int(r), int(r) + 1, 2):
					if dx * dx + dz * dz <= r * r and G.world.vastar.is_point_solid(G.world.vnav_cell(ix + dx, iz + dz)):
						clear = false
						break
				if not clear:
					break
			if clear:
				bd = d
				best = Vector3(ix, G.world.ground_y(ix, iz), iz)
	_open_c = best
	var nsol = 0
	for ix in range(G.world.VW):
		for iz in range(G.world.VH):
			if G.world.vastar.is_point_solid(Vector2i(ix, iz)):
				nsol += 1
	print("TURN bounds %s, grid %dx%d, %d solid cells" % [str(b), G.world.VW, G.world.VH, nsol])
	print("TURN open ground at (%.0f, %.0f), %s" % [best.x, best.z, "found" if bd < 1e9 else "none found: the middle of the map"])
	return best

# --turntest [--kinds=jeep,truck,...] [--secs=30]: a wheeled vehicle alone on an open field, sent to
# marks all round it near and far: how long each takes to get there, how far it drives doing it, and
# whether it ever does (the long tests found lorries and jeeps circling a mark close by for a minute)
func _turn_test() -> void:
	await _wait(0.5)
	var kinds = _arg("kinds", "jeep,truck,ammotruck,technical,ambulance").split(",")
	var secs = float(_arg("secs", "30"))
	var angs = [0, 45, 90, 135, 180, -90, -135]
	var dists = [9, 14, 22, 40]
	if _arg("case", "") != "":
		angs = [int(_arg("case", "").split("@")[0])]
		dists = [int(_arg("case", "").split("@")[1])]
	var bad = 0
	var total = 0
	var tsum = 0.0
	for k in kinds:
		var line = "TURN %-10s" % k
		for d in dists:
			for a in angs:
				start_game({"map": "field", "mode": "capture", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
				await _wait(0.3)
				var c: Vector3 = _free_spot(G.world.rally_point(0) + Vector3(40, 0, 0))
				if _arg("open", "1") == "1":
					c = _open_ground(float(_arg("room", "28")))
				var v = spawn_vehicle(k, 0, c, 0.0, true)
				await _wait(0.8)
				if _arg("case", "") != "":
					# (the ground round it: # solid on the vehicle grid and inside something, + solid on the grid
					# only, o inside something only, S the vehicle)
					for zz in range(10, -14, -1):
						var row = "    %4d " % zz
						for xx in range(-28, 10, 1):
							var wx = c.x + xx
							var wz = c.z + zz
							var sol = G.world.vastar.is_point_solid(G.world.vnav_cell(wx, wz))
							var ins = G.world.inside_any(wx, wz, 1.2)
							var vb = G.world.veh_blocked_at(wx, wz, 1.2, G.world.vastar)
							var inb = G.world.bounds.has_point(Vector2(wx, wz))
							row += "S" if xx == 0 and zz == 0 else ("|" if not inb else ("X" if vb else ("+" if sol else ("o" if ins else "."))))
						print(row)
				var ra = deg_to_rad(float(a))
				var tgt: Vector3 = v.pos + Vector3(sin(ra), 0, cos(ra)) * float(d)
				v.command(tgt)
				var r = 4.5 + v.spec["len"] * 0.35
				var t = 0.0
				var odo = 0.0
				var lp: Vector3 = v.pos
				var got = -1.0
				while t < secs:
					await _wait(0.25)
					t += 0.25
					odo += G.dist2d(v.pos, lp)
					lp = v.pos
					if _arg("case", "") != "" and int(t * 4) % 4 == 0:
						var to = G.flat(tgt - v.pos)
						StuckLog.dump = true
						var pts = []
						for q in v.path:
							pts.append("(%.0f,%.0f)" % [q.x - c.x, q.z - c.z])
						print("    path %s goal (%.0f,%.0f) | %s" % [" ".join(pts), v.goal.x - c.x, v.goal.z - c.z, str(v.get_meta("arc_dbg", ""))])
						var fw = v.forward()
						var why_b = "clear 8 m"
						for kk in range(1, 17):
							var q: Vector3 = v.pos + fw * (kk * 0.5 + v.spec["len"] * 0.35)
							if G.world.veh_blocked_at(q.x, q.z, v.spec["wid"] * 0.5 + 0.2, G.world.vastar):
								why_b = "blocked %.1f m ahead at (%.1f,%.1f): grid solid %s, inside %s" % [kk * 0.5, q.x - c.x, q.z - c.z, str(G.world.vastar.is_point_solid(G.world.vnav_cell(q.x, q.z))), str(G.world.inside_any(q.x, q.z, v.spec["wid"] * 0.5 + 0.2))]
								break
						print("    ahead: " + why_b)
						print("  t%.0f pos (%.1f,%.1f) yaw %.0f ang-to-mark %.0f dist %.1f speed %.1f why %s drive %s path %d/%d cmd %s leg %s" % [t, v.pos.x - c.x, v.pos.z - c.z, rad_to_deg(v.yaw), rad_to_deg(wrapf(atan2(to.x, to.z) - v.yaw, -PI, PI)), to.length(), v.speed, v.why, str(v._drive_cache), v.path_i, v.path.size(), str(v.cmd != null), str(v.get_meta("leg", 0))])
					if G.dist2d(v.pos, tgt) < r:
						got = t
						break
				total += 1
				if got < 0.0:
					bad += 1
					line += " [%d@%d: NO %.0fm/%.0fm off]" % [a, d, odo, G.dist2d(v.pos, tgt)]
				else:
					tsum += got
					if got > 4.0 + d / 3.0 or odo > d * 2.5 + 8.0:
						line += " [%d@%d: %.1fs %.0fm]" % [a, d, got, odo]
		print(line)
	print("TURN RESULT: %d of %d marks never reached, %.1f s on average for the rest" % [bad, total, tsum / maxf(1.0, total - bad)])
	get_tree().quit()

# troops getting off a truck: where each man is, what he's doing and how fast, for a few seconds afterwards
func _dis_test() -> void:
	await _wait(0.5)
	start_game({"map": "field", "mode": "capture", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(0.5)
	var c: Vector3 = _free_spot(G.world.rally_point(0) + Vector3(30, 0, 0))
	var tr = spawn_vehicle(_arg("veh", "truck"), 0, c, PI / 2.0, _arg("crew", "1") == "1")
	var men = []
	for k in range(4):
		var m = spawn_soldier(0, c.x, c.z + 6.0, "rifle")
		m.mount(tr, tr.free_seat("pass"))
		men.append(m)
	await _wait(1.0)
	for m in men:
		m.dismount(false)
	for k in range(40):
		await _wait(0.1)
		var line = "DIS %.2f |" % (k * 0.1)
		for m in men:
			line += " (%.2f,%.2f) v%.1f %s %s |" % [m.pos.x - c.x, m.pos.z - c.z, G.flat(m.vel).length(), str(m.task), "V" if m.vault != null else ""]
		print(line)
	if _arg("cshot", "") != "":
		var i2 = 0
		for s in G.soldiers:
			await _look(s.pos + Vector3(-2.5, 1.6, -2.5), s.pos + Vector3(0, 0.6, 0))
			await _snap(_arg("cshot", "/tmp"), "crouch%d" % i2)
			await _look(s.pos + Vector3(3.5, -1.0, 3.5) + Vector3(0, 0, 0), s.pos + Vector3(0, 0.6, 0))
			await _snap(_arg("cshot", "/tmp"), "crouch%d_out" % i2)
			i2 += 1
	get_tree().quit()

# dogfight: two fighters a side meet over the field; count hits, smoke trails, kills and parachutes
func _dog_test() -> void:
	await _wait(0.5)
	Engine.time_scale = 2.0
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(0.5)
	for t in [0, 1]:
		for k in range(2):
			var ep = Reinforce.entry_point(t) + Vector3(k * 30.0, 0, 0)
			var pv = spawn_vehicle("fighter", t, ep, atan2(G.world.capture.x - ep.x, G.world.capture.z - ep.z))
			pv.life_t = 999.0
	for k in range(int(_arg("n", "12"))):
		await _wait(float(_arg("dt", "5")))
		var line = "DOGTEST t%d" % (k * 5)
		for v in G.vehicles:
			if v.kind == "fighter":
				line += " | T%d hp %.0f alt %.0f trail %d %s%s dir %s pull %.1f tgt %s" % [v.team, v.hp, v.alt, v.get_meta("trail", 0), "dead " if v.dead else "", "evading" if v.get_meta("ev_t", 0.0) > 0.0 else "", str(v.get_meta("dir", Vector3.ZERO)), v.get_meta("pull_t", 0.0), str(v.get_meta("dog_t").pos.distance_to(v.pos)) if v.has_meta("dog_t") and is_instance_valid(v.get_meta("dog_t")) else "-"]
		var chutes = G.soldiers.filter(func(x): return x.state == "chute").size()
		var landed = G.soldiers.filter(func(x): return x.state == "alive" and x.vehicle == null).size()
		print(line, " | chutes %d on ground %d" % [chutes, landed])
	get_tree().quit()

# a wounded man far from the field hospital gets carried back on a stretcher by two men
# an ambulance fetches a wounded man: medics out with a stretcher, back in, to the hospital, inside, out again
func _amb_test() -> void:
	await _wait(0.5)
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(0.5)
	var home: Vector3 = G.world.rally_point(0)
	var fw = G.flat(G.world.capture - home).normalized()
	var hp = _free_spot(home)
	Build.place("hospital", 0, hp, fw, true)
	var amb = spawn_vehicle("ambulance", 0, _free_spot(hp + fw * 12.0), atan2(fw.x, fw.z))
	var wp = _free_spot(hp + fw * 60.0)
	var w = spawn_soldier(0, wp.x, wp.z, "rifle")
	var wname = w.sname
	await _wait(0.5)
	w.hp = 30.0
	w.make_wounded()
	w.bleed = 0.0
	for k in range(45):
		await _wait(2.0)
		var meds = amb.get_meta("medics", [])
		var ws = (w.state + (" in-veh" if w.vehicle != null else "") + (" stretcher" if w.has_meta("stretcher") else "")) if is_instance_valid(w) else "gone(in hospital)"
		var back = G.soldiers.filter(func(x): return x.sname == wname and not is_instance_valid(w) and x.state == "alive")
		print("AMBTEST pos %s yaw %.2f path %s | " % [str(amb.pos), amb.yaw, str(amb.path)] + "why %s path %d/%d y%.1f r%.1f st%.1f inp %s | " % [amb.why, amb.path_i, amb.path.size(), amb.yield_t, amb.reverse_t, amb.stuck_t, str(amb.player_inputs)] + "t%d amb d_w %.1f d_h %.1f spd %.1f | medics %s | w %s | rec %d | back out %s" % [k * 2, G.dist2d(amb.pos, wp), G.dist2d(amb.pos, hp), amb.speed, ",".join(meds.map(func(m): return (m.task if m.task != null else "-") + ("@veh" if m.vehicle != null else "") if is_instance_valid(m) else "x")), ws, Medical.recovering.size(), str(back.size() > 0) + (" dist_h %.0f" % G.dist2d(back[0].pos, hp) if back.size() > 0 else "")])
		if back.size() > 0 and G.dist2d(back[0].pos, hp) > 15.0:
			break
	get_tree().quit()

# the anti-tank gun's loader drill against a tank down the field
func _at_test(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	await _wait(0.5)
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(0.5)
	G.pc.force_free = true
	var c: Vector3 = _free_spot(G.world.rally_point(0))
	var fw = G.flat(G.world.capture - c).normalized()
	var ag = spawn_vehicle("atgun", 0, c, atan2(fw.x, fw.z))
	var tk = spawn_vehicle("tank", 1, _free_spot(c + fw * 110.0), atan2(-fw.x, -fw.z), false)
	await _wait(1.0)
	var side = Vector3(fw.z, 0, -fw.x)
	var shots = 0
	var fired = 0
	var was = 0.0
	for k in range(400):
		await _wait(0.1)
		if not is_instance_valid(ag) or ag.dead:
			break
		if ag.atload_t > was + 0.5:
			fired += 1
		was = ag.atload_t
		if ag.atload_t > 0.0 and shots < 4:
			var ph = 1.0 - ag.atload_t / 2.3
			if (shots == 0 and ph > 0.2) or (shots == 1 and ph > 0.45) or (shots == 2 and ph > 0.7) or (shots == 3 and ph > 0.9):
				var gp: Vector3 = ag.gunner().pos if ag.gunner() != null else ag.pos
				await _look(ag.pos + side * 4.2 - fw * 1.2 + Vector3(0, 2.2, 0), ag.pos - fw * 0.8 + Vector3(0, 0.8, 0))
				await _snap(dir, "atgun_%d" % shots)
				shots += 1
		if shots >= 4 and fired >= 2:
			break
	print("ATTEST shots fired %d, pictures %d, tank hp %.0f, driver %s gunner %s" % [fired, shots, tk.hp if is_instance_valid(tk) else -1.0, str(ag.driver() != null), str(ag.gunner() != null)])
	get_tree().quit()

# vehicles with their headlights on at night, from the side, from in front and from above
# the militia's own vehicles side by side
func _var_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	await _wait(0.3)
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false, "factions": ["militia", "army", "army", "army"]})
	await _wait(0.5)
	G.pc.force_free = true
	var c: Vector3 = _free_spot(G.world.capture + Vector3(-20, 0, 0))
	var k = 0
	for kind in ["oldtank", "gunbus", "techaa", "technical"]:
		var v = spawn_vehicle(kind, 0, _free_spot(c + Vector3(k * 9.0, 0, 0)), PI * 0.5, false)
		print("VARSHOT ", kind, " -> ", v.kind, " ", v.spec["name"], " hp ", v.hp)
		k += 1
	await _wait(1.0)
	await _look(c + Vector3(13.0, 5.0, -14.0), c + Vector3(13.0, 1.0, 0))
	await _snap(dir, "militia_vehicles")
	get_tree().quit()

# one AI-vs-AI battle, start to finish (or to a time cap), summed up on one line for balance tuning
func _balance() -> void:
	await _wait(0.3)
	G.settings["ai_side"] = true
	var mode = _arg("mode", "capture")
	var seed_ = int(_arg("seed", str(randi())))
	seed(seed_)
	G.random_seed = seed_
	start_game({"map": _arg("map", "field"), "mode": mode, "size": int(_arg("size", "12")), "limit": int(_arg("limit", "150")), "reinforce": true,
		"armor": _arg("armor", "light"), "reinf_mode": "truck", "teams": 2, "factions": (_arg("fac", "army,army") + ",army,army").split(",")})
	var cap = float(_arg("cap", "420"))
	var t0 = Time.get_ticks_msec()
	var fuel_dry = {}
	while not G.over and G.sim_time < cap:
		await _wait(5.0)
		for v in G.vehicles:
			if not v.dead and v.fuel <= 0.0 and not v.spec.get("static", false) and not v.spec.get("air", false):
				fuel_dry[v.get_instance_id()] = true
	var k = [0, 0]
	for s in G.soldiers:
		if s.state == "dead" and s.team < 2:
			k[1 - s.team] += 1
	var vl = [0, 0]
	for v in G.vehicles:
		if v.dead and v.team >= 0 and v.team < 2:
			vl[v.team] += 1
	var styles = "%s/%s" % [Commander.style_of(0), Commander.style_of(1)]
	print("BALANCE mode=%s map=%s seed=%d win=%d t=%d real=%ds score=%s kills=%d/%d vlost=%d/%d styles=%s flips=%d(s%d/t%d/b%d) dry=%d cook=%d drums=%d trees=%d feint=%d regroup=%d counter=%d adapt=%d toss=%d stuck=%d losses=%s" % [
		mode, G.map_id, seed_, G.win_team, int(G.sim_time), (Time.get_ticks_msec() - t0) / 1000, str(G.cap_score if mode != "deathmatch" else G.score),
		k[0], k[1], vl[0], vl[1], styles, G.bal.get("flip", 0), G.bal.get("flip_slope", 0), G.bal.get("flip_turn", 0), G.bal.get("flip_blast", 0), fuel_dry.size(), G.bal.get("cook", 0), G.bal.get("drum", 0), G.bal.get("tree", 0),
		Commander.events["feint"], Commander.events["regroup"], Commander.events["counter"], Ops.events.get("adapt", 0), G.bal.get("toss", 0), _stuck_count(), str(Ops.losses.slice(0, 2)).replace(" ", "")])
	get_tree().quit()

# the battle builder: squads put down for both sides hold still, then fight once Start is pressed
func _builder_test(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await _wait(0.3)
	G.ui.builder_next = true
	start_game({"map": _arg("map", "field"), "mode": "capture", "size": 8, "limit": 999, "reinforce": true, "armor": "heavy", "teams": 2})
	await _wait(0.5)
	var c: Vector3 = G.world.capture
	var men = []
	for t in [0, 1]:
		var side = -1.0 if t == 0 else 1.0
		for k in range(6):
			var p = _free_spot(c + Vector3(side * 35.0, 0, -10.0 + k * 4.0))
			var sx = spawn_soldier(t, p.x, p.z, "")
			if sx != null:
				men.append(sx)
		var mg = Build.find_spot(c + Vector3(side * 30.0, 0, 8.0), "mgnest", 10.0, 20, true)
		if mg != null:
			Build.place("mgnest", t, mg, Vector3(-side, 0, 0), true)
	var p0 = men.map(func(m): return m.pos)
	print("BUILDERTEST builder ", G.builder, " soldiers ", G.soldiers.size(), " size_mode ", G.mode, " bar ", G.ui.builder_bar != null and G.ui.builder_bar.visible)
	await _wait(10.0)
	var moved = 0.0
	for i in range(men.size()):
		if is_instance_valid(men[i]):
			moved = maxf(moved, G.dist2d(men[i].pos, p0[i]))
	print("BUILDERTEST held: kills ", G.score, " max moved ", moved)
	await _snap(dir, "builder_set")
	builder_start()
	await _wait(35.0)
	var dead = G.soldiers.filter(func(x): return x.state == "dead").size()
	print("BUILDERTEST after start: builder ", G.builder, " dead ", dead, " score ", G.score)
	await _snap(dir, "builder_fight")
	get_tree().quit()

# a jeep thrown over by a shell, fuel drums going up one after another, a tree crashing down
func _phys_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	await _wait(0.3)
	start_game({"map": _arg("map", "field"), "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(0.5)
	G.pc.force_free = true
	var c: Vector3 = _free_spot(G.world.capture + Vector3(10, 0, 10))
	var jeep = spawn_vehicle("jeep", 0, c, 0.0, true)
	var dp = _free_spot(c + Vector3(9, 0, 3))
	G.world.build_now(func(): G.world.fuel_drums(dp.x, dp.z, 3))
	G.world.build_now(func(): G.world.fuel_drums(dp.x + 2.4, dp.z + 0.5, 2))
	var tree = null
	var td = 1e9
	for col in G.world.cols:
		if col.alive and col.has_meta("tree"):
			var d = G.dist2d((col.lo + col.hi) * 0.5, c)
			if d < td:
				td = d
				tree = col
	await _wait(1.0)
	var drums0 = G.world.cols.filter(func(x): return x.alive and x.has_meta("boom")).size()
	await _look(c + Vector3(-14, 6, -10), c + Vector3(3, 1, 2))
	Combat.explode(jeep.pos + Vector3(-2.0, 0.3, 0.5), null, 1.3)
	Combat.explode(dp, null, 0.8)
	await _wait(0.6)
	await _snap(dir, "flip_mid")
	await _wait(2.5)
	await _snap(dir, "flip_after")
	var drums1 = G.world.cols.filter(func(x): return x.alive and x.has_meta("boom")).size()
	print("PHYSSHOT jeep flipped ", jeep.has_meta("flipped"), " dead ", jeep.dead, " drums ", drums0, "->", drums1, " tree at ", td)
	if tree != null:
		var tp: Vector3 = (tree.lo + tree.hi) * 0.5
		tree.set_meta("fall", Vector3(1, 0, 0.3).normalized())
		await _look(tp + Vector3(-3, 4, -12), tp + Vector3(2, 1.5, 0))
		G.world.destroy_col(tree)
		await _wait(0.6)
		await _snap(dir, "tree_falling")
		await _wait(2.0)
		await _snap(dir, "tree_down")
		print("PHYSSHOT logs ", G.world.cols.filter(func(x): return x.alive and x.has_meta("log")).size())
	get_tree().quit()

# a truck sent to hitch up an anti-tank gun, then driven off with it
func _tow_test() -> void:
	G.settings["time"] = "day"
	apply_time()
	await _wait(0.3)
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(0.5)
	var c: Vector3 = _free_spot(G.world.rally_point(0))
	var tr = spawn_vehicle("truck", 0, c, 0.0, true)
	var gun = spawn_vehicle("atgun", 0, _free_spot(c + Vector3(25, 0, 10)), 0.0, false)
	await _wait(1.0)
	print("TOWTEST order: ", VehExt.order_tow(tr), " driver ", tr.driver() != null)
	for k in range(30):
		await _wait(1.0)
		if tr.towing != null:
			break
	print("TOWTEST hitched ", tr.towing == gun, " dist ", G.dist2d(tr.pos, gun.pos))
	tr.command(tr.pos + Vector3(-40, 0, -20))
	await _wait(15.0)
	print("TOWTEST after drive: towing ", tr.towing == gun, " gap ", G.dist2d(tr.pos, gun.pos), " bar ", tr.has_meta("tow_bar"), " moved ", G.dist2d(gun.pos, c + Vector3(25, 0, 10)))
	print("TOWTEST unhitch: ", VehExt.order_tow(tr), " bar ", tr.has_meta("tow_bar"))
	get_tree().quit()

# the title screen with its little battle going on behind
func _attract_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await _wait(0.5)
	start_attract()
	await _wait(float(_arg("secs", "25")))
	print("ATTRACT started ", G.started, " attract ", G.attract, " soldiers ", G.soldiers.size(), " root ", G.ui.root.visible, " title ", G.ui.title.visible)
	await _snap(dir, "title")
	await _wait(6.0)
	await _snap(dir, "title2")
	G.ui._show_settings()
	await _wait(0.5)
	print("ATTRACT settings root ", G.ui.root.visible)
	await _snap(dir, "settings")
	get_tree().quit()

# --lookshot=DIR [--map=town] [--time=day] [--wait=20] [--pow=1.6]: how the game looks, for the visual
# pass: a battle left to run (drawn only for the pictures, so it's quick under software rendering), then a
# wide view, a street view, a man up close, and a shell bursting among four men on open ground, caught
# just before, as it flashes, a moment later, half a second on and a second and a half on.
# --puff=1: five grey puffs hung still in the air, to check smoke is drawn from where the camera is.
func _look_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	seed(int(_arg("seed", "5")))
	G.settings["time"] = _arg("time", "day")
	apply_time()
	G.ui.visible = false
	G.pc.force_free = true
	await _wait(0.5)
	start_game({"map": _arg("map", "town"), "mode": "capture", "size": 14, "limit": 9999, "reinforce": true, "armor": "light", "reinf_mode": "truck", "teams": 2})
	get_viewport().disable_3d = true
	await _wait(float(_arg("wait", "20")))
	get_viewport().disable_3d = false
	G.ui.visible = false
	# where the men are: the middle of the living, and the man nearest it
	var c = Vector3.ZERO
	var n = 0
	for s in G.soldiers:
		if s.state == "alive":
			c += s.pos
			n += 1
	c = c / maxf(1.0, n) if n > 0 else G.world.capture
	await _look(c + Vector3(-70, 55, -70), c)
	await _wait(0.3)
	await _snap(dir, "wide")
	await _look(c + Vector3(-22, 7, -18), c + Vector3(0, 1, 0))
	await _wait(0.2)
	await _snap(dir, "street")
	var near = null
	var bd = 1e9
	for s in G.soldiers:
		if s.state == "alive" and s.vehicle == null and s.pos.distance_to(c) < bd:
			bd = s.pos.distance_to(c)
			near = s
	if near != null:
		var f0 = Vector3(sin(near.body_yaw), 0, cos(near.body_yaw))
		await _look(near.pos + f0 * 5.0 + Vector3(2.0, 1.8, 0), near.pos + Vector3(0, 1.0, 0))
		await _wait(0.2)
		await _snap(dir, "close")
	# a shell among four men on open ground, seen from 18 m (nothing standing within 25 m, if there's such
	# a spot, so no wall gets between the camera and it)
	var bp: Vector3 = _free_spot(c + Vector3(24, 0, 18))
	var bnd: Rect2 = G.world.bounds
	for tries in range(400):
		var q = Vector3(randf_range(bnd.position.x + 40, bnd.end.x - 40), 0, randf_range(bnd.position.y + 40, bnd.end.y - 40))
		if G.world.cols_in_rect(q.x - 25, q.z - 25, q.x + 25, q.z + 25).is_empty() and not G.world.in_water(q.x, q.z):
			bp = q
			break
	bp.y = G.world.surface_y(bp.x, bp.z, 50.0)
	for k in range(4):
		var a = k * TAU / 4.0 + 0.4
		var m = spawn_soldier(1, bp.x + cos(a) * 3.0, bp.z + sin(a) * 3.0, "rifle")
		m.set_meta("frozen_ai", true)
	await _look(bp + Vector3(-15, 4.5, -10), bp + Vector3(0, 2.0, 0))
	await _wait(0.4)
	await _snap(dir, "boom_0")
	if _arg("puff", "") != "":
		for k in range(6):
			var p = G.fx._one_shot_smoke(bp + Vector3(-10 + k * 4, 3, 0), Color(0.3, 0.3, 0.3, 0.9), 4, 3.0, 3.0, 3.0, false)
			p.initial_velocity_max = 0.0
			p.initial_velocity_min = 0.0
			p.gravity = Vector3.ZERO
			if _arg("puff", "") == "2":
				match k:
					1: p.one_shot = false
					2: p.explosiveness = 0.0
					3:
						p.color = Color(1, 0, 0, 1)
						p.color_ramp = null
					4:
						p.emitting = false
						p.restart()
					5: p.local_coords = true
		await _wait(0.5)
		await _snap(dir, "puff")
	Combat.explode(bp + Vector3(0, 0.2, 0), null, float(_arg("pow", "1.6")))
	await get_tree().process_frame
	await get_tree().process_frame
	await _snap(dir, "boom_a")
	await _wait(0.15)
	await _snap(dir, "boom_b")
	await _wait(0.4)
	await _snap(dir, "boom_c")
	await _wait(1.0)
	await _snap(dir, "boom_d")
	print("LOOKSHOT done")
	get_tree().quit()

# effects up close: a machine gun's tracers from commander height, a shot-up truck, a flare at night
func _fx_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = _arg("time", "dusk")
	apply_time()
	await _wait(0.5)
	start_game({"map": _arg("map", "field"), "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(0.5)
	G.pc.force_free = true
	var c: Vector3 = _free_spot(G.world.capture)
	var gunner = spawn_soldier(0, c.x - 30.0, c.z, "lmg")
	var targ = []
	for k in range(4):
		var t = spawn_soldier(1, c.x + 25.0, c.z - 6.0 + k * 4.0, "rifle")
		t.hp = 9999.0
		targ.append(t)
	var tr = spawn_vehicle("truck", 1, _free_spot(c + Vector3(5, 0, 12)), 0.0, false)
	await _wait(1.0)
	for k in range(30):
		Combat.fire_ray(gunner, tr.center() + Vector3(-12, 0, randf_range(-2, 2)), (tr.center() + Vector3(randf_range(-1.5, 1.5), randf_range(-0.6, 0.4), randf_range(-1.5, 1.5)) - (tr.center() + Vector3(-12, 0, 0))).normalized(), G.WEAPONS["hmg"], true)
	tr.take_damage(90.0, gunner, tr.center() + Vector3(-1, 0.3, 0))
	gunner.order = {"mode": "hold", "point": gunner.pos}
	await _wait(2.5)
	await _look(c + Vector3(-5, 70, 30), c)
	var g0: Vector3 = c + Vector3(-30, 1.2, -4)
	for f in range(36):
		Combat.bright = f % 4 == 0
		var tgt: Vector3 = c + Vector3(25, 1.0, randf_range(-8, 8))
		Combat.fire_ray(targ[0], g0, (tgt - g0).normalized(), G.WEAPONS["lmg"], true)
		Combat.bright = false
		await get_tree().physics_frame
		await get_tree().physics_frame
	print("FXSHOT tracers ", G.fx.tracers.size(), " bright ", G.fx.tracers.filter(func(t): return t.has("bright")).size(), " lens ", G.fx.tracers.map(func(t): return int(t["len"])))
	await _snap(dir, "tracers_high")
	await _look(tr.center() + Vector3(-6, 1.5, 3), tr.center())
	await _wait(0.3)
	await _snap(dir, "truck_holes")
	print("FXSHOT holes ", tr.get_meta("holes", []).size(), " flares ", Combat.flares.size())
	G.settings["time"] = "night"
	apply_time()
	Combat.flare(c, c + Vector3(10, 0, 0))
	await _wait(5.0)
	await _look(c + Vector3(-30, 8, 30), c + Vector3(10, 10, 0))
	await _snap(dir, "flare")
	get_tree().quit()

# camo nets thrown over a few finished structures, from two angles
func _camo_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	await _wait(0.5)
	start_game({"map": _arg("map", "field"), "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(0.5)
	G.pc.force_free = true
	var c: Vector3 = G.world.rally_point(0)
	var fw = G.flat(G.world.capture - c).normalized()
	var side = Vector3(fw.z, 0, -fw.x)
	var made = []
	var k = 0
	for kind in ["fob2", "mgnest", "depot", "mortarpit"]:
		var sp = Build.find_spot(c + side * (k - 1.5) * 13.0 + fw * 8.0, kind, 12.0, 40, true)
		if sp != null:
			var st = Build.place(kind, 0, sp, fw, true)
			if st != null:
				made.append(st)
		k += 1
	await _wait(0.5)
	for st in made:
		Build.add_camo(st)
	print("CAMOSHOT nets ", made.size())
	await _wait(0.5)
	await _look(c - fw * 14.0 + Vector3(0, 9.0, 0), c + fw * 8.0)
	await _wait(0.5)
	await _snap(dir, "camo_wide")
	if not made.is_empty():
		var p: Vector3 = made[0]["p"]
		await _look(p - fw * 9.0 + side * 6.0 + Vector3(0, 3.5, 0), p)
		await _wait(0.5)
		await _snap(dir, "camo_hut")
	if made.size() > 1:
		var p2: Vector3 = made[1]["p"]
		await _look(p2 - fw * 7.0 - side * 5.0 + Vector3(0, 3.0, 0), p2)
		await _wait(0.5)
		await _snap(dir, "camo_nest")
	get_tree().quit()

func _light_shot(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "night"
	apply_time()
	await _wait(0.5)
	start_game({"map": _arg("map", "field"), "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(0.5)
	G.pc.force_free = true
	var c: Vector3 = _free_spot(G.world.rally_point(0))
	var fw = G.flat(G.world.capture - c).normalized()
	var side = Vector3(fw.z, 0, -fw.x)
	var vs = []
	var k = 0
	for kind in ["jeep", "truck", "tank"]:
		var v = spawn_vehicle(kind, 0, _free_spot(c + side * (k - 1) * 7.0), atan2(fw.x, fw.z), false)
		v.set_meta("force_light", true)
		vs.append(v)
		k += 1
	await _wait(2.0)
	await _look(c - fw * 9.0 + side * 9.0 + Vector3(0, 4.0, 0), c + fw * 8.0)
	await _wait(0.5)
	await _snap(dir, "lights_behind")
	await _look(c + fw * 22.0 + side * 6.0 + Vector3(0, 2.5, 0), c)
	await _wait(0.5)
	await _snap(dir, "lights_front")
	await _look(c + side * 16.0 + fw * 6.0 + Vector3(0, 3.0, 0), c + fw * 6.0)
	await _wait(0.5)
	await _snap(dir, "lights_side")
	get_tree().quit()

# a man shot in the leg gets walked back by a mate; a grenade thrown with the full wind-up; a mag handed over
func _help_test(dir: String) -> void:
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	await _wait(0.5)
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(0.5)
	G.pc.force_free = true
	var c: Vector3 = _free_spot(G.world.capture + Vector3(-40, 0, 0))
	var men = []
	for k in range(3):
		men.append(spawn_soldier(0, c.x + k * 1.5, c.z, "rifle"))
	force_cls = ["medic"]
	var med = spawn_soldier(0, c.x - 30.0, c.z + 4.0, "")
	force_cls = []
	await _wait(1.0)
	var w = men[0]
	w.hp = 55.0
	w.set_meta("leg_wound", true)
	var p0 = w.pos
	var helped = false
	for k in range(12):
		await _wait(1.0)
		if w.has_meta("helper"):
			helped = true
			if dir != "" and k == 4:
				var h = w.get_meta("helper")
				await _look(w.pos + Vector3(3.5, 1.6, 3.0), (w.pos + h.pos) * 0.5 + Vector3(0, 1.0, 0))
				await _snap(dir, "helpwalk")
	print("HELPTEST tasks ", men.map(func(x): return str(x.task)))
	print("HELPTEST helped %s moved %.1f m toward medic (dist now %.1f) helper task %s" % [str(helped), G.dist2d(w.pos, p0), G.dist2d(w.pos, med.pos), str(w.get_meta("helper").task) if w.has_meta("helper") and is_instance_valid(w.get_meta("helper")) else "-"])
	# a throw
	var t = men[2]
	var g0 = G.grenades.size()
	t.grenades = 1
	Combat.throw_grenade(t, t.pos + Vector3(20, 0, 0), "frag")
	await _wait(0.3)
	var mid = G.grenades.size()
	if dir != "":
		await _look(t.pos + Vector3(0.5, 1.6, 4.0), t.pos + Vector3(0, 1.2, 0))
		await _snap(dir, "throw_windup")
	await _wait(0.7)
	print("HELPTEST grenade: in the air after 0.3 s %d, after 1.0 s %d" % [mid - g0, G.grenades.size() - g0])
	# a hand-off
	var a = men[1]
	var b = spawn_soldier(0, a.pos.x + 1.2, a.pos.z, "rifle")
	await _wait(0.3)
	b.reserve = 0
	b.mag = 2
	a.reserve = a.W["mag"] * 5
	var r0 = b.reserve
	await _wait(4.0)
	print("HELPTEST handoff: receiver reserve %d -> %d" % [r0, b.reserve])
	get_tree().quit()

# vehicles crossing each other's path in both directions: how many get where they were sent
func _jam_test() -> void:
	await _wait(0.5)
	start_game({"map": _arg("map", "field"), "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(0.5)
	var a: Vector3 = _free_spot(G.world.rally_point(0))
	var b: Vector3 = _free_spot(a + G.flat(G.world.capture - a).normalized() * 70.0)
	var side = G.flat(b - a).normalized()
	side = Vector3(side.z, 0, -side.x)
	var kinds = ["truck", "supplytruck", "jeep", "tank", "ammotruck", "halftrack"]
	var vs = []
	for k in range(kinds.size()):
		var from = a if k % 2 == 0 else b
		var to = b if k % 2 == 0 else a
		var p0 = _free_spot(from + side * ((k / 2) - 1) * 6.0)
		var v = spawn_vehicle(kinds[k], 0, p0, atan2(to.x - p0.x, to.z - p0.z))
		vs.append([v, _free_spot(to + side * ((k / 2) - 1) * 4.0), 0.0])
	await _wait(1.0)
	for e in vs:
		e[0].command(e[1])
	var t = 0.0
	while t < float(_arg("secs", "90")):
		await _wait(1.0)
		t += 1.0
		for e in vs:
			if e[2] == 0.0 and is_instance_valid(e[0]) and G.dist2d(e[0].pos, e[1]) < 12.0:
				e[2] = t
		if int(t) % 15 == 0:
			var st = []
			for e in vs:
				st.append("%s %.0fm %s" % [e[0].kind, G.dist2d(e[0].pos, e[1]), e[0].why])
			print("JAMTEST t%d " % int(t), ", ".join(st))
	var got = vs.filter(func(e): return e[2] > 0.0)
	print("JAMTEST arrived %d of %d, times %s" % [got.size(), vs.size(), str(vs.map(func(e): return int(e[2])))])
	get_tree().quit()

# taking over one man from the commander's view, and handing him back
func _ctl_test() -> void:
	await _wait(0.5)
	start_game({"map": "field", "mode": "commander", "size": 6, "limit": 999, "reinforce": true, "armor": "light", "teams": 2})
	await _wait(3.0)
	var u = G.soldiers.filter(func(o): return o.team == 0 and o.state == "alive" and o.vehicle == null)[0]
	G.pc.selection = [u]
	G.ui.show_unit(u)
	await _wait(0.3)
	G.pc.possess(u)
	await _wait(2.0)
	print("CTLTEST possessed %s rts %s player %s" % [str(G.player == u), str(G.pc.rts), u.sname])
	G.pc.leave_soldier()
	await _wait(0.5)
	print("CTLTEST back rts %s player %s tool %s" % [str(G.pc.rts), str(G.player), G.ui.tool])
	get_tree().quit()

# a mortar crew dropping rounds and a jeep gunner changing his belt, with pictures through each drill
func _load_test(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	G.settings["time"] = "day"
	apply_time()
	await _wait(0.5)
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(0.5)
	G.pc.force_free = true
	var c: Vector3 = _free_spot(G.world.rally_point(0))
	var fw = G.flat(G.world.capture - c).normalized()
	var mt = spawn_vehicle("mortar", 0, c, atan2(fw.x, fw.z))
	var jp = spawn_vehicle("jeep", 0, _free_spot(c + Vector3(fw.z, 0, -fw.x) * 14.0), atan2(fw.x, fw.z))
	for k in range(4):
		var e = _free_spot(c + fw * (140.0 + k * 4.0) + Vector3(fw.z, 0, -fw.x) * (k * 3.0))
		spawn_soldier(1, e.x, e.z, "rifle")
	await _wait(1.0)
	jp.belt = 4
	var side = Vector3(fw.z, 0, -fw.x)
	var mshots = 0
	var bshots = 0
	var fired = 0
	var belts = 0
	for k in range(300):
		await _wait(0.1)
		if mt.load_t > 0.0 and mshots < 4:
			var ph = 1.0 - mt.load_t / 1.9
			if (mshots == 0 and ph > 0.1) or (mshots == 1 and ph > 0.35) or (mshots == 2 and ph > 0.55) or (mshots == 3 and ph > 0.75):
				await _look(mt.pos + side * 3.2 + fw * 1.6 + Vector3(0, 1.9, 0), mt.pos + Vector3(0, 0.8, 0))
				await _snap(dir, "mortar_%d" % mshots)
				mshots += 1
		if jp.belt_t > 0.0 and bshots < 3:
			var pb = 1.0 - jp.belt_t / 3.4
			if (bshots == 0 and pb > 0.1) or (bshots == 1 and pb > 0.4) or (bshots == 2 and pb > 0.85):
				var gp: Vector3 = jp.gunner().pos if jp.gunner() != null else jp.pos
				var jf: Vector3 = jp.forward()
				var js = Vector3(jf.z, 0, -jf.x)
				await _look(gp - jf * 2.2 + js * 1.6 + Vector3(0, 2.6, 0), gp + jf * 0.4 + Vector3(0, 1.2, 0))
				await _snap(dir, "belt_%d" % bshots)
				bshots += 1
		if jp.belt_t > 0.0 and jp.belt_t < 0.12:
			belts += 1
		fired = 20 - mt.shells
		if mshots >= 4 and bshots >= 3:
			break
		if not is_instance_valid(mt):
			print("LOADTEST mortar gone at t%.1f" % (k * 0.1))
			break
		if k % 5 == 0 and k < 40:
			print("LOADTEST t%.1f mortar hp %.0f dead %s gunner %s load %.2f cd %.1f" % [k * 0.1, mt.hp, str(mt.get("dead")), str(mt.gunner() != null), mt.load_t, mt.cannon_cd])
		if k % 20 == 0:
			print("LOADTEST t%.0f mortar load %.1f cd %.1f shells %d | jeep belt %d belt_t %.1f heat %.2f" % [k * 0.1, mt.load_t, mt.cannon_cd, mt.shells, jp.belt, jp.belt_t, jp.gun_heat])
	print("LOADTEST mortar shots %d, shells used %d, belt drill seen %d, belt now %d, mortar crew %d jeep crew %d" % [mshots, fired, bshots, jp.belt, mt.crew_count() if mt.has_method("crew_count") else -1, jp.crew_count() if jp.has_method("crew_count") else -1])
	get_tree().quit()

func _cb_test() -> void:
	await _wait(0.5)
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(0.5)
	var p = _free_spot(G.world.rally_point(0))
	var st = Build.place("cbgun", 0, p, Vector3(1, 0, 0), true)
	await _wait(0.5)
	print("CBTEST site ", st != null and st["done"], " alive ", Build.alive(st))
	Support.fire_mission(1, p + Vector3(15, 0, 0), null, 12, 12.0, 1.6)
	await _wait(25.0)
	print("CBTEST intercepted ", Combat.intercepts, " of 13 shells")
	get_tree().quit()

func _stretch_test() -> void:
	await _wait(0.5)
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(0.5)
	var home: Vector3 = G.world.rally_point(0)
	var fw = G.flat(G.world.capture - home).normalized()
	var hp = _free_spot(home)
	Build.place("hospital", 0, hp, fw, true)
	var wp = _free_spot(hp + fw * 80.0)
	var w = spawn_soldier(0, wp.x, wp.z, "rifle")
	force_cls = ["medic"]
	var m = spawn_soldier(0, wp.x + 8.0, wp.z, "")
	force_cls = []
	var b = spawn_soldier(0, wp.x - 8.0, wp.z, "rifle")
	await _wait(0.5)
	w.hp = 30.0
	w.make_wounded()
	w.bleed = 0.0
	for k in range(30):
		await _wait(2.0)
		var st = w.get_meta("stretcher") if w.has_meta("stretcher") else null
		print("STRETCHTEST t%d w %s d_hosp %.1f | medic task %s | b task %s | stage %s heal %.1f" % [k * 2, w.state, G.dist2d(w.pos, hp), str(m.task), str(b.task), str(st["stage"]) if st != null else "-", w.heal_t])
		if w.state != "wounded":
			break
	get_tree().quit()

# commander economy: a depot queue, an upgrade and a supply convoy
func _prod_test() -> void:
	await _wait(0.5)
	Engine.time_scale = 3.0
	start_game({"map": "field", "mode": "commander", "size": 6, "limit": 999, "reinforce": true, "armor": "light", "teams": 2})
	await _wait(1.0)
	var home: Vector3 = G.world.rally_point(0)
	var fw = G.flat(G.world.capture - home).normalized()
	var dep = Build.place("depot", 0, _free_spot(home - fw * 20.0 + Vector3(fw.z, 0, -fw.x) * 20.0), fw, true)
	var dump = Build.place("supply", 0, _free_spot(home + Vector3(fw.z, 0, -fw.x) * -18.0), fw, true)
	Support.points[0] = 200
	var v0 = G.vehicles.filter(func(x): return x.team == 0 and not x.dead).size()
	print("PRODTEST call jeep ", Support.call_in(0, "jeep", G.world.capture), " tank ", Support.call_in(0, "tank", G.world.capture), " research ", Prod.start_research(0, "armour"))
	print("PRODTEST points after orders ", Support.points[0], " | ", Prod.status(0))
	Prod.convoy_t[0] = 1.0
	for k in range(12):
		await _wait(8.0)
		print("PRODTEST t%d | %s | points %d | vehicles %d (from %d) | armour %s | fog hidden enemies %d" % [k * 8, Prod.status(0), Support.points[0], G.vehicles.filter(func(x): return x.team == 0 and not x.dead).size(), v0, str(Prod.has(0, "armour")), G.soldiers.filter(func(x): return x.team == 1 and Fog.hidden(x)).size()])
	get_tree().quit()

# a spitter against a soldier who can't shoot back
func _spit_test() -> void:
	await _wait(0.5)
	start_game({"map": "field", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(0.5)
	var c: Vector3 = _free_spot(G.world.capture)
	var bait = spawn_soldier(0, c.x, c.z, "pistol")
	bait.order = {"mode": "hold", "point": bait.pos}
	for k in ["spitter", "bloater", "armored"]:
		Soldier.zombie_next = k
		var z = spawn_soldier(1, c.x + 14.0, c.z + (0.0 if k == "spitter" else (25.0 if k == "bloater" else -25.0)), "pistol")
		Soldier.zombie_next = ""
		Modes.make_zombie(z, k)
		z.hp = 99999.0
	var shot = 0
	for i in range(8):
		await _wait(1.0)
		shot = maxi(shot, Modes.spits.size())
		var sz = null
		for z in G.soldiers:
			if z.zombie and z.ztype == "spitter":
				sz = z
		print("SPITTEST t%d spits %d puddles %d bait hp %.0f state %s | spitter d %.1f blocked %s spit_t %.1f now %.1f" % [i, Modes.spits.size(), Modes.puddles.size(), bait.hp, bait.state, G.dist2d(sz.pos, bait.pos), str(G.blocked(sz.head_pos(), bait.chest())), sz.get_meta("spit_t", 0.0), G.sim_time])
		if not Modes.puddles.is_empty():
			print("   puddle at ", Modes.puddles[0]["p"], " bait at ", bait.pos)
	# the bloater bursts when it dies
	for z in G.soldiers:
		if z.zombie and z.ztype == "bloater" and z.state != "dead":
			Combat.kill(z, null, false)
	await _wait(0.5)
	print("SPITTEST bloater burst done, bait state %s hp %.0f" % [bait.state, bait.hp])
	get_tree().quit()

# commander orders: a half-track with troops is sent somewhere, then told to dismount
func _order_test() -> void:
	await _wait(0.5)
	start_game({"map": _arg("map", "field"), "mode": "commander", "size": 8, "limit": 999, "reinforce": false, "armor": "normal", "teams": 2})
	await _wait(1.0)
	var home: Vector3 = G.world.rally_point(0)
	var p0 = _free_spot(home + Vector3(6, 0, 6))
	var v = spawn_vehicle("halftrack", 0, p0, 0.0)
	AI.batch_begin()
	var riders = []
	for i in range(1, v.seats.size()):
		if v.seats[i] == null:
			var r = spawn_soldier(0, p0.x, p0.z, "")
			r.mount(v, i)
			riders.append(r)
	var sq = AI.batch_end()
	print("ORDERTEST riders %d squad %d crew squad %s (crew flag %s)" % [riders.size(), sq["members"].size() if sq != null else -1, str(v.driver().squad != sq), str(v.driver().squad.get("crew", false))])
	var s1 = spawn_soldier(0, home.x, home.z, "")
	print("ORDERTEST lone soldier joined crew squad: %s, joined riders: %s" % [str(s1.squad.get("crew", false)), str(s1.squad == sq)])
	G.pc._select_vehicle(v, false)
	var dest = _free_spot(p0 + G.flat(G.world.capture - p0).normalized() * 45.0)
	var cam = G.pc.cam
	# order straight through the API (the click is the same call)
	v.command(dest)
	for r in riders:
		r.order = {"mode": "move", "point": dest}
	for k in range(8):
		await _wait(4.0)
		print("ORDERTEST t%d dist %.1f speed %.1f aboard %d" % [k * 4, G.dist2d(v.pos, dest), v.speed, riders.filter(func(r): return r.vehicle == v).size()])
	G.pc.selection = riders.duplicate()
	G.pc.sel_vehicle = v
	G.pc.dismount_selected(true)
	await _wait(12.0)
	var on_foot = riders.filter(func(r): return is_instance_valid(r) and r.state == "alive" and r.vehicle == null).size()
	for r in riders:
		print("  rider ", r.state if is_instance_valid(r) else "gone", " veh ", r.vehicle != null if is_instance_valid(r) else "-", " seat ", r.seat if is_instance_valid(r) else -9, " task ", r.task if is_instance_valid(r) else "")
	print("  seats ", v.seats.map(func(x): return "-" if x == null else x.sname), " dead ", v.dead)
	print("ORDERTEST after dismount: on foot %d of %d, crew still aboard %s" % [on_foot, riders.size(), str(v.driver() != null)])
	print("ORDERTEST free spawns: vehicles %d" % G.vehicles.filter(func(x): return x.team == 0 and not x.dead).size())
	get_tree().quit()

func _ladder_test() -> void:
	await _wait(0.5)
	start_game({"map": _arg("map", "town"), "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	var lads = G.world.towers.filter(func(T): return T.get("ladder", false))
	print("LADDERTEST ladders %d" % lads.size())
	if lads.is_empty():
		get_tree().quit()
		return
	var T = lads[0]
	var lo: Vector3 = T["stair_bottom"]
	var s = spawn_soldier(0, lo.x + T["n"].x * 6.0, lo.z + T["n"].z * 6.0, "rifle")
	print("LADDERTEST roof cps %d" % T["cps"].size())
	AI.take_post(s, T["cps"][0])
	for k in range(14):
		await _wait(1.0)
		print("LADDERTEST t%d pos %.1f,%.1f,%.1f ground %.1f climb %s route %s task %s" % [k, s.pos.x, s.pos.y, s.pos.z, G.world.ground_y(s.pos.x, s.pos.z), s.climb != null, s.route != null, s.task])
	AI.go_downstairs(s)
	for k in range(8):
		await _wait(1.0)
		print("LADDERTEST down t%d pos %.1f,%.1f,%.1f climb %s route %s" % [k, s.pos.x, s.pos.y, s.pos.z, s.climb != null, s.route != null])
	get_tree().quit()

func _door_test() -> void:
	await _wait(0.5)
	start_game({"map": _arg("map", "town"), "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	print("DOORTEST doors %d panes %d tables %d" % [Doors.doors.size(), Doors.panes.size(), G.world.tables.size()])
	if not G.world.tables.is_empty():
		var tb = G.world.tables[0]
		var nc = G.world.cols.size()
		G.world.flip_table(tb, Vector3(1, 0, 0))
		print("DOORTEST flipped a table: alive %s cols %d -> %d" % [tb["c"].alive, nc, G.world.cols.size()])
	for dq in Doors.doors:
		print("  door ", dq["c"], " n ", dq["n"])
	if Doors.doors.is_empty():
		get_tree().quit()
		return
	var d = Doors.doors[0]
	var b = G.world.buildings[d["b"]]
	var inside = Vector3(b["x"], 0, b["z"])
	var outside = d["c"] + d["n"] * 5.0
	var s = spawn_soldier(0, outside.x, outside.z, "rifle")
	s.order = {"mode": "hold", "point": s.pos}
	await _wait(0.5)
	for k in range(5):
		AI.go_to(s, inside, 1.0)
		await _wait(1.0)
		print("  walker ", s.pos, " task ", s.task, " mt ", s.move_target, " route ", s.route.size() if s.route != null else -1)
	print("DOORTEST walker at %.1f from door, door goal %.2f ang %.2f, inside %s" % [G.dist2d(s.pos, d["c"]), d["goal"], d["ang"], Doors.building_at(s.pos) == d["b"]])
	# grenade through a window
	var p = null
	var tp = Vector3.ZERO
	for q in Doors.panes:
		if q["alive"] and q["b"] != d["b"]:
			for dd in [9.0, 7.0, 11.0, 5.0, 13.0]:
				var cand = q["c"] + q["n"] * dd
				var hh = Vector3(cand.x, G.world.ground_y(cand.x, cand.z) + 1.6, cand.z)
				if G.ray(hh, q["c"] + q["n"] * 0.3, G.L_WORLD).is_empty() and not G.world.solid_at(cand.x, cand.z, 0.4, hh.y - 1.6):
					p = q
					tp = cand
					break
		if p != null:
			break
	if p != null:
		var bb = G.world.buildings[p["b"]]
		var tgt = Vector3(bb["x"], G.world.ground_y(bb["x"], bb["z"]), bb["z"])
		var th = spawn_soldier(1, tp.x, tp.z, "rifle")
		th.order = {"mode": "hold", "point": th.pos}
		await _wait(0.5)
		var aim = Doors.throw_point(th, tgt)
		var rh = G.ray(th.head_pos(), p["c"] + p["n"] * 0.3, G.L_WORLD, th.rids)
		if not rh.is_empty() and rh.collider.has_meta("col"):
			var cc = rh.collider.get_meta("col")
			print("  hit col lo ", cc.lo, " hi ", cc.hi, " pane c ", p["c"], " w ", p["w"])
		print("DOORTEST window aim changed %s  bld %d/%d  ray %s  n %s  dist %.1f" % [aim != tgt, Doors.building_at(tgt), p["b"], rh.get("position", "clear"), p["n"], G.dist2d(th.pos, p["c"])])
		Combat.throw_grenade(th, aim, "smoke")
		var g = G.grenades[G.grenades.size() - 1]
		await _wait(1.2)
		var gp = g.global_position if is_instance_valid(g) else Vector3.ZERO
		print("DOORTEST grenade inside %s pane broken %s" % [Doors.building_at(gp) == p["b"], not p["alive"]])
	get_tree().quit()

func _breach_test() -> void:
	await _wait(0.5)
	start_game({"map": "town", "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	var b = G.world.buildings[3]
	var e = spawn_soldier(1, b["x"], b["z"], "rifle")
	e.order = {"mode": "hold", "point": e.pos}
	var dir = Vector3(1, 0, 0)
	for k in range(5):
		var p = Vector3(b["x"], 0, b["z"]) - dir * 24.0 + Vector3(0, 0, (k - 2) * 2.0)
		spawn_soldier(0, p.x, p.z, "rifle")
	for t in range(30):
		await _wait(1.0)
		if Squad.events["breach"] > 0 and t > 8:
			break
	var inside = 0
	for o in G.soldiers:
		if o.team == 0 and o.state == "alive" and Squad._building_at(o.pos) != null:
			inside += 1
	print("BREACHTEST events %s enemy %s attackers inside %d" % [str(Squad.events), e.state, inside])
	get_tree().quit()

# (bug hunting) --probe=x,z,x,z... --map=M: the ground height function against what is really there at each
# spot - every static body a line down from 30 m up meets, with its name, groups and metas
func _probe(spots: String) -> void:
	await _wait(0.5)
	start_game({"map": _arg("map", "valley"), "mode": _arg("mode", "sandbox"), "size": 4, "limit": 100, "reinforce": false, "armor": "light", "reinf_mode": "truck", "teams": 2})
	await _wait(1.0)
	var v = spots.split(",")
	for i in range(0, v.size() - 1, 2):
		var x = float(v[i])
		var z = float(v[i + 1])
		var out = "PROBE (%.0f, %.0f): ground_y %.2f surface_y %.2f in_water %s |" % [x, z, G.world.ground_y(x, z), G.world.surface_y(x, z, 30.0), str(G.world.in_water(x, z))]
		var ex = []
		var from = Vector3(x, 30.0, z)
		for k in range(6):
			var h = G.ray(from, Vector3(x, -20.0, z), 0xFFFFFFFF, ex)
			if h.is_empty():
				break
			var c = h.collider
			out += " hit %s at %.2f (layer %d, parent %s, metas %s)" % [c.name, h.position.y, c.collision_layer if "collision_layer" in c else -1, c.get_parent().name if c.get_parent() else "-", str(c.get_meta_list())]
			ex.append(h.rid)
		print(out)
	get_tree().quit()

# (tests) ammunition passed between men: a few men of each squad left dry, machine gunners left low; after
# 40 s, how many magazines were thrown and belts carried up, and how much each of them has now
func _ammo_test() -> void:
	await _wait(0.5)
	var sd = int(_arg("seed", str(randi() % 100000)))
	seed(sd)
	print("AMMOTEST seed %d" % sd)
	start_game({"map": _arg("map", "field"), "mode": "sandbox", "size": 16, "limit": 9999, "reinforce": false, "armor": "none", "reinf_mode": "truck", "teams": 2})
	# (once they've moved up from their base, where the supply crates would fill them up at once)
	await _wait(float(_arg("after", "30")))
	# (with --calm, the other side taken off the field: nobody killed before the ammunition gets to him)
	if _arg("calm", "") != "":
		for s0 in G.soldiers.duplicate():
			if s0.team != 0:
				s0.queue_free()
				G.soldiers.erase(s0)
			elif s0.state == "dead":
				s0.reserve = 0
				s0.mag = 0
		G.world.ammo_points.clear()      # (and no crates: what they get, they get from each other)
	AmmoShare.reset()
	var dry = []
	var low = []
	var seen_sq = {}
	for s in G.soldiers:
		if s.state != "alive" or s.squad == null or s.is_player:
			continue
		if s.W["id"] == "lmg":
			s.reserve = int(s.W["mag"] * 0.2)
			s.mag = int(s.W["mag"] * 0.3)
			low.append(s)
		# (a man with mates to share with: a man alone - a guard following an officer - has nobody to throw him
		# one, and with the crates and the dead emptied he stays dry, which is right but isn't this test)
		elif not seen_sq.has(s.squad) and not s.W["rocket"] and not s.W["flame"] and s.squad["members"].filter(func(m): return is_instance_valid(m) and m.state == "alive").size() >= 3:
			seen_sq[s.squad] = true
			s.reserve = 0
			s.mag = 2
			dry.append(s)
		s.decide_t = 0.0
	# (with --far: the men within 11 m of each dry man left with nothing to give either, so he has to walk)
	if _arg("far", "") != "":
		for d0 in dry:
			for m0 in d0.squad["members"]:
				if m0 != d0 and is_instance_valid(m0) and G.dist2d(m0.pos, d0.pos) < 11.0:
					m0.reserve = 0
	print("AMMOTEST start: %d left dry, %d machine gunners low" % [dry.size(), low.size()])
	var r0 = {}
	for g1 in low:
		r0[g1] = g1.reserve
	for k in range(6):
		await _wait(10.0)
		print("AMMOTEST %d s: %s" % [(k + 1) * 10, str(dry.map(func(x): return "%s %s %d+%d task %s wid %s" % [x.sname, x.state, x.mag, x.reserve, str(x.task), x.wid]))])
		for g0 in low:
			var b0 = g0.get_meta("bearer") if g0.has_meta("bearer") else null
			print("AMMOTEST   gunner %s %s %d+%d, task %s, moving %s | bearer %s" % [g0.sname, g0.state, g0.mag, g0.reserve, str(g0.task), str(g0.move_target != null),
				"none" if b0 == null or not is_instance_valid(b0) else "%s %s task %s, %.1f m off, moving %s, %.1f m up/down" % [b0.sname, b0.state, str(b0.task), G.dist2d(b0.pos, g0.pos), str(b0.move_target != null or b0.route != null), b0.pos.y - g0.pos.y]])
	print("AMMOTEST after 60 s: events %s | dry men now %s | gunners now %s" % [str(AmmoShare.events),
		str(dry.map(func(x): return "%s %d+%d%s" % [x.sname, x.mag, x.reserve, "" if x.state == "alive" else " (" + x.state + ")"])),
		str(low.map(func(x): return "%s %d+%d%s" % [x.sname, x.mag, x.reserve, "" if x.state == "alive" else " (" + x.state + ")"]))])
	# (what counts is that the dry men and the gunners got rounds - by whichever way - not which of the rules
	# brought them: a mate's older "here, take a mag" sometimes got there first, and the test failed on men
	# who had been filled up)
	var men_ok = dry.all(func(x): return x.state != "alive" or x.reserve > 0 or x.mag >= int(x.W["mag"]) * 0.5)
	for x in dry:
		if x.state == "alive" and x.reserve <= 0 and x.mag < int(x.W["mag"]) * 0.5:
			var nm = null
			var nd = 1e9
			for m0 in (x.squad["members"] if x.squad != null else []):
				if m0 != x and is_instance_valid(m0) and m0.state == "alive" and m0.reserve >= int(m0.W["mag"]) * 2 and not m0.W["rocket"] and not m0.W["flame"]:
					if G.dist2d(m0.pos, x.pos) < nd:
						nd = G.dist2d(m0.pos, x.pos)
						nm = m0
			print("AMMOTEST   still dry: %s (%s, task %s, in a vehicle %s, squad of %d) - nearest mate with rounds to spare %s" % [x.sname, x.wid, str(x.task), str(x.vehicle != null),
				x.squad["members"].size() if x.squad != null else 0, "none" if nm == null else "%s %.0f m off, task %s, %.1f m up/down, in a vehicle %s" % [nm.sname, nd, str(nm.task), nm.pos.y - x.pos.y, str(nm.vehicle != null)]])
	var guns_ok = low.is_empty() or low.any(func(x): return x.state != "alive" or x.reserve > int(r0.get(x, 0)))
	print("AMMOTEST RESULT: %s" % ("PASS" if men_ok and guns_ok else "FAIL (%s)" % ("a dry man still dry" if not men_ok else "no gunner got a belt")))
	get_tree().quit()

# --radiojam: an enemy jamming truck put down on the field. Side 0 calls artillery near it and far from it, one of
# its radiomen beside it calls a fire mission; then the truck is knocked out and the same is tried again.
func _radio_jam_test() -> void:
	await _wait(0.5)
	seed(3)
	start_game({"map": _arg("map", "field"), "mode": "sandbox", "size": 8, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(2.0)
	var jp = G.main._free_spot(G.world.capture + Vector3(10, 0, 10))
	var jv = spawn_vehicle("jammer", 1, jp, 0.0, true)
	Support.points[0] = 500
	await _wait(1.0)
	var near_p = G.main._free_spot(jp + Vector3(40, 0, 0))
	var far_p = G.main._free_spot(jp + Vector3(0, 0, 140))
	var r1 = Support.call_in(0, "artillery", near_p)
	Support.arty_next[0] = 0.0
	var r2 = Support.call_in(0, "artillery", far_p)
	Support.arty_next[0] = 0.0
	var m0 = Support.missions.size()
	var rad = spawn_soldier(0, jp.x + 20.0, jp.z, "rifle")
	Support.fire_mission(0, far_p, rad, 6, 10.0, 1.45)
	var r3 = Support.missions.size() > m0
	print("JAMTEST with the truck: artillery 40 m from it %s, 140 m from it %s, a radioman 20 m from it calling fire far off %s | refused %d" % [
		"went" if r1 else "refused", "went" if r2 else "refused", "went" if r3 else "refused", Comms.jam_n])
	jv.take_damage(99999.0, null, jv.pos)
	await _wait(1.0)
	Support.arty_next[0] = 0.0
	var r4 = Support.call_in(0, "artillery", near_p)
	print("JAMTEST truck knocked out (dead %s): artillery 40 m from where it was %s" % [str(jv.dead), "went" if r4 else "refused"])
	print("JAMTEST RESULT: %s" % ("PASS" if (not r1) and r2 and (not r3) and r4 else "FAIL"))
	get_tree().quit()

# --baserecruit [--map=M]: commander mode. A rifle squad bought and sent to a spot, a tank ordered from a depot
# put up for the test; where each man and the tank first appear (from the door of the base, and from the map's
# edge), whether the men make one squad, and whether they get to the spot. And the AI side's recruits likewise.
func _base_recruit_test() -> void:
	await _wait(0.5)
	seed(int(_arg("seed", "5")))
	start_game({"map": _arg("map", "field"), "mode": "commander", "size": 8, "limit": 999, "reinforce": true, "armor": "light", "teams": 2})
	await _wait(3.0)
	var hq = Build.hq(0)
	if hq == null:
		print("RECRUITTEST no HQ")
		get_tree().quit()
		return
	var f = Build._front(hq)
	var dspot = G.main._free_spot(hq["p"] + Vector3(f.z, 0, -f.x) * 30.0 - f * 4.0)
	var dep = Build.place("depot", 0, dspot, f, true)
	Support.points[0] = 200
	Support.points[1] = 200
	var dest = G.main._free_spot(hq["p"] + f * 45.0)
	var before = {}
	for s in G.soldiers:
		before[s] = true
	var vb = {}
	for v in G.vehicles:
		vb[v] = true
	G.ui._recruit("inf", dest)
	Prod.order(0, "tank")
	var hd = Prod.door(hq)
	var bb: Rect2 = G.world.bounds
	var seen = {}
	for k in range(90):
		await _wait(1.0)
		for s in G.soldiers:
			if before.has(s) or seen.has(s) or s.state == "dead":
				continue
			seen[s] = true
			var edge = minf(minf(s.pos.x - bb.position.x, bb.end.x - s.pos.x), minf(s.pos.z - bb.position.y, bb.end.y - s.pos.z))
			var sd = Prod.door(Prod.train_site(s.team, null)) if Prod.train_site(s.team, null) != null else hd
			print("RECRUITTEST t%d side %d: %s appeared %.1f m from the base door, %.0f m from the map edge%s" % [int(G.sim_time), s.team, s.cls,
				G.dist2d(s.pos, sd[0]), edge, ", in a vehicle" if s.vehicle != null else ""])
		for v in G.vehicles:
			if vb.has(v) or seen.has(v):
				continue
			seen[v] = true
			var edge2 = minf(minf(v.pos.x - bb.position.x, bb.end.x - v.pos.x), minf(v.pos.z - bb.position.y, bb.end.y - v.pos.z))
			print("RECRUITTEST t%d side %d: a %s appeared %.1f m from the depot door, %.0f m from the map edge" % [int(G.sim_time), v.team, v.kind, G.dist2d(v.pos, Prod.door(dep)[0]) if dep != null else -1.0, edge2])
	var ours = []
	var sq = {}
	var there = 0
	for s in seen:
		if s is Node and s.has_method("chest") and s.team == 0 and s.state != "dead":
			ours.append(s)
			sq[s.squad["id"] if s.squad != null else -1] = true
			if G.dist2d(s.pos, dest) < 10.0:
				there += 1
	print("RECRUITTEST ours: %d men in %d squad(s), %d within 10 m of where they were sent | trained %d, vehicles rolled out %d | status '%s'" % [ours.size(), sq.size(), there, int(Prod.events.get("trained", 0)), int(Prod.events.get("rolled", 0)), Prod.status(0)])
	get_tree().quit()

# --sweeptest [--map=M] [--seed=N] [--secs=150]: an AI battle; every 2 s, how many men are out sweeping for mines,
# how many enemy mines there are, and whether a mine has gone off or been found yet
func _sweep_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	seed(int(_arg("seed", "6")))
	start_game({"map": _arg("map", "field"), "mode": _arg("mode", "capture"), "size": 18, "limit": 999, "reinforce": true, "armor": "light", "teams": 2,
		"factions": (_arg("fac", "army,militia") + ",army,army").split(",")})
	var man_secs = 0.0
	var first = -1.0
	for t in range(int(_arg("secs", "150")) / 2):
		await _wait(2.0)
		var n = 0
		for s in G.soldiers:
			if s.state == "alive" and s.task == "sweep":
				n += 1
		man_secs += 2.0 * n
		if n > 0 and first < 0.0:
			first = G.sim_time
		if t % 15 == 14:
			print("SWEEPTEST t%d: %d sweeping, mines %d, gone off or found %d" % [int(G.sim_time), n, Combat.mines.size(), Combat.mine_alerts.size() if "mine_alerts" in Combat else -1])
			for jv in G.vehicles:
				if jv.kind == "jammer":
					print("SWEEPTEST   jamming truck of side %d: %s, %.0f m from its spot, speed %.1f, %.0f m from the front's middle | call-ins jammed so far %d" % [jv.team,
						"dead" if jv.dead else "alive", G.dist2d(jv.pos, VehExt.jammer_spot(jv)) if not jv.dead else -1.0, jv.speed, G.dist2d(jv.pos, G.world.capture), Comms.jam_n])
	print("SWEEPTEST %s: %.0f man-seconds sweeping, the first at %s" % [_arg("map", "field"), man_secs, "never" if first < 0.0 else "%d s" % int(first)])
	get_tree().quit()

# --jittertest: how much the gun in a man's hands shakes. For the men of side 0 for 8 s of a battle, every tick:
# how far the gun moves in the frame of his chest from one tick to the next beyond a steady glide (the second
# difference), how far it sits off the hand that holds it, and how far it lags behind where it should be
func _jitter_test() -> void:
	await _wait(0.5)
	seed(int(_arg("seed", "4")))
	start_game({"map": _arg("map", "field"), "mode": "sandbox", "size": 10, "limit": 9999, "reinforce": false, "armor": "none", "reinf_mode": "instant", "teams": 2})
	await _wait(float(_arg("after", "12")))
	var hist = {}
	var sums = {"stand": [0.0, 0.0, 0.0, 0], "move": [0.0, 0.0, 0.0, 0]}
	for t in range(480):
		await get_tree().physics_frame
		for s in G.soldiers:
			if s.team != 0 or s.state != "alive" or s.vehicle != null or s.gun_node == null or s.lod_frozen:
				continue
			var ch = s.parts[1].global_transform
			var lp: Vector3 = ch.affine_inverse() * s.gun_node.global_position
			var h = hist.get(s, [])
			var hw = hist.get(str(s.id), [])
			hw.append(s.gun_want_loc)
			if hw.size() > 3:
				hw.pop_front()
			hist[str(s.id)] = hw
			var pp = hist.get("p" + str(s.id), [])
			pp.append(s.targets[1].affine_inverse() * (s.P[5] if s.anchor_l else s.P[8]))
			if pp.size() > 3:
				pp.pop_front()
			hist["p" + str(s.id)] = pp
			h.append(lp)
			if h.size() > 3:
				h.pop_front()
			hist[s] = h
			# what the pose code chooses between, each tick: a big jerk is put down to whichever changed
			var spd = Vector2(s.vel.x, s.vel.z).length()
			var rl = s.reload_t > 0.0
			var spr = s.sprint_pose
			var fl = {"ready": s.ready_pose, "reload": rl, "sprint": spr, "blocked": s.gun_blocked, "crouch": s.crouch > 0.5, "prone": s.prone,
				"hands busy": s.hand_t != null, "throw": s.throw_t > 0.0, "at ease": spd < 0.6, "left hand": s.anchor_l, "gun": s.wid,
				"shoulder": s.ready_pose and not rl and not spr and not s.gun_blocked and (s.ads or s.burst > 0 or s.fire_cd > -0.8 or s.prone)}
			var fh = hist.get("f" + str(s.id), [])
			fh.append(fl)
			if fh.size() > 3:
				fh.pop_front()
			hist["f" + str(s.id)] = fh
			hist["cv_next" + str(s.id)] = [s.aim_yaw, s.body_yaw, s.aim_pitch, s.crouch]
			var fc = hist.get("fc" + str(s.id), -1.0)
			hist["fc" + str(s.id)] = s.fire_cd
			if s.fire_cd > float(fc) + 0.05:
				hist["shot" + str(s.id)] = G.sim_time
			if h.size() == 3:
				var j = (h[2] - 2.0 * h[1] + h[0]).length()
				if j > 0.03 and fh.size() == 3:
					var why = []
					for kk in fl.keys():
						if fh[0][kk] != fh[2][kk] or fh[1][kk] != fh[2][kk]:
							why.append(kk + (" on" if typeof(fl[kk]) == TYPE_BOOL and fl[kk] else (" off" if typeof(fl[kk]) == TYPE_BOOL else "")))
					if why.is_empty():
						var cv = hist.get("cv" + str(s.id), null)
						if G.sim_time - float(hist.get("shot" + str(s.id), -9.0)) < 0.1:
							why.append("fired")
						elif cv != null:
							var dt = G.DT
							var rates = {"aim swung": absf(G.wrap_a(s.aim_yaw - cv[0])) / dt / 3.0, "body turned": absf(G.wrap_a(s.body_yaw - cv[1])) / dt / 3.0,
								"aim pitched": absf(s.aim_pitch - cv[2]) / dt / 2.0, "crouching": absf(s.crouch - cv[3]) / dt / 3.0,
								"chest wobble": s.parts[1].angular_velocity.length() / 4.0}
							var bk = ""
							var bv = 1.0
							for rk in rates:
								if rates[rk] > bv:
									bv = rates[rk]
									bk = rk
							why.append(bk if bk != "" else ("nothing changed, moving" if spd > 0.6 else "nothing changed, still"))
					var wk = ", ".join(why)
					var ca = hist.get("causes", {})
					ca[wk] = int(ca.get(wk, 0)) + 1
					hist["causes"] = ca
					hist["spikes"] = int(hist.get("spikes", 0)) + 1
				hist["cv" + str(s.id)] = hist["cv_next" + str(s.id)]
				var k = "move" if Vector2(s.vel.x, s.vel.z).length() > 1.0 else "stand"
				var dl = hist.get("d" + k, [])
				dl.append(j)
				hist["d" + k] = dl
				sums[k][0] += j
				sums[k][1] += s.grip.distance_to(s.gun_node.global_position)
				sums[k][2] += (s.hand_r().distance_to(s.gun_node.global_position) if not s.anchor_l else s.hand_l().distance_to(s.gun_node.global_position))
				sums[k][3] += 1
				var gb = hist.get("gb" + str(s.id), null)
				if gb != null and gb != s.gun_blocked:
					hist["flips"] = int(hist.get("flips", 0)) + 1
				hist["gb" + str(s.id)] = s.gun_blocked
				if s.gun_blocked:
					hist["blocked_n"] = int(hist.get("blocked_n", 0)) + 1
				if hw.size() == 3:
					sums[k].resize(6)
					sums[k][4] = float(sums[k][4] if sums[k][4] != null else 0.0) + (hw[2] - 2.0 * hw[1] + hw[0]).length()
				if pp.size() == 3:
					sums[k].resize(6)
					sums[k][5] = float(sums[k][5] if sums[k][5] != null else 0.0) + (pp[2] - 2.0 * pp[1] + pp[0]).length()
	var tot = maxi(1, sums["stand"][3] + sums["move"][3])
	var ca: Dictionary = hist.get("causes", {})
	var ks = ca.keys()
	ks.sort_custom(func(x, y): return ca[x] > ca[y])
	print("JITTER jerks over 30 mm: %d, put down to:" % int(hist.get("spikes", 0)))
	for k in ks.slice(0, 14):
		print("JITTER   %4d  %s" % [ca[k], k])
	print("JITTER the gun up against a wall: %.1f%% of the time, flipping up or down %.1f times a man-minute" % [100.0 * int(hist.get("blocked_n", 0)) / tot, float(hist.get("flips", 0)) / (tot / 3600.0)])
	for k in sums:
		var dl2: Array = hist.get("d" + k, [])
		dl2.sort()
		if dl2.size() > 10:
			print("JITTER %s: shake a tick - median %.2f mm, 90th %.2f mm, 99th %.1f mm" % [k, 1000.0 * dl2[dl2.size() / 2], 1000.0 * dl2[int(dl2.size() * 0.9)], 1000.0 * dl2[int(dl2.size() * 0.99)]])
		var n = maxi(1, sums[k][3])
		if sums[k].size() >= 6:
			print("JITTER %s: the target shakes %.1f mm a tick, the pose's hand %.1f mm" % [k, 1000.0 * float(sums[k][4]) / n, 1000.0 * float(sums[k][5]) / n])
		print("JITTER %s: %d samples, shake in the chest's frame %.1f mm a tick, behind where it should be %.1f mm, off the hand %.1f mm" % [k, sums[k][3], 1000.0 * sums[k][0] / n, 1000.0 * sums[k][1] / n, 1000.0 * sums[k][2] / n])
	get_tree().quit()

# --guntest [--map=M] [--after=60] [--seed=N]: a battle; after a while every man of side 0 is out of rounds
# (half of them with the rifle empty and the pistol out), their own dead and crates emptied too, so the only
# guns with rounds left are the enemy's. Who goes and takes one, and who is left dry?
func _gun_test() -> void:
	await _wait(0.5)
	seed(int(_arg("seed", "3")))
	start_game({"map": _arg("map", "field"), "mode": "sandbox", "size": 16, "limit": 9999, "reinforce": false, "armor": "none", "reinf_mode": "truck", "teams": 2})
	await _wait(float(_arg("after", "60")))
	var men = []
	var i = 0
	for s in G.soldiers:
		if s.team != 0:
			continue
		if s.state == "dead":
			s.reserve = 0
			s.mag = 0
			continue
		if s.is_player or s.vehicle != null or s.W["rocket"] or s.W["flame"]:
			continue
		s.reserve = 0
		s.mag = 0
		if i % 2 == 0:
			s.to_sidearm()
		else:
			s.mag = 1
		i += 1
		s.decide_t = 0.0
		men.append(s)
	for a0 in G.world.ammo_points.duplicate():
		if a0["team"] == 0:
			G.world.ammo_points.erase(a0)
	var bodies = 0
	for o in G.soldiers:
		if o.state == "dead" and o.team != 0 and o.gun_body != null and is_instance_valid(o.gun_body) and o.reserve + o.mag > 0:
			bodies += 1
	AmmoShare.reset()
	print("GUNTEST start at %d s: %d of ours out of rounds, %d enemy dead with a gun and rounds" % [int(G.sim_time), men.size(), bodies])
	for k in range(6):
		await _wait(10.0)
		var armed = 0
		var going = 0
		var dead = 0
		var dry_why = {}
		for s in men:
			if s.state != "alive":
				dead += 1
			elif s.has_meta("gun_team"):
				armed += 1
			elif s.task == "resupply":
				going += 1
			elif AmmoShare.gun_dry(s):
				var nb = 1e9
				for o in G.soldiers:
					if o.state == "dead" and o.gun_body != null and is_instance_valid(o.gun_body) and o.reserve + o.mag > 0:
						nb = minf(nb, G.dist2d(o.pos, s.pos))
				var k2 = "task %s, nearest gun %s" % [str(s.task), "none" if nb > 1e8 else ("%d m" % int(nb) if nb < 40.0 else "over 40 m")]
				dry_why[k2] = int(dry_why.get(k2, 0)) + 1
		print("GUNTEST %d s: %d carrying an enemy gun, %d on the way to one, %d down, still dry %s | events %s" % [(k + 1) * 10, armed, going, dead, str(dry_why), str(AmmoShare.events)])
	for s in men:
		var gh = s.get_meta("gun_hunt") if s.has_meta("gun_hunt") else null
		print("GUNTEST   %s: %s, %s %d+%d%s, task %s%s%s" % [BugBox.who(s), s.state, s.wid, s.mag, s.reserve, " (rifle slung, empty)" if s.primary != null else "",
			str(s.task), "" if gh == null else ", went for a gun %d m off at %d s (%s)" % [int(gh[1]), int(gh[0]), "ours" if int(gh[2]) == 0 else "theirs"],
			", carrying theirs" if s.has_meta("gun_team") else ""])
	var took = int(AmmoShare.events.get("enemy_gun", 0))
	print("GUNTEST RESULT: %s (%d enemy guns taken)" % ["PASS" if took > 0 or bodies == 0 else "FAIL", took])
	get_tree().quit()

# --pathbench [--maps=a,b] [--n=24] [--seed=1] [--show=8]: how well men find their way. On each map, walks
# between random spots on open ground, in and out of buildings, and up and down floors where a map has
# them, a dozen at a time with nobody else on the map and nothing to do but walk. For each: did he get
# there, how long it took against the shortest way at his pace, how long he stood still on the way, how
# often he had to clamber out of a spot he was wedged in, and how many moments he was inside a wall.
func _path_bench() -> void:
	await _wait(0.5)
	var maps = _arg("maps", "town,field,forest,valley,river,city,factory,office,trenches,beach,pass,front").split(",")
	var nper = int(_arg("n", "24"))
	var speed = 3.5
	var all_r = []
	var grand = {"n": 0, "got": 0, "stand": 0.0, "scr": 0, "clip": 0}
	for m in maps:
		seed(int(_arg("seed", "1")) * 1000 + maps.find(m))
		start_game({"map": m, "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
		await _wait(0.5)
		var W = G.world
		var b: Rect2 = W.bounds
		var pairs = []
		var tries = 0
		while pairs.size() < nper and tries < 4000:
			tries += 1
			var kind = ["open", "open", "open", "in", "out"][pairs.size() % 5]
			if W.buildings.is_empty() or tries > 2500:
				kind = "open"
			var a = _bench_spot(kind == "out")
			var t = _bench_spot(kind == "in")
			if a == null or t == null:
				continue
			var d = G.dist2d(a, t)
			if d < 15.0 or d > 160.0:
				continue
			var ideal = _bench_len(a, t)
			if ideal < 0.0:
				continue
			pairs.append([a, t, ideal, kind])
		# upstairs, where the map has floors
		if Levels.on:
			var up = 0
			for k in range(400):
				if up >= nper / 4:
					break
				var lk = randi_range(1, Levels.grids.size() - 1)
				if lk < 1:
					break
				var q = Levels.free_near(Vector3(randf_range(b.position.x, b.end.x), Levels.floor_y(lk), randf_range(b.position.y, b.end.y)))
				if q == null or Levels.level_of(q) < 1:
					continue
				var a = _bench_spot(false)
				if a == null or G.dist2d(a, q) > 120.0:
					continue
				var lp_: Array = Levels.path(a, q)
				var ln_ = 0.0
				var pv_ = a
				for w in lp_:
					ln_ += pv_.distance_to(w)
					pv_ = w
				pairs.append([a, q, ln_ if ln_ > 1.0 else G.dist2d(a, q) * 1.4, "up"])
				up += 1
		if _arg("terrain", "") == "1":
			# where the ground the bodies stand on and the ground everything else uses disagree
			var bad = 0
			var n = 0
			var worst = 0.0
			var wp = Vector3.ZERO
			var bb: Rect2 = W.bounds
			var x = bb.position.x + 2.0
			while x < bb.end.x - 2.0:
				var z = bb.position.y + 2.0
				while z < bb.end.y - 2.0:
					var g = W.ground_y(x, z)
					var hit = G.ray(Vector3(x, g + 30.0, z), Vector3(x, g - 30.0, z), G.L_WORLD)
					if not hit.is_empty() and hit.collider == W.terrain_body:
						n += 1
						var dd = hit.position.y - g
						if absf(dd) > 0.4:
							bad += 1
							if absf(dd) > absf(worst):
								worst = dd
								wp = Vector3(x, g, z)
					z += 3.0
				x += 3.0
			print("TERRAIN %-9s %d of %d open spots where the solid ground is over 0.4 m off the height used for walking; worst %.2f m at (%.0f,%.0f)" % [m, bad, n, worst, wp.x, wp.z])
			continue
		if _arg("probe", "") != "":
			var pc = _arg("probe", "").split(",")
			for dx in [-1.0, -0.5, 0.0, 0.5, 1.0]:
				var x = float(pc[0]) + dx
				var z = float(pc[1])
				var hit = G.ray(Vector3(x, 8.0, z), Vector3(x, -5.0, z), G.L_WORLD)
				var who = ""
				if not hit.is_empty():
					var c = hit.collider
					who = "%s %s parent %s" % [c.name, c.get_class(), c.get_parent().name if c.get_parent() else "-"]
					for sh in c.get_children():
						if sh is CollisionShape3D and sh.shape is BoxShape3D:
							who += " box %s at %s" % [str(sh.shape.size), str(sh.global_position)]
				print("PROBE (%.1f,%.1f) ground %.2f surface(from 1.2) %.2f surface(from 2.4) %.2f ray hit %s %s solid %s inside %s" % [x, z, W.ground_y(x, z), W.surface_y(x, z, 1.2), W.surface_y(x, z, 2.4),
					"%.2f" % hit.position.y if not hit.is_empty() else "-", who, str(W.astar.is_point_solid(W.nav_cell(x, z))), str(W.inside_any(x, z, 0.3, 1.2))])
		if _arg("case", "") != "":
			# one walk, traced: --case=ax,az,bx,bz
			var cc = _arg("case", "").split(",")
			var a = Vector3(float(cc[0]), 0, float(cc[1]))
			var t = Vector3(float(cc[2]), 0, float(cc[3]))
			a.y = W.ground_y(a.x, a.z)
			t.y = W.ground_y(t.x, t.z)
			if cc.size() > 4:
				t.y = Levels.floor_y(int(cc[4]))
				t = Levels.free_near(t)
			pairs = [[a, t, _bench_len(a, t), "case"]]
			print("PATHBENCH case shortest %.0f m" % pairs[0][2])
		var res = []
		var i0 = 0
		while i0 < pairs.size():
			var batch = pairs.slice(i0, i0 + 12)
			i0 += 12
			var men = []
			var tmax = 0.0
			for p in batch:
				var s = spawn_soldier(0, p[0].x, p[0].z, "rifle")
				s.set_meta("bench", true)
				s.set_meta("bench_to", p[1])
				s.set_meta("odo", 0.0)
				s.set_meta("stand", 0.0)
				s.set_meta("scr", 0)
				s.set_meta("clip", 0)
				s.set_meta("lp", s.pos)
				AI.go_to(s, p[1], speed)
				men.append([s, p, G.sim_time])
				tmax = maxf(tmax, p[2] / speed * 3.0 + 15.0)
			var t0 = G.sim_time
			while G.sim_time - t0 < tmax:
				await _wait(0.25)
				var left = 0
				for e in men:
					var s = e[0]
					if not is_instance_valid(s) or s.has_meta("bench_got"):
						continue
					left += 1
					var lp: Vector3 = s.get_meta("lp")
					var mv = G.dist2d(s.pos, lp)
					s.set_meta("odo", float(s.get_meta("odo")) + mv)
					s.set_meta("lp", s.pos)
					if mv < 0.25 * 0.3:
						s.set_meta("stand", float(s.get_meta("stand")) + 0.25)
					if s.scramble != null and not s.has_meta("in_scr"):
						s.set_meta("scr", int(s.get_meta("scr")) + 1)
						s.set_meta("in_scr", true)
					elif s.scramble == null:
						s.remove_meta("in_scr")
					if s.vault == null and s.climb == null and W.inside_any(s.pos.x, s.pos.z, 0.12, s.pos.y + 0.3) and Doors.building_at(s.pos) < 0:
						s.set_meta("clip", int(s.get_meta("clip")) + 1)
						if _arg("clipwhy", "") == "1":
							var hit = G.ray(Vector3(s.pos.x, s.pos.y + 3.0, s.pos.z), Vector3(s.pos.x, s.pos.y - 0.5, s.pos.z), G.L_WORLD)
							print("CLIPWHY %s at (%.1f,%.2f,%.1f) ground %.2f vault %s scramble %s climb %s | above him: %s" % [m, s.pos.x, s.pos.y, s.pos.z, W.ground_y(s.pos.x, s.pos.z), str(s.vault != null), str(s.scramble != null), str(s.climb != null),
								("%.2f %s" % [hit.position.y, str(hit.collider.get_meta("kind", hit.collider.name))]) if not hit.is_empty() else "-"])
				if _arg("case", "") != "" and int((G.sim_time - t0) * 4) % 4 == 0:
					var s = men[0][0]
					var pts = []
					for q in s.path.slice(s.path_i, s.path_i + 6):
						pts.append("(%.1f,%.1f,%.1f)" % [q.x, q.y, q.z])
					print("  t%.0f lvl %d->%d pos (%.1f,%.1f,%.1f) %s partial %s path %d/%d %s want %.1f vel %.1f stuck %d unstick %.1f vault %s swim %s cell solid %s" % [G.sim_time - t0, Levels.level_of(s.pos), Levels.level_of(s.move_target) if s.move_target != null else -1, s.pos.x, s.pos.y, s.pos.z, str(s.get_meta("bench_fr", "")), str(s.partial),
						s.path_i, s.path.size(), " ".join(pts), s.want.length(), s.vel.length(), s.stuck_n, s.unstick_t, str(s.vault != null), str(s.get("swim") if "swim" in s else "-"), str(W.astar.is_point_solid(W.nav_cell(s.pos.x, s.pos.z)))])
				if left == 0:
					break
			for e in men:
				var s = e[0]
				var p = e[1]
				var got = s.get_meta("bench_got") if s.has_meta("bench_got") else -1.0
				var tt = (got - e[2]) if got > 0.0 else -1.0
				var r = {"map": m, "kind": p[3], "a": p[0], "t": p[1], "ideal": p[2], "time": tt, "ratio": (tt / (p[2] / speed)) if tt > 0.0 else 99.0,
					"left": G.dist2d(s.pos, p[1]), "odo": float(s.get_meta("odo")), "stand": float(s.get_meta("stand")), "scr": int(s.get_meta("scr")), "clip": int(s.get_meta("clip")),
					"at": s.pos, "stuck_hard": 0, "falls": int(s.get_meta("falls", 0)), "fall_at": s.get_meta("fall_at", [])}
				res.append(r)
				s.remove_meta("bench")
				s.queue_free()
				G.soldiers.erase(s)
			await _wait(0.2)
		var got = res.filter(func(r): return r["time"] > 0.0)
		var ratios = got.map(func(r): return r["ratio"])
		ratios.sort()
		var med = ratios[ratios.size() / 2] if not ratios.is_empty() else 0.0
		var p90 = ratios[int(ratios.size() * 0.9)] if not ratios.is_empty() else 0.0
		var stand = res.reduce(func(acc, r): return acc + r["stand"], 0.0)
		var scr = res.reduce(func(acc, r): return acc + r["scr"], 0)
		var clip = res.reduce(func(acc, r): return acc + r["clip"], 0)
		var falls = res.reduce(func(acc, r): return acc + r["falls"], 0)
		var fat = []
		for r in res:
			for q in r["fall_at"]:
				fat.append("(%.0f,%.1f,%.0f)" % [q.x, q.y, q.z])
		var kinds = {}
		for r in res:
			var kk = r["kind"]
			if not kinds.has(kk):
				kinds[kk] = [0, 0]
			kinds[kk][0] += 1
			if r["time"] > 0.0:
				kinds[kk][1] += 1
		print("PATHBENCH %-9s got there %2d/%2d (%s) | time vs shortest: median %.2f, worst tenth %.2f | stood still %4.0f s | clambered out %d | in a wall %d | fell %d %s" % [m, got.size(), res.size(),
			" ".join(kinds.keys().map(func(k): return "%s %d/%d" % [k, kinds[k][1], kinds[k][0]])), med, p90, stand, scr, clip, falls, " ".join(fat.slice(0, 8))])
		grand["falls"] = int(grand.get("falls", 0)) + falls
		res.sort_custom(func(x, y): return x["ratio"] > y["ratio"])
		for r in res.slice(0, int(_arg("show", "4"))):
			if r["ratio"] < 1.6 and r["time"] > 0.0:
				break
			print("PATHBENCH   %s %s (%.0f,%.0f)->(%.0f,%.0f%s) shortest %.0f m: %s, walked %.0f m, stood %.0f s, clambered %d, in a wall %d, ended %.0f m off at (%.0f,%.0f)" % [m, r["kind"], r["a"].x, r["a"].z, r["t"].x, r["t"].z,
				", floor %d" % Levels.level_of(r["t"]) if r["kind"] == "up" else "", r["ideal"], ("%.0f s, %.1fx" % [r["time"], r["ratio"]]) if r["time"] > 0.0 else "DIDN'T GET THERE",
				r["odo"], r["stand"], r["scr"], r["clip"], r["left"], r["at"].x, r["at"].z])
		grand["n"] += res.size()
		grand["got"] += got.size()
		grand["stand"] += stand
		grand["scr"] += scr
		grand["clip"] += clip
		all_r.append_array(res)
	var allg = all_r.filter(func(r): return r["time"] > 0.0).map(func(r): return r["ratio"])
	allg.sort()
	print("PATHBENCH ALL got there %d/%d | median %.2f, worst tenth %.2f | stood still %.0f s | clambered %d | in a wall %d | fell %d" % [grand["got"], grand["n"],
		allg[allg.size() / 2] if not allg.is_empty() else 0.0, allg[int(allg.size() * 0.9)] if not allg.is_empty() else 0.0, grand["stand"], grand["scr"], grand["clip"], int(grand.get("falls", 0))])
	get_tree().quit()

# --camshot=x,y,z,lx,ly,lz --map=m [--out=file.png]: an empty map seen from a camera put there, looking at
# the second point (for checking how a place looks)
func _cam_shot(spec: String) -> void:
	await _wait(0.5)
	start_game({"map": _arg("map", "beach"), "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(1.0)
	var c = spec.split(",")
	var cam = Camera3D.new()
	add_child(cam)
	cam.position = Vector3(float(c[0]), float(c[1]), float(c[2]))
	cam.look_at(Vector3(float(c[3]), float(c[4]), float(c[5])))
	cam.fov = 60.0
	cam.far = 900.0
	cam.make_current()
	for k in range(6):
		await get_tree().process_frame
	var img = get_viewport().get_texture().get_image()
	img.save_png(_arg("out", "/tmp/camshot.png"))
	print("CAMSHOT saved")
	get_tree().quit()

# --ferrytest [--secs=120]: a river battle, watching the men told to get in the assault boats: how many
# get in, how many give up, and the ones stood pushing at a boat they can't get into, and why
func _ferry_test() -> void:
	await _wait(0.5)
	G.settings["ai_side"] = true
	seed(int(_arg("seed", "4")))
	start_game({"map": "river", "mode": "capture", "size": int(_arg("size", "16")), "limit": 999, "reinforce": true, "armor": "light", "reinf_mode": "truck", "teams": 2})
	await _wait(0.5)
	var told = {}
	var got_in = 0
	var blocked = {}
	var t = 0.0
	while t < float(_arg("secs", "120")):
		await _wait(0.5)
		t += 0.5
		for s in G.soldiers:
			if s.state == "dead" or s.state == "wounded":
				continue
			var id = s.get_instance_id()
			if s.vehicle != null and is_instance_valid(s.vehicle) and s.vehicle.kind == "dinghy":
				if not s.has_meta("ferried"):
					s.set_meta("ferried", true)
					got_in += 1
				told.erase(id)
				continue
			if s.task == "board" and s.board_target != null and is_instance_valid(s.board_target) and s.board_target.kind == "dinghy":
				told[id] = s.board_target
				var v = s.board_target
				if told.keys()[0] == id and int(t * 2) % 4 == 0:
					print("FERRYMAN t%.0f (%.1f,%.2f,%.1f) %.1f m from boat at (%.1f,%.1f) [mount within %.1f] water %s swim %s vel %.1f want %.1f move_target %s path %d/%d stuck %d decide %.1f" % [t, s.pos.x, s.pos.y, s.pos.z, G.dist2d(s.pos, v.pos), v.pos.x, v.pos.z,
						v.spec["len"] * 0.5 + 1.5, str(G.world.in_water(s.pos.x, s.pos.z)), str(s.swim), s.vel.length(), s.want.length(), ("(%.1f,%.1f)" % [s.move_target.x, s.move_target.z]) if s.move_target != null else "-", s.path_i, s.path.size(), s.stuck_n, s.decide_t])
				if Vector2(s.vel.x, s.vel.z).length() < 0.3 and s.want.length() > 0.8:
					blocked[id] = blocked.get(id, 0.0) + 0.5
					if int(blocked[id] * 2) % 6 == 0:
						var hit = G.ray(s.pos + Vector3(0, 1.0, 0), s.pos + Vector3(0, 1.0, 0) + G.flat(s.want).normalized() * 1.2, G.L_WORLD | G.L_VEH)
						print("FERRY t%.0f man (%.1f,%.2f,%.1f) %.1f m from his boat at (%.1f,%.2f,%.1f) len %.1f, water %s swim %s, path %d/%d move_target %s, want %.1f, boat speed %.1f, boat seats free %d, in front of him: %s" % [t, s.pos.x, s.pos.y, s.pos.z,
							G.dist2d(s.pos, v.pos), v.pos.x, v.pos.y, v.pos.z, v.spec["len"], str(G.world.in_water(s.pos.x, s.pos.z)), str(s.swim), s.path_i, s.path.size(),
							("(%.1f,%.1f)" % [s.move_target.x, s.move_target.z]) if s.move_target != null else "-", s.want.length(), v.speed, v.free_seat() + 1,
							(str(hit.collider.name) + " at %.1f m" % hit.position.distance_to(s.pos + Vector3(0, 1.0, 0))) if not hit.is_empty() else "nothing"])
			elif told.has(id) and s.vehicle != null and s.vehicle.kind == "dinghy":
				got_in += 1
				told.erase(id)
			elif told.has(id) and s.task != "board":
				print("FERRY t%.0f a man stopped heading for the boat %.1f m from it: task now %s" % [t, G.dist2d(s.pos, told[id].pos) if is_instance_valid(told[id]) else -1.0, str(s.task)])
				told.erase(id)
	var bl = 0.0
	for k in blocked:
		bl += blocked[k]
	var across = 0
	for s in G.soldiers:
		if s.has_meta("ferried") and s.state == "alive" and s.vehicle == null:
			across += 1
	print("FERRY got out on the far side and still alive: %d" % across)
	print("FERRY told to board %d, got in %d, pushing and not moving %.0f man-seconds" % [told.size() + got_in, got_in, bl])
	get_tree().quit()

# --pathbench --crowd=1 [--maps=..] [--n=6]: men in numbers. A squad of 12 moving 40-90 m to stand in a
# loose block at the far end; and two squads of 10 swapping places, one inside a building and one outside,
# through its doors at the same moment. How long the last man takes against the shortest way, how much
# of the walking was spent pushing and not moving, and who never got there.
func _crowd_bench() -> void:
	await _wait(0.5)
	var maps = _arg("maps", "town,city,office,factory,field,beach").split(",")
	var speed = 3.5
	var tot = {"runs": 0, "men": 0, "got": 0, "blocked": 0.0, "walk": 0.0, "ratios": []}
	for m in maps:
		seed(int(_arg("seed", "1")) * 777 + maps.find(m))
		start_game({"map": m, "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
		await _wait(0.5)
		var W = G.world
		var line = []
		for run in range(int(_arg("n", "6"))):
			var kind = "squad" if run % 2 == 0 or W.buildings.is_empty() else "swap"
			var groups = []      # [from slots, to slots]
			if kind == "squad":
				var a = null
				var b = null
				for k in range(300):
					a = _bench_spot(false)
					b = _bench_spot(false)
					if a != null and b != null and G.dist2d(a, b) > 40.0 and G.dist2d(a, b) < 90.0 and _bench_len(a, b) > 0.0:
						break
					a = null
				if a == null:
					continue
				var sa = _bench_slots(a, 12, false)
				var sb = _bench_slots(b, 12, false)
				if sa.size() < 12 or sb.size() < 12:
					continue
				groups.append([sa, sb])
			else:
				var a = null
				var b = null
				for k in range(300):
					a = _bench_spot(true)
					b = _bench_spot(false)
					if a != null and b != null and G.dist2d(a, b) > 20.0 and G.dist2d(a, b) < 45.0 and _bench_len(a, b) > 0.0:
						break
					a = null
				if a == null:
					continue
				var sa = _bench_slots(a, 10, true)
				var sb = _bench_slots(b, 10, false)
				if sa.size() < 6 or sb.size() < 6:
					continue
				var nn = mini(sa.size(), sb.size())
				groups.append([sa.slice(0, nn), sb.slice(0, nn)])
				groups.append([sb.slice(0, nn), sa.slice(0, nn)])
			var men = []
			var ideal = 0.0
			for g in groups:
				for i in range(g[0].size()):
					var s = spawn_soldier(0, g[0][i].x, g[0][i].z, "rifle")
					s.set_meta("bench", true)
					s.set_meta("bench_to", g[1][i])
					men.append([s, g[1][i], G.sim_time])
					ideal = maxf(ideal, _bench_len(g[0][i], g[1][i]))
			await _wait(0.3)
			for e in men:
				AI.go_to(e[0], e[1], speed)
			var t0 = G.sim_time
			var blocked = 0.0
			var walk = 0.0
			var lim = ideal / speed * 3.0 + 20.0
			while G.sim_time - t0 < lim:
				await _wait(0.25)
				var left = 0
				for e in men:
					var s = e[0]
					if s.has_meta("bench_got"):
						continue
					left += 1
					walk += 0.25
					if Vector2(s.vel.x, s.vel.z).length() < 0.3 and s.vault == null and s.scramble == null:
						blocked += 0.25
				if left == 0:
					break
			var got = men.filter(func(e): return e[0].has_meta("bench_got"))
			var last = 0.0
			for e in got:
				last = maxf(last, float(e[0].get_meta("bench_got")) - t0)
			var ratio = last / maxf(1.0, ideal / speed) if got.size() == men.size() else 99.0
			line.append("%s %d/%d %.2fx blocked %.0f%%" % [kind, got.size(), men.size(), ratio, 100.0 * blocked / maxf(1.0, walk)])
			if got.size() < men.size() and _arg("show", "") != "":
				for e in men:
					if not e[0].has_meta("bench_got"):
						print("CROWD   %s %s: one never got there, ended %.1f m off at (%.1f,%.1f) heading for (%.1f,%.1f)" % [m, kind, G.dist2d(e[0].pos, e[1]), e[0].pos.x, e[0].pos.z, e[1].x, e[1].z])
			tot["runs"] += 1
			tot["men"] += men.size()
			tot["got"] += got.size()
			tot["blocked"] += blocked
			tot["walk"] += walk
			if ratio < 50.0:
				tot["ratios"].append(ratio)
			for e in men:
				e[0].remove_meta("bench")
				e[0].queue_free()
				G.soldiers.erase(e[0])
			await _wait(0.2)
		print("CROWD %-8s %s" % [m, " | ".join(line)])
	var rs: Array = tot["ratios"]
	rs.sort()
	print("CROWD ALL %d runs, %d of %d men got there, last man median %.2fx of the shortest, worst %.2fx; %.1f%% of the walking spent pushing and not moving" % [tot["runs"], tot["got"], tot["men"],
		rs[rs.size() / 2] if not rs.is_empty() else 0.0, rs[rs.size() - 1] if not rs.is_empty() else 0.0, 100.0 * tot["blocked"] / maxf(1.0, tot["walk"])])
	get_tree().quit()

# --pathbench --veh=1 [--maps=..] [--kinds=jeep,truck,halftrack,tank] [--n=8]: vehicles finding their
# way. Each kind, four at a time, sent from one random spot a vehicle can stand on to another 40-150 m
# off. Did it get there; its time against the shortest way on its grid at its top speed; how long it
# spent reversing, and stopped or crawling while it still had somewhere to go; and walls it hit.
func _veh_bench() -> void:
	await _wait(0.5)
	var maps = _arg("maps", "town,field,forest,valley,river,city,factory,beach,front").split(",")
	var kinds = _arg("kinds", "jeep,truck,halftrack,tank").split(",")
	var nper = int(_arg("n", "8"))
	var grand = {}
	for m in maps:
		seed(int(_arg("seed", "1")) * 31 + maps.find(m))
		var line = []
		for k in kinds:
			start_game({"map": m, "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
			await _wait(0.4)
			var W = G.world
			var tracked = bool(Vehicle.SPECS[k].get("tracked", false))
			var g: AStarGrid2D = W.tastar if tracked else W.vastar
			var res = []
			var done = 0
			while done < nper:
				var batch = []
				var tries = 0
				if _arg("vcase", "") != "":
					var cc = _arg("vcase", "").split(",")
					var a = Vector3(float(cc[0]), 0, float(cc[1]))
					var b = Vector3(float(cc[2]), 0, float(cc[3]))
					a.y = W.ground_y(a.x, a.z)
					b.y = W.ground_y(b.x, b.z)
					var pts: PackedVector2Array = g.get_point_path(W.vnav_cell(a.x, a.z), W.vnav_cell(b.x, b.z), false)
					var ln = 0.0
					for i in range(1, pts.size()):
						ln += pts[i].distance_to(pts[i - 1])
					batch.append([a, b, ln * W.VCS])
					tries = 99999
					done = nper - 1
				while batch.size() < mini(4, nper - done) and tries < 2000:
					tries += 1
					var a = _bench_spot(false)
					var b = _bench_spot(false)
					if a == null or b == null:
						continue
					var d = G.dist2d(a, b)
					if d < 40.0 or d > 150.0:
						continue
					var ca = W.vnav_cell(a.x, a.z)
					var cb = W.vnav_cell(b.x, b.z)
					if g.is_point_solid(ca) or g.is_point_solid(cb) or W.veh_blocked_at(a.x, a.z, 2.0, g) or W.veh_blocked_at(b.x, b.z, 2.0, g):
						continue
					var clash = false
					for o in batch:
						if G.dist2d(o[0], a) < 25.0 or G.dist2d(o[1], b) < 15.0:
							clash = true
					if clash:
						continue
					var pts: PackedVector2Array = g.get_point_path(ca, cb, false)
					if pts.size() < 2:
						continue
					var ln = 0.0
					for i in range(1, pts.size()):
						ln += pts[i].distance_to(pts[i - 1])
					ln *= W.VCS
					batch.append([a, b, ln])
				if batch.is_empty():
					break
				var vs = []
				for p in batch:
					var yaw = randf() * TAU
					if _arg("vcase", "") != "" and _arg("vcase", "").split(",").size() > 4:
						yaw = deg_to_rad(float(_arg("vcase", "").split(",")[4]))
					var v = spawn_vehicle(k, 0, p[0], yaw, true)
					vs.append([v, p, 0.0, 0.0, 0.0, 0.0, -1.0, v.pos])     # v, pair, odo, reverse s, stopped s, hits, got, last pos
				await _wait(0.8)
				for e in vs:
					e[0].command(e[1][1])
				if _arg("vcase", "") != "":
					StuckLog.dump = true
				var t0 = G.sim_time
				var lim = 0.0
				for p in batch:
					lim = maxf(lim, p[2] / float(vs[0][0].spec["speed"]) * 3.5 + 25.0)
				while G.sim_time - t0 < lim:
					await _wait(0.25)
					var left = 0
					if _arg("vcase", "") != "" and int((G.sim_time - t0) * 4) % 4 == 0:
						var v = vs[0][0]
						var pts = []
						for q in v.path.slice(v.path_i, v.path_i + 5):
							pts.append("(%.0f,%.0f)" % [q.x, q.z])
						print("  t%.0f pos (%.1f,%.1f) yaw %.0f speed %.1f why %s path %d/%d %s goal (%.0f,%.0f) detour %s arc %s" % [G.sim_time - t0, v.pos.x, v.pos.z, rad_to_deg(v.yaw), v.speed, str(v.why), v.path_i, v.path.size(), " ".join(pts),
							v.goal.x, v.goal.z, ("(%.0f,%.0f)" % [v.detour.x, v.detour.z]) if v.detour != null and G.sim_time < v.detour_t else "-", str(v.get_meta("arc_dbg", ""))])
					for e in vs:
						var v = e[0]
						if e[6] >= 0.0 or not is_instance_valid(v) or v.dead:
							continue
						left += 1
						var r = 4.5 + v.spec["len"] * 0.35
						e[2] += G.dist2d(v.pos, e[7])
						e[7] = v.pos
						if v.speed < -0.3:
							e[3] += 0.25
						if absf(v.speed) < 0.6:
							e[4] += 0.25
						if G.dist2d(v.pos, e[1][1]) < r:
							e[6] = G.sim_time - t0
					if left == 0:
						break
				for e in vs:
					var v = e[0]
					var p = e[1]
					var ideal_t = p[2] / float(v.spec["speed"])
					res.append({"got": e[6], "ratio": (e[6] / maxf(1.0, ideal_t)) if e[6] >= 0.0 else 99.0, "rev": e[3], "stop": e[4], "odo": e[2], "a": p[0], "b": p[1], "ln": p[2],
						"at": v.pos if is_instance_valid(v) else Vector3.ZERO, "hp": (1.0 - v.hp / float(v.spec["hp"])) if is_instance_valid(v) else 0.0})
					if is_instance_valid(v):
						var crew = v.seats.filter(func(sd): return sd != null and is_instance_valid(sd))
						v.remove()
						for sd in crew:
							sd.queue_free()
							G.soldiers.erase(sd)
				done += batch.size()
				await _wait(0.3)
			var got = res.filter(func(r): return r["got"] >= 0.0)
			var rs = got.map(func(r): return r["ratio"])
			rs.sort()
			var rev = res.reduce(func(a, r): return a + r["rev"], 0.0)
			var stop = res.reduce(func(a, r): return a + r["stop"], 0.0)
			var dmg = res.reduce(func(a, r): return a + r["hp"], 0.0)
			var dn = res.filter(func(r): return r["hp"] > 0.03).size()
			line.append("%s %d/%d med %.2fx worst %.2fx rev %.0fs stopped %.0fs" % [k, got.size(), res.size(), rs[rs.size() / 2] if not rs.is_empty() else 0.0, rs[rs.size() - 1] if not rs.is_empty() else 0.0, rev, stop])
			var gk = grand.get(k, {"n": 0, "got": 0, "rs": [], "rev": 0.0, "stop": 0.0})
			gk["n"] += res.size()
			gk["got"] += got.size()
			gk["rs"].append_array(rs)
			gk["rev"] += rev
			gk["stop"] += stop
			gk["dmg"] = float(gk.get("dmg", 0.0)) + dmg
			gk["dn"] = int(gk.get("dn", 0)) + dn
			grand[k] = gk
			res.sort_custom(func(x, y): return x["ratio"] > y["ratio"])
			for r in res.slice(0, int(_arg("show", "2"))):
				if r["ratio"] < 1.8:
					break
				print("VEHBENCH   %s %s (%.0f,%.0f)->(%.0f,%.0f) shortest %.0f m: %s, drove %.0f m, reversing %.0f s, stopped %.0f s, ended %.0f m off at (%.0f,%.0f), damage %.0f%%" % [m, k, r["a"].x, r["a"].z, r["b"].x, r["b"].z, r["ln"],
					("%.0f s, %.1fx" % [r["got"], r["ratio"]]) if r["got"] >= 0.0 else "DIDN'T GET THERE", r["odo"], r["rev"], r["stop"], G.dist2d(r["at"], r["b"]), r["at"].x, r["at"].z, r["hp"] * 100.0])
		print("VEHBENCH %-8s %s" % [m, " | ".join(line)])
	print("VEHBENCH driver thinking: %.1f us a tick on average over %d ticks" % [float(Vehicle.arc_us) / maxf(1.0, Vehicle.arc_n), Vehicle.arc_n])
	for k in grand:
		var gk = grand[k]
		var rs: Array = gk["rs"]
		rs.sort()
		print("VEHBENCH ALL %-9s got there %d/%d, median %.2fx, worst tenth %.2fx, reversing %.0f s, stopped %.0f s, damaged on %d trips (%.0f%% of a vehicle's worth in all)" % [k, gk["got"], gk["n"], rs[rs.size() / 2] if not rs.is_empty() else 0.0, rs[int(rs.size() * 0.9)] if not rs.is_empty() else 0.0, gk["rev"], gk["stop"], int(gk.get("dn", 0)), float(gk.get("dmg", 0.0)) * 100.0])
	get_tree().quit()

# up to n standing places 1.6 m apart round a spot (on its building's ground floor, with inside)
func _bench_slots(c: Vector3, n: int, inside: bool) -> Array:
	var W = G.world
	var bi = Doors.building_at(c)
	var cands = []
	for ix in range(-4, 5):
		for iz in range(-4, 5):
			var p = c + Vector3(ix * 1.6, 0, iz * 1.6)
			var cl = W.nav_cell(p.x, p.z)
			if W.astar.is_point_solid(cl) or W.in_water(p.x, p.z) or W.inside_any(p.x, p.z, 0.4):
				continue
			if inside and Doors.building_at(p) != bi:
				continue
			if not inside and Doors.building_at(p) >= 0:
				continue
			p.y = W.ground_y(p.x, p.z)
			cands.append(p)
	cands.sort_custom(func(a, b): return G.dist2d(a, c) < G.dist2d(b, c))
	return cands.slice(0, n)

# a random spot on open ground (or, with inside, on the ground floor of a building) a man can stand on
func _bench_spot(inside: bool):
	var W = G.world
	var b: Rect2 = W.bounds
	for k in range(200):
		var p: Vector3
		if inside:
			if W.buildings.is_empty():
				return null
			var bd = W.buildings[randi() % W.buildings.size()]
			p = Vector3(float(bd["x"]) + randf_range(-4, 4), 0, float(bd["z"]) + randf_range(-4, 4))
			if Doors.building_at(p) < 0:
				continue
		else:
			p = Vector3(randf_range(b.position.x + 8, b.end.x - 8), 0, randf_range(b.position.y + 8, b.end.y - 8))
			if Doors.building_at(p) >= 0:
				continue
		var c = W.nav_cell(p.x, p.z)
		if W.astar.is_point_solid(c) or W.in_water(p.x, p.z) or W.inside_any(p.x, p.z, 0.45):
			continue
		p = W.nav_pos(c)
		p.y = W.ground_y(p.x, p.z)
		return p
	return null

# the shortest way on the walking grid, in metres (-1: there's none)
func _bench_len(a: Vector3, t: Vector3) -> float:
	var W = G.world
	var ca = W.nav_cell(a.x, a.z)
	var ct = W.nav_cell(t.x, t.z)
	var pts: PackedVector2Array = W.astar.get_point_path(ca, ct, false)
	if pts.size() < 2:
		return -1.0
	var ln = 0.0
	for i in range(1, pts.size()):
		ln += pts[i].distance_to(pts[i - 1])
	return ln * W.NCS

func _map_test() -> void:
	await _wait(0.5)
	for m in ["river", "forest", "city", "pass", "beach", "random"]:
		var t0 = Time.get_ticks_msec()
		start_game({"map": m, "mode": "assault" if m == "beach" else "frontline", "size": 8, "limit": 100, "reinforce": true, "armor": "light", "reinf_mode": "truck", "teams": 2})
		var load_ms = Time.get_ticks_msec() - t0
		await _wait(15.0)
		var wet = 0
		for o in G.soldiers:
			if o.state == "alive" and G.world.in_water(o.pos.x, o.pos.z):
				wet += 1
		print("MAPTEST %s size %dx%d load %d ms | alive %d v %d | points %d | wading %d | vehicles %d | sim %.2f ms" % [m, G.world.TW, G.world.TH_, load_ms, G.alive_count(0), G.alive_count(1), Obj.points.size(), wet, G.vehicles.size(), (tick_us / 1000.0) / maxi(tick_n, 1)])
		tick_us = 0
		tick_n = 0
	get_tree().quit()

# a man crouching at a post on an upper floor: does he stay put or bob about?
func _crouch_test() -> void:
	if _arg("cshot", "") != "":
		G.ui.visible = false
		G.pc.force_free = true
	await _wait(0.5)
	start_game({"map": _arg("map", "town"), "mode": "sandbox", "size": 1, "limit": 100, "reinforce": false, "armor": "none", "reinf_mode": "instant", "teams": 2})
	await _wait(1.0)
	for s in G.soldiers.duplicate():
		s.queue_free()
	G.soldiers.clear()
	var n = 0
	for T in G.world.towers:
		if T.get("ladder", false) or T["cps"].is_empty() or n >= 3:
			continue
		var cp = T["cps"][0]
		var sb: Vector3 = T["stair_bottom"]
		var s = spawn_soldier(0, sb.x, sb.z, "rifle")
		AI.take_post(s, cp)
		n += 1
	await _wait(float(_arg("crouchwait", "25")))
	for k in range(24):
		await _wait(0.25)
		var line = "CROUCH t%.2f" % (k * 0.25)
		for s in G.soldiers:
			var chest_rel = s.parts[1].global_position.y - s.pos.y
			line += " | y%.2f fl%.2f cr%.2f ct%.2f kn%s pr%s chest%.2f st%s in%s" % [s.pos.y, s.pos.y - G.world.ground_y(s.pos.x, s.pos.z), s.crouch, s.crouch_t, s.kneel, s.prone, chest_rel, s.state, s.in_cover]
		print(line)
	get_tree().quit()

# --replay=FILE [--secs=60] [--shots=DIR --look=X,Z]: a battle a watchdog saved when it found something
# (--replays=DIR on the soak, the monkey and the nightly test), or a bug report's battle.save, or the
# report's whole .zip: loaded and left to run with the watchdogs printing what they find as they find it.
# With --shots, a picture every 5 s from above the spot given by --look.
func _replay(path: String) -> void:
	await _wait(0.5)
	var d = null
	if path.ends_with(".zip"):
		var zr = ZIPReader.new()
		if zr.open(path) == OK:
			if "battle.save" in zr.get_files():
				d = bytes_to_var(zr.read_file("battle.save"))
			zr.close()
	else:
		var f = FileAccess.open(path, FileAccess.READ)
		if f != null:
			d = f.get_var()
			if not (d is Dictionary):
				d = bytes_to_var(FileAccess.get_file_as_bytes(path))
	if not (d is Dictionary) or not d.get("battle", false):
		print("REPLAY can't read a battle from ", path)
		get_tree().quit(1)
		return
	stop_attract()
	G.ui.title.visible = false
	print("REPLAY ", Scenario.load_battle(false, 1, d))
	Watch.reset()
	Watch.verbose = true
	var secs = float(_arg("secs", "60"))
	var shots = _arg("shots", "")
	var look = _arg("look", "")
	var at = Vector3.ZERO
	if look != "":
		var xz = look.split(",")
		at = Vector3(float(xz[0]), 0, float(xz[1]))
		at.y = G.world.ground_y(at.x, at.z)
		G.pc.force_free = true
	if shots != "":
		DirAccess.make_dir_recursive_absolute(shots)
	# --follow=X,Z: the man nearest that spot, every 2 s: what he's after and why he isn't firing
	var fol = null
	if _arg("follow", "") != "":
		var fz = _arg("follow", "").split(",")
		var fp = Vector3(float(fz[0]), 0, float(fz[1]))
		var bd = 1e9
		for sx in G.soldiers:
			if sx.state == "alive" and G.dist2d(sx.pos, fp) < bd:
				bd = G.dist2d(sx.pos, fp)
				fol = sx
	var t = 0.0
	var n = 0
	while t < secs:
		await _wait(1.0)
		t += 1.0
		if fol != null and is_instance_valid(fol) and int(t) % 2 == 0:
			print("FOLLOW %3.0f %s at %s: %s" % [t, BugBox.who(fol), BugBox.where(fol.pos), Watch.fire_state(fol)])
		if shots != "" and int(t) % 5 == 0:
			if look != "":
				await _look(at + Vector3(14, 12, 14), at)
			await _snap(shots, "replay_%03d" % n)
			n += 1
	print("REPLAY %.0f s | watchdogs: %s | errors %d" % [secs, Watch.summary(), BugBox.err_n])
	get_tree().quit()

# --playtest: a scripted player going through what a real one does, each step checked: commanding (buy
# a squad, buy a jeep, order them about), fighting as one of the men (take control, shoot), driving, as
# the dead (buy them, send them in, grow the hive, become one), and seeing a battle through to its end and
# back to the title. The last line is "PLAYTEST RESULT: PASS" or "FAIL: <the steps that failed>" (also any
# script error, or anyone with no proper position or under the ground), and it quits with code 1 on a fail.
var pt_fails = []
func _pt(step: String, ok: bool, detail: String = "") -> void:
	print("PLAYTEST %-34s %s%s" % [step, "ok" if ok else "FAILED", (" - " + detail) if detail != "" else ""])
	if not ok:
		pt_fails.append(step)
		# (what the game was saying just then)
		var said = []
		for l in BugBox.lines:
			if str(l[1]) == "msg" or str(l[1]) == "card" or str(l[1]) == "order":
				said.append(str(l[2]))
		print("PLAYTEST      the game said: %s" % " | ".join(said.slice(maxi(0, said.size() - 4))))

# a key held down, as the keyboard sends it
func _pt_key(k: int, down: bool) -> void:
	var ev = InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = down
	Input.parse_input_event(ev)

func _pt_click(p: Vector3) -> void:
	# (the tool used where the point is on screen, as a click there would)
	var cam = get_viewport().get_camera_3d()
	G.pc.use_tool(cam.unproject_position(p))

func _pt_look(p: Vector3) -> void:
	G.pc.force_free = true
	await _look(p + Vector3(0, 40, -25), p)

func _play_test() -> void:
	await _wait(0.5)
	var e0 = BugBox.script_err_n
	var fatal = 0
	# ---- the commander
	stop_attract()
	G.ui.title.visible = false
	start_game({"map": "field", "mode": "commander", "size": 6, "limit": 999, "reinforce": true, "armor": "none", "teams": 2})
	await _wait(2.0)
	Watch.reset()
	Support.points[0] = 500.0
	var rally: Vector3 = _free_spot(G.world.rally_point(0) + G.flat(G.world.capture - G.world.rally_point(0)).normalized() * 12.0)
	await _pt_look(rally)
	var n0 = G.soldiers.filter(func(o): return o.team == 0 and o.state != "dead").size()
	G.ui._card_clicked("r:inf")
	_pt_click(rally)
	# (they're trained at the HQ now and walk out of its door one by one, rather than arriving already aboard a
	# lorry: up to 40 s)
	var n1 = 0
	for w0 in range(20):
		await _wait(2.0)
		n1 = G.soldiers.filter(func(o): return o.team == 0 and o.state != "dead").size()
		if n1 >= n0 + 6:
			break
	_pt("commander: buy a rifle squad", n1 >= n0 + 6, "%d men -> %d" % [n0, n1])
	# a vehicle: the first one on offer that needs nothing built first
	var v0 = G.vehicles.size()
	var vk = ""
	for k in ["jeep", "technical", "motorbike", "ammotruck", "supplytruck"]:
		if Support.COSTS.has(k) and Support.unlocked(0, k) and Faction.support_ok(0, k) and Rules.callin_ok(0, k):
			vk = k
			break
	# (counted by its kind: one of the others knocked out while it was coming kept the total the same, and the
	# test failed with the lorry on its way)
	var kind_n = func(k): return G.vehicles.filter(func(o): return is_instance_valid(o) and o.team == 0 and o.kind == k).size()
	var k0 = kind_n.call(vk) if vk != "" else 0
	if vk != "":
		G.ui._card_clicked("sup:" + vk)
		_pt_click(rally + Vector3(8, 0, 0))
		# (it comes from HQ, and without a radio a runner takes the request back first: in the build machine's
		# battle he took more than a minute and a half)
		# (the runner was what made this step fail now and then: the vehicle itself now comes out of the HQ or the
		# depot. Up to 240 s, and what held it up is said if it still doesn't come)
		var tw = 0.0
		while kind_n.call(vk) <= k0 and tw < 240.0:
			await _wait(2.0)
			tw += 2.0
	var rn = Comms.runner[0] if Comms.runner.size() > 0 else null
	_pt("commander: buy a vehicle (%s)" % vk, vk != "" and kind_n.call(vk) > k0, "%d %s -> %d (%d vehicles in all, %d before)%s" % [k0, vk, kind_n.call(vk) if vk != "" else 0, G.vehicles.size(), v0,
		"" if kind_n.call(vk) > k0 else " | requests still waiting %d, runner %s" % [Comms.queue[0].size() if Comms.queue.size() > 0 else -1, "none" if rn == null or not is_instance_valid(rn) else "%s %s, %.0f m from HQ" % [rn.sname, rn.state, G.dist2d(rn.pos, Build.hq(0)["p"]) if Build.hq(0) != null else -1.0]]])
	# order the newest squad to move up
	var men = G.soldiers.filter(func(o): return o.team == 0 and o.state == "alive" and o.vehicle == null and not o.is_player)
	G.pc.selection = men.slice(maxi(0, men.size() - 8))
	var start_c = Vector3.ZERO
	for m in G.pc.selection:
		start_c += m.pos / G.pc.selection.size()
	var goal = _free_spot(start_c + G.flat(G.world.capture - start_c).normalized() * 30.0)
	G.ui.tool = "sel"
	await _pt_look(goal)
	# (a right-click on the spot, as the player gives it)
	G.pc._order_move(get_viewport().get_camera_3d().unproject_position(goal))
	await _wait(15.0)
	var c2 = Vector3.ZERO
	var cn = 0
	for m in G.pc.selection:
		if is_instance_valid(m) and m.state == "alive":
			c2 += m.pos
			cn += 1
	c2 = c2 / maxi(cn, 1)
	_pt("commander: order a squad forward", cn > 0 and G.dist2d(c2, goal) < G.dist2d(start_c, goal) - 10.0, "%.0f m from the spot -> %.0f m" % [G.dist2d(start_c, goal), G.dist2d(c2, goal)])
	G.pc.order_selected("hold")
	G.pc.order_selected("holdfire")
	G.pc.order_selected("holdfire")
	G.pc.clear_selection()
	await _wait(1.0)
	# ---- one of the men: take control and shoot
	var u = null
	for m in G.soldiers:
		if m.team == 0 and m.state == "alive" and m.vehicle == null and m.wid == "rifle":
			u = m
			break
	# (no rifleman left on his feet - they'd all been hit, or were in the back of a lorry - any man on foot
	# with a gun will do)
	if u == null:
		for m in G.soldiers:
			if m.team == 0 and m.state == "alive" and m.vehicle == null and not m.W["rocket"] and m.mag > 0:
				u = m
				break
	G.pc.possess(u)
	await _wait(1.0)
	_pt("take control of a soldier", G.player == u and u != null)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var mag0 = int(u.mag) if u != null else 0
	G.pc.mouse_down = true
	for k in range(10):
		await _wait(0.12)
		G.pc.mouse_down = k % 2 == 0
	G.pc.mouse_down = false
	var shot = u != null and (int(u.mag) < mag0 or G.sim_time - float(u.fired_t) < 3.0)
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		print("PLAYTEST (no mouse capture on this machine: the shot is fired through the same call the trigger makes)")
		if u != null and not shot:
			Combat.fire_weapon(u, u.muzzle, -u.global_transform.basis.z, 0.0)
			u.mag -= 1
			shot = G.sim_time - float(u.fired_t) < 1.0
	_pt("shoot as the soldier", shot, "magazine %d -> %d" % [mag0, int(u.mag) if u != null else -1])
	# (facing open ground: a man with a wall, sandbags or a lorry right in front of him can't walk forward
	# through it - nor through a mate standing there)
	if u != null:
		for k in range(8):
			var a = G.pc.cam_yaw + k * TAU / 8.0
			var at = u.pos + Vector3(0, 0.9, 0)
			var dirk = Vector3(sin(a), 0, cos(a))
			var mate_ahead = G.soldiers.any(func(o): return o != u and o.state != "dead" and absf(o.pos.y - u.pos.y) < 1.0 and (o.pos - u.pos).dot(dirk) > 0.0 and (o.pos - u.pos).dot(dirk) < 6.0 and ((o.pos - u.pos) - dirk * (o.pos - u.pos).dot(dirk)).length() < 0.9)
			if G.ray(at, at + dirk * 6.0, G.L_WORLD | G.L_VEH).is_empty() and not mate_ahead:
				G.pc.cam_yaw = a
				break
	_pt_key(KEY_W, true)
	var p0 = u.pos if u != null else Vector3.ZERO
	var trace = []
	for k in range(5):
		await _wait(0.5)
		if u != null:
			trace.append("%.1f m want %s vel %s%s%s" % [G.dist2d(u.pos, p0), str(u.want.round()), str(u.vel.round()), " VAULT" if u.vault != null else "", " CLIMB" if u.climb != null else ""])
	_pt_key(KEY_W, false)
	var walked = G.dist2d(u.pos, p0) if u != null else 0.0
	var why = ""
	if u != null and walked <= 2.0:
		var vn = 1e9
		for v in G.vehicles:
			vn = minf(vn, G.dist2d(v.pos, u.pos))
		why = " | %s %s, %.1f m up from the ground below, leg wound %s, nearest vehicle %.0f m, state %s, keys W %s | %s" % [u.cls, u.sname, u.pos.y - G.world.ground_y(u.pos.x, u.pos.z), u.has_meta("leg_wound"), vn, u.state, Keys.held(KEY_W), " / ".join(trace)]
	_pt("walk as the soldier", u != null and walked > 2.0, "%.1f m%s" % [walked, why])
	G.pc.leave_soldier()
	await _wait(0.5)
	_pt("let go of him", G.player == null)
	for k in Watch.counts:
		if k in Watch.FATAL:
			fatal += int(Watch.counts[k])
	quit_to_title()
	G.ui.show_menu()
	await _wait(1.0)
	# ---- drive a jeep (in a sandbox battle: put one down with its crew, take its driver)
	stop_attract()
	G.ui.title.visible = false
	start_game({"map": "field", "mode": "sandbox", "size": 2, "limit": 999, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(2.0)
	Watch.reset()
	var jp_at: Vector3 = _free_spot(G.world.rally_point(0) + Vector3(0, 0, 10))
	await _pt_look(jp_at)
	G.ui._card_clicked("v:jeep")
	G.ui.tool = "v:jeep"
	_pt_click(jp_at)
	await _wait(3.0)
	var jeep = null
	for v in G.vehicles:
		if v.kind == "jeep" and v.team == 0 and not v.dead:
			jeep = v
	_pt("sandbox: put down a jeep", jeep != null)
	if jeep != null and jeep.driver() != null:
		G.pc.possess(jeep.driver())
		await _wait(1.0)
		var jp0: Vector3 = jeep.pos
		_pt_key(KEY_W, true)
		await _wait(4.0)
		_pt_key(KEY_W, false)
		await _wait(1.0)
		_pt("drive the jeep", G.dist2d(jeep.pos, jp0) > 5.0, "%.1f m" % G.dist2d(jeep.pos, jp0))
		G.pc.leave_soldier()
		await _wait(0.5)
	else:
		_pt("drive the jeep", false, "no jeep with a driver")
	for k in Watch.counts:
		if k in Watch.FATAL:
			fatal += int(Watch.counts[k])
	quit_to_title()
	G.ui.show_menu()
	await _wait(1.0)
	_pt("back to the title", not G.started and G.ui.title.visible)
	# ---- as the dead
	stop_attract()
	G.ui.title.visible = false
	Hive.start("attack", "town")
	await _wait(2.0)
	Watch.reset()
	Hive.bio = 200.0
	var z0 = G.soldiers.filter(func(o): return o.zombie and o.state != "dead").size()
	G.ui._card_clicked("zs:walker")
	G.ui._card_clicked("zs:runner")
	await _wait(4.0)
	var z1 = G.soldiers.filter(func(o): return o.zombie and o.state != "dead").size()
	_pt("the dead: buy walkers and runners", z1 >= z0 + 6, "%d -> %d" % [z0, z1])
	var gb = Hive.bio
	G.ui._card_clicked("zg:legs")
	_pt("the dead: grow the hive", Hive.bio < gb, "biomass %.0f -> %.0f" % [gb, Hive.bio])
	var zs = G.soldiers.filter(func(o): return o.zombie and o.state == "alive")
	var zc0 = Vector3.ZERO
	for z in zs:
		zc0 += z.pos / maxi(zs.size(), 1)
	var tgt: Vector3 = G.world.capture
	await _pt_look(tgt)
	G.ui.tool = "z:attack"
	_pt_click(tgt)
	await _wait(12.0)
	var zc1 = Vector3.ZERO
	var zn = 0
	for z in zs:
		if is_instance_valid(z) and z.state == "alive":
			zc1 += z.pos
			zn += 1
	zc1 = zc1 / maxi(zn, 1)
	_pt("the dead: send them in", zn == 0 or G.dist2d(zc1, tgt) < G.dist2d(zc0, tgt) - 8.0, "%.0f m off -> %.0f m" % [G.dist2d(zc0, tgt), G.dist2d(zc1, tgt)])
	var one = null
	for z in G.soldiers:
		if z.zombie and z.state == "alive":
			one = z
			break
	G.pc.possess(one)
	await _wait(1.0)
	_pt("the dead: become one of them", one != null and G.player == one)
	G.pc.leave_soldier()
	for k in Watch.counts:
		if k in Watch.FATAL:
			fatal += int(Watch.counts[k])
	Hive.stop()
	quit_to_title()
	G.ui.show_menu()
	await _wait(1.0)
	# ---- a battle seen through to the end
	stop_attract()
	G.ui.title.visible = false
	# (the enemy wiped out, and our men left to take the flags until the score runs out)
	start_game({"map": "field", "mode": "capture", "size": 6, "limit": 4, "reinforce": false, "armor": "none", "teams": 2})
	await _wait(3.0)
	var t_end = 0.0
	while not G.over and t_end < 300.0:
		for e in G.soldiers.duplicate():
			if e.team == 1 and e.state != "dead":
				Combat.kill(e, null, false)
		await _wait(2.0)
		t_end += 2.0
		if int(t_end) % 40 == 0:
			var tasks = {}
			for s in G.soldiers:
				if s.team == 0 and s.state != "dead":
					var k = "%s%s" % [str(s.task), " (you)" if s.is_player else ""]
					tasks[k] = int(tasks.get(k, 0)) + 1
			print("PLAYTEST      t%d: mode %s, score %s, our men %s" % [int(t_end), G.mode, str(G.score) if "score" in G else "?", str(tasks)])
			if t_end == 80.0:
				for s in G.soldiers:
					if s.team == 0 and s.state != "dead":
						print("PLAYTEST        %s at %s, task %s, moving to %s, route %s, speed %.1f, cover %s, vis_t %s, squad order %s, decide_t %.1f, halt %.1f, leader %s, objective %s, threat known %s, may bound %s, meta %s" % [BugBox.who(s), BugBox.where(s.pos), str(s.task),
							BugBox.where(s.move_target) if s.move_target != null else "nothing", str(s.route != null), Vector2(s.vel.x, s.vel.z).length(), str(s.cover != null),
							str(s.vis_t != null), str(s.squad.get("order", null)).substr(0, 120) if s.squad != null else "-", s.decide_t, float(s.get("halt_t") if "halt_t" in s else 0.0) - G.sim_time, str(s.squad != null and Squad.leader_of(s.squad) == s), BugBox.where(AI.objective_for(s)),
							str(s.has_seen and G.sim_time - s.seen_t < 12.0), str(Squad.may_bound(s)), str(s.get_meta_list())])
	_pt("win a battle", G.over and G.win_team == 0, "over %s, winner %d, after %.0f s" % [str(G.over), int(G.win_team), t_end])
	await _wait(8.0)
	quit_to_title()
	G.ui.show_menu()
	await _wait(1.0)
	_pt("back to the title after the end", not G.started and G.ui.title.visible)
	var errs = BugBox.script_err_n - e0
	if errs > 0:
		pt_fails.append("%d script errors" % errs)
	if fatal > 0:
		pt_fails.append("%d fatal watchdog findings" % fatal)
	for e in BugBox.errors.slice(maxi(0, BugBox.errors.size() - 10)):
		print("PLAYTEST error: ", str(e[1]).substr(0, 300))
	print("PLAYTEST RESULT: %s" % ("PASS" if pt_fails.is_empty() else "FAIL: " + ", ".join(pt_fails)))
	get_tree().quit(0 if pt_fails.is_empty() else 1)

# --snipetest: a sniper and his spotter up a tower, and an enemy walking across the open 30 to 60 m off.
# Every 3 s: what each of them is after and why he isn't firing (the watchdog found a pair on the
# valley that saw the enemy close for six minutes and never fired).
func _snipe_test() -> void:
	await _wait(0.5)
	start_game({"map": _arg("map", "valley"), "mode": "sandbox", "size": 0, "limit": 999, "reinforce": false, "armor": "none", "teams": 2, "armies": false})
	await _wait(1.0)
	var T = null
	var c0: Vector3 = G.world.rally_point(0)
	var bd = 1e9
	for t2 in G.world.towers:
		if t2.has("cps") and t2["cps"].size() >= 2 and G.world.tower_ok(t2):
			var tp = Vector3(t2["x"], 0, t2["z"])
			if G.dist2d(tp, c0) < bd:
				bd = G.dist2d(tp, c0)
				T = t2
	if T == null:
		print("SNIPETEST no tower")
		get_tree().quit(1)
		return
	var tp0 = Vector3(T["x"], 0, T["z"])
	var post0 = T["cps"][0]
	# (--at=X,Z: the high post nearest that spot instead - a roof or an upper floor)
	if _arg("at", "") != "":
		var az = _arg("at", "").split(",")
		var ap = Vector3(float(az[0]), 0, float(az[1]))
		var bc = 1e9
		for cp in G.world.cover:
			if cp.upper and G.dist2d(cp.p, ap) < bc:
				bc = G.dist2d(cp.p, ap)
				post0 = cp
		tp0 = Vector3(post0.p.x, 0, post0.p.z)
	var sn = spawn_soldier(0, tp0.x + 3.0, tp0.z + 3.0, "")
	sn.set_class("sniper")
	var sp = spawn_soldier(0, tp0.x + 4.0, tp0.z + 3.0, "")
	sp.set_class("spotter")
	await _wait(0.5)
	AI.take_post(sn, post0)
	await _wait(20.0)
	print("SNIPETEST tower at %s, sniper %s up %.1f m task %s, spotter %s up %.1f m task %s" % [BugBox.where(tp0), BugBox.where(sn.pos), sn.pos.y - G.world.ground_y(sn.pos.x, sn.pos.z), str(sn.task), BugBox.where(sp.pos), sp.pos.y - G.world.ground_y(sp.pos.x, sp.pos.z), str(sp.task)])
	# the enemy: out in the open, 30 to 60 m off, walking across
	var out = G.flat(G.world.capture - tp0).normalized()
	var side = Vector3(out.z, 0, -out.x)
	var e = spawn_soldier(1, tp0.x + out.x * float(_arg("dist", "40")), tp0.z + out.z * float(_arg("dist", "40")), "rifle")
	e.order = {"mode": "move", "point": _free_spot(e.pos + side * 40.0)}
	e.set_meta("hold_fire", 1)
	var f0 = [sn.fired_t, sp.fired_t]
	for k in range(12):
		await _wait(3.0)
		for m in [sn, sp]:
			if is_instance_valid(m) and m.state != "dead":
				print("SNIPETEST %2d s %s: %s" % [(k + 1) * 3, BugBox.who(m), Watch.fire_state(m)])
		if is_instance_valid(sn) and sn.cover != null:
			print("SNIPETEST      eye to the enemy %s, sees %s, at %s, moving to %s, decide %.1f" % ["blocked" if G.blocked(sn.head_pos(), e.chest()) else "clear", str(sn.vis_t), BugBox.where(sn.pos), str(sn.move_target), sn.decide_t])
			print("SNIPETEST      threat %s %.0f m, fire from post %s, post in a tower %s, broken %s, waiting since %s, has_seen %s" % [str(sn.has_threat), G.dist2d(sn.threat, sn.pos), str(AI.can_fire_from(sn.cover, sn.threat)), str(sn.cover.tower != null), str(sn.broken), str(sn.get_meta("postshot", "-")), str(sn.has_seen)])
		# what the sniper's eye and his peek over the cover meet on the way to the enemy
		if is_instance_valid(sn) and sn.cover != null and e.state != "dead":
			var ey: Vector3 = sn.head_pos()
			var pe: Vector3 = AI.peek_pos(sn.cover)
			for q in [["eye", ey], ["peek", pe]]:
				var h = G.ray(q[1], e.chest(), G.L_WORLD)
				var what = "clear"
				if not h.is_empty():
					var cc = h.collider.get_meta("col") if h.collider.has_meta("col") else null
					what = "%s at %.1f m (%s)" % [Watch._wall_text(cc) if cc != null else str(h.collider.name), q[1].distance_to(h.position), BugBox.where(h.position)]
				print("SNIPETEST      %s at %.2f m up (post at %.2f, he's at %.2f): %s" % [q[0], q[1].y, sn.cover.p.y, sn.pos.y, what])
		if e.state == "dead":
			break
	print("SNIPETEST RESULT sniper fired %s, spotter fired %s, enemy %s" % [str(sn.fired_t > f0[0]), str(sp.fired_t > f0[1]), e.state])
	get_tree().quit()

# --fuzz [--n=20] [--secs=90] [--seed=N] [--replays=DIR]: battles of every kind thrown together at random -
# any map, any mode, any size, armour, reinforcements by lorry or not, three or four sides in a free-for-
# all, the militia on either side, the hive on any map it allows - with the watchdogs on, and now and then
# the camera handed to one of the men for a few seconds, as a player would. Each battle on one line; the
# last line is "FUZZ RESULT: PASS" or "FAIL" (script errors, or anyone with no proper position or under the
# ground), with the seed to run the same battles again.
const FUZZ_MAPS = ["town", "field", "trenches", "valley", "river", "forest", "city", "pass", "beach", "random", "front", "factory", "office"]
const FUZZ_MODES = ["sandbox", "deathmatch", "capture", "frontline", "assault", "laststand", "destroy", "breakthrough", "sabotage", "escort", "rescue", "koth", "commander", "horde", "siege", "hive"]
func _fuzz_test() -> void:
	await _wait(0.5)
	stop_attract()
	G.ui.title.visible = false
	var n = int(_arg("n", "20"))
	var secs = float(_arg("secs", "90"))
	var sd = int(_arg("seed", str(int(Time.get_unix_time_from_system()) % 100000)))
	print("FUZZ seed %d, %d battles of %.0f s" % [sd, n, secs])
	var rng = RandomNumberGenerator.new()
	rng.seed = sd
	var fails = []
	var tot = {}
	var e_all0 = BugBox.script_err_n
	for i in range(n):
		var mp = FUZZ_MAPS[rng.randi() % FUZZ_MAPS.size()]
		var md = FUZZ_MODES[rng.randi() % FUZZ_MODES.size()]
		var desc = ""
		seed(sd * 100 + i)
		var e0 = BugBox.script_err_n
		var fe0 = BugBox.err_n
		var t0 = Time.get_ticks_msec()
		# (--only=N: just that one of the run's battles, the same as it was)
		var skip = int(_arg("only", "-1")) >= 0 and i != int(_arg("only", "-1"))
		if md == "hive":
			var hm = ["town", "city", "office", "factory"][rng.randi() % 4]
			var hk = "defend" if hm == "office" and rng.randf() < 0.5 else "attack"
			mp = hm
			desc = "hive %s" % hk
			if skip:
				continue
			Hive.start(hk, hm)
			await _wait(1.0)
		else:
			if md == "horde":
				mp = ["town", "office", "city", "factory"][rng.randi() % 4]
				G.settings["horde_diff"] = rng.randi() % 3
			var o = {"map": mp, "mode": md, "size": [6, 12, 20, 30, 44][rng.randi() % 5], "limit": 99999, "reinforce": rng.randf() < 0.7,
				"armor": ["none", "light", "heavy"][rng.randi() % 3], "teams": 2}
			if md == "deathmatch" and rng.randf() < 0.5:
				o["teams"] = 3 + rng.randi() % 2
			if rng.randf() < 0.3:
				o["reinf_mode"] = "truck"
			if rng.randf() < 0.3:
				o["factions"] = [Faction.LIST[rng.randi() % 2], Faction.LIST[rng.randi() % 2], "army", "army"]
			desc = "size %d, armour %s, %s%s%s%s" % [o["size"], o["armor"], "reinforced" if o["reinforce"] else "no reinforcements",
				" by lorry" if o.get("reinf_mode", "") == "truck" else "", ", %d sides" % o["teams"] if o["teams"] > 2 else "", ", " + "/".join(o["factions"].slice(0, 2)) if o.has("factions") else ""]
			if skip:
				continue
			start_game(o)
		Watch.reset()
		var t = 0.0
		var held = null
		# (the battle's own dice, so --only=N plays it the same as in the whole run)
		var brng = RandomNumberGenerator.new()
		brng.seed = sd * 1000 + i
		while t < secs and G.started and not G.over:
			await _wait(3.0)
			t += 3.0
			if md == "hive" and int(t) % 30 == 0:
				Hive.hunt()
				for k in ["walker", "runner", "crawler"]:
					if Hive.can(k):
						Hive.buy(k)
			# (now and then a man taken over for a few seconds, walking and firing, then let go)
			if held != null:
				G.pc.mouse_down = false
				_pt_key(KEY_W, false)
				if G.player != null:
					G.pc.leave_soldier()
				held = null
			elif brng.randf() < 0.15:
				var mine = G.soldiers.filter(func(m): return m.state == "alive" and m.team == 0 and not m.zombie)
				if not mine.is_empty():
					held = mine[brng.randi() % mine.size()]
					G.pc.possess(held)
					_pt_key(KEY_W, true)
					G.pc.mouse_down = true
		G.pc.mouse_down = false
		_pt_key(KEY_W, false)
		if G.player != null:
			G.pc.leave_soldier()
		var errs = BugBox.script_err_n - e0
		for k in Watch.counts:
			tot[k] = int(tot.get(k, 0)) + int(Watch.counts[k])
		var bad = []
		if errs > 0:
			bad.append("%d script errors" % errs)
		for k in Watch.FATAL:
			if int(Watch.counts.get(k, 0)) > 0:
				bad.append("%d %s" % [int(Watch.counts[k]), k])
		print("FUZZ %2d %-8s %-12s %-50s %3.0f s in %3.0f s | %s%s" % [i, mp, md, desc.substr(0, 50), t, (Time.get_ticks_msec() - t0) / 1000.0, Watch.summary(),
			(" | over" if G.over else "")])
		for k in Watch.examples:
			for ex in Watch.examples[k]:
				print("     %s: %s" % [k, str(ex).substr(0, 600)])
		# (each different error once, with how many times)
		var seen_e = {}
		for e in BugBox.errors.slice(maxi(0, BugBox.errors.size() - (BugBox.err_n - fe0))):
			var key = str(e[1]).get_slice(" <- ", 0)
			seen_e[key] = int(seen_e.get(key, 0)) + 1
		for key in seen_e.keys().slice(0, 8):
			var full = ""
			for e in BugBox.errors:
				if str(e[1]).begins_with(key):
					full = str(e[1])
					break
			print("     error x%d: %s" % [seen_e[key], full.substr(0, 700)])
		if not bad.is_empty():
			fails.append("%d %s %s (%s)" % [i, mp, md, ", ".join(bad)])
		if Hive.on != "":
			Hive.stop()
		quit_to_title()
		await _wait(0.5)
		stop_attract()
		G.ui.title.visible = false
	var ts = []
	for k in tot:
		ts.append("%s %d" % [k, tot[k]])
	print("FUZZ totals: script errors %d | watchdogs: %s" % [BugBox.script_err_n - e_all0, ", ".join(ts) if not ts.is_empty() else "nothing"])
	print("FUZZ RESULT: %s (seed %d)" % ["PASS" if fails.is_empty() else "FAIL: " + "; ".join(fails), sd])
	get_tree().quit(0 if fails.is_empty() else 1)

# --matrix [--part=K/N] [--from=I] [--secs=180] [--size=20] [--shots=DIR] [--only=NAME]: every mode the game offers on
# every map it's offered on - the sandbox and the commander on all of them, the horde on its four, playing
# the horde on its, and each kind of battle the campaign uses on the maps it uses it on. Each battle is run
# with the watchdogs on and judged: did both sides fight (shots, hits, kills), how many men stood about with
# the enemy near and never fired, did the objective move, any errors, how much a step cost. Anything odd
# is listed under its battle as "ODD: ...". With --shots, three pictures of each (needs a window).
func _matrix_list() -> Array:
	var L = []
	for m in G.ui.MAP_IDS:
		L.append({"map": m, "mode": "sandbox"})
	for m in G.ui.MAP_IDS:
		L.append({"map": m, "mode": "commander"})
	for m in G.ui.MODE_MAPS["horde"]:
		L.append({"map": m, "mode": "horde"})
	for m in ["town", "city", "office", "factory"]:
		L.append({"map": m, "mode": "hive", "hive": "attack"})
	L.append({"map": "office", "mode": "hive", "hive": "defend"})
	var seen = {}
	for ms in Campaign.REGIONS:
		var key = "%s/%s" % [ms["map"], ms["mode"]]
		if not seen.has(key):
			seen[key] = true
			L.append({"map": ms["map"], "mode": ms["mode"], "campaign": ms["name"]})
	return L

func _matrix_test() -> void:
	await _wait(0.5)
	if _arg("dbgarc", "") == "1":
		StuckLog.dump = true
	stop_attract()
	G.ui.title.visible = false
	var L = _matrix_list()
	var part = _arg("part", "0/1").split("/")
	var k = int(part[0])
	var n = int(part[1])
	var secs = float(_arg("secs", "180"))
	var size = int(_arg("size", "20"))
	var shots = _arg("shots", "")
	var only = _arg("only", "")
	var odd_all = []
	print("MATRIX %d battles in all, this part %d of %d, %.0f s each" % [L.size(), k + 1, n, secs])
	if shots != "" and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(shots)
		RenderingServer.render_loop_enabled = false
	for i in range(L.size()):
		# (--from=N picks a run back up after the machine running it restarted)
		if i % n != k or i < int(_arg("from", "0")):
			continue
		var b: Dictionary = L[i]
		var name = "%s %s%s" % [b["map"], b["mode"], (" " + b["hive"]) if b.has("hive") else ""]
		if only != "" and not name.contains(only):
			continue
		seed(1000 + i)
		var e0 = BugBox.script_err_n
		var ee0 = BugBox.err_n
		var t0 = Time.get_ticks_msec()
		if b["mode"] == "hive":
			Hive.start(b["hive"], b["map"])
			await _wait(1.0)
		else:
			if b["mode"] == "horde":
				G.settings["horde_diff"] = 1
			start_game({"map": b["map"], "mode": b["mode"], "size": size, "limit": 999999 if b["mode"] in ["sandbox", "commander"] else G.default_limit(b["mode"]),
				"reinforce": true, "reinf_mode": "truck", "armor": "light", "teams": 2})
		await _wait(1.0)
		Watch.reset()
		var st0 = _obj_text()
		var idle_n = 0
		var idle_of = 0
		var cost = 0.0
		var cost_n = 0
		var t = 0.0
		var pics = 0
		while t < secs and G.started and not G.over:
			await _wait(5.0)
			t += 5.0
			cost += float(sim_ms)
			cost_n += 1
			# (who's on his feet, with an enemy within 70 m that he can see, and hasn't fired for 30 s)
			if int(t) % 15 == 0:
				for sx in G.soldiers:
					if sx.state != "alive" or sx.zombie or sx.vehicle != null or sx.is_player or sx.W["id"] in ["none", "binoculars"]:
						continue
					# (seen with his own eyes: "seen" also counts what his squad tells him)
					if sx.target != null and is_instance_valid(sx.target) and sx.target.state != "dead" and G.sim_time - float(sx.seen_t) < 3.0 and G.dist2d(sx.target.pos, sx.pos) < 70.0 \
							and not G.blocked(sx.head_pos(), sx.target.chest()):
						idle_of += 1
						if G.sim_time - float(sx.fired_t) > 30.0:
							idle_n += 1
			if shots != "" and pics < 3 and t >= (pics + 1) * secs / 4.0:
				await _matrix_pic(shots, "%02d_%s_%d" % [i, name.replace(" ", "_"), pics])
				pics += 1
		var st1 = _obj_text()
		var odd = []
		var T = Stats.teams
		var fight = []
		for tm in range(mini(T.size(), 2)):
			fight.append("side %d: %d shots, %d hits, %d kills, %d dead, %d alive" % [tm, int(T[tm]["shots"]), int(T[tm]["hits"]), int(T[tm]["kills"]), int(T[tm]["deaths"]),
				G.soldiers.filter(func(o): return o.team == tm and o.state != "dead").size()])
		var errs = BugBox.script_err_n - e0
		if errs > 0:
			odd.append("%d script errors" % errs)
		if BugBox.err_n - ee0 - errs > 0:
			odd.append("%d engine errors" % (BugBox.err_n - ee0 - errs))
		for kf in Watch.FATAL:
			if int(Watch.counts.get(kf, 0)) > 0:
				odd.append("%d %s" % [int(Watch.counts[kf]), kf])
		if T.size() >= 2:
			var zed = b["mode"] in ["horde", "hive"]
			for tm in range(2):
				if int(T[tm]["shots"]) == 0 and not (zed and tm == 1) and not (b["mode"] == "hive" and tm == 1):
					odd.append("side %d never fired" % tm)
			if int(T[0]["kills"]) + int(T[1]["kills"]) == 0 and t >= 120.0:
				odd.append("nobody killed in %.0f s" % t)
			for tm in range(2):
				if int(T[tm]["shots"]) > 200 and float(T[tm]["hits"]) / float(T[tm]["shots"]) < 0.01:
					odd.append("side %d hit with under 1%% of %d shots" % [tm, int(T[tm]["shots"])])
		if idle_of >= 10 and float(idle_n) / idle_of > 0.25:
			odd.append("%d%% of men with an enemy in plain sight hadn't fired in 30 s" % int(100.0 * idle_n / idle_of))
		if st0 == st1 and not b["mode"] in ["sandbox", "commander", "hive", "horde"] and st0 != "":
			odd.append("the objective never moved (%s)" % st1)
		if cost_n > 0 and cost / cost_n > 25.0:
			odd.append("slow: %.1f ms a step" % (cost / cost_n))
		print("MATRIX %2d %-26s %3.0f s in %3.0f s | %s | objective '%s' -> '%s' | %.1f ms a step | idle %d/%d | physics %d active, %d pairs, %d islands | watchdogs: %s%s" % [i, name, t, (Time.get_ticks_msec() - t0) / 1000.0,
			"; ".join(fight), st0, st1, cost / maxi(cost_n, 1), idle_n, idle_of, PhysicsServer3D.get_process_info(PhysicsServer3D.INFO_ACTIVE_OBJECTS),
			PhysicsServer3D.get_process_info(PhysicsServer3D.INFO_COLLISION_PAIRS), PhysicsServer3D.get_process_info(PhysicsServer3D.INFO_ISLAND_COUNT), Watch.summary(), " | OVER, winner %d" % G.win_team if G.over else ""])
		# (how often the newer tactics came up in this battle: the counts run on through the run, so the
		# totals are the last line's)
		print("MATRIXEV %2d rearguard %d, road smoke %d, door grenades %d of %d stacks, magazines thrown %d, walked for %d, belts carried %d, grenades picked up %d, MG loaders %d, loader took the gun %d, crews back in %d of %d sent, check fire %d, went for a gun %d, took ours %d, took theirs %d, mine sweeps %d, tank shells AP %d HE %d, rounds swapped %d, frags cooked %d of %d, thrown back %d, jamming trucks %d, call-ins jammed %d" % [i,
			int(Squad.events.get("rearguard", 0)), int(Tactics.events.get("road_smoke", 0)), int(Tactics.events.get("stack_nade", 0)), int(Tactics.events.get("stack", 0)),
			int(AmmoShare.events.get("mag", 0)), int(AmmoShare.events.get("walk", 0)), int(AmmoShare.events.get("belt", 0)),
			int(AmmoShare.events.get("nade_pick", 0)), int(AmmoShare.events.get("loader", 0)), int(AmmoShare.events.get("took_gun", 0)),
			int(Tactics.events.get("recrew", 0)), int(Tactics.events.get("recrew_go", 0)), Support.check_fire,
			int(AmmoShare.events.get("gun_go", 0)), int(AmmoShare.events.get("own_gun", 0)), int(AmmoShare.events.get("enemy_gun", 0)), int(Tactics.events.get("sweep", 0)),
			int(Tactics.events.get("ap_shot", 0)), int(Tactics.events.get("he_shot", 0)), int(Tactics.events.get("ammo_swap", 0)),
			Combat.cook_n[0], Combat.cook_n[1], Combat.back_n, G.vehicles.filter(func(jv): return jv.kind == "jammer").size(), Comms.jam_n])
		for kx in Watch.examples:
			for ex in Watch.examples[kx].slice(0, 3):
				print("     %s: %s" % [kx, str(ex).substr(0, 1800)])
		var seen_e = {}
		for e in BugBox.errors.slice(maxi(0, BugBox.errors.size() - (BugBox.err_n - ee0))):
			var key = str(e[1]).get_slice(" <- ", 0)
			if not seen_e.has(key):
				seen_e[key] = true
				print("     error: %s" % str(e[1]).substr(0, 600))
		for o in odd:
			print("     ODD: %s" % o)
			odd_all.append("%s: %s" % [name, o])
		if Hive.on != "":
			Hive.stop()
		quit_to_title()
		await _wait(0.5)
		stop_attract()
		G.ui.title.visible = false
	print("MATRIX odd: %d" % odd_all.size())
	for o in odd_all:
		print("MATRIX ODD %s" % o)
	print("MATRIX RESULT: %s" % ("PASS" if odd_all.filter(func(x): return x.contains("error") or x.contains("bad position") or x.contains("under the ground")).is_empty() else "FAIL"))
	get_tree().quit()

func _obj_text() -> String:
	var a = Obj.status_text()
	if a == "":
		a = Modes.status_text()
	return a

# a picture from above the busiest place: where most of the living are within 40 m of each other
func _matrix_pic(dir: String, nm: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var best = Vector3.ZERO
	var bn = -1
	for sx in G.soldiers:
		if sx.state != "alive":
			continue
		var c = 0
		for o in G.soldiers:
			if o.state == "alive" and o.team != sx.team and G.dist2d(o.pos, sx.pos) < 40.0:
				c += 1
		if c > bn:
			bn = c
			best = sx.pos
	G.pc.force_free = true
	RenderingServer.render_loop_enabled = true
	await _look(best + Vector3(-22, 18, -22), best)
	for k in range(4):
		await get_tree().process_frame
	await _snap(dir, nm)
	# (nothing drawn between pictures: on a machine with no graphics card drawing every frame is what
	# takes the time)
	RenderingServer.render_loop_enabled = false

# --idlewhy [--map=city] [--mode=sandbox] [--secs=180] [--size=20]: every 10 s, each man on his feet who
# has seen an enemy within 70 m in the last 3 s and hasn't fired for 30 s is put down to his first reason
# not to be firing. The counts at the end say where the AI's time goes when it should be shooting.
func _idle_why() -> void:
	await _wait(0.5)
	stop_attract()
	G.ui.title.visible = false
	seed(int(_arg("seed", "7")))
	if _arg("hive", "") != "":
		Hive.start(_arg("hive", "attack"), _arg("map", "city"))
	else:
		start_game({"map": _arg("map", "city"), "mode": _arg("mode", "sandbox"), "size": int(_arg("size", "20")), "limit": 999999, "reinforce": true, "reinf_mode": "truck", "armor": "light", "teams": 2})
	await _wait(1.0)
	var why = {}
	var n = 0
	var of = 0
	var n2 = 0
	var hist = {}
	var ex = {}
	var t = 0.0
	var secs = float(_arg("secs", "180"))
	while t < secs:
		await _wait(10.0)
		t += 10.0
		for sx in G.soldiers:
			if sx.state != "alive" or sx.zombie or sx.vehicle != null or sx.is_player or sx.W["id"] in ["none", "binoculars"]:
				continue
			var tg = sx.target
			if tg == null or not is_instance_valid(tg) or tg.state == "dead" or G.sim_time - float(sx.seen_t) > 3.0 or G.dist2d(tg.pos, sx.pos) > 70.0:
				continue
			if _arg("own", "1") == "1" and G.blocked(sx.head_pos(), tg.chest()) and not (sx.in_cover and sx.cover != null and not G.blocked(AI.peek_pos(sx.cover), tg.chest())):
				continue
			of += 1
			if G.sim_time - float(sx.fired_t) <= 30.0:
				continue
			n += 1
			var r = _idle_reason(sx, tg)
			why[r] = int(why.get(r, 0)) + 1
			# (and where his time went since his last shot, with an enemy in sight: the instant above can catch
			# a man a moment after he first saw one, or between two of his reasons)
			if sx.vis_run >= 10.0:
				n2 += 1
				var tot = 0.0
				for k2 in sx.nf_hist:
					tot += float(sx.nf_hist[k2])
				for k2 in sx.nf_hist:
					hist[k2] = float(hist.get(k2, 0.0)) + float(sx.nf_hist[k2]) / maxf(tot, 0.01)
			if not ex.has(r) or ex[r].size() < 2:
				if not ex.has(r):
					ex[r] = []
				ex[r].append("%s at %s: %s" % [BugBox.who(sx), BugBox.where(sx.pos), Watch.fire_state(sx)])
	print("IDLEWHY %s %s: %d of %d looks at men with an enemy in sight hadn't fired in 30 s" % [_arg("map", "city"), _arg("mode", "sandbox"), n, of])
	print("IDLETIME %s %s: %d of %d looks were men who had had an enemy in sight for 10 s or more since their last shot; where that time went:" % [_arg("map", "city"), _arg("mode", "sandbox"), n2, of])
	print("IDLEWATCH %s %s: %s | tactics %s | squad %s | ammo %s" % [_arg("map", "city"), _arg("mode", "sandbox"), str(Watch.counts), str(Tactics.events), str(Squad.events), str(AmmoShare.events)])
	var hk = hist.keys()
	hk.sort_custom(func(a, b): return hist[a] > hist[b])
	for k in hk:
		print("IDLETIME %5.1f  %s" % [hist[k], k])
	var ks = why.keys()
	ks.sort_custom(func(a, b): return why[a] > why[b])
	for k in ks:
		print("IDLEWHY %4d  %s" % [why[k], k])
		for e in ex[k]:
			print("IDLEWHY          e.g. %s" % e.substr(0, 700))
	get_tree().quit()

func _idle_reason(sx, tg) -> String:
	var tc: Vector3 = tg.chest()
	var eye: Vector3 = sx.head_pos()
	var clear_eye = not G.blocked(eye, tc)
	var clear_peek = sx.in_cover and sx.cover != null and not G.blocked(AI.peek_pos(sx.cover), tc)
	var d = G.dist2d(tg.pos, sx.pos)
	if sx.mag <= 0 and sx.reserve <= 0:
		return "out of ammunition"
	if sx.reload_t > 0.0:
		return "reloading"
	if int(sx.get_meta("hold_fire", 0)) > 0:
		return "told to hold fire"
	if sx.task != null and str(sx.task) in ["medic", "resupply", "regroup", "withdraw", "drag", "help_walk", "get_radio", "descend", "construct", "build", "repair", "post"]:
		return "busy: task %s" % str(sx.task)
	if sx.move_target != null or sx.route != null:
		return "on the move: %s" % ((sx.nf_why if sx.nf_why != "-" else "between shots / no stop") if G.sim_time - sx.nf_t < 0.5 else "firing code not running (task %s)" % str(sx.task))
	if not clear_eye and not clear_peek:
		if sx.in_cover:
			return "in cover with no line from it"
		return "no line to him (not in cover)"
	if d > float(sx.W["range"][1]) if sx.W.has("range") else false:
		return "out of his weapon's range"
	if sx.in_cover and not clear_eye and clear_peek:
		return "in cover, would have a line if he peeked"
	if sx.suppressed() if sx.has_method("suppressed") else float(sx.supp) > 0.7:
		return "pinned down (suppression %.1f)" % float(sx.supp)
	var mz: Vector3 = sx.muzzle if "muzzle" in sx else eye
	var fd = (tc - mz)
	var ff = AI.friendly_in_line(sx, mz, fd.normalized(), fd.length())
	if ff != null:
		var fdist = G.dist2d(ff.pos, sx.pos) if "pos" in ff else -1.0
		var past = (G.flat(ff.pos - sx.pos).length() > G.flat(tc - sx.pos).length()) if "pos" in ff else false
		return "a friend in the way (%s, %s the target)" % ["%.0f m from him" % fdist, "beyond" if past else "short of"]
	return "line clear, not firing (task %s, cover %s)" % [str(sx.task), str(sx.in_cover)]

# --abtest [--n=8] [--secs=240] [--size=20] [--maps=town,city,...] [--mode=sandbox]: the new AI against
# the old, the same battles played twice with the sides swapped (each map's battle once with the new AI
# as side 0, once as side 1, the same dice both times). Totals at the end: kills, deaths, the men left
# standing, and how many battles each was ahead in.
func _ab_test() -> void:
	await _wait(0.5)
	stop_attract()
	G.ui.title.visible = false
	var maps = _arg("maps", "town,field,city,forest,trenches,valley,factory,river").split(",")
	var n = int(_arg("n", str(maps.size())))
	var secs = float(_arg("secs", "240"))
	var tot = {"new": {"kills": 0, "deaths": 0, "left": 0, "ahead": 0, "hits": 0, "shots": 0, "moving": 0}, "old": {"kills": 0, "deaths": 0, "left": 0, "ahead": 0, "hits": 0, "shots": 0, "moving": 0}}
	for i in range(n):
		var mp = maps[i % maps.size()]
		for swap in range(2):
			AI.old_ai_team = 1 if swap == 0 else 0
			var new_t = 1 - AI.old_ai_team
			seed(int(_arg("seed0", "5000")) + i)
			start_game({"map": mp, "mode": _arg("mode", "sandbox"), "size": int(_arg("size", "20")), "limit": 999999, "reinforce": _arg("reinf", "0") == "1", "armor": _arg("armor", "none"), "teams": 2})
			await _wait(1.0)
			var t = 0.0
			while t < secs and G.started and not G.over:
				await _wait(5.0)
				t += 5.0
			var T = Stats.teams
			var r = {}
			for side in ["new", "old"]:
				var tm = new_t if side == "new" else AI.old_ai_team
				r[side] = {"kills": int(T[tm]["kills"]), "deaths": int(T[tm]["deaths"]), "left": G.soldiers.filter(func(o): return o.team == tm and o.state == "alive").size(), "hits": int(T[tm]["hits"]), "shots": int(T[tm]["shots"]), "moving": int(T[tm].get("shots_moving", 0))}
				for k in r[side]:
					tot[side][k] += r[side][k]
			var lead = "new" if r["new"]["left"] - r["old"]["left"] + r["new"]["kills"] - r["old"]["kills"] > 0 else ("old" if r["new"]["left"] - r["old"]["left"] + r["new"]["kills"] - r["old"]["kills"] < 0 else "even")
			if lead != "even":
				tot[lead]["ahead"] += 1
			print("ABTEST %-9s new AI as side %d: new %d kills %d dead %d left | old %d kills %d dead %d left | %s ahead" % [mp, new_t, r["new"]["kills"], r["new"]["deaths"], r["new"]["left"], r["old"]["kills"], r["old"]["deaths"], r["old"]["left"], lead])
			quit_to_title()
			await _wait(0.5)
			stop_attract()
			G.ui.title.visible = false
	AI.old_ai_team = -1
	for side in ["new", "old"]:
		var x = tot[side]
		print("ABTEST TOTAL %s AI: %d kills, %d dead, %d left standing, ahead in %d battles, hit %.1f%% of %d shots (%d%% fired on the move)" % [side, x["kills"], x["deaths"], x["left"], x["ahead"], 100.0 * x["hits"] / maxf(1.0, x["shots"]), x["shots"], int(100.0 * x["moving"] / maxf(1.0, x["shots"]))])
	get_tree().quit()

# --endtest [--only=NAME] [--cap=900]: each kind of battle played to its end on its own, as small as it
# goes (the lowest limit the setup offers, 12 a side): does it end, who wins, how long it takes, does the
# end screen come up and does it go back to the title. The horde, the commander and playing the horde are
# ended the way a player would see them end (the last of the living killed, the HQ taken, the hive's dead
# all down) to check what follows. The last line is "ENDTEST RESULT: PASS" or "FAIL: <the ones that didn't>".
func _end_test() -> void:
	await _wait(0.5)
	stop_attract()
	G.ui.title.visible = false
	var cap = float(_arg("cap", "900"))
	var only = _arg("only", "")
	Squad.SMART_FLANK = _arg("flank", "smart") != "random"
	var L = [
		{"map": "field", "mode": "capture", "limit": 100}, {"map": "town", "mode": "capture", "limit": 100}, {"map": "factory", "mode": "capture", "limit": 100},
		{"map": "valley", "mode": "assault", "limit": 50}, {"map": "beach", "mode": "assault", "limit": 50},
		{"map": "valley", "mode": "assault", "limit": 50, "night": true},
		{"map": "river", "mode": "frontline", "limit": 50}, {"map": "front", "mode": "frontline", "limit": 50},
		{"map": "trenches", "mode": "breakthrough", "limit": 50}, {"map": "pass", "mode": "breakthrough", "limit": 50},
		{"map": "forest", "mode": "general", "limit": 999999}, {"map": "city", "mode": "destroy", "limit": 999999},
		{"map": "field", "mode": "sandbox", "limit": 999999, "wipe": 1}, {"map": "forest", "mode": "sandbox", "limit": 999999, "wipe": 1, "noreinf": true},
		{"map": "town", "mode": "commander", "limit": 999999, "wipe": 1},
		{"map": "town", "mode": "horde", "limit": 999999, "wipe": 0}, {"map": "town", "mode": "hive", "hive": "attack", "wipe": 0}, {"map": "office", "mode": "hive", "hive": "defend", "wipe": 1}]
	var fails = []
	for b in L:
		var name = "%s%s %s%s%s" % [b["map"], " night" if b.get("night", false) else "", b["mode"], (" " + b["hive"]) if b.has("hive") else "", " no reinforcements" if b.get("noreinf", false) else ""]
		if only != "" and not name.contains(only):
			continue
		seed(int(_arg("seed", "77")))
		var e0 = BugBox.script_err_n
		if b["mode"] == "hive":
			Hive.start(b["hive"], b["map"])
			await _wait(1.0)
		else:
			if b["mode"] == "horde":
				G.settings["horde_diff"] = 1
			# (--aiside=1: the AI commands both sides, as when you watch a battle)
			if _arg("aiside", "") != "":
				G.settings["ai_side"] = _arg("aiside", "") == "1"
			start_game({"map": b["map"], "mode": b["mode"], "size": 12, "limit": b["limit"], "reinforce": not b.get("noreinf", false), "reinf_mode": "truck", "armor": "light", "teams": 2, "night_op": b.get("night", false), "sb_end": true})
		await _wait(2.0)
		var t = 0.0
		var wiped = false
		while not G.over and t < cap:
			await _wait(5.0)
			t += 5.0
			if int(t) % 60 == 0 or (_arg("why", "") == "1" and int(t) == int(_arg("whyt", "240"))):
				var own = []
				for pt in Obj.points:
					own.append(str(pt["owner"]))
				if _arg("why", "") == "1" and t >= float(_arg("whyt", "240")) and int(t) % 120 == int(_arg("whyt", "240")) % 120:
					for e in G.soldiers:
						if e.team == int(_arg("whyside", "0")) and e.state != "dead":
							var ob = AI.objective_for(e)
							var ldr = e.squad.get("leader") if e.squad != null else null
							var lt = "none"
							if ldr != null and is_instance_valid(ldr):
								lt = "%s %s at (%.0f,%.0f) task %s state %s%s" % [ldr.cls, ldr.sname, ldr.pos.x, ldr.pos.z, str(ldr.task), str(ldr.state), " (himself)" if ldr == e else ""]
							print("ENDWHY  ...think %.1f decide_t %.1f state %s vehicle %s order %s board %s no_board %.0f | leader %s | slot %s" % [e.think, e.decide_t, str(e.state), e.vehicle.kind if e.vehicle != null else "-", str(e.order), str(e.board_target != null), e.no_board_t - G.sim_time, lt, str(Squad.slot(e))])
							var ncp = G.world.cover_near(e.pos, 15.0).size()
							print("ENDWHY  cover points within 15 m %d, in a building %s, prone %s" % [ncp, str(Doors.building_at(e.pos) >= 0), str(e.prone)])
							print("ENDWHY  %s %s at (%.0f,%.0f,%.0f) task %s order %s | objective (%.0f,%.0f) %.0f m off | moving to %s | sees enemy %s | in cover %s | squad %s | path %d" % [e.cls, e.sname, e.pos.x, e.pos.y, e.pos.z, str(e.task), str(AI.order_of(e).get("mode", "")), ob.x, ob.z, G.dist2d(ob, e.pos), "-" if e.move_target == null else "(%.0f,%.0f)" % [e.move_target.x, e.move_target.z], str(e.vis_t != null), str(e.in_cover), str(e.squad.get("id", -1)) if e.squad != null else "-", e.path.size() if "path" in e else -1])
					print("ENDWHY  bounds %s, water %s" % [str(G.world.bounds), str(not G.world.water.is_empty())])
					for e in G.soldiers:
						if e.team == 0 and e.state != "dead" and e.pos.x < -150.0:
							var pth = G.world.find_path(e.pos, AI.objective_for(e))
							print("ENDWHY  path from (%.0f,%.0f): %d points, in water %s, on nav solid %s, last state %s, decide_t %.1f, why %s" % [e.pos.x, e.pos.z, pth.size(), str(G.world.in_water(e.pos.x, e.pos.z)), str(G.world.astar.is_point_solid(G.world.nav_cell(e.pos.x, e.pos.z))), str(e.state), e.decide_t, str(e.get_meta("idle_why", ""))])
							break
					for v in G.vehicles:
						if v.team == 0 and not v.dead and v.spec.get("boat", false):
							var riders = 0
							for st in v.seats:
								if st != null:
									riders += 1
							var nf = v.forward()
							var nz: Vector3 = v.pos + nf * v.spec["len"] * 0.4
							print("ENDWHY  boat nose (%.0f,%.0f) wet %s ground %.2f water %.2f | yaw %.0f | water boxes %s | goal-dir %.0f" % [nz.x, nz.z, str(G.world.in_water(nz.x, nz.z)), G.world.ground_y(nz.x, nz.z), G.world.water_level(nz.x, nz.z), rad_to_deg(v.yaw), str(G.world.water), rad_to_deg(atan2(v.mission["drop"].x - v.pos.x, v.mission["drop"].z - v.pos.z)) if v.mission != null else 0.0])
							print("ENDWHY  boat %s at (%.0f,%.0f) riders %d why %s mission %s goal (%.0f,%.0f) path %d/%d speed %.1f driver %s | %s | %s" % [v.kind, v.pos.x, v.pos.z, riders, v.why, str(v.mission), v.goal.x, v.goal.z, v.path_i, v.path.size(), v.speed, str(v.driver() != null), str(v.get_meta("prog_last", "")), Watch._veh_why(v)])
					for i in range(Obj.points.size()):
						print("ENDWHY  flag %d at (%.0f,%.0f) owner %d" % [i, Obj.points[i]["p"].x, Obj.points[i]["p"].z, Obj.points[i]["owner"]])
				print("ENDTEST   %4.0f s: %s | flags %s | alive %d v %d | dead %d v %d" % [t, _obj_text(), ",".join(own), G.alive_count(0), G.alive_count(1), int(Stats.teams[0]["deaths"]), int(Stats.teams[1]["deaths"])])
			# (the ones that end when a side is gone: after a while, that side is made to go)
			if b.has("wipe") and t > 60.0:
				wiped = true
				for e in G.soldiers.duplicate():
					if e.team == int(b["wipe"]) and e.state != "dead" and (b["mode"] != "horde" or not e.zombie):
						Combat.kill(e, null, false)
				# (commander is won by taking out the other side's HQ and every FOB, not its men)
				if b["mode"] == "commander":
					for st in Build.sites.duplicate():
						if st["team"] == int(b["wipe"]) and Build.alive(st) and (st["kind"] == "hq" or Build.is_fob(st)):
							Build._lose(st, true)
		if _arg("deaths", "") == "1":
			for tm in range(2):
				_death_summary("ENDDEATH side %d" % tm, Stats.death_log.filter(func(d): return int(d.get("team", -1)) == tm))
		var over = G.over
		var winner = G.win_team
		var t_over = t
		# (how it ended: the last few deaths and messages)
		var lastl = BugBox.lines.filter(func(l): return str(l[1]) in ["death", "msg", "radio"]).slice(-6)
		for l in lastl:
			print("ENDTEST      %s %s: %s" % [BugBox.clock(float(l[0])), str(l[1]), str(l[2]).substr(0, 200)])
		await _wait(6.0)
		var screen = G.ui.win.visible or (G.ui.report != null and G.ui.report.visible)
		if Hive.on != "":
			Hive.stop()
		quit_to_title()
		G.ui.show_menu()
		await _wait(1.0)
		var back = G.ui.title.visible and not G.started
		var errs = BugBox.script_err_n - e0
		var ok = over and back and errs == 0 and (screen == null or screen)
		# (the sandbox has no winner: with reinforcements on, a side that's wiped out gets fresh men and the
		# battle runs until the player leaves it. What counts there is that it keeps going and leaving works.)
		if b["mode"] == "sandbox" and not b.get("noreinf", false):
			ok = not over and back and errs == 0
		print("ENDTEST %-22s %s after %4.0f s%s, winner %d, end screen %s, back to the title %s, script errors %d | %s" % [name, "ENDED" if over else "DID NOT END", t_over, " (one side made to go)" if wiped else "", winner, str(screen), str(back), errs, _obj_text()])
		print("ENDTEST %-22s tactics | squad %s | tac %s | ops %s | cmd %s" % [name, str(Squad.events), str(Tactics.events), str(Ops.events), str(Commander.events)])
		print("ENDTEST %-22s friendly fire %s | %s" % [name, str(Stats.teams.map(func(x): return int(x["teamkills"]))), "; ".join(Stats.tk_log.slice(-12))])
		if not ok:
			fails.append(name)
		stop_attract()
		G.ui.title.visible = false
	print("ENDTEST RESULT: %s" % ("PASS" if fails.is_empty() else "FAIL: " + ", ".join(fails)))
	get_tree().quit(0 if fails.is_empty() else 1)

# --deathwhy [--maps=...] [--secs=200] [--size=20]: sandbox battles on the maps given, and what every
# man killed was doing at the time - in cover, in a building or in the open; moving or still; under fire;
# whether he could see the man who killed him; how far off; what killed him - counted up at the end.
func _death_why() -> void:
	await _wait(0.5)
	stop_attract()
	G.ui.title.visible = false
	var maps = _arg("maps", "town,field,city,forest").split(",")
	if _arg("ai", "new") == "old":
		AI.old_ai_team = -2
	var all = []
	for mp in maps:
		seed(900 + all.size())
		start_game({"map": mp, "mode": _arg("mode", "sandbox"), "size": int(_arg("size", "20")), "limit": 999999, "reinforce": false, "armor": _arg("armor", "none"), "teams": 2})
		await _wait(1.0)
		var t = 0.0
		while t < float(_arg("secs", "200")) and G.started and not G.over:
			await _wait(5.0)
			t += 5.0
		all.append_array(Stats.death_log)
		quit_to_title()
		await _wait(0.5)
		stop_attract()
		G.ui.title.visible = false
	_death_summary("DEATHWHY", all)
	get_tree().quit()

func _death_summary(tag: String, all: Array) -> void:
	var n = all.size()
	print("%s %d deaths" % [tag, n])
	if n == 0:
		return
	var cats = {}
	for d in all:
		var keys = ["%s, %s" % [d["where"], "moving" if d["moving"] else "still"],
			"under fire" if d["supp"] > 0.3 else "not under fire",
			"could see his killer" if d["saw_him"] else "couldn't see his killer",
			"had fired in the last 5 s" if d["fired_recently"] else "hadn't fired in 5 s",
			"killed at %s" % ("under 15 m" if d["range"] < 15.0 else ("15-40 m" if d["range"] < 40.0 else ("40-80 m" if d["range"] < 80.0 else "over 80 m"))),
			"by %s%s" % [d["cause"], " from a vehicle" if d["by_vehicle"] else ""], "task %s" % d["task"]]
		for k in keys:
			cats[k] = int(cats.get(k, 0)) + 1
	var ks = cats.keys()
	ks.sort_custom(func(a, b): return cats[a] > cats[b])
	for k in ks:
		print("%s %4d %3d%%  %s" % [tag, cats[k], int(100.0 * cats[k] / n), k])
