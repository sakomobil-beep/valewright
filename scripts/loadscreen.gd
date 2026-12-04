extends CanvasLayer
## Ladebildschirm (Kingman, 03.12. / 04.12.): Vollbild mit wechselnder Szene aus einer echten Siedlung, Fortschrittsbalken,
## „Rechenwerk“-Tafel mit den echten Rechenschritten des Kartenaufbaus und einem Spieltipp. Liegt als Autoload „Laden“
## über allem und bleibt beim Szenenwechsel bestehen.
## Soll sich anfühlen wie bei großen Aufbauspielen (Kingman 04.12.: 7–8 Sekunden): jeder Schritt bleibt mindestens
## seine Mindestzeit stehen, der Balken zeigt aber nie mehr, als wirklich fertig ist. Zum Schluss bleibt der Bildschirm,
## bis die ersten Spielbilder gezeichnet sind (Shader werden dabei übersetzt – sonst ruckelt es nach dem Laden).
## Der Kartenaufbau läuft in einem Stück – step()/sub() zeichnen deshalb sofort (RenderingServer.force_draw).

const GOLD := Color(0.94, 0.77, 0.36)
const TEXT := Color(1.0, 0.95, 0.85)
const DIM := Color(0.8, 0.72, 0.58)
const GREEN := Color(0.55, 0.94, 0.44)
const SCENES := ["felder", "dorf", "werkstatt", "kaserne", "hoch", "platz", "berge"]
const STEPS_NEW := ["LS_TERRAIN", "LS_WATER", "LS_FOREST", "LS_MOUNTAINS", "LS_ENEMIES", "LS_SETTLERS", "LS_GRAPHICS"]
const STEPS_LOAD := ["LS_TERRAIN", "LS_WATER", "LS_FOREST", "LS_MOUNTAINS", "LS_BUILDINGS", "LS_SETTLERS", "LS_GRAPHICS"]
# Mindestzeit je Schritt (Sekunden) – zusammen ca. 7,7 s, mit Spielstand ca. 8 s
const MIN_DUR := {"LS_TERRAIN": 1.4, "LS_WATER": 0.9, "LS_FOREST": 1.5, "LS_MOUNTAINS": 1.3, "LS_ENEMIES": 1.0,
	"LS_BUILDINGS": 1.3, "LS_SETTLERS": 0.8, "LS_GRAPHICS": 0.8}
const WARM_FRAMES := 40   # so viele Spielbilder hinter dem Ladebildschirm zeichnen (Shader vorbereiten)
const HOLD := 1.0         # „Fertig“ so lange stehen lassen
const FADE := 0.6

var active := false
var _steps: Array = []
var _root: Control
var _bar_bg: Control
var _panel: Control
var _last_scene := ""
var _ci: RID            # eigene Zeichenfläche für Balken, Tafel und Schrift – wird sofort gezeichnet
var _font: Font
var _mono: Font
var _t0 := 0
var _real_start: Array = []   # echte Startzeit je Schritt (s seit Beginn), -1 = noch nicht
var _real_end: Array = []     # echte Endzeit je Schritt, -1 = läuft noch
var _disp_end: Array = []     # Zeitpunkt, an dem der Schritt auf dem Bildschirm fertig ist
var _cur_real := 0
var _stats: Array = []        # je Schritt [Endwert, Format] für den Zähler; leer = noch unbekannt
var _gen_done := false
var _frames := 0
var _done_at := -1.0
var _paused_by_me := false
var _ending := false
var _bg: TextureRect

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

func _now() -> float:
	return float(Time.get_ticks_msec() - _t0) / 1000.0

