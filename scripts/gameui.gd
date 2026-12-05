extends CanvasLayer
## Menüs: Hauptmenü, Neues Spiel, Kampagne, Laden, Pausenmenü, Sieg/Niederlage, Kapitel geschafft.

var main: Node3D
var _win: Control

const GOLD := Color(0.91, 0.77, 0.42)
const TEXT := Color(0.96, 0.9, 0.78)

func _style(c: Control, alpha := 0.94) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.165, 0.114, 0.07, alpha)
	sb.border_color = Color(0.79, 0.64, 0.29)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.set_content_margin_all(22)
	c.add_theme_stylebox_override("panel", sb)

# ---------- Holzrahmen (prozedural, 9-Slice) und moderne Bedienelemente ----------
var _wood_texs := {}
# Fensterrahmen im neuen Stil (Kingman, 03.12.): dunkle, glatte Fläche mit feinem Goldrand und runden Ecken –
# keine Holzleisten und Nägel mehr. Der Name bleibt, weil alle Menüs diese Funktion benutzen.
const FRAME_TOP := Color(0.29, 0.205, 0.135, 0.97)
const FRAME_BOTTOM := Color(0.21, 0.145, 0.095, 0.97)
const FRAME_EDGE := Color(0.72, 0.54, 0.23)
func _wood_frame(B := 26) -> StyleBoxTexture:
	var _wood_tex: ImageTexture = _wood_texs.get(0)
	var n := 64
	var rad := 11.0
	if _wood_tex == null:
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var half := n * 0.5
		for y in n:
			for x in n:
				# Abstand zum Rand eines abgerundeten Rechtecks (negativ = innen)
				var q := Vector2(absf(x + 0.5 - half), absf(y + 0.5 - half)) - Vector2(half - rad, half - rad)
				var d: float = Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - rad
				var c: Color = FRAME_TOP.lerp(FRAME_BOTTOM, float(y) / (n - 1))
				var edge := clampf(d + 2.6, 0.0, 1.0)             # 2 px Goldrand
				c = c.lerp(FRAME_EDGE, edge)
				if d > -4.2 and d < -2.6:
					c = c.darkened(0.25)                          # feine dunkle Linie innen am Rand
				c.a *= clampf(0.5 - d, 0.0, 1.0)                  # weiche Außenkante
				img.set_pixel(x, y, c)
		_wood_tex = ImageTexture.create_from_image(img)
		_wood_texs[0] = _wood_tex
	var sb := StyleBoxTexture.new()
	sb.texture = _wood_tex
	sb.set_texture_margin_all(16)
	sb.set_content_margin_all(22 if B > 12 else 14)
	return sb

# ---------- Schriften und Glas-Stil (Kingman 04.12.: moderneres Design für alle Menüs) ----------
# Poppins für Menüs und Texte, Lora (fett) für Titel – beide frei (SIL Open Font License, fonts/LICENSE-Poppins-Lora.txt).
# Emojis kommen weiter aus der Ersatzschrift des Spiels (i18n.gd hängt emoji.ttf an die Standardschrift).
var _fonts := {}
func _font(kind: String) -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var f: Font = null
	if kind == "title":
		var base: FontFile = load("res://fonts/Lora-Variable.ttf")
		if base:
			_fallback(base)
			var fv := FontVariation.new()
			fv.base_font = base
			fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
			f = fv
	else:
		var ff: FontFile = load("res://fonts/Poppins-%s.ttf" % kind)   # Regular / Medium / Bold
		if ff:
			_fallback(ff)
			f = ff
	if f == null:
		f = ThemeDB.fallback_font
	_fonts[kind] = f
	return f

func _fallback(ff: FontFile) -> void:
	if ThemeDB.fallback_font and ff.fallbacks.is_empty():
		var fb: Array[Font] = [ThemeDB.fallback_font]
		ff.fallbacks = fb

# dunkle Glasfläche mit feinem Goldrand und weichem Schatten
func _glass(alpha := 0.9, radius := 18) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.075, 0.055, 0.035, alpha)
	sb.border_color = Color(0.91, 0.75, 0.38, 0.5)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(28)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 22
	return sb

