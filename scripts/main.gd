extends Node3D
## Valewright – Hauptszene (Godot-Umzug, Etappe 1: Welt & Kamera)

const Terrain := preload("res://scripts/terrain.gd")
const CameraRig := preload("res://scripts/camera_rig.gd")
const Builder := preload("res://scripts/builder.gd")
const Economy := preload("res://scripts/economy.gd")
const Settlers := preload("res://scripts/settlers.gd")
const Decor := preload("res://scripts/decor.gd")
const Military := preload("res://scripts/military.gd")
const Missions := preload("res://scripts/missions.gd")
const SaveGame := preload("res://scripts/savegame.gd")
const GameUI := preload("res://scripts/gameui.gd")
const Hud := preload("res://scripts/hud.gd")
const Market := preload("res://scripts/market.gd")
var hud: Node
var market: Node
var missions: Node
var savegame: Node
var gameui: CanvasLayer
var _autosave := 0.0
var military: Node3D
var settlers: Node3D
var economy: Node
var stock_label: Label
var builder: Node3D

var terrain: Node3D
var fps_label: Label
var rb
var fog
var trails
var ui_layer: CanvasLayer
var toast_box: VBoxContainer

func _ready() -> void:
	_setup_environment()
	terrain = Terrain.new()
	terrain.prepare(Session.cfg)
	fog = preload("res://scripts/fog.gd").new()
	fog.name = "Nebel"
	fog.setup(terrain)
	add_child(fog)
	trails = preload("res://scripts/trails.gd").new()   # Trampelpfade
	trails.name = "Pfade"
	trails.setup(terrain)
	add_child(trails)
	terrain.name = "Gelaende"
	add_child(terrain)
	_build_lager()
	_setup_camera()
	_setup_ui()
	economy = Economy.new()
	economy.name = "Wirtschaft"
	economy.terrain = terrain
	add_child(economy)
	_setup_stock()
	Laden.sub(0.72)
	settlers = Settlers.new()
	settlers.name = "Siedler"
	settlers.terrain = terrain
	settlers.economy = economy
	economy.pop_src = settlers
	add_child(settlers)
	var decor := Decor.new()
	decor.name = "Leben"
	decor.terrain = terrain
	decor.economy = economy
	add_child(decor)
	var mg := Merge.new()   # fertige Gebäude zu wenigen Stücken verschmelzen (FPS, Kingman 03.12.)
	mg.name = "Verschmelzen"
	mg.economy = economy
	var hq = get_node_or_null("Haupthaus")
	if hq:
		mg.extra_roots.append(hq)
	add_child(mg)
	builder = Builder.new()
	builder.settlers = settlers
	builder.economy = economy
	builder.name = "Bauen"
	builder.terrain = terrain
	builder.camera = $Kamera/Camera3D
	add_child(builder)
	builder.setup_ui(ui_layer)
	Laden.sub(0.85)
	military = Military.new()
	military.name = "Militaer"
	military.terrain = terrain
	military.economy = economy
	military.settlers = settlers
	military.builder = builder
	add_child(military)
	settlers.military = military
	builder.military = military
	rb.settlers = settlers
	rb.military = military
	fog.settlers = settlers
	trails.settlers = settlers
	trails.economy = economy
	$Baustellen.settlers = settlers
	fog.military = military
	$Tiere.settlers = settlers
	missions = Missions.new()
	missions.name = "Missionen"
	missions.main = self
	missions.mission = int(Session.cfg.get("mission", 0))
	add_child(missions)
	savegame = SaveGame.new()
	savegame.main = self
	add_child(savegame)
	gameui = GameUI.new()
	gameui.main = self
	gameui.layer = 10
	gameui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(gameui)
	missions.finished.connect(gameui.chapter_won)
	military.game_won.connect(func(): gameui.game_end(true))
	military.game_lost.connect(func(): gameui.game_end(false))
	if not Session.started:
		# Hauptmenü: die Welt dient als Kulisse
		ui_layer.visible = false
		fog.reveal_all()
		gameui.apply_settings()
		var mv := MenuVillage.new()   # Dorf als Kulisse fürs Menü und fürs Intro
		mv.name = "MenuDorf"
		add_child(mv)
		mv.build(self)
		gameui.village = mv
		if not Session.get_meta("intro_shown", false):
			Session.set_meta("intro_shown", true)   # Intro nur beim Programmstart, nicht bei jeder Rückkehr ins Menü
			gameui.play_intro(gameui.main_menu)
		else:
			gameui.main_menu()
		return
	missions.setup(ui_layer)
	hud = Hud.new()
	hud.name = "HUD"
	hud.main = self
	add_child(hud)
	hud.setup(ui_layer)
	hud.dock(rb.row)
	market = Market.new()
	market.main = self
	add_child(market)
	gameui.apply_settings()
	var test := String(Session.cfg.get("mode", "")) == "test"
	if Session.load_data != null:
		Laden.step("LS_BUILDINGS")
		savegame.apply(Session.load_data)
		Session.load_data = null
		if test:
			_test_mode(false)
	else:
		Laden.step("LS_ENEMIES")
		military.start_ais(int(Session.cfg.get("ais", 1)), String(Session.cfg.get("diff", "leicht")), Session.cfg.get("ai_list", []))
		military.start_hq_guards()   # 2 Wächter bewachen das Haupthaus ab Spielbeginn
		if int(Session.cfg.get("tut_chapter", 0)) >= 4:
			missions.prepare_chapter.call_deferred(int(Session.cfg.get("tut_chapter", 0)))
		military.recompute()
		if test:
			_test_mode(true)
		elif missions.mission != 0:
			_toast(tr("MSG_GOALS_RIGHT"))
	Laden.step("LS_SETTLERS")
	Laden.finish.call_deferred()   # nach dem ersten fertigen Bild ausblenden