# Ladebildschirm zeigen – vor dem Szenenwechsel aufrufen und dann zwei Bilder warten, damit er schon zu sehen ist
func begin(loading: bool, info: String) -> void:
	_steps = STEPS_LOAD if loading else STEPS_NEW
	var n := _steps.size()
	_real_start = []
	_real_end = []
	_disp_end = []
	_stats = []
	for i in n:
		_real_start.append(-1.0)
		_real_end.append(-1.0)
		_disp_end.append(-1.0)
		_stats.append([])
	_t0 = Time.get_ticks_msec()
	_real_start[0] = 0.0
	_cur_real = 0
	_gen_done = false
	_frames = 0
	_done_at = -1.0
	_ending = false
	_paused_by_me = false
	_build(info)
	visible = true
	active = true
	_draw_dyn()

# nächster Schritt des Aufbaus – alle Schritte davor sind damit wirklich fertig
func step(key: String) -> void:
	if not active:
		return
	var i := _steps.find(key)
	if i < 0 or i <= _cur_real:
		return
	_mark_until(i)
	_flush()

func _mark_until(i: int) -> void:
	var t := _now()
	for k in i:
		if _real_end[k] < 0.0:
			if _real_start[k] < 0.0:
				_real_start[k] = t
			_real_end[k] = t
	_real_start[i] = t
	_cur_real = i
	_update_disp()

# Fortschritt innerhalb des laufenden Schritts – hier nur noch Anlass zum Neuzeichnen
func sub(_frac: float) -> void:
	if active:
		_flush()

func _flush() -> void:
	_draw_dyn()
	RenderingServer.force_draw(false, 0.0)

# Bildschirm-Endzeiten: nie vor dem echten Ende, nie kürzer als die Mindestzeit
func _update_disp() -> void:
	var prev := 0.0
	for k in _steps.size():
		if _real_end[k] < 0.0:
			break
		_disp_end[k] = maxf(_real_end[k], prev + float(MIN_DUR.get(_steps[k], 0.8)))
		prev = _disp_end[k]

# Kartenaufbau fertig (main.gd ruft das nach dem ersten Bild auf): Zahlen einsammeln, Spiel anhalten,
# dann noch die Spielbilder vorzeichnen lassen – der Rest läuft in _process()
func finish() -> void:
	if not active or _gen_done:
		return
	_mark_until(_steps.size() - 1)   # alle Rechenschritte fertig, jetzt läuft „Grafik wird vorbereitet“
	_gen_done = true
	_collect_stats()
	if not get_tree().paused:
		get_tree().paused = true   # während der Ladebildschirm steht, läuft die Spielzeit nicht weiter
		_paused_by_me = true

func _collect_stats() -> void:
	var sc := get_tree().current_scene
	if sc == null:
		return
	var ter = sc.get_node_or_null("Gelaende")
	var eco = sc.get_node_or_null("Wirtschaft")
	var mil = sc.get_node_or_null("Militaer")
	var set_ = sc.get_node_or_null("Siedler")
	for k in _steps.size():
		match String(_steps[k]):
			"LS_TERRAIN":
				if ter:
					var w := int(ter.RES) + 1
					_stats[k] = [w * w, tr("LS_D_TERRAIN") % [w, w, "%s"]]
			"LS_WATER":
				if ter:
					_stats[k] = [ter.lakes.size(), tr("LS_D_WATER") % ["%s"]]
			"LS_FOREST":
				if ter:
					_stats[k] = [ter.trees.size(), tr("LS_D_FOREST") % ["%s", _fmt(ter.rocks.size())]]
			"LS_MOUNTAINS":
				if ter:
					_stats[k] = [ter.deposits.size(), tr("LS_D_MOUNTAINS") % [ter.mountains.size(), "%s"]]
			"LS_ENEMIES":
				if mil:
					var g := 0
					for ai in mil.ais:   # Wachen der Gegner: Besatzung von Haupthaus und Türmen
						var bl: Array = ai.get("buildings", [])
						for b in bl:
							g += int(b.get("garrison", 0))
						var lg = ai.get("lager")
						if lg is Dictionary and not (lg in bl):
							g += int(lg.get("garrison", 0))
					_stats[k] = [g, tr("LS_D_ENEMIES") % [mil.ais.size(), "%s"]]
			"LS_BUILDINGS":
				if eco:
					_stats[k] = [eco.buildings.size(), tr("LS_D_BUILDINGS")]
			"LS_SETTLERS":
				if set_:
					_stats[k] = [set_.workers.size(), tr("LS_D_SETTLERS")]
			"LS_GRAPHICS":
				_stats[k] = [WARM_FRAMES, tr("LS_D_GRAPHICS")]