# Spielwelt hinter dem Menü weichzeichnen und abdunkeln (ganzer Bildschirm oder nur links)
var _backdrop_sh: Shader
func _backdrop(par: Control, dim: float, left_fade := 0.0) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_STOP   # nichts dahinter anklickbar
	if _backdrop_sh == null:
		_backdrop_sh = load("res://shaders/menu_backdrop.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _backdrop_sh
	m.set_shader_parameter("left_fade", left_fade)
	r.material = m
	par.add_child(r)
	# Abdunkeln als eigene Fläche darüber (im Shader allein wirkt es zu schwach)
	var dk := TextureRect.new()
	dk.set_anchors_preset(Control.PRESET_FULL_RECT)
	dk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var g := Gradient.new()
	var dc := Color(0.06, 0.042, 0.025)
	if left_fade > 0.0:
		g.offsets = PackedFloat32Array([0.0, left_fade, minf(1.0, left_fade + 0.3)])
		g.colors = PackedColorArray([Color(dc, dim), Color(dc, dim * 0.9), Color(dc, 0.0)])
	else:
		g.offsets = PackedFloat32Array([0.0, 1.0])
		g.colors = PackedColorArray([Color(dc, dim), Color(dc, dim)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 256
	gt.height = 4
	dk.texture = gt
	par.add_child(dk)
	return r

func _modern_theme() -> Theme:
	var th := Theme.new()
	th.default_font = _font("Regular")
	th.default_font_size = 16
	var mk := func(bg: Color, border: Color, left := 1) -> StyleBoxFlat:
		var b := StyleBoxFlat.new()
		b.bg_color = bg
		b.border_color = border
		b.set_border_width_all(1)
		b.border_width_left = left
		b.set_corner_radius_all(10)
		b.content_margin_left = 16
		b.content_margin_right = 16
		b.content_margin_top = 7
		b.content_margin_bottom = 7
		return b
	for t in ["OptionButton", "Button", "CheckBox"]:
		th.set_stylebox("normal", t, mk.call(Color(0.05, 0.035, 0.022, 0.55), Color(0.91, 0.75, 0.38, 0.22)))
		th.set_stylebox("hover", t, mk.call(Color(0.91, 0.75, 0.38, 0.16), Color(0.91, 0.77, 0.42, 0.95), 4))
		th.set_stylebox("pressed", t, mk.call(Color(0.91, 0.75, 0.38, 0.28), Color(0.95, 0.8, 0.45, 1.0), 4))
		th.set_stylebox("hover_pressed", t, mk.call(Color(0.91, 0.75, 0.38, 0.3), Color(0.95, 0.8, 0.45, 1.0), 4))
		th.set_stylebox("disabled", t, mk.call(Color(0.05, 0.035, 0.022, 0.3), Color(0.91, 0.75, 0.38, 0.1)))
		th.set_stylebox("focus", t, mk.call(Color(0, 0, 0, 0), Color(0.91, 0.77, 0.42, 0.5)))
		th.set_font("font", t, _font("Medium"))
		th.set_color("font_color", t, TEXT)
		th.set_color("font_hover_color", t, GOLD)
		th.set_color("font_pressed_color", t, GOLD)
		th.set_color("font_hover_pressed_color", t, GOLD)
		th.set_color("font_disabled_color", t, Color(TEXT, 0.4))
		th.set_font_size("font_size", t, 16)
	th.set_stylebox("panel", "PopupMenu", mk.call(Color(0.08, 0.06, 0.04, 0.98), Color(0.91, 0.75, 0.38, 0.6)))
	th.set_stylebox("hover", "PopupMenu", mk.call(Color(0.91, 0.75, 0.38, 0.2), Color(0, 0, 0, 0)))
	th.set_font_size("font_size", "PopupMenu", 16)
	th.set_color("font_color", "Label", TEXT)
	th.set_font_size("font_size", "Label", 16)
	var track := StyleBoxFlat.new()   # Schieberegler: dunkle Spur, goldene Füllung, runder Knopf
	track.bg_color = Color(0.05, 0.035, 0.022, 0.8)
	track.set_corner_radius_all(4)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := track.duplicate()
	fill.bg_color = Color(0.91, 0.75, 0.38, 0.85)
	var fill_h := track.duplicate()
	fill_h.bg_color = Color(0.98, 0.83, 0.48)
	th.set_stylebox("slider", "HSlider", track)
	th.set_stylebox("grabber_area", "HSlider", fill)
	th.set_stylebox("grabber_area_highlight", "HSlider", fill_h)
	th.set_icon("grabber", "HSlider", _knob(false))
	th.set_icon("grabber_highlight", "HSlider", _knob(true))
	var sep := StyleBoxLine.new()   # feine goldene Trennlinie
	sep.color = Color(0.91, 0.75, 0.38, 0.3)
	sep.thickness = 1
	th.set_stylebox("separator", "HSeparator", sep)
	th.set_constant("separation", "HSeparator", 14)
	return th

# goldener Abschnittstitel mit feiner Linie
func _section(vb: Control, txt: String) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	vb.add_child(hb)
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", GOLD)
	hb.add_child(l)
	var line := ColorRect.new()
	line.color = Color(0.79, 0.64, 0.29, 0.35)
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(line)

func _window(min_w := 520.0) -> VBoxContainer:
	close()
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_backdrop(root, 0.72)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _glass())
	p.theme = _modern_theme()
	p.custom_minimum_size = Vector2(min_w, 0)
	center.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	p.add_child(vb)
	_win = root
	_fit_window.call_deferred(p)
	return vb

# Fenster, die höher oder breiter als der Bildschirm sind (kleine Auflösung, Windows-Skalierung),
# werden passend verkleinert – so bleibt z. B. der Zurück-Knopf immer erreichbar.
func _fit_window(p: Control) -> void:
	if not is_instance_valid(p):
		return
	await get_tree().process_frame   # Größe erst nach dem Aufbau des Inhalts bekannt
	if not is_instance_valid(p):
		return
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var sz: Vector2 = p.get_combined_minimum_size().max(p.size)
	var k := minf(1.0, minf((vs.y - 24.0) / maxf(sz.y, 1.0), (vs.x - 24.0) / maxf(sz.x, 1.0)))
	if k >= 1.0:
		p.scale = Vector2.ONE
		return
	# Drehpunkt so wählen, dass das verkleinerte Fenster genau in der Bildschirmmitte steht
	# (ein zu großes Fenster setzt der CenterContainer an den oberen Rand)
	var pos: Vector2 = p.position
	var want: Vector2 = (vs - sz * k) * 0.5 - pos
	p.pivot_offset = Vector2(want.x / (1.0 - k) if sz.x * k < vs.x and pos.x != want.x else sz.x * 0.5, want.y / (1.0 - k))
	p.scale = Vector2(k, k)

func close() -> void:
	if _win:
		_win.queue_free()
	_win = null

func _label(vb: Control, txt: String, size := 16, col := TEXT, center := false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if size >= 26 and col == GOLD:
		l.add_theme_font_override("font", _font("title"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(l)
	return l

func _button(vb: Control, txt: String, cb: Callable, translate := true) -> Button:
	var b := Button.new()
	b.text = txt
	if not translate:
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.custom_minimum_size = Vector2(0, 46)
	b.add_theme_font_size_override("font_size", 18)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(cb)
	vb.add_child(b)
	return b

# ---------- Intro beim Programmstart: Odenforge-Logo, dann der Spieltitel ----------
# 3D-Schmiede (Intro3D): drei Hammerschläge lassen ODENFORGE aufglühen, Kamera fährt aufs Wappen →
# „präsentiert“ → Ausblenden → „Ein Tal erwacht“ in der echten Spielwelt (_intro_world) → Hauptmenü.
# Jede Taste oder ein Klick überspringt.
var _intro: Control
var _intro_done: Callable

func play_intro(done: Callable) -> void:
	_intro_done = done
	_intro = Control.new()
	_intro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_intro)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.015)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro.add_child(bg)
	# 3D-Szene „Hammerschlag am Amboss“ (Kingman 04.12.): Odenforge-Wappen entsteht in der Schmiede
	var svc := SubViewportContainer.new()
	svc.set_anchors_preset(Control.PRESET_FULL_RECT)
	svc.stretch = true
	svc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro.add_child(svc)
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	svc.add_child(sv)
	var scene := Intro3D.new()
	sv.add_child(scene)
	var pres := Label.new()
	pres.text = tr("INTRO_PRESENTS")
	pres.set_anchors_preset(Control.PRESET_FULL_RECT)
	pres.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pres.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	pres.position.y = -get_viewport().get_visible_rect().size.y * 0.06
	pres.add_theme_font_size_override("font_size", 24)
	pres.add_theme_color_override("font_color", Color(0.85, 0.72, 0.45))
	pres.modulate.a = 0.0
	_intro.add_child(pres)
	var sfx = main.get_node_or_null("Sfx") if main else null
	var tw := create_tween()
	var last := 0.0
	for s in Intro3D.STRIKES:   # Amboss-Klang genau zu den drei Schlägen
		tw.tween_interval(float(s) - last)
		tw.tween_callback(func(): if sfx: sfx.play("anvil", -3.0))
		last = float(s)
	tw.tween_interval(5.3 - last)
	tw.tween_property(pres, "modulate:a", 1.0, 0.6)
	tw.tween_interval(Intro3D.LENGTH - 5.9)
	tw.tween_property(svc, "modulate:a", 0.0, 0.7)
	tw.parallel().tween_property(pres, "modulate:a", 0.0, 0.7)
	tw.tween_callback(func(): svc.queue_free(); pres.queue_free(); _intro_world(sfx))   # Amboss-Szene weg, die echte Spielwelt erscheint
	_intro.set_meta("tween", tw)
	_intro.gui_input.connect(func(e): if (e is InputEventMouseButton and e.pressed) or (e is InputEventKey and e.pressed): _end_intro())

# zweiter Teil (Kingman 05.12.: „brillant“): „Ein Tal erwacht“ – in der echten Spielwelt.
# Morgenlicht, die Kamera gleitet tief vom Fluss heran und zieht einen Bogen ums Haupthaus; dabei wächst
# Haus um Haus ein Dorf aus dem Boden. Der goldene Titel erscheint Buchstabe für Buchstabe, ein Lichtstreif
# läuft darüber – dann gleitet er an seinen Platz im Hauptmenü, und das Menü blendet ein.
const IW_LEN := 9.2
const IW_RISE := 1.3      # erstes Haus
const IW_RISE_STEP := 0.26
const IW_TITLE := 5.5
var village: MenuVillage
var _iw := {}             # Zustand des Welt-Intros (leer = läuft nicht)

func _menu_pose() -> Dictionary:
	var yaw := 0.78
	var hq := Vector3.ZERO
	return {"yaw": yaw, "pitch": 0.5, "dist": 46.0, "target": hq - Vector3(cos(yaw), 0, -sin(yaw)) * 9.0}

func _set_pose(p: Dictionary) -> void:
	var rig = main.get_node_or_null("Kamera")
	if rig:
		rig.yaw = p.yaw
		rig.pitch = p.pitch
		rig.dist = p.dist
		rig.target = Vector3(p.target.x, rig.target.y, p.target.z)

func _intro_world(sfx) -> void:
	if _intro == null or not is_instance_valid(_intro):
		return
	var old: Tween = _intro.get_meta("tween")
	if old and old.is_valid():
		old.kill()
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var k := clampf(minf(vs.y / 1080.0, vs.x / 1700.0), 0.62, 1.3)
	var sun: DirectionalLight3D = null
	var env: Environment = null
	for c in main.get_children():
		if c is DirectionalLight3D:
			sun = c
		elif c is WorldEnvironment:
			env = c.environment
	var sky: ProceduralSkyMaterial = env.sky.sky_material if env and env.sky else null
	_iw = {"t": 0.0, "sfx": sfx, "sun": sun, "env": env, "sky": sky, "k": k, "horn": false, "menu": false}
	if sun:
		_iw.sun0 = [sun.rotation_degrees, sun.light_color, sun.light_energy]
	if env:
		_iw.env0 = [env.fog_density, env.fog_light_color, env.ambient_light_energy]
	if sky:
		_iw.sky0 = [sky.sky_top_color, sky.sky_horizon_color]
	# schwarze Blende (blendet auf) – der dunkle Hintergrund vom Amboss-Teil wird dazu weiterbenutzt
	_iw.black = _intro.get_child(0)
	# weicher dunkler Schein hinter dem Titel
	var halo := TextureRect.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.02, 0.012, 0.005, 0.92), Color(0.02, 0.012, 0.005, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	halo.texture = gt
	halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	halo.modulate.a = 0.0
	_intro.add_child(halo)
	_iw.halo = halo
	# Titel aus einzelnen Buchstaben (gleiche Schrift wie im Menü, nur größer)
	var f := _font("title")
	var fs := int(150 * k)
	var word := "Valewright"
	var tc := Control.new()
	tc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro.add_child(tc)
	var sh := ShaderMaterial.new()
	sh.shader = load("res://shaders/title_shine.gdshader")
	var letters: Array = []
	for i in word.length():
		var l := Label.new()
		l.text = word[i]
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.add_theme_font_override("font", f)
		l.add_theme_font_size_override("font_size", fs)
		l.add_theme_color_override("font_color", GOLD)
		l.add_theme_color_override("font_outline_color", Color(0.2, 0.12, 0.04, 0.9))
		l.add_theme_constant_override("outline_size", int(8 * k))
		l.material = sh
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.position = Vector2(f.get_string_size(word.substr(0, i), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, 0)
		l.modulate.a = 0.0
		tc.add_child(l)
		letters.append(l)
	var tw := f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var th := f.get_height(fs)
	_iw.tc = tc
	_iw.letters = letters
	_iw.shine = sh
	_iw.pos0 = Vector2((vs.x - tw) * 0.5, vs.y * 0.34 - th * 0.5)
	_iw.pos1 = Vector2(120.0 * k, 84.0 * k)       # Platz des Titels im Hauptmenü
	_iw.sc1 = float(int(112 * k)) / float(fs)
	tc.position = _iw.pos0
	halo.size = Vector2(tw * 1.7, th * 2.6)
	halo.position = Vector2((vs.x - halo.size.x) * 0.5, vs.y * 0.34 - halo.size.y * 0.5 + th * 0.2)
	var sub := _plain(_intro, tr("GAME_SUBTITLE").to_upper().replace(". ", "  ·  ").trim_suffix("."), _font("Medium"), int(26 * k), TEXT)
	sub.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	sub.add_theme_constant_override("outline_size", int(6 * k))
	sub.size = Vector2(vs.x, 40 * k)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(0, _iw.pos0.y + th * 1.02)
	sub.modulate.a = 0.0
	_iw.sub = sub
	# Kino-Balken oben und unten
	var bars: Array = []
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.size = Vector2(vs.x, vs.y * 0.1)
		_intro.add_child(bar)
		bars.append(bar)
	_iw.bars = bars
	_iw.vs = vs
	_intro.move_child(_iw.black, -1)   # Blende liegt über allem
	if village:
		village.set_all(0.0)
	# Ton „Melodie“ (Kingman 05.12., Variante B): jedes Haus spielt einen Glockenton, die Töne steigen mit dem Dorf,
	# darunter Streicher und Morgengeräusche, zum Titel ein Bläser-Akkord mit Glitzern. Fertig gemischt im Takt
	# der Bilder (sounds/intro_tal.ogg, Hörprobe Intro-Ton-B_Melodie.mp3) – ersetzt die einzelnen Klopfer und das Horn.
	var snd: AudioStream = load("res://sounds/intro_tal.ogg")
	if snd:
		var ap := AudioStreamPlayer.new()
		ap.stream = snd
		ap.volume_db = -2.0
		add_child(ap)
		ap.play()
		ap.finished.connect(ap.queue_free)
		_iw.audio = ap
	_intro_set(0.0)

static func _ez(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

func _intro_set(t: float) -> void:
	_iw.t = t
	var vs: Vector2 = _iw.vs
	(_iw.black as ColorRect).color.a = 1.0 - _ez(t / 1.1)
	# Morgenlicht → Tag
	var sk := _ez(t / 6.2)
	var sun: DirectionalLight3D = _iw.sun
	if sun:
		var r0: Vector3 = _iw.sun0[0]
		sun.rotation_degrees = Vector3(lerpf(-13.0, r0.x, sk), r0.y, r0.z)
		sun.light_color = Color(1.0, 0.6, 0.34).lerp(_iw.sun0[1], sk)
		sun.light_energy = lerpf(1.05, _iw.sun0[2], sk)
	var env: Environment = _iw.env
	if env:
		env.fog_density = lerpf(0.0065, _iw.env0[0], _ez(t / 4.5))
		env.fog_light_color = Color(1.0, 0.72, 0.5).lerp(_iw.env0[1], sk)
		env.ambient_light_energy = lerpf(0.26, _iw.env0[2], sk)
	var sky: ProceduralSkyMaterial = _iw.sky
	if sky:
		sky.sky_top_color = Color(0.3, 0.36, 0.6).lerp(_iw.sky0[0], sk)
		sky.sky_horizon_color = Color(1.0, 0.66, 0.42).lerp(_iw.sky0[1], sk)
	# Kamera: tief vom Fluss her → Bogen ums Dorf → Menü-Blick (eine weiche Kurve durch drei Punkte)
	var c: Dictionary = _menu_pose()
	var ter = main.terrain
	var a := {"yaw": c.yaw + 1.75, "pitch": 0.17, "dist": 27.0, "target": Vector3(clampf(ter.river_x(6.0), -40.0, 40.0) * 0.72, 0, 6.0)}
	var b := {"yaw": c.yaw + 0.85, "pitch": 0.3, "dist": 35.0, "target": Vector3(2.0, 0, 1.0)}
	var u := _ez(t / 6.6)
	var p := {}
	for key in ["yaw", "pitch", "dist"]:
		p[key] = lerpf(lerpf(a[key], b[key], u), lerpf(b[key], c[key], u), u)
	p.target = (a.target as Vector3).lerp(b.target, u).lerp((b.target as Vector3).lerp(c.target, u), u)
	_set_pose(p)
	# Dorf wächst
	if village:
		for i in village.count():
			var d := t - (IW_RISE + i * IW_RISE_STEP)
			village.rise(i, d / 0.6)
	# Titel: Buchstaben fallen an ihren Platz
	var letters: Array = _iw.letters
	var kk: float = _iw.k
	for i in letters.size():
		var d := (t - IW_TITLE - i * 0.075) / 0.42
		var l: Label = letters[i]
		l.modulate.a = _ez(d * 1.6)
		var e := clampf(d, 0.0, 1.0)
		var back := 1.0 + 2.6 * pow(e - 1.0, 3) + 1.6 * pow(e - 1.0, 2)
		l.position.y = -46.0 * kk * (1.0 - back)
	(_iw.halo as Control).modulate.a = _ez((t - IW_TITLE) / 0.8) * (1.0 - _ez((t - 7.5) / 0.6))
	(_iw.shine as ShaderMaterial).set_shader_parameter("pos", lerpf(-0.15, 1.2, clampf((t - 6.5) / 0.95, 0.0, 1.0)) if t > 6.5 else -1.0)
	(_iw.sub as Label).modulate.a = _ez((t - 6.6) / 0.6) * (1.0 - _ez((t - 7.4) / 0.4))
	# Titel gleitet an seinen Platz im Menü, Balken fahren weg, Menü blendet ein
	var gl := _ez((t - 7.6) / 0.95)
	var tc: Control = _iw.tc
	tc.position = (_iw.pos0 as Vector2).lerp(_iw.pos1, gl)
	tc.scale = Vector2.ONE * lerpf(1.0, _iw.sc1, gl)
	var bo := _ez((t - 7.3) / 0.9)
	var bh: float = vs.y * 0.1
	(_iw.bars[0] as Control).position = Vector2(0, -bh * bo)
	(_iw.bars[1] as Control).position = Vector2(0, vs.y - bh + bh * bo)
	if t >= 8.1 and not _iw.menu:
		_iw.menu = true
		main_menu()
		_intro.get_parent().move_child(_intro, -1)   # Intro bleibt über dem Menü
		_intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _iw.menu and _win:
		_win.modulate.a = _ez((t - 8.1) / 0.7)
		tc.modulate.a = 1.0 - _ez((t - 8.75) / 0.4)
	if t >= IW_LEN:
		_end_intro()

func _unhandled_key_input(e: InputEvent) -> void:
	if _intro and is_instance_valid(_intro) and e.pressed:
		_end_intro()

func _end_intro() -> void:
	if _intro == null or not is_instance_valid(_intro):
		return
	var tw: Tween = _intro.get_meta("tween")
	if tw and tw.is_valid():
		tw.kill()
	if not _iw.is_empty():   # Licht und Himmel wieder wie im Spiel
		if _iw.sun:
			_iw.sun.rotation_degrees = _iw.sun0[0]
			_iw.sun.light_color = _iw.sun0[1]
			_iw.sun.light_energy = _iw.sun0[2]
		if _iw.env:
			_iw.env.fog_density = _iw.env0[0]
			_iw.env.fog_light_color = _iw.env0[1]
			_iw.env.ambient_light_energy = _iw.env0[2]
		if _iw.sky:
			_iw.sky.sky_top_color = _iw.sky0[0]
			_iw.sky.sky_horizon_color = _iw.sky0[1]
	var ap = _iw.get("audio")
	if ap and is_instance_valid(ap) and ap.playing and float(_iw.get("t", 0.0)) < IW_LEN - 0.1:
		var ft := create_tween()   # übersprungen: Ton sanft ausblenden statt abreißen
		ft.tween_property(ap, "volume_db", -40.0, 0.5)
		ft.tween_callback(ap.queue_free)
	var had_menu: bool = _iw.get("menu", false)
	_iw = {}
	if village:
		village.set_all(1.0)
	_intro.queue_free()
	_intro = null
	if had_menu and _win:
		_win.modulate.a = 1.0
		_set_pose(_menu_pose())
	elif _intro_done.is_valid():
		_intro_done.call()

# ---------- Tutorial: von vorn oder ab einem späteren Kapitel ----------
func tutorial_menu() -> void:
	var vb := _window(460)
	_label(vb, "MENU_TUTORIAL", 30, GOLD, true)
	_label(vb, "TUTM_HINT", 15, TEXT, true)
	vb.add_child(HSeparator.new())
	for row in [[0, "TUTM_START"], [4, "TUTM_CH4"], [5, "TUTM_CH5"], [6, "TUTM_CH6"]]:
		var ch: int = row[0]
		_button(vb, row[1], func(): Session.new_game({"mode": "tutorial", "ais": 0, "diff": "leicht", "seed": 4711, "mission": -1, "tempo": "schnell", "tut_chapter": ch}))
	_button(vb, "UI_BACK", main_menu)

# ---------- Hauptmenü ----------
# Neues Design (Kingman 04.12.): Menü links auf weichgezeichnetem, dunklem Verlauf, rechts bleibt die Spielwelt frei.
# Großer Titel, „Weiterspielen“ mit dem letzten Spielstand, Menüpunkte als schlichte Schrift (goldener Balken unter
# der Maus), unten links Version + Sprache, oben rechts Odenforge, unten rechts „Neu in …“.
func main_menu() -> void:
	close()
	if not Session.started and _iw.is_empty():
		_set_pose(_menu_pose())
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var k := clampf(minf(vs.y / 1080.0, vs.x / 1700.0), 0.62, 1.3)   # alles mit der Bildschirmgröße mitwachsen lassen
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _modern_theme()
	add_child(root)
	_win = root
	var bd := _backdrop(root, 0.93, 0.27)   # Spiel mischt Farben linear – darum hohe Werte
	bd.mouse_filter = Control.MOUSE_FILTER_IGNORE   # rechts bleibt die Welt sichtbar
	var X := 120.0 * k
	var col := VBoxContainer.new()
	col.position = Vector2(X, 84.0 * k)
	col.add_theme_constant_override("separation", 0)
	root.add_child(col)
	var title := _plain(col, "Valewright", _font("title"), int(112 * k), GOLD)
	title.add_theme_constant_override("line_spacing", 0)
	_plain(col, tr("GAME_SUBTITLE").to_upper().replace(". ", " · ").trim_suffix("."), _font("Medium"), int(19 * k), TEXT)
	_gap(col, 14 * k)
	var line := ColorRect.new()
	line.color = GOLD
	line.custom_minimum_size = Vector2(84 * k, maxf(2.0, 3.0 * k))
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(line)
	_gap(col, 44 * k)
	# Weiterspielen – nur, wenn es einen Spielstand gibt
	var last := _last_save()
	if last != "":
		_continue_button(col, last, k)
		_gap(col, 30 * k)
	var items := [["MENU_NEW", new_game_menu], ["MENU_CAMPAIGN", campaign_menu], ["MENU_TUTORIAL", tutorial_menu],
		["MENU_LOAD", func(): load_menu(false)], ["MENU_SETTINGS", func(): settings_menu(false)],
		["MENU_ACH", func(): achievements_page(false)], ["MENU_HELP", func(): help_page(false)], ["MENU_ABOUT", func(): about_page(false)]]
	for it in items:
		_menu_item(col, _no_icon(tr(it[0])), it[1], k, 25, TEXT)
	if OS.get_name() != "Web":
		_gap(col, 12 * k)
		var sep := ColorRect.new()
		sep.color = Color(GOLD, 0.35)
		sep.custom_minimum_size = Vector2(300 * k, 1)
		sep.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		col.add_child(sep)
		_gap(col, 10 * k)
		_menu_item(col, _no_icon(tr("MENU_QUIT")), func(): get_tree().quit(), k, 22, Color(0.77, 0.72, 0.63))
	# unten links: Version, Altersfreigabe, Sprache
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", int(22 * k))
	foot.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	foot.offset_left = X
	foot.offset_top = -60.0 * k
	foot.offset_bottom = -30.0 * k
	foot.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(foot)
	var dim := Color(0.77, 0.72, 0.63)
	_plain(foot, BuildInfo.VERSION + "  ·  " + BuildInfo.STAMP, _font("Regular"), int(15 * k), dim)
	_plain(foot, tr("AGE_BADGE"), _font("Regular"), int(15 * k), Color(GOLD, 0.85))   # Alterskennzeichnung (JMStV)
	var lang := HBoxContainer.new()
	lang.add_theme_constant_override("separation", 2)
	foot.add_child(lang)
	for code in ["de", "en"]:
		var on := TranslationServer.get_locale().begins_with(code)
		var b := _flat_btn(lang, code.to_upper(), _font("Bold" if on else "Regular"), int(15 * k), GOLD if on else dim)
		b.pressed.connect(func(): I18n.set_language(code); main_menu())
		if code == "de":
			_plain(lang, "|", _font("Regular"), int(15 * k), dim)
	# oben rechts: ein Spiel von Odenforge
	var by := HBoxContainer.new()
	by.add_theme_constant_override("separation", int(12 * k))
	by.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	by.offset_right = -60.0 * k
	by.offset_top = 40.0 * k
	by.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	root.add_child(by)
	var byv := VBoxContainer.new()
	byv.add_theme_constant_override("separation", -4)
	by.add_child(byv)
	var l1 := _plain(byv, tr("MENU_BY"), _font("Regular"), int(14 * k), TEXT)
	l1.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var l2 := _plain(byv, "ODENFORGE", _font("title"), int(26 * k), GOLD)
	l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var logo := TextureRect.new()
	logo.texture = load("res://icon.svg")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(54, 54) * k
	by.add_child(logo)
	# unten rechts: Neuerungen dieser Version
	var news := tr("NEWS_LINES")
	if news != "NEWS_LINES" and vs.x >= 1100.0:
		var card := PanelContainer.new()
		var cs := _glass(0.72, 18)
		cs.shadow_size = 0
		cs.set_content_margin_all(26 * k)
		card.add_theme_stylebox_override("panel", cs)
		card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		card.offset_right = -60.0 * k
		card.offset_bottom = -70.0 * k
		card.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		card.grow_vertical = Control.GROW_DIRECTION_BEGIN
		root.add_child(card)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", int(8 * k))
		card.add_child(cv)
		_plain(cv, (tr("NEWS_T") % BuildInfo.VERSION).to_upper(), _font("Bold"), int(14 * k), GOLD)
		_gap(cv, 4 * k)
		for ln in news.split("\n"):
			if ln.strip_edges() != "":
				_plain(cv, "•  " + ln.strip_edges(), _font("Regular"), int(19 * k), TEXT)

# Emoji vorn weglassen („🆕 Neues Spiel“ → „Neues Spiel“) – das Hauptmenü kommt ohne Bildzeichen aus
func _no_icon(t: String) -> String:
	t = t.strip_edges()
	while t.length() > 0 and t.unicode_at(0) > 0x2000:
		var sp := t.find(" ")
		t = t.substr(sp + 1).strip_edges() if sp >= 0 else ""
	return t

# Text ohne Übersetzung (schon übersetzt) in fester Schrift
func _plain(par: Control, txt: String, f: Font, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	par.add_child(l)
	return l

func _gap(par: Control, h: float) -> void:
	var g := Control.new()
	g.custom_minimum_size = Vector2(0, h)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	par.add_child(g)

func _flat_btn(par: Control, txt: String, f: Font, size: int, col: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.flat = true
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.add_theme_font_override("font", f)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", col)
	b.add_theme_color_override("font_hover_color", GOLD)
	var e := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		b.add_theme_stylebox_override(st, e)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	par.add_child(b)
	return b

# Menüpunkt: schlichte Schrift; unter der Maus goldener Balken links, leichter Schimmer und Pfeil
func _menu_item(par: Control, txt: String, cb: Callable, k: float, size: int, col: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(440 * k, 56 * k)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.add_theme_font_override("font", _font("Regular"))
	b.add_theme_font_size_override("font_size", int(size * k))
	b.add_theme_color_override("font_color", col)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_focus_color", col)
	var n := StyleBoxEmpty.new()
	n.content_margin_left = 26 * k
	var h := StyleBoxTexture.new()   # Schimmer von links nach rechts auslaufend + goldener Balken
	h.texture = _hover_tex()
	h.content_margin_left = 26 * k
	for st in ["normal", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, n)
	for st in ["hover", "pressed", "hover_pressed"]:
		b.add_theme_stylebox_override(st, h)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.mouse_entered.connect(func(): b.text = txt + "   ›")
	b.mouse_exited.connect(func(): b.text = txt)
	b.pressed.connect(cb)
	par.add_child(b)
	return b

var _knobs := {}
func _knob(hi: bool) -> ImageTexture:
	if _knobs.has(hi):
		return _knobs[hi]
	var n := 20
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length()
			var c := Color(1.0, 0.9, 0.6) if hi else Color(0.96, 0.86, 0.62)
			if d > n * 0.5 - 2.5:
				c = Color(0.55, 0.4, 0.15)
			c.a = clampf(n * 0.5 - d, 0.0, 1.0)
			img.set_pixel(x, y, c)
	_knobs[hi] = ImageTexture.create_from_image(img)
	return _knobs[hi]

var _hover_t: ImageTexture
func _hover_tex() -> ImageTexture:
	if _hover_t:
		return _hover_t
	var w := 256
	var img := Image.create(w, 4, false, Image.FORMAT_RGBA8)
	for x in w:
		var c := Color(0.92, 0.75, 0.38, 0.22 * (1.0 - float(x) / w))
		if x < 5:
			c = Color(0.93, 0.75, 0.38, 1.0)
		for y in 4:
			img.set_pixel(x, y, c)
	_hover_t = ImageTexture.create_from_image(img)
	return _hover_t

# neuester Spielstand (Autosave oder eigener Platz)
func _last_save() -> String:
	var best := ""
	var best_d := ""
	for slot in ["auto", "auto2", "auto3", "1", "2", "3"]:
		var info = Session.slot_info(slot)
		if info == null or not (info is Dictionary):
			continue
		var d := String(info.get("date", ""))
		if d > best_d:
			best_d = d
			best = slot
	return best

func _slot_name(slot: String) -> String:
	if slot == "auto":
		return tr("SLOT_AUTO")
	if slot.begins_with("auto"):
		return tr("SLOT_AUTO_OLD") % (2 if slot == "auto2" else 3)
	return tr("SLOT_N") % int(slot)

func _continue_button(par: Control, slot: String, k: float) -> void:
	var info: Dictionary = Session.slot_info(slot)
	var b := Button.new()
	b.custom_minimum_size = Vector2(430 * k, 78 * k)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var mk := func(c: Color) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.set_corner_radius_all(int(39 * k))
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = 10
		return sb
	b.add_theme_stylebox_override("normal", mk.call(Color(0.925, 0.75, 0.38)))
	b.add_theme_stylebox_override("hover", mk.call(Color(0.98, 0.83, 0.48)))
	b.add_theme_stylebox_override("pressed", mk.call(Color(0.85, 0.68, 0.32)))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.pressed.connect(func(): Session.load_game(slot))
	par.add_child(b)
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 34 * k
	hb.add_theme_constant_override("separation", int(18 * k))
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)
	var dark := Color(0.16, 0.1, 0.05)
	var play := _plain(hb, "▶", _font("Regular"), int(24 * k), dark)
	play.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	play.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", int(-4 * k))
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)
	var t1 := _plain(vb, tr("MENU_CONTINUE_GAME"), _font("Bold"), int(26 * k), dark)
	t1.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	var date := String(info.get("date", ""))   # „2026-12-04 23:10:05“ → „04.12. · 23:10“
	if date.length() >= 16:
		date = "%s.%s. · %s" % [date.substr(8, 2), date.substr(5, 2), date.substr(11, 5)]
	var mins := int(float(info.get("time", 0.0)) / 60.0)
	var play_t := ("%d h %02d min" % [mins / 60, mins % 60]) if mins >= 60 else ("%d min" % mins)
	var t2 := _plain(vb, tr("CONT_INFO") % [_slot_name(slot), date, play_t], _font("Medium"), int(15 * k), Color(0.36, 0.24, 0.1))
	t2.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))

# ---------- Neues Spiel ----------
func new_game_menu() -> void:
	var outer := _window(0)
	var pc: PanelContainer = outer.get_parent()
	pc.add_theme_stylebox_override("panel", _glass())
	pc.theme = _modern_theme()
	_label(outer, "MENU_NEW", 32, GOLD, true)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 28)
	outer.add_child(cols)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	vb.custom_minimum_size = Vector2(470, 0)
	cols.add_child(vb)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	cols.add_child(right)
	var c := {"mode": "free", "ais": 1, "diff": "leicht", "seed": randi() % 100000, "mission": 0, "victory": "conquest"}
	_section(vb, tr("NG_VICTORY"))
	var ov := OptionButton.new()
	var vkeys := ["conquest", "economy", "territory", "endless"]
	for k in vkeys:
		ov.add_item(tr("VIC_" + k.to_upper()))
	vb.add_child(ov)
	var vdesc := _label(vb, tr("VICD_CONQUEST"), 13)
	ov.item_selected.connect(func(i): c.victory = vkeys[i]; vdesc.text = tr("VICD_" + String(vkeys[i]).to_upper()))
	_section(vb, tr("NG_AIS"))
	var ob := OptionButton.new()
	for i in 4:
		ob.add_item(str(i), i)
	ob.selected = 1
	vb.add_child(ob)
	# je Gegner eigene Stärke und eigenes Verhalten
	c.ai_list = []
	var rows: Array = []
	var names := ["AI_RABENECK", "AI_HOHENSTEIN", "AI_WALDBRUNN"]
	for i in 3:
		var a := {"diff": "leicht", "peaceful": false}
		c.ai_list.append(a)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		var nl := Label.new()
		nl.text = names[i]
		nl.custom_minimum_size = Vector2(250, 0)
		nl.add_theme_color_override("font_color", [Color(1, 0.45, 0.4), Color(1, 0.85, 0.3), Color(0.8, 0.55, 1)][i])
		hb.add_child(nl)
		var od := OptionButton.new()
		for k in ["leicht", "mittel", "schwer"]:
			od.add_item(tr("DIFF_" + k.to_upper()))
		od.item_selected.connect(func(j): a.diff = ["leicht", "mittel", "schwer"][j])
		hb.add_child(od)
		var pb := OptionButton.new()
		pb.add_item(tr("AI_AGGRESSIVE"))
		pb.add_item(tr("AI_PEACEFUL"))
		pb.item_selected.connect(func(j): a.peaceful = j == 1)
		hb.add_child(pb)
		hb.visible = i < 1
		vb.add_child(hb)
		rows.append(hb)
	ob.item_selected.connect(func(i):
		c.ais = i
		for k in 3:
			rows[k].visible = k < i)
	_label(vb, "NG_AI_HINT", 12)
	_section(vb, tr("NG_MAP"))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 6)
	vb.add_child(g)
	# große Kartenvorschau rechts, in einem eigenen Glasrahmen
	var pf := PanelContainer.new()
	var fsb := _glass(0.6, 14)
	fsb.shadow_size = 0
	fsb.set_content_margin_all(14)
	pf.add_theme_stylebox_override("panel", fsb)
	right.add_child(pf)
	var prev := TextureRect.new()
	prev.custom_minimum_size = Vector2(360, 360)
	prev.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	prev.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pf.add_child(prev)
	var legend := Label.new()
	legend.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	legend.text = tr("NG_LEGEND")
	legend.add_theme_font_size_override("font_size", 13)
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(legend)
	var redraw := func(): prev.texture = _map_preview(c)
	var opts := [
		["size", "MG_SIZE", ["klein", "mittel", "gross", "riesig"], 1],
		["terrain", "MG_TERRAIN", ["flach", "huegel", "gebirge", "gemischt"], 3],
		["water", "MG_WATER", ["wenig", "normal", "viel"], 1],
		["forest", "MG_FOREST", ["licht", "normal", "dicht"], 1],
		["res", "MG_RES", ["knapp", "normal", "reich"], 1],
		["start", "MG_START", ["wenig", "normal", "viel"], 1],
		["tempo", "MG_TEMPO", ["gemuetlich", "normal", "schnell"], 1],
		["modus", "MG_MODUS", ["kampf", "frieden"], 0],
		["unlock", "MG_UNLOCK", ["schritt", "alle"], 0],
	]
	c.map_m = MAP_M["mittel"]
	for o in opts:
		var key: String = o[0]
		var vals: Array = o[2]
		c[key] = vals[o[3]]
		var l := Label.new()
		l.text = tr(o[1])
		g.add_child(l)
		var ob2 := OptionButton.new()
		ob2.custom_minimum_size = Vector2(0, 34)
		ob2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for v in vals:
			ob2.add_item(tr("MGV_" + String(v).to_upper()))
		ob2.selected = o[3]
		ob2.item_selected.connect(func(i):
			c[key] = vals[i]
			if key == "size":
				c.map_m = MAP_M[vals[i]]
			redraw.call())
		g.add_child(ob2)
	var sl := Label.new()
	sl.text = tr("MG_SEED")
	g.add_child(sl)
	var sh := HBoxContainer.new()
	var sp := SpinBox.new()
	sp.max_value = 99999
	sp.value = c.seed
	sp.value_changed.connect(func(v): c.seed = int(v); redraw.call())
	sh.add_child(sp)
	var rb := Button.new()
	rb.text = "🎲"
	rb.pressed.connect(func(): sp.value = randi() % 100000)
	sh.add_child(rb)
	var cb := Button.new()
	cb.text = tr("NG_MAP_CLASSIC")
	cb.pressed.connect(func(): sp.value = 4711)
	sh.add_child(cb)
	g.add_child(sh)
	redraw.call()
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(spacer)
	var st := _button(right, "NG_START", func(): Session.new_game(c))
	st.custom_minimum_size = Vector2(0, 56)
	st.add_theme_font_size_override("font_size", 22)
	var sbs := StyleBoxFlat.new()
	sbs.bg_color = Color(0.55, 0.38, 0.12)
	sbs.border_color = Color(0.95, 0.8, 0.45)
	sbs.set_border_width_all(2)
	sbs.set_corner_radius_all(10)
	st.add_theme_stylebox_override("normal", sbs)
	var sbh: StyleBoxFlat = sbs.duplicate()
	sbh.bg_color = Color(0.68, 0.48, 0.16)
	st.add_theme_stylebox_override("hover", sbh)
	st.add_theme_color_override("font_color", Color(1, 0.96, 0.85))
	_button(right, "UI_BACK", main_menu)

# ---------- Kampagne ----------
func campaign_menu() -> void:
	var vb := _window(620)
	_label(vb, "📜 " + tr("CAMPAIGN_TITLE"), 30, GOLD, true)
	_label(vb, "CAMPAIGN_BOOK1", 18, GOLD, true)
	for ch in main.missions.CHAPTERS:
		var id: int = ch.id
		var locked: bool = id > 1 and not Session.campaign.get(str(id - 1), false)
		var done: bool = Session.campaign.get(str(id), false)
		var card := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0.25)
		sb.border_color = Color(0.79, 0.64, 0.29, 0.6)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(10)
		sb.set_content_margin_all(12)
		card.add_theme_stylebox_override("panel", sb)
		card.modulate = Color(1, 1, 1, 0.55) if locked else Color.WHITE
		vb.add_child(card)
		var cv := VBoxContainer.new()
		card.add_child(cv)
		_label(cv, "%s %s %d: %s %s" % [ch.icon, tr("UI_CHAPTER"), id, tr(ch.key + "_NAME"), "✔" if done else ""], 19, GOLD)
		if locked:
			_label(cv, tr("CH_LOCKED") % (id - 1))
		else:
			_label(cv, tr(ch.key + "_STORY"), 14)
			var c2: Dictionary = ch.cfg.duplicate()
			c2.merge({"mode": "mission", "mission": id})
			_button(cv, "CH_START", func(): Session.new_game(c2))
	_button(vb, "UI_BACK", main_menu)

# ---------- Laden / Speichern ----------
func load_menu(in_game: bool) -> void:
	var vb := _window(480)
	_label(vb, "MENU_LOAD", 28, GOLD, true)
	for slot in ["auto", "auto2", "auto3", "1", "2", "3"]:
		var info = Session.slot_info(slot)
		if slot in ["auto2", "auto3"] and info == null:
			continue
		var name: String = tr("SLOT_AUTO") if slot == "auto" else (tr("SLOT_AUTO_OLD") % (2 if slot == "auto2" else 3) if slot.begins_with("auto") else tr("SLOT_N") % int(slot))
		var txt := "%s – %s" % [name, tr("SLOT_EMPTY") if info == null else String(info.get("date", ""))]
		var b := _button(vb, txt, func(): Session.load_game(slot), false)
		b.disabled = info == null
		_thumb(b, slot)
	_button(vb, "UI_BACK", pause_menu if in_game else main_menu)

# kleines Vorschaubild des Spielstands auf dem Knopf
func _thumb(b: Button, slot: String) -> void:
	var f := Session.save_path(slot).replace(".json", ".png")
	if not FileAccess.file_exists(f) or Session.slot_info(slot) == null:
		return
	var im := Image.load_from_file(f)
	if im == null or im.is_empty():
		return
	im.resize(128, 72, Image.INTERPOLATE_BILINEAR)
	b.icon = ImageTexture.create_from_image(im)
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, 84)

