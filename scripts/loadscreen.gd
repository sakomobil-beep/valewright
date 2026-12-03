extends CanvasLayer
## Ladebildschirm (Kingman, 03.12.): Vollbild mit wechselnder Szene aus einer echten Siedlung, Fortschrittsbalken mit
## den Schritten des Kartenaufbaus und einem Spieltipp. Liegt als Autoload „Laden“ über allem und bleibt beim
## Szenenwechsel bestehen. Der Kartenaufbau läuft in einem Stück – zwischen den Schritten zeichnet step() deshalb
## sofort ein Bild (RenderingServer.force_draw), damit der Balken wirklich mitläuft.

const GOLD := Color(0.94, 0.77, 0.36)
const TEXT := Color(1.0, 0.95, 0.85)
const DIM := Color(0.8, 0.72, 0.58)
const GREEN := Color(0.55, 0.94, 0.44)
const SCENES := ["felder", "dorf", "werkstatt", "kaserne", "hoch", "platz", "berge"]
const STEPS_NEW := ["LS_TERRAIN", "LS_WATER", "LS_FOREST", "LS_MOUNTAINS", "LS_ENEMIES", "LS_SETTLERS"]
const STEPS_LOAD := ["LS_TERRAIN", "LS_WATER", "LS_FOREST", "LS_MOUNTAINS", "LS_BUILDINGS", "LS_SETTLERS"]

var active := false
var _steps: Array = []
var _cur := -1
var _root: Control
var _bar_bg: Control
var _list: HBoxContainer
var _last_scene := ""
var _ci: RID            # eigene Zeichenfläche für Balken und Schrift – wird sofort gezeichnet, nicht erst im nächsten Bild
var _font: Font
var _prog := 0.0
var _step_txt := ""

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

# Ladebildschirm zeigen – vor dem Szenenwechsel aufrufen und dann zwei Bilder warten, damit er schon zu sehen ist
func begin(loading: bool, info: String) -> void:
	_steps = STEPS_LOAD if loading else STEPS_NEW
	_cur = -1
	_build(info)
	visible = true
	active = true
	_show_step(0, false)

# nächster Schritt des Aufbaus (Index in der Schrittliste) – zeichnet sofort neu
func step(key: String) -> void:
	if not active:
		return
	var i := _steps.find(key)
	if i < 0 or i <= _cur:
		return
	_show_step(i, true)

# Fortschritt innerhalb des laufenden Schritts (0..1) – für lange Schritte, damit der Balken nicht stehen bleibt
func sub(frac: float) -> void:
	if not active or _cur < 0:
		return
	_prog = (float(_cur) + clampf(frac, 0.0, 0.95)) / float(_steps.size())
	_draw_dyn()
	RenderingServer.force_draw(false, 0.0)

# fertig: Balken voll, kurz stehen lassen, dann ausblenden
func finish() -> void:
	if not active:
		return
	active = false
	_cur = _steps.size()
	_step_txt = "✔ " + tr("LS_DONE")
	_set_progress(1.0)
	RenderingServer.force_draw(false, 0.0)
	await get_tree().create_timer(0.35, true, false, true).timeout
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.45)
	await tw.finished
	visible = false
	if _ci.is_valid():
		RenderingServer.free_rid(_ci)
		_ci = RID()
	if is_instance_valid(_root):
		_root.queue_free()
	_root = null

func _show_step(i: int, draw_now: bool) -> void:
	_cur = i
	_step_txt = tr(_steps[i]) + " …"
	_prog = float(i) / float(_steps.size())
	_draw_dyn()
	if draw_now:
		RenderingServer.force_draw(false, 0.0)
		if OS.get_environment("LS_SHOT") != "":   # nur für Tests: jeden Schritt als Bild speichern
			get_viewport().get_texture().get_image().save_png(OS.get_environment("LS_SHOT") + "_%d.png" % i)
			print("LS step %d %s %d ms" % [i, _steps[i], Time.get_ticks_msec()])

func _set_progress(f: float) -> void:
	_prog = f
	_draw_dyn()