func _fmt(v: int) -> String:   # 32761 → „32.761“
	var s := str(absi(v))
	var o := ""
	while s.length() > 3:
		o = "." + s.substr(s.length() - 3) + o
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + o

func _process(_dt: float) -> void:
	if not visible or _root == null:
		return
	if _gen_done and not _ending:
		_frames += 1
		var g := _steps.size() - 1
		if _real_end[g] < 0.0 and (_frames >= WARM_FRAMES or _now() - _real_start[g] > 4.0):   # langsamer PC: höchstens 4 s
			_real_end[g] = _now()
			_stats[g] = [_frames, tr("LS_D_GRAPHICS")]
			_update_disp()
		if _real_end[g] >= 0.0 and _now() >= _disp_end[g]:
			_ending = true
			_done_at = _now()
			_end()
	_draw_dyn()

func _end() -> void:
	active = false
	await get_tree().create_timer(HOLD, true, false, true).timeout
	if _paused_by_me and get_tree().paused:
		get_tree().paused = false
	_paused_by_me = false
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, FADE)
	await tw.finished
	visible = false
	if _ci.is_valid():
		RenderingServer.free_rid(_ci)
		_ci = RID()
	if is_instance_valid(_root):
		_root.queue_free()
	_root = null

# solange geladen wird, kommt keine Taste und kein Klick beim Spiel an
func _input(e: InputEvent) -> void:
	if visible and _root != null and (e is InputEventKey or e is InputEventMouseButton):
		get_viewport().set_input_as_handled()

# welcher Schritt steht gerade auf dem Bildschirm, und wie weit ist er (0..1)
func _disp_state() -> Array:
	var now := _now()
	var prev := 0.0
	for k in _steps.size():
		var mind := float(MIN_DUR.get(_steps[k], 0.8))
		if _disp_end[k] >= 0.0 and now >= _disp_end[k]:
			prev = _disp_end[k]
			continue
		var f: float
		if _disp_end[k] >= 0.0:
			f = (now - prev) / maxf(0.01, _disp_end[k] - prev)
		else:
			# echtes Ende noch unbekannt: bis 85 % der Mindestzeit normal, danach immer langsamer – nie ganz voll
			var x := (now - prev) / mind
			f = x * 0.85 if x < 1.0 else 0.85 + 0.12 * (1.0 - exp(-(x - 1.0)))
		return [k, clampf(f, 0.0, 0.97)]
	return [_steps.size(), 1.0]