func save_menu() -> void:
	var vb := _window(480)
	_label(vb, "MENU_SAVE", 28, GOLD, true)
	for slot in ["1", "2", "3"]:
		var info = Session.slot_info(slot)
		var txt := "%s – %s" % [tr("SLOT_N") % int(slot), tr("SLOT_EMPTY") if info == null else String(info.get("date", ""))]
		var sb := _button(vb, txt, func():
			main.savegame.save(slot)
			if shot:
				shot.save_png(Session.save_path(slot).replace(".json", ".png"))
			close()
			get_tree().paused = false, false)
		_thumb(sb, slot)
	_button(vb, "UI_BACK", pause_menu)

# ---------- Pause ----------
var shot: Image = null   # Bild der Spielszene für die Vorschau im Speicherstand

func pause_menu() -> void:
	if not get_tree().paused and DisplayServer.get_name() != "headless" and get_viewport().get_texture():
		var im := get_viewport().get_texture().get_image()
		if im and not im.is_empty():
			im.resize(192, 108, Image.INTERPOLATE_BILINEAR)
			shot = im
	get_tree().paused = true
	var vb := _window(400)
	_label(vb, "MENU_PAUSE", 28, GOLD, true)
	_button(vb, "MENU_CONTINUE", func(): close(); get_tree().paused = false)
	_button(vb, "MENU_SAVE", save_menu)
	_button(vb, "MENU_LOAD", func(): load_menu(true))
	_button(vb, "MENU_SETTINGS", func(): settings_menu(true))
	_button(vb, "MENU_ACH", func(): achievements_page(true))
	_button(vb, "MENU_HELP", func(): help_page(true))
	_button(vb, "MENU_MAIN", func(): get_tree().paused = false; Session.to_menu())