func _refresh_list() -> void:
	_draw_dyn()

func _process(_dt: float) -> void:
	if visible and _root != null:
		_draw_dyn()   # nach Größenänderungen und im ersten Bild (Layout erst dann bekannt)

# Balken, Schritt-Text, Prozent und Schrittliste direkt über den RenderingServer zeichnen: das wirkt sofort,
# auch mitten im Kartenaufbau (Labels und Größen von Controls würden erst im nächsten Bild aktualisiert)
func _draw_dyn() -> void:
	if not _ci.is_valid() or _bar_bg == null or not is_instance_valid(_bar_bg) or _bar_bg.size.x < 10.0:
		return
	RenderingServer.canvas_item_clear(_ci)
	var r := _bar_bg.get_global_rect()
	var inner := Rect2(r.position + Vector2(3, 3), Vector2((r.size.x - 6.0) * clampf(_prog, 0.0, 1.0), r.size.y - 6.0))
	if inner.size.x > 1.0:
		RenderingServer.canvas_item_add_rect(_ci, inner, GOLD)
		RenderingServer.canvas_item_add_rect(_ci, Rect2(inner.position, Vector2(inner.size.x, inner.size.y * 0.4)), Color(1, 0.92, 0.6, 0.35))
	var base_y := r.position.y - 12.0
	_text(_step_txt, Vector2(r.position.x, base_y), 22, TEXT, -1, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 120.0)
	_text("%d %%" % int(round(_prog * 100.0)), Vector2(r.position.x, base_y), 22, GOLD, -1, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x)
	# Schrittliste gleichmäßig unter dem Balken
	var n := _steps.size()
	for k in n:
		var done := k < _cur
		var now := k == _cur
		var txt: String = ("✔ " if done else ("● " if now else "○ ")) + tr(_steps[k])
		var cx: float = r.position.x + r.size.x * (k + 0.5) / n
		_text(txt, Vector2(cx - r.size.x / n * 0.5, r.end.y + 24.0), 13, GREEN if done else (GOLD if now else DIM), -1, HORIZONTAL_ALIGNMENT_CENTER, r.size.x / n)

func _text(t: String, pos: Vector2, size: int, col: Color, _o: int, align: HorizontalAlignment, width: float) -> void:
	_font.draw_string_outline(_ci, pos, t, align, width, size, 4, Color(0, 0, 0, 0.7))
	_font.draw_string(_ci, pos, t, align, width, size, col)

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
	if tex:
		var bg := TextureRect.new()
		bg.texture = tex
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_root.add_child(bg)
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
	# Fortschritt unten
	var panel := VBoxContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_bottom = -56
	panel.custom_minimum_size = Vector2(1000, 0)
	panel.offset_left = -500
	panel.offset_right = 500
	panel.add_theme_constant_override("separation", 10)
	_root.add_child(panel)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 30)   # Platz für Schritt-Text und Prozent (direkt gezeichnet)
	panel.add_child(gap)
	_bar_bg = Panel.new()
	_bar_bg.custom_minimum_size = Vector2(0, 22)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.165, 0.11, 0.067)
	sb.border_color = Color(0.72, 0.54, 0.23)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(11)
	_bar_bg.add_theme_stylebox_override("panel", sb)
	panel.add_child(_bar_bg)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 22)   # Platz für die Schrittliste (direkt gezeichnet)
	panel.add_child(gap2)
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
		panel.add_child(tp)
		var th := HBoxContainer.new()
		th.add_theme_constant_override("separation", 16)
		tp.add_child(th)
		_label(th, "💡 " + tr("LS_TIP"), 15, GOLD).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var tl := _label(th, tip, 19, TEXT)
		tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl.add_theme_constant_override("outline_size", 0)
	_root.modulate.a = 1.0
	_font = _root.get_theme_default_font()
	if _ci.is_valid():
		RenderingServer.free_rid(_ci)
	_ci = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(_ci, _root.get_canvas_item())
	RenderingServer.canvas_item_set_z_index(_ci, 50)