# 🧪 Testmodus: alles frei bauen und Abläufe anschauen – kein Nebel, keine Gebietsgrenze,
# alle Erze gefunden, reichlich Baumaterial und Leute, keine Lagergrenzen, keine Gegner
func _test_mode(fresh: bool) -> void:
	economy.test_mode = true
	fog.reveal_all()
	military.claims.append({"pos": Vector3.ZERO, "r": terrain.SIZE, "owner": 0, "b": null, "test": true})
	military.recompute()
	for d in terrain.deposits:
		if not d.found:
			terrain.reveal_deposit(d)
	if fresh:
		for k in economy.stock.keys():
			economy.stock[k] = 999
		economy.residents = 400
		economy.builders_n = 8
		economy.changed.emit()
		_toast(tr("MSG_TESTMODE"))

func _setup_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.42, 0.62, 0.85)
	sky_mat.sky_horizon_color = Color(0.82, 0.88, 0.92)
	sky_mat.ground_horizon_color = Color(0.82, 0.88, 0.92)
	sky_mat.ground_bottom_color = Color(0.66, 0.76, 0.84)   # unter dem Horizont heller Dunst statt des dunklen Streifens am Kartenrand
	sky_mat.ground_curve = 0.08
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("ffeed8")   # warmes Himmelslicht wie im Browser
	env.ambient_light_energy = 0.4     # Schattenseiten etwas heller (02.12.)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES   # wie ACESFilmic im Browser: kräftige, satte Farben
	env.tonemap_exposure = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.1
	env.adjustment_contrast = 1.08
	env.ssao_enabled = true            # Umgebungsverdeckung wie im Browser
	env.ssao_radius = 1.5
	env.glow_enabled = false           # Bloom aus: erzeugte flackernde weiße Lichthöfe
	env.glow_intensity = 0.55
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.3   # nur wirklich Helles leuchtet (Lampen, Glut), keine hellen Baumstämme
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color(0.8, 0.87, 0.92)
	env.fog_density = 0.0004          # nur ganz leichter Dunst (stärkerer Dunst machte das Bild milchig)
	env.fog_aerial_perspective = 0.1
	env.fog_sky_affect = 0.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.94, 0.82)   # eine Spur wärmer
	sun.shadow_opacity = 0.82              # Schatten nicht ganz so hart dunkel
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 180.0
	sun.shadow_blur = 2.2                  # weichere Schattenkanten
	sun.directional_shadow_blend_splits = true
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	sun.name = "Sonne"
	add_child(sun)