func _unhandled_input(e: InputEvent) -> void:
	if Session.started and e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE and main.builder.placing == "":
		if _win:
			close()
			get_tree().paused = false
		else:
			pause_menu()

# ---------- Ende ----------
func chapter_won(id: int) -> void:
	var vb := _window(520)
	_label(vb, "🏆", 48, GOLD, true)
	_label(vb, tr("CH_WON") % id, 26, GOLD, true)
	_label(vb, tr(main.missions.chapter(id).key + "_WIN"), 16, TEXT, true)
	if id == 4:
		_label(vb, "📜 " + tr("BOOK1_END"), 18, GOLD, true)
	var nx: Dictionary = main.missions.chapter(id + 1)
	if not nx.is_empty():
		var c2: Dictionary = nx.cfg.duplicate()
		c2.merge({"mode": "mission", "mission": id + 1})
		_button(vb, "CH_NEXT", func(): Session.new_game(c2))
	_button(vb, "CH_KEEP", close)
	_button(vb, "MENU_MAIN", Session.to_menu)

func game_end(won: bool) -> void:
	if won and main.missions.mission > 0:
		return   # Kapitel melden sich selbst über ihre Ziele
	if won and String(Session.cfg.get("victory", "conquest")) == "endless":
		return   # Endlosspiel: kein Siegfenster, einfach weiter
	if won and main.missions.won:
		return
	if won:
		main.missions.won = true
	var vb := _window(460)
	_label(vb, "👑" if won else "💀", 48, GOLD, true)
	_label(vb, "MSG_VICTORY" if won else "MSG_DEFEAT", 22, GOLD, true)
	if won:
		_label(vb, "MSG_KEEP_PLAYING", 15, TEXT, true)
		_button(vb, "CH_KEEP", close)
	_button(vb, "MENU_MAIN", Session.to_menu)

