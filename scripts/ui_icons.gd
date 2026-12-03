class_name UiIcons
# Waren- und Gebäudebilder aus der Browser-Version (statt Emoji-Platzhalter)

static var _cache := {}

static func item_tex(k: String) -> Texture2D:
	return _load("res://icons/items/%s.png" % k)

static func bld_tex(t: String) -> Texture2D:
	return _load("res://icons/buildings/%s.png" % t)

static func _load(p: String) -> Texture2D:
	if not _cache.has(p):
		_cache[p] = load(p) if ResourceLoader.exists(p) else null
	return _cache[p]

# Bild-Code für RichTextLabel
static func bb(k: String, size := 18) -> String:
	if ResourceLoader.exists("res://icons/items/%s.png" % k):
		return "[img=%d]res://icons/items/%s.png[/img]" % [size, k]
	return ""

static func icon_rect(k: String, size := 22) -> TextureRect:
	var r := TextureRect.new()
	r.texture = item_tex(k)
	r.custom_minimum_size = Vector2(size, size)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.tooltip_text = TranslationServer.translate("ITEM_" + k.to_upper())
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	return r

# Kosten als Reihe: Symbol + Zahl
static func cost_row(c: Dictionary, size := 20, col := Color(1, 0.95, 0.85)) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 2)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in c:
		hb.add_child(icon_rect(k, size))
		var l := Label.new()
		l.text = str(int(c[k])) + " "
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", col)
		hb.add_child(l)
	return hb

# kleiner Holzrahmen für alle Spiel-Leisten und -Fenster (wie Baumenü)
static var _wood_helper: Node
static func wood(margin := 10) -> StyleBox:
	if _wood_helper == null:
		_wood_helper = load("res://scripts/gameui.gd").new()
	var sb: StyleBoxTexture = _wood_helper._wood_frame(12)
	sb.set_content_margin_all(margin + 2)
	return sb


# Fenster mit der Maus verschiebbar machen (Kingman, 02.12.): irgendwo auf den Rahmen oder eine freie Stelle
# klicken und ziehen. Das Fenster bleibt dabei immer im Bild.
static func draggable(p: Control) -> void:
	var st := {"drag": false}
	p.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			st.drag = e.pressed
		elif e is InputEventMouseMotion and st.drag:
			if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				st.drag = false
				return
			p.position += e.relative
			p.set_meta("moved", true)
			keep_on_screen(p))

# Fenster zurück ins Bild holen, falls es (z. B. nach einer Größenänderung) über den Rand geraten ist
static func keep_on_screen(p: Control) -> void:
	if not p.is_inside_tree():
		return
	var vs := p.get_viewport_rect().size
	var pos := p.position
	pos.x = clampf(pos.x, 0.0, maxf(0.0, vs.x - p.size.x))
	pos.y = clampf(pos.y, 0.0, maxf(0.0, vs.y - minf(p.size.y, 80.0)))
	if not pos.is_equal_approx(p.position):
		p.position = pos


# Titelzeile für Spielfenster im neuen Stil: goldener Titel, rechts ein Schließen-Kreuz, darunter eine feine Linie
static func title_bar(vb: Control, text: String, on_close: Callable) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_PASS
	vb.add_child(hb)
	var l := Label.new()
	l.text = text
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_size_override("font_size", 21)
	l.add_theme_color_override("font_color", Color(0.94, 0.77, 0.36))
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	hb.add_child(l)
	hb.add_child(close_btn(on_close))
	var line := ColorRect.new()
	line.color = Color(0.72, 0.54, 0.23, 0.6)
	line.custom_minimum_size = Vector2(0, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(line)
	return hb

static func close_btn(on_close: Callable) -> Button:
	var x := Button.new()
	x.text = "✕"
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(30, 30)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.35, 0.165, 0.11)
	sb.set_corner_radius_all(6)
	x.add_theme_stylebox_override("normal", sb)
	var sh: StyleBoxFlat = sb.duplicate()
	sh.bg_color = Color(0.62, 0.2, 0.14)
	x.add_theme_stylebox_override("hover", sh)
	x.add_theme_stylebox_override("pressed", sh)
	x.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	x.add_theme_color_override("font_color", Color.WHITE)
	x.pressed.connect(on_close)
	return x