func _build_lager() -> void:
	# Haupthaus (Rathaus-Lager) – Modell aus der Browser-Version übernommen
	var g: Node3D = load("res://models/lager.glb").instantiate()
	g.name = "Haupthaus"
	g.scale = Vector3.ONE * 1.5
	g.position = Vector3(0, terrain.height(0, 0), 0)
	Builder.tame_glass(g)   # mattes Fensterglas (keine wirren Spiegelungen)
	add_child(g)

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m

func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

func _setup_camera() -> void:
	var rig := CameraRig.new()
	rig.name = "Kamera"
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.fov = 50.0
	cam.far = 800.0
	rig.add_child(cam)
	rig.terrain = terrain
	add_child(rig)

func _setup_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui_layer = layer
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.165, 0.114, 0.07, 0.88)
	sb.border_color = Color(0.79, 0.64, 0.29)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	panel.free()
	fps_label = Label.new()

func _setup_stock() -> void:
	rb = preload("res://scripts/resbar.gd").new()
	rb.economy = economy
	rb.settlers = settlers
	rb.military = military
	ui_layer.add_child(rb)
	stock_label = Label.new()
	economy.changed.connect(_update_stock)
	var music := preload("res://scripts/music.gd").new()   # Hintergrundmusik
	music.name = "Musik"
	music.main = self
	add_child(music)
	var grass := preload("res://scripts/grass.gd").new()
	grass.name = "Gras"
	grass.terrain = terrain
	grass.rig = $Kamera
	grass.economy = economy
	add_child(grass)
	var falter := preload("res://scripts/butterflies.gd").new()   # Schmetterlinge über den Blumeninseln
	falter.name = "Falter"
	falter.terrain = terrain
	falter.rig = $Kamera
	falter.grass = grass
	add_child(falter)
	var fowl := preload("res://scripts/fowl.gd").new()   # Enten und Hühner
	fowl.name = "Federvieh"
	fowl.terrain = terrain
	fowl.economy = economy
	fowl.fog = fog
	add_child(fowl)
	var wildlife := preload("res://scripts/wildlife.gd").new()
	wildlife.name = "Tiere"
	wildlife.terrain = terrain
	wildlife.economy = economy
	add_child(wildlife)
	var cats := preload("res://scripts/cats.gd").new()   # Hauskatzen an den Wohnhäusern
	cats.name = "Katzen"
	cats.terrain = terrain
	cats.economy = economy
	add_child(cats)
	var cons := preload("res://scripts/construction.gd").new()
	cons.name = "Baustellen"
	cons.economy = economy
	cons.terrain = terrain
	add_child(cons)
	var villagers := preload("res://scripts/villagers.gd").new()
	villagers.name = "Dorfleben"
	villagers.settlers = settlers
	villagers.economy = economy
	add_child(villagers)
	var effects := preload("res://scripts/effects.gd").new()
	effects.name = "Effekte"
	effects.economy = economy
	add_child(effects)
	var sfx := preload("res://scripts/sfx.gd").new()
	sfx.name = "Sfx"
	sfx.terrain = terrain
	sfx.rig = $Kamera
	sfx.economy = economy
	add_child(sfx)
	var wsh := preload("res://scripts/workshops.gd").new()
	wsh.name = "Werkstaetten"
	wsh.economy = economy
	wsh.settlers = settlers
	wsh.rig = $Kamera
	add_child(wsh)
	var ach := preload("res://scripts/achievements.gd").new()
	ach.name = "Erfolge"
	ach.main = self
	add_child(ach)
	economy.message.connect(_toast)
	_update_stock()

# Werkzeug wird knapp: einmal warnen (wieder scharf, sobald über 10)
var _tool_t := 0.0
var _tool_warned := false
func _tool_check(dt: float) -> void:
	_tool_t += dt
	if _tool_t < 3.0:
		return
	_tool_t = 0.0
	var n := int(economy.stock.get("werkzeug", 0))
	if n > 10:
		_tool_warned = false
	elif n < 5 and not _tool_warned:
		_tool_warned = true
		var smith: bool = economy.buildings.any(func(b): return b.get("owner", 0) == 0 and b.type == "schmied" and not b.get("removed", false))
		economy.message.emit(tr("MSG_TOOLS_SMITH") if smith else tr("MSG_TOOLS_LOW"))
		get_node("Sfx").play("horn", -8.0)