# ---------- Hilfe ----------
const HELP_TOPICS := ["START", "CONTROLS", "BUILD", "INFO", "WORKERS", "CHAINS", "HOUSES", "UNLOCK", "PEOPLE", "MINING", "BRIDGE", "MILITARY", "MARKET", "WINDOWS", "GOALS", "SAVE", "TIPS"]

func help_page(in_game: bool) -> void:
	var vb := _window(760)
	_label(vb, "MENU_HELP", 28, GOLD, true)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(720, 560)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 6)
	sc.add_child(inner)
	for k in HELP_TOPICS:
		_label(inner, "HELP_%s_T" % k, 20, GOLD)
		_label(inner, "HELP_%s" % k, 15).add_theme_constant_override("line_spacing", 3)
		inner.add_child(HSeparator.new())
	_button(vb, "UI_BACK", pause_menu if in_game else main_menu)

# ---------- Über das Spiel ----------
func achievements_page(in_game: bool) -> void:
	var vb := _window(760)
	var A = preload("res://scripts/achievements.gd")
	var done: Dictionary = {}
	var node = main.get_node_or_null("Erfolge") if main else null
	if node:
		done = node.done
	else:
		var c := ConfigFile.new()
		if c.load(A.FILE) == OK and c.has_section("erfolge"):
			for k in c.get_section_keys("erfolge"):
				done[k] = c.get_value("erfolge", k)
	_label(vb, "MENU_ACH", 30, GOLD, true)
	_label(vb, tr("ACH_COUNT") % [done.size(), A.LIST.size()], 15, TEXT, true).auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(740, 440)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	var gr := GridContainer.new()
	gr.columns = 2
	gr.add_theme_constant_override("h_separation", 10)
	gr.add_theme_constant_override("v_separation", 10)
	gr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(gr)
	for e in A.LIST:
		var id: String = e[0]
		var ok := done.has(id)
		var pc := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.25, 0.18, 0.07, 0.85) if ok else Color(0.12, 0.12, 0.12, 0.6)
		sb.border_color = GOLD if ok else Color(0.3, 0.3, 0.3)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 10; sb.content_margin_right = 10; sb.content_margin_top = 6; sb.content_margin_bottom = 6
		pc.add_theme_stylebox_override("panel", sb)
		pc.custom_minimum_size = Vector2(360, 70)
		gr.add_child(pc)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		pc.add_child(hb)
		var ic := Label.new()
		ic.text = e[1] if ok else "🔒"
		ic.add_theme_font_size_override("font_size", 32)
		ic.modulate = Color.WHITE if ok else Color(1, 1, 1, 0.5)
		hb.add_child(ic)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(tv)
		_label(tv, "ACH_" + id.to_upper(), 16, GOLD if ok else Color(0.7, 0.7, 0.7))
		var d := _label(tv, "ACHD_" + id.to_upper(), 12, TEXT if ok else Color(0.6, 0.6, 0.6))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(vb, "UI_BACK", pause_menu if in_game else main_menu)