# Balken, Texte und Rechenwerk-Tafel direkt über den RenderingServer zeichnen: das wirkt sofort,
# auch mitten im Kartenaufbau (Labels und Größen von Controls würden erst im nächsten Bild aktualisiert)
func _draw_dyn() -> void:
	if not _ci.is_valid() or _bar_bg == null or not is_instance_valid(_bar_bg) or _bar_bg.size.x < 10.0:
		return
	RenderingServer.canvas_item_clear(_ci)
	if _bg:   # langsamer Zoom aufs Hintergrundbild
		var z := 1.0 + 0.05 * clampf(_now() / 9.0, 0.0, 1.0)
		_bg.pivot_offset = _bg.size * 0.5
		_bg.scale = Vector2(z, z)
	var st := _disp_state()
	var cur: int = st[0]
	var frac: float = st[1]
	var n := _steps.size()
	var done_all := cur >= n
	var prog := 1.0 if done_all else (float(cur) + frac) / float(n)
	var r := _bar_bg.get_global_rect()
	var inner := Rect2(r.position + Vector2(3, 3), Vector2((r.size.x - 6.0) * clampf(prog, 0.0, 1.0), r.size.y - 6.0))
	if inner.size.x > 1.0:
		RenderingServer.canvas_item_add_rect(_ci, inner, GOLD)
		RenderingServer.canvas_item_add_rect(_ci, Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.4)), Color(1, 0.92, 0.6, 0.35))
		if not done_all:   # Glanz, der über den gefüllten Teil wandert
			var gw := 70.0
			var gx := inner.position.x + fmod(_now() * 260.0, inner.size.x + gw) - gw
			for j in 7:
				var a := 0.22 * (1.0 - absf(j - 3) / 3.5)
				var x0 := gx + j * gw / 7.0
				var x1 := minf(x0 + gw / 7.0, inner.end.x)
				x0 = maxf(x0, inner.position.x)
				if x1 > x0:
					RenderingServer.canvas_item_add_rect(_ci, Rect2(x0, inner.position.y, x1 - x0, inner.size.y), Color(1, 1, 1, a))
	var base_y := r.position.y - 12.0
	var head: String
	var hcol := TEXT
	if done_all:
		head = "✔ " + tr("LS_DONE")
		hcol = GREEN
	else:
		head = tr(_steps[cur]) + " …"
		var c := _counter(cur, frac)
		if c != "":
			head += "  " + c
	_text(head, Vector2(r.position.x, base_y), 22, hcol, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 120.0, _font)
	_text("%d %%" % int(floor(prog * 100.0 + 0.0001)), Vector2(r.position.x, base_y), 22, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x, _font)
	var shown_t := _now() if _done_at < 0.0 else _done_at
	_text(tr("LS_TIME") % [int(shown_t) / 60, int(shown_t) % 60], Vector2(r.position.x, r.end.y + 22.0), 14, DIM, HORIZONTAL_ALIGNMENT_LEFT, 300.0, _mono)
	_text(tr("LS_STEP") % [mini(cur + 1, n), n], Vector2(r.position.x, r.end.y + 22.0), 14, DIM, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x, _mono)
	_draw_panel(cur, frac)

# Zählerstand des laufenden Schritts, z. B. „2.418 / 3.912 Bäume“ (nur, wenn die echten Zahlen schon da sind)
func _counter(k: int, frac: float) -> String:
	if k >= _steps.size() or (_stats[k] as Array).is_empty():
		return ""
	var tot: int = _stats[k][0]
	var v := int(round(tot * clampf(frac, 0.0, 1.0)))
	return String(_stats[k][1]) % ("%s / %s" % [_fmt(v), _fmt(tot)])

func _detail(k: int) -> String:
	if (_stats[k] as Array).is_empty():
		return ""
	return String(_stats[k][1]) % _fmt(int(_stats[k][0]))