func _toast(text: String) -> void:
	var snd := "msg"
	if text == tr("MSG_VICTORY"): snd = "win"
	elif text == tr("MSG_DEFEAT"): snd = "lose"
	elif "%s" in tr("MSG_AI_ATTACK") and text.begins_with(tr("MSG_AI_ATTACK").split("%s")[0]): snd = "horn"
	get_node("Sfx").play(snd, -6.0)
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(1, 0.93, 0.7))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 8)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if toast_box == null:
		toast_box = VBoxContainer.new()
		toast_box.anchor_left = 0.5
		toast_box.anchor_right = 0.5
		toast_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
		toast_box.offset_top = 120
		toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_layer.add_child(toast_box)
	toast_box.add_child(l)
	var tw := create_tween()
	tw.tween_interval(3.5)
	tw.tween_property(l, "modulate:a", 0.0, 1.0)
	tw.tween_callback(l.queue_free)

func _update_stock() -> void:
	var s := ""
	for k in ["stamm", "bretter", "stein", "werkzeug"]:
		s += "%s %s %d    " % [economy.icon(k), tr("ITEM_" + k.to_upper()), economy.stock[k]]
	var extra := ""
	for k in economy.stock:
		if economy.stock[k] > 0 and not k in ["stamm", "bretter", "stein", "werkzeug"]:
			extra += "%s %d  " % [economy.icon(k), economy.stock[k]]
	stock_label.text = s.strip_edges() + ("\n" + extra.strip_edges() if extra != "" else "")

func _notification(what: int) -> void:
	# beim Schließen des Fensters noch schnell automatisch speichern
	if what == NOTIFICATION_WM_CLOSE_REQUEST and Session.started and savegame:
		savegame.save("auto")
	if what == NOTIFICATION_TRANSLATION_CHANGED and stock_label:
		_update_stock()

# Wolkenschatten: Verschiebung hier in doppelter Genauigkeit rechnen und auf 256 begrenzen (Muster wiederholt sich
# alle 256 Felder, daher ohne Sprung) – die Grafikkarte bekommt nur kleine Zahlen, keine Streifen nach langer Spielzeit
func _cloud_drift() -> void:
	var t: float = Time.get_ticks_msec() / 1000.0
	RenderingServer.global_shader_parameter_set("cloud_off", Vector4(fmod(t * 0.012, 256.0), fmod(t * 0.005, 256.0),
		fmod(t * 0.012 * 2.3 + 7.0, 256.0), fmod(t * 0.005 * 2.3 + 7.0, 256.0)))

# Tiere und Kleinzeug in der Ferne ausblenden (FPS, Kingman 04.12.): ab FAR_SMALL bzw. FAR_BIG Metern Abstand zur
# Kamera werden sie nicht mehr gezeichnet – dort sind sie nur noch wenige Bildpunkte groß. Neue Tiere werden alle 2 s erfasst.
const FAR_GROUPS := {"Federvieh": 75.0, "Katzen": 75.0, "Falter": 60.0, "Leben": 75.0, "Tiere": 120.0}
var _far_t := 0.0
func _far_hide(dt: float) -> void:
	_far_t -= dt
	if _far_t > 0.0:
		return
	_far_t = 2.0
	for gname in FAR_GROUPS:
		var g = get_node_or_null(gname)
		if g == null:
			continue
		var d: float = FAR_GROUPS[gname]
		for gi in g.find_children("*", "GeometryInstance3D", true, false):
			if gi.visibility_range_end == 0.0:
				gi.visibility_range_end = d
				gi.visibility_range_end_margin = 6.0   # kleiner Puffer, damit nichts an der Grenze flackert

func _process(dt: float) -> void:
	_cloud_drift()
	_far_hide(dt)
	if not Session.started:
		var rig := $Kamera
		rig.yaw += dt * 0.05
		return
	_tool_check(dt)
	_autosave += dt
	if _autosave > 300.0:
		_autosave = 0.0
		savegame.save("auto")
		var tex := get_viewport().get_texture()
		if tex and DisplayServer.get_name() != "headless":
			var im := tex.get_image()
			if im and not im.is_empty():
				im.resize(192, 108, Image.INTERPOLATE_BILINEAR)
				im.save_png(Session.save_path("auto").replace(".json", ".png"))
	fps_label.text = tr("UI_FPS") % Engine.get_frames_per_second()