func about_page(in_game: bool) -> void:
	var vb := _window(560)
	var logo := TextureRect.new()
	logo.texture = load("res://icon.svg")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, 110)
	vb.add_child(logo)
	_label(vb, "Valewright", 38, GOLD, true)
	_label(vb, "GAME_SUBTITLE", 17, TEXT, true)
	var ver := _label(vb, tr("ABOUT_VERSION") % (BuildInfo.VERSION + " · " + BuildInfo.STAMP), 13, TEXT, true)
	ver.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_label(vb, "AGE_RATING", 13, GOLD, true)   # Alterskennzeichnung (JMStV, Selbsteinstufung)
	vb.add_child(HSeparator.new())
	# langer Text (Beschreibung + Mitwirkende) scrollt – der Zurück-Knopf bleibt immer sichtbar
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, clampf(get_viewport().get_visible_rect().size.y - 440.0, 200.0, 420.0))
	vb.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 10)
	sc.add_child(inner)
	_label(inner, "ABOUT_TEXT", 15, TEXT, true)
	inner.add_child(HSeparator.new())
	_label(inner, "ABOUT_CREDITS_T", 18, GOLD, true)
	_label(inner, "ABOUT_CREDITS", 14, TEXT, true)
	_button(vb, "UI_BACK", pause_menu if in_game else main_menu)

# ---------- Einstellungen ----------
const SETTINGS := "user://settings.cfg"
var opts := {"music": 0.6, "ambient": 0.8, "volume": 0.8, "shadows": true, "effects": true, "cam_speed": 1.0, "language": "", "grass": "hoch",
	"preset": "hoch", "window": "vollbild", "res": "1920x1080", "vsync": true, "fps": 0, "scale": 1.0, "aa": "msaa2",
	"shadow_q": "hoch", "tree_dist": 75, "show_fps": false, "haze": false, "look": "aus", "auto_fps": true}
# Voreinstellungen: ein Klick stellt alles passend ein
const PRESETS := {
	"niedrig": {"shadows": true, "effects": false, "grass": "niedrig", "scale": 0.75, "aa": "fxaa", "shadow_q": "niedrig", "tree_dist": 45, "look": "aus"},
	"mittel": {"shadows": true, "effects": false, "grass": "mittel", "scale": 1.0, "aa": "fxaa", "shadow_q": "mittel", "tree_dist": 60, "look": "aus"},
	"hoch": {"shadows": true, "effects": true, "grass": "hoch", "scale": 1.0, "aa": "msaa2", "shadow_q": "hoch", "tree_dist": 75, "look": "aus"},
	"ultra": {"shadows": true, "effects": true, "grass": "hoch", "scale": 1.0, "aa": "msaa4", "shadow_q": "sehr_hoch", "tree_dist": 120, "look": "aus"},
	# Maximum (02.12.): alles, was der Forward+-Renderer hergibt – globale Beleuchtung, Spiegelungen, Lichtstrahlen, Tiefenunschärfe
	"maximum": {"shadows": true, "effects": true, "grass": "hoch", "scale": 1.0, "aa": "msaa4", "shadow_q": "sehr_hoch", "tree_dist": 120, "look": "voll"},
}
var _settings_tab := "allg"
var _fps_label: Label