func _draw_panel(cur: int, frac: float) -> void:
	if _panel == null or not is_instance_valid(_panel):
		return
	var pr := _panel.get_global_rect()
	var rowh: float = _panel.get_meta("rowh", 46.0)
	var x := pr.position.x + 22.0
	var w := pr.size.x - 44.0
	_text("⚙ " + tr("LS_RECHENWERK"), Vector2(x, pr.position.y + 34.0), 20, GOLD, HORIZONTAL_ALIGNMENT_LEFT, w, _font)
	for k in _steps.size():
		var y := pr.position.y + 72.0 + k * rowh
		var name := tr(_steps[k])
		if k < cur:
			_text("✔", Vector2(x, y), 19, GREEN, HORIZONTAL_ALIGNMENT_LEFT, 30.0, _font)
			_text(name, Vector2(x + 32.0, y), 19, TEXT, HORIZONTAL_ALIGNMENT_LEFT, w - 120.0, _font)
			var real: float = _real_end[k] - _real_start[k] if _real_start[k] >= 0.0 else 0.0
			_text(("%.2f s" % real).replace(".", ","), Vector2(x, y), 15, GREEN, HORIZONTAL_ALIGNMENT_RIGHT, w, _mono)
			_text(_detail(k), Vector2(x + 32.0, y + 21.0), 13, DIM, HORIZONTAL_ALIGNMENT_LEFT, w - 32.0, _mono)
		elif k == cur:
			var spin: String = ["◐", "◓", "◑", "◒"][int(_now() * 8.0) % 4]
			_text(spin, Vector2(x, y), 19, GOLD, HORIZONTAL_ALIGNMENT_LEFT, 30.0, _font)
			_text(name + " …", Vector2(x + 32.0, y), 19, GOLD, HORIZONTAL_ALIGNMENT_LEFT, w - 200.0, _font)
			_text(_counter(k, frac), Vector2(x + 32.0, y + 21.0), 13, TEXT, HORIZONTAL_ALIGNMENT_LEFT, w - 32.0, _mono)
			var bb := Rect2(x + w - 160.0, y - 13.0, 160.0, 11.0)   # kleiner Balken für den laufenden Schritt
			RenderingServer.canvas_item_add_rect(_ci, bb, Color(0.59, 0.43, 0.2))
			RenderingServer.canvas_item_add_rect(_ci, bb.grow(-1.0), Color(0.24, 0.16, 0.09))
			RenderingServer.canvas_item_add_rect(_ci, Rect2(bb.position + Vector2(2, 2), Vector2((bb.size.x - 4.0) * frac, bb.size.y - 4.0)), GOLD)
		else:
			_text("○", Vector2(x, y), 19, DIM, HORIZONTAL_ALIGNMENT_LEFT, 30.0, _font)
			_text(name, Vector2(x + 32.0, y), 19, DIM, HORIZONTAL_ALIGNMENT_LEFT, w - 120.0, _font)

func _text(t: String, pos: Vector2, size: int, col: Color, align: HorizontalAlignment, width: float, f: Font) -> void:
	if t == "":
		return
	f.draw_string_outline(_ci, pos, t, align, width, size, 4, Color(0, 0, 0, 0.7))
	f.draw_string(_ci, pos, t, align, width, size, col)