func load_settings() -> void:
	var c := ConfigFile.new()
	if c.load(SETTINGS) == OK:
		for k in opts:
			opts[k] = c.get_value("game", k, opts[k])

func save_settings() -> void:
	var c := ConfigFile.new()
	c.load(SETTINGS)
	for k in opts:
		c.set_value("game", k, opts[k])
	c.save(SETTINGS)

func apply_settings() -> void:
	load_settings()
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, opts.volume)))
	_apply_display()
	var mus = main.get_node_or_null("Musik") if main else null
	if mus:
		mus.set_volume(float(opts.music))
	var sf = main.get_node_or_null("Sfx") if main else null
	if sf:
		sf.ambient = float(opts.get("ambient", 0.8))
	if main == null:
		return
	var sun: DirectionalLight3D = main.get_node_or_null("Sonne")
	if sun:
		sun.shadow_enabled = opts.shadows
		var sq: Array = {"niedrig": [2048, 90.0, 0], "mittel": [4096, 140.0, 1], "hoch": [4096, 180.0, 2], "sehr_hoch": [8192, 240.0, 3]}.get(String(opts.shadow_q), [4096, 180.0, 2])
		RenderingServer.directional_shadow_atlas_set_size(int(sq[0]), true)
		sun.directional_shadow_max_distance = float(sq[1])
		RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][int(sq[2])])
	for we in main.find_children("*", "WorldEnvironment", false, false):
		we.environment.ssao_enabled = opts.effects
		# Dunst in der Ferne: aus = nur der ganz leichte Grund-Dunst wie früher, an = stärker (wirkt milchiger)
		we.environment.fog_enabled = true
		we.environment.fog_density = 0.0011 if opts.haze else 0.0004
		we.environment.fog_aerial_perspective = 0.35 if opts.haze else 0.1
		_apply_look(we.environment)
	var ef = main.get_node_or_null("Effekte")
	if ef:
		ef.enabled = opts.effects
	var gr = main.get_node_or_null("Gras")
	if gr:
		gr.set_quality(String(opts.grass))
	var rig = main.get_node_or_null("Kamera")
	if rig:
		rig.pan_speed = 0.9 * opts.cam_speed
	var ter = main.get_node_or_null("Gelaende")
	if ter == null and "terrain" in main:
		ter = main.terrain
	if ter and ter.has_method("set_tree_dist"):
		ter.set_tree_dist(float(opts.tree_dist))

# Bildwirkung (Kingman, 02.12.: „das Maximum aus der Engine holen, aber mit guten FPS“).
#  aus    = wie bisher
#  mittel = indirektes Licht im Bildraum, dezenter Lichtschein, leichte Tiefenunschärfe (Miniatur-Look)
#  voll   = zusätzlich globale Beleuchtung (SDFGI), Spiegelungen im Wasser, Lichtstrahlen im Dunst
# Jede Stufe lässt sich in den Einstellungen wählen; „auto_fps“ schaltet eine Stufe zurück, wenn es ruckelt.
func _apply_look(env: Environment) -> void:
	var lv: int = {"aus": 0, "mittel": 1, "voll": 2}.get(String(opts.get("look", "aus")), 0)
	env.ssil_enabled = lv >= 1
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.9
	env.glow_enabled = lv >= 1
	env.glow_intensity = 0.35
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.15   # nur wirklich Helles (Sonne auf Wasser, weiße Wände) – kein Flackern an Gras und Bäumen
	env.glow_hdr_scale = 1.5
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	# SDFGI aus (Kingman, 03.12.): sein Lichtgitter aktualisiert sich in Scheiben entlang der Kartenachsen –
	# dabei lief ein Balken senkrecht und waagerecht übers ganze Bild. Indirektes Licht kommt bei „Maximum“ weiter von SSIL.
	env.sdfgi_enabled = false
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.4
	env.sdfgi_use_occlusion = true
	env.sdfgi_energy = 0.9
	env.ssr_enabled = lv >= 2
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.2
	env.ssr_fade_out = 2.5
	env.volumetric_fog_enabled = lv >= 2
	env.volumetric_fog_density = 0.004
	env.volumetric_fog_albedo = Color(0.9, 0.93, 0.97)
	env.volumetric_fog_anisotropy = 0.55     # Licht streut nach vorn → sichtbare Strahlen gegen die Sonne
	env.volumetric_fog_length = 220.0
	env.volumetric_fog_sky_affect = 0.0
	env.volumetric_fog_gi_inject = 0.6
	env.adjustment_contrast = 1.1 if lv >= 1 else 1.08
	var rig = main.get_node_or_null("Kamera") if main else null
	if rig and rig.get("cam"):
		if lv >= 1:
			if _dof == null:
				_dof = CameraAttributesPractical.new()
			_dof.dof_blur_far_enabled = true
			_dof.dof_blur_near_enabled = true
			_dof.dof_blur_amount = 0.045 if lv == 1 else 0.06
			rig.cam.attributes = _dof
		else:
			rig.cam.attributes = null

var _dof: CameraAttributesPractical
var _fps_t := 0.0
var _fps_n := 0
var _fps_wait := 8.0
var _menu_t := 0.0
func _process(dt: float) -> void:
	if not _iw.is_empty():
		_intro_set(float(_iw.t) + dt)
	elif not Session.started and main and (_intro == null or not is_instance_valid(_intro)):
		_menu_t += dt   # Hauptmenü: die Kamera schwenkt ganz langsam hin und her
		var mp := _menu_pose()
		mp.yaw += 0.09 * sin(_menu_t * 0.07)
		_set_pose(mp)
	if main == null:
		return
	var lv: String = String(opts.get("look", "aus"))
	if lv == "aus":
		return
	# Tiefenunschärfe folgt dem Zoom: scharf ist immer der Bereich um die Bildmitte
	var rig = main.get_node_or_null("Kamera")
	if rig and _dof:
		var d: float = float(rig.dist)
		_dof.dof_blur_far_distance = d * 1.75
		_dof.dof_blur_far_transition = d * 1.4
		_dof.dof_blur_near_distance = d * 0.45
		_dof.dof_blur_near_transition = d * 0.3
	# FPS-Wächter: läuft es über mehrere Sekunden unter 40 Bildern, eine Stufe zurück
	if not opts.get("auto_fps", true) or get_tree().paused:
		return
	if _fps_wait > 0.0:
		_fps_wait -= dt
		return
	_fps_t += dt
	_fps_n += 1
	if _fps_t >= 5.0:
		var fps: float = _fps_n / _fps_t
		_fps_t = 0.0
		_fps_n = 0
		if fps < 40.0:
			opts.look = "mittel" if lv == "voll" else "aus"
			opts.preset = "eigene"
			_fps_wait = 8.0
			save_settings()
			apply_settings()
			if main.has_method("_toast"):
				main._toast(tr("MSG_LOOK_DOWN"))

# Fenster, Auflösung, VSync, FPS, Render-Skalierung (FSR), Kantenglättung, FPS-Anzeige
func _apply_display() -> void:
	var vp := get_viewport()
	match String(opts.window):
		"fenster":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var r := String(opts.res).split("x")
			if r.size() == 2:
				DisplayServer.window_set_size(Vector2i(int(r[0]), int(r[1])))
		"exklusiv":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if opts.vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(opts.fps)
	var sc := float(opts.scale)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if sc < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = sc
	vp.msaa_3d = {"msaa2": Viewport.MSAA_2X, "msaa4": Viewport.MSAA_4X, "msaa8": Viewport.MSAA_8X}.get(String(opts.aa), Viewport.MSAA_DISABLED)
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if String(opts.aa) == "fxaa" else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = String(opts.aa) == "taa"
	if opts.show_fps and _fps_label == null:
		var cl := CanvasLayer.new()
		cl.layer = 50
		add_child(cl)
		_fps_label = Label.new()
		_fps_label.position = Vector2(8, 4)
		_fps_label.add_theme_font_size_override("font_size", 14)
		_fps_label.add_theme_color_override("font_color", Color(0.6, 1.0, 0.5))
		_fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_fps_label.add_theme_constant_override("outline_size", 4)
		cl.add_child(_fps_label)
		var tm := Timer.new()
		tm.wait_time = 0.5
		tm.autostart = true
		tm.timeout.connect(func(): if _fps_label: _fps_label.text = "%d FPS" % Engine.get_frames_per_second())
		cl.add_child(tm)
	if _fps_label:
		_fps_label.get_parent().visible = opts.show_fps