func _label(par: Node, txt: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("outline_size", 4)
	par.add_child(l)
	return l

func _pick_scene() -> Texture2D:
	var have: Array = SCENES.filter(func(s): return ResourceLoader.exists("res://loading/%s.jpg" % s) and s != _last_scene)
	if have.is_empty():
		return null
	var s: String = have[randi() % have.size()]
	_last_scene = s
	return load("res://loading/%s.jpg" % s)

func _tip() -> String:
	var tips: Array = []
	for line in tr("HELP_TIPS").split("\n"):
		var t := line.strip_edges().trim_prefix("•").strip_edges()
		if t != "":
			tips.append(t)
	for k in 8:
		var key := "LS_TIP_%d" % (k + 1)
		if tr(key) != key:
			tips.append(tr(key))
	return tips[randi() % tips.size()] if not tips.is_empty() else ""

func _build(info: String) -> void:
	if is_instance_valid(_root):
		_root.queue_free()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP   # nichts dahinter anklickbar, solange geladen wird
	add_child(_root)
	var bg_col := ColorRect.new()
	bg_col.color = Color(0.13, 0.09, 0.055)
	bg_col.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(bg_col)
	var tex := _pick_scene()
	_bg = null
	if tex:
		_bg = TextureRect.new()
		_bg.texture = tex
		_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_root.add_child(_bg)
	# dunkler Verlauf oben und unten, damit Schrift lesbar bleibt
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.52, 0.8, 1.0])
	grad.colors = PackedColorArray([Color(0.08, 0.05, 0.02, 0.55), Color(0.08, 0.05, 0.02, 0.0), Color(0.08, 0.05, 0.02, 0.0), Color(0.08, 0.05, 0.02, 0.88), Color(0.08, 0.05, 0.02, 0.96)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	var sh := TextureRect.new()
	sh.texture = gt
	sh.set_anchors_preset(Control.PRESET_FULL_RECT)
	sh.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_root.add_child(sh)
	# Titel
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.offset_top = 36
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	_root.add_child(top)
	var t := _label(top, "Valewright", 84, GOLD)
	var lora: FontFile = load("res://fonts/Lora-Variable.ttf")   # gleiche Titelschrift wie im Hauptmenü
	if lora:
		var fv := FontVariation.new()
		fv.base_font = lora
		fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 700}
		t.add_theme_font_override("font", fv)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_constant_override("outline_size", 10)
	t.add_theme_color_override("font_outline_color", Color(0.25, 0.15, 0.05, 0.85))
	var sub := _label(top, tr("GAME_SUBTITLE"), 22, TEXT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# was geladen wird (rechts oben)
	var inf := _label(_root, info, 16, TEXT)
	inf.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	inf.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	inf.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	inf.offset_right = -36
	inf.offset_top = 30
	# Fortschritt unten über die ganze Breite
	var vp := get_viewport()
	var vs: Vector2 = vp.get_visible_rect().size if vp else Vector2(1600, 900)
	var mx := 60.0 if vs.x >= 1400.0 else 36.0
	_bar_bg = Panel.new()
	_bar_bg.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bar_bg.offset_left = mx
	_bar_bg.offset_right = -mx
	_bar_bg.offset_top = -96
	_bar_bg.offset_bottom = -72
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.165, 0.11, 0.067)
	sb.border_color = Color(0.72, 0.54, 0.23)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	_bar_bg.add_theme_stylebox_override("panel", sb)
	_root.add_child(_bar_bg)
	# Rechenwerk-Tafel links über dem Balken (Inhalt wird direkt gezeichnet)
	var rowh := 46.0 if vs.y >= 860.0 else 36.0
	var ph := 84.0 + _steps.size() * rowh
	var pw := minf(760.0, vs.x * 0.46)
	_panel = Panel.new()
	_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_panel.offset_left = mx
	_panel.offset_right = mx + pw
	_panel.offset_bottom = -150
	_panel.offset_top = -150 - ph
	_panel.set_meta("rowh", rowh)
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.12, 0.08, 0.045, 0.86)
	ps.border_color = Color(0.72, 0.54, 0.23)
	ps.set_border_width_all(2)
	ps.set_corner_radius_all(14)
	_panel.add_theme_stylebox_override("panel", ps)
	_root.add_child(_panel)
	# Tipp rechts daneben, unten bündig mit der Tafel
	var tip := _tip()
	if tip != "":
		var tp := PanelContainer.new()
		var ts := StyleBoxFlat.new()
		ts.bg_color = Color(0.165, 0.11, 0.067, 0.92)
		ts.border_color = Color(0.72, 0.54, 0.23)
		ts.set_border_width_all(1)
		ts.set_corner_radius_all(12)
		ts.set_content_margin_all(16)
		tp.add_theme_stylebox_override("panel", ts)
		tp.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		tp.offset_left = mx + pw + 40.0
		tp.offset_right = -mx
		tp.offset_bottom = -150
		tp.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_root.add_child(tp)
		var th := VBoxContainer.new()
		th.add_theme_constant_override("separation", 6)
		tp.add_child(th)
		_label(th, "💡 " + tr("LS_TIP"), 15, GOLD)
		var tl := _label(th, tip, 19, TEXT)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.custom_minimum_size = Vector2(200, 0)
		tl.add_theme_constant_override("outline_size", 0)
	_root.modulate.a = 1.0
	_font = _root.get_theme_default_font()
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["DejaVu Sans Mono", "Consolas", "Courier New", "monospace"])
	_mono = mono
	if _ci.is_valid():
		RenderingServer.free_rid(_ci)
	_ci = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(_ci, _root.get_canvas_item())
	RenderingServer.canvas_item_set_z_index(_ci, 50)