func settings_menu(in_game: bool) -> void:
	load_settings()
	var vb := _window(560)
	_label(vb, "MENU_SETTINGS", 28, GOLD, true)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	vb.add_child(tabs)
	for tk in [["allg", "SET_TAB_GENERAL"], ["grafik", "SET_TAB_GRAPHICS"]]:
		var tb := Button.new()
		tb.text = tk[1]
		tb.toggle_mode = true
		tb.button_pressed = _settings_tab == tk[0]
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var key: String = tk[0]
		tb.pressed.connect(func(): _settings_tab = key; settings_menu(in_game))
		tabs.add_child(tb)
	var set := func(k: String, v, custom := true):
		opts[k] = v
		if custom and k in ["shadows", "effects", "grass", "scale", "aa", "shadow_q", "tree_dist"]:
			opts.preset = "eigene"
		save_settings()
		apply_settings()
	var opt := func(label: String, keys: Array, names: Array, cur, cb: Callable) -> OptionButton:
		var hb := HBoxContainer.new()
		vb.add_child(hb)
		var l := _label(hb, label, 15)
		l.custom_minimum_size.x = 250
		var ob := OptionButton.new()
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for n in names:
			ob.add_item(tr(n))
		ob.selected = maxi(0, keys.find(cur))
		ob.item_selected.connect(func(i): cb.call(keys[i]))
		hb.add_child(ob)
		return ob
	if _settings_tab == "allg":
		_label(vb, "SET_VOLUME")
		var vol := HSlider.new()
		vol.min_value = 0.0; vol.max_value = 1.0; vol.step = 0.05; vol.value = opts.volume
		vol.value_changed.connect(func(v): set.call("volume", v))
		vb.add_child(vol)
		_label(vb, "SET_MUSIC")
		var mv := HSlider.new()
		mv.min_value = 0.0; mv.max_value = 1.0; mv.step = 0.05; mv.value = opts.music
		mv.value_changed.connect(func(v): set.call("music", v, false))
		vb.add_child(mv)
		_label(vb, "SET_AMBIENT")
		var av := HSlider.new()
		av.min_value = 0.0; av.max_value = 1.0; av.step = 0.05; av.value = float(opts.get("ambient", 0.8))
		av.value_changed.connect(func(v): set.call("ambient", v, false))
		vb.add_child(av)
		_label(vb, "SET_CAMSPEED")
		var cs := HSlider.new()
		cs.min_value = 0.4; cs.max_value = 2.0; cs.step = 0.1; cs.value = opts.cam_speed
		cs.value_changed.connect(func(v): set.call("cam_speed", v))
		vb.add_child(cs)
		_label(vb, "SET_LANGUAGE")
		var hb := HBoxContainer.new()
		vb.add_child(hb)
		for lang in ["de", "en"]:
			var b := Button.new()
			b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			b.text = "Deutsch" if lang == "de" else "English"
			b.pressed.connect(func(): I18n.set_language(lang); settings_menu(in_game))
			hb.add_child(b)
		_label(vb, "SET_KEYS", 12)
	else:
		# Voreinstellung
		opt.call("SET_PRESET", ["niedrig", "mittel", "hoch", "ultra", "maximum", "eigene"], ["SETP_NIEDRIG", "SETP_MITTEL", "SETP_HOCH", "SETP_ULTRA", "SETP_MAXIMUM", "SETP_EIGENE"], String(opts.preset), func(k):
			if PRESETS.has(k):
				for pk in PRESETS[k]:
					opts[pk] = PRESETS[k][pk]
			opts.preset = k
			save_settings(); apply_settings(); settings_menu(in_game))
		_label(vb, "SET_SEC_SCREEN", 14, GOLD)
		opt.call("SET_WINDOW", ["vollbild", "exklusiv", "fenster"], ["SETW_VOLLBILD", "SETW_EXKLUSIV", "SETW_FENSTER"], String(opts.window), func(k): set.call("window", k, false); settings_menu(in_game))
		if String(opts.window) == "fenster":
			var rs := ["1280x720", "1600x900", "1920x1080", "2560x1440", "3840x2160"]
			opt.call("SET_RES", rs, rs, String(opts.res), func(k): set.call("res", k, false))
		var vs := CheckButton.new(); vs.text = "SET_VSYNC"; vs.button_pressed = opts.vsync
		vs.toggled.connect(func(v): set.call("vsync", v, false))
		vb.add_child(vs)
		opt.call("SET_FPS", [0, 30, 60, 120, 144], ["SETF_UNLIMITED", "30", "60", "120", "144"], int(opts.fps), func(k): set.call("fps", k, false))
		opt.call("SET_SCALE", [1.0, 0.85, 0.75, 0.6], ["SETS_100", "SETS_85", "SETS_75", "SETS_60"], float(opts.scale), func(k): set.call("scale", k))
		opt.call("SET_AA", ["aus", "fxaa", "msaa2", "msaa4", "msaa8", "taa"], ["SETA_AUS", "SETA_FXAA", "SETA_MSAA2", "SETA_MSAA4", "SETA_MSAA8", "SETA_TAA"], String(opts.aa), func(k): set.call("aa", k))
		_label(vb, "SET_SEC_DETAIL", 14, GOLD)
		var sh := CheckButton.new(); sh.text = "SET_SHADOWS"; sh.button_pressed = opts.shadows
		sh.toggled.connect(func(v): set.call("shadows", v))
		vb.add_child(sh)
		opt.call("SET_SHADOWQ", ["niedrig", "mittel", "hoch", "sehr_hoch"], ["SETQ_NIEDRIG", "SETQ_MITTEL", "SETQ_HOCH", "SETQ_SEHR_HOCH"], String(opts.shadow_q), func(k): set.call("shadow_q", k))
		opt.call("SET_TREES", [45, 60, 75, 120], ["SETT_45", "SETT_60", "SETT_75", "SETT_120"], int(opts.tree_dist), func(k): set.call("tree_dist", k))
		var gk := ["hoch", "mittel", "niedrig", "aus"]
		opt.call("SET_GRASS", gk, gk.map(func(k): return "SETG_" + k.to_upper()), String(opts.grass), func(k): set.call("grass", k))
		var fx := CheckButton.new(); fx.text = "SET_EFFECTS"; fx.button_pressed = opts.effects
		fx.toggled.connect(func(v): set.call("effects", v))
		vb.add_child(fx)
		opt.call("SET_LOOK", ["aus", "mittel", "voll"], ["SETL_AUS", "SETL_MITTEL", "SETL_VOLL"], String(opts.look), func(k): set.call("look", k))
		var af := CheckButton.new(); af.text = "SET_AUTOFPS"; af.button_pressed = opts.auto_fps
		af.toggled.connect(func(v): set.call("auto_fps", v, false))
		vb.add_child(af)
		var hz := CheckButton.new(); hz.text = "SET_HAZE"; hz.button_pressed = opts.haze
		hz.toggled.connect(func(v): set.call("haze", v, false))
		vb.add_child(hz)
		var sf := CheckButton.new(); sf.text = "SET_SHOWFPS"; sf.button_pressed = opts.show_fps
		sf.toggled.connect(func(v): set.call("show_fps", v, false))
		vb.add_child(sf)
	_button(vb, "UI_BACK", pause_menu if in_game else main_menu)


# Vorschaubild der Karte (Höhen, Wasser, Berge)
const MAP_M := {"klein": 360, "mittel": 480, "gross": 640, "riesig": 800}   # Kartengrößen in Metern

func _map_preview(c: Dictionary) -> ImageTexture:
	var t = load("res://scripts/terrain.gd").new()
	t.prepare(c)
	var n := 220
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	var cell: float = t.SIZE / n
	var fn := FastNoiseLite.new()
	fn.seed = int(c.get("seed", 1))
	fn.frequency = 0.03
	var dens: float = {"licht": 0.25, "normal": 0.4, "dicht": 0.55}.get(String(c.get("forest", "normal")), 0.4)
	for j in n:
		for i in n:
			var x: float = (i + 0.5) * cell - t.SIZE * 0.5
			var z: float = (j + 0.5) * cell - t.SIZE * 0.5
			var h: float = t.height(x, z)
			# Schummerung: Licht von Nordwesten
			var dx: float = t.height(x + cell, z) - t.height(x - cell, z)
			var dz: float = t.height(x, z + cell) - t.height(x, z - cell)
			var shade: float = clampf(1.0 - (dx + dz) * 0.18, 0.6, 1.3)
			var col: Color
			if h < t.WATER_Y + 0.2:
				var depth: float = clampf((t.WATER_Y - h) / 3.0, 0, 1)
				col = Color(0.36, 0.62, 0.82).lerp(Color(0.16, 0.36, 0.62), depth)
				shade = 1.0
			elif h < t.WATER_Y + 0.6:
				col = Color(0.82, 0.76, 0.55)
			elif h > 14.0:
				col = Color(0.93, 0.93, 0.9)
			elif t.mountain(x, z) > 2.0:
				col = Color(0.55, 0.5, 0.42).lerp(Color(0.68, 0.64, 0.58), clampf((t.mountain(x, z) - 2.0) / 8.0, 0, 1))
			else:
				col = Color(0.42, 0.66, 0.3).lerp(Color(0.56, 0.7, 0.34), clampf(h / 7.0, 0, 1))
				var fv: float = fn.get_noise_2d(x, z) * 0.5 + 0.5
				if fv < dens:
					col = col.lerp(Color(0.16, 0.38, 0.15), clampf((dens - fv) * 6.0, 0.0, 0.85))
			img.set_pixel(i, j, Color(col.r * shade, col.g * shade, col.b * shade))
	# Startplatz (Mitte) markieren
	for yy in range(-4, 5):
		for xx in range(-4, 5):
			var r := Vector2(xx, yy).length()
			if r <= 4.5:
				img.set_pixel(n / 2 + xx, n / 2 + yy, Color(0.95, 0.8, 0.3) if r < 3.2 else Color(0.25, 0.15, 0.05))
	t.free()
	return ImageTexture.create_from_image(img)
