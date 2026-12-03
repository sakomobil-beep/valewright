extends Node
## Bedienleiste oben rechts: Uhrzeit, Pause/Tempo, Statistik, Produktionsketten, Markt, Menü.
## Dazu Minikarte unten rechts und Tageszeit (Sonnenlauf).

const DAY_SECONDS := 720.0      # ein ganzer Tag dauert 12 Minuten
const CHAINS := [
	["CHAIN_MATERIALS", ["foerster", "holzfaeller", "saegewerk", "steinmetz", "steinmine"]],
	["CHAIN_FOOD", ["brunnen", "bauernhof", "muehle", "baeckerei", "fischer", "schweinezucht", "metzger"]],
	["CHAIN_FINE", ["kuhstall", "konditorei"]],
	["CHAIN_METAL", ["rutengaenger", "kohlemine", "eisenmine", "schmelze", "schmied", "wagner"]],
	["CHAIN_GOLD", ["goldmine", "muenzpraege"]],
	["CHAIN_BEER", ["imker", "hopfenbauer", "brauerei", "wirtshaus"]],
	["CHAIN_CLOTH", ["schaefer", "weberei", "schneider"]],
	["CHAIN_POTTERY", ["lehmgrube", "toepfer", "koehler"]],
	["CHAIN_LUXURY", ["winzer", "kelterei", "goldschmied"]],
	["CHAIN_MILITARY", ["waffenschnitzer", "waffenschmied", "kaserne"]],
]

var main: Node3D
var layer: CanvasLayer
var _sun_set := false
var speed := 1.0
var _speed_btns := []
var day_t := DAY_SECONDS * (8.0 / 24.0)    # Start um 08:00
var minimap: TextureRect
var _mm_overlay: Control
var _mm_t := 0.0
var _win: PanelContainer
var _win_kind := ""
var _win_t := 0.0
var _sound_btn: Button
var _bell: Button
var news: Array = []          # [Uhrzeit, Text]
var _unread := 0
var labels_on := false
var _game_time := 0.0

var stats_win: Node

var _bar: PanelContainer

func setup(l: CanvasLayer) -> void:
	layer = l
	stats_win = preload("res://scripts/stats_window.gd").new()
	stats_win.main = main
	stats_win.layer = l
	add_child(stats_win)
	var bar := PanelContainer.new()
	_bar = bar
	bar.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	bar.anchor_left = 1.0
	bar.anchor_right = 1.0
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.offset_right = -22
	bar.offset_top = 20
	layer.add_child(bar)
	var hb0 := HBoxContainer.new()
	hb0.add_theme_constant_override("separation", 0)
	bar.add_child(hb0)
	var RB := preload("res://scripts/resbar.gd")
	RB._sep(hb0)
	var hb: HBoxContainer = RB._block(hb0, "BAR_SPEED")
	for sp in [[0.0, "⏸"], [1.0, "▶"], [2.0, "⏩"], [4.0, "⏭"]]:
		var b := _icon_btn(hb, sp[1], func(): set_speed(sp[0]))
		b.tooltip_text = tr({0.0: "SPD_PAUSE", 1.0: "SPD_NORMAL", 2.0: "SPD_FAST", 4.0: "SPD_FASTEST"}[sp[0]])
		_speed_btns.append([b, sp[0]])
	RB._sep(hb0)
	hb = RB._block(hb0, "BAR_WINDOWS")
	_win_btns["stats"] = _icon_btn(hb, "📊", func(): stats_win.toggle("stats"))
	_win_btns["stats"].tooltip_text = tr("UI_STATS") + " (T)"
	_win_btns["balance"] = _icon_btn(hb, "📈", func(): stats_win.toggle("balance"))
	_win_btns["balance"].tooltip_text = tr("UI_BALANCE")
	_win_btns["chains"] = _icon_btn(hb, "🔗", func(): open_window("chains"))
	_win_btns["chains"].tooltip_text = tr("UI_CHAINS") + " (K)"
	_win_btns["military"] = _icon_btn(hb, "⚔️", func(): stats_win.toggle("military"))
	_win_btns["military"].tooltip_text = tr("UI_MILITARY")
	_win_btns["market"] = _icon_btn(hb, "🏪", func(): main.market.open())
	_win_btns["market"].tooltip_text = tr("UI_MARKET")
	var gp := Control.new()
	gp.custom_minimum_size = Vector2(6, 0)
	hb.add_child(gp)
	_win_btns["labels"] = _icon_btn(hb, "🏷️", toggle_labels)
	_win_btns["labels"].tooltip_text = tr("UI_LABELS")
	_sound_btn = _icon_btn(hb, "🔊", toggle_sound)
	_sound_btn.tooltip_text = tr("UI_SOUND")
	_bell = _icon_btn(hb, "🔔", func(): open_window("news"))
	_bell.tooltip_text = tr("UI_NEWS")
	_win_btns["news"] = _bell
	_icon_btn(hb, "☰", func(): main.gameui.pause_menu()).tooltip_text = tr("UI_MENU_BTN")
	if String(Session.cfg.get("mode", "")) == "test":
		# 🧪 Testmodus: eigenes kleines Feld unter der Leiste – Baustellen auf Knopfdruck sofort fertig
		var tp := PanelContainer.new()
		_panel_style(tp, 6)
		tp.position = Vector2(20, 108)
		layer.add_child(tp)
		var th := HBoxContainer.new()
		th.add_theme_constant_override("separation", 8)
		tp.add_child(th)
		var tl := Label.new()
		tl.text = tr("MENU_TEST")
		tl.add_theme_font_size_override("font_size", 15)
		tl.add_theme_color_override("font_color", Color(0.95, 0.85, 0.55))
		th.add_child(tl)
		_instant_btn = _icon_btn(th, tr("UI_INSTANT"), toggle_instant)
		_instant_btn.add_theme_font_size_override("font_size", 15)
		_instant_btn.tooltip_text = tr("UI_INSTANT_TIP")
	main.economy.message.connect(_log_news)
	set_speed(1.0)
	_setup_minimap()

# Knöpfe in die durchgehende Rohstoffleiste einhängen (rechts bündig)
func dock(row: HBoxContainer) -> void:
	_bar.get_parent().remove_child(_bar)
	_bar.anchor_left = 0.0
	_bar.anchor_right = 0.0
	_bar.offset_right = 0
	_bar.offset_top = 0
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_bar)

func _panel_style(c: Control, m := 10) -> void:
	c.add_theme_stylebox_override("panel", UiIcons.wood(m))

var _win_btns := {}
var _mark_t := 0.0

# Knopf-Stil der Leiste: dunkles Feld mit feinem Rand; „an“ = goldenes Feld (laufendes Tempo, offenes Fenster)
static func _btn_box(on: bool, hover := false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.72, 0.54, 0.23) if on else (Color(0.3, 0.2, 0.1, 0.95) if hover else Color(0.165, 0.11, 0.067, 0.92))
	sb.border_color = Color(1.0, 0.89, 0.6) if on else (Color(0.91, 0.77, 0.42, 0.9) if hover else Color(0.36, 0.26, 0.16))
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(7)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	if on:
		sb.shadow_color = Color(1.0, 0.84, 0.42, 0.45)
		sb.shadow_size = 4
	return sb

func _mark(b: Button, on: bool) -> void:
	if b.get_meta("on", false) == on and b.has_meta("on"):
		return
	b.set_meta("on", on)
	b.add_theme_stylebox_override("normal", _btn_box(on))
	b.add_theme_stylebox_override("hover", _btn_box(on, true))
	b.add_theme_stylebox_override("pressed", _btn_box(true))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

# welche Fenster sind gerade offen? (Knöpfe leuchten)
func _mark_windows() -> void:
	var sw: String = stats_win.mode if stats_win and stats_win.win and is_instance_valid(stats_win.win) else ""
	for k in ["stats", "balance", "military"]:
		_mark(_win_btns[k], sw == k)
	_mark(_win_btns["chains"], _win != null and _win_kind == "chains")
	_mark(_win_btns["news"], _win != null and _win_kind == "news")
	var mk = main.get("market")
	_mark(_win_btns["market"], mk != null and mk._win != null and is_instance_valid(mk._win))
	_mark(_win_btns["labels"], labels_on)

func _icon_btn(parent: Control, txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(34, 44)
	b.add_theme_font_size_override("font_size", 17)
	_mark(b, false)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

var _instant_btn: Button
func toggle_instant() -> void:
	main.economy.instant_build = not main.economy.instant_build
	_mark(_instant_btn, main.economy.instant_build)
	main._toast(tr("MSG_INSTANT_ON") if main.economy.instant_build else tr("MSG_INSTANT_OFF"))

func set_speed(v: float) -> void:
	speed = v
	Engine.time_scale = v
	for e in _speed_btns:
		_mark(e[0], e[1] == v)

# Rechtsklick schließt offene Fenster (Statistik, Bilanz, Militär, Produktionsketten, Meldungen, Markt)
func _input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT):
		return
	var closed := false
	var bl = main.get("builder")
	if bl and bl.info_panel.visible and bl.placing == "":
		bl.close_info()
		closed = true
	if stats_win and stats_win.win and is_instance_valid(stats_win.win):
		stats_win.toggle(stats_win.mode)
		closed = true
	if _win:
		_win.queue_free()
		_win = null
		_win_kind = ""
		closed = true
	var mk = main.get("market")
	if mk and mk._win:
		mk._win.queue_free()
		mk._win = null
		closed = true
	if closed:
		get_viewport().set_input_as_handled()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and Session.started:
		match e.keycode:
			KEY_SPACE:
				set_speed(1.0 if speed == 0.0 else 0.0)
			KEY_1:
				set_speed(1.0)
			KEY_2:
				set_speed(2.0)
			KEY_3:
				set_speed(4.0)
			KEY_T:
				stats_win.toggle("stats")
			KEY_B:
				stats_win.toggle("balance")
			KEY_K:
				open_window("chains")
			KEY_M:
				stats_win.toggle("military")
			KEY_L:
				toggle_labels()
			KEY_V:
				toggle_sound()
			KEY_N:
				open_window("news")

# ---------- Tageszeit ----------
func _process(dt: float) -> void:
	_game_time += dt
	_mark_t += dt
	if _mark_t > 0.15 and not _win_btns.is_empty():
		_mark_t = 0.0
		_mark_windows()
	_update_plates()
	# keine Tageszeit: immer heller Tag, die Sonne steht fest
	if not _sun_set:
		_sun_set = true
		var sun: DirectionalLight3D = main.get_node("Sonne")
		# wie im Browser: Sonne von links oben (-40, 55, 30), warmes Licht
		sun.look_at_from_position(Vector3(-40, 55, 30), Vector3.ZERO, Vector3.UP)
		sun.light_energy = 1.25
		sun.light_color = Color("ffdcaa")
	_mm_t += dt
	if _mm_t > 0.5:
		_mm_t = 0.0
		_mm_overlay.queue_redraw()
	if _win and _win_kind != "":
		_win_t += dt
		if _win_t > 1.0:
			_win_t = 0.0
			_fill_window()

# ---------- Minikarte ----------
const MM := 170
var _mm_base: Image
var _mm_fog_t := 0.0
func _setup_minimap() -> void:
	var t: Node3D = main.terrain
	var img := Image.create(MM, MM, false, Image.FORMAT_RGB8)
	for j in MM:
		for i in MM:
			var x: float = (i + 0.5) / MM * t.SIZE - t.SIZE * 0.5
			var z: float = (j + 0.5) / MM * t.SIZE - t.SIZE * 0.5
			var h: float = t.height(x, z)
			var c := Color(0.45, 0.6, 0.28)
			if h < t.WATER_Y:
				c = Color(0.3, 0.55, 0.7)
			elif t.mountain(x, z) > 12.0:
				c = Color(0.9, 0.9, 0.92)
			elif t.mountain(x, z) > 3.0:
				c = Color(0.55, 0.53, 0.5)
			c = c.darkened(clampf(-(t.height(x, z) - t.height(x - 2, z - 2)) * 0.08, -0.15, 0.15))
			img.set_pixel(i, j, c)
	_mm_base = img
	var panel := PanelContainer.new()
	_panel_style(panel, 4)
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = -14
	panel.offset_bottom = -14
	layer.add_child(panel)
	minimap = TextureRect.new()
	minimap.texture = ImageTexture.create_from_image(img)
	minimap.custom_minimum_size = Vector2(MM, MM)
	minimap.mouse_filter = Control.MOUSE_FILTER_STOP
	minimap.gui_input.connect(_mm_input)
	panel.add_child(minimap)
	_mm_overlay = Control.new()
	_mm_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mm_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mm_overlay.draw.connect(_mm_draw)
	minimap.add_child(_mm_overlay)

func _to_mm(p: Vector3) -> Vector2:
	var s: float = main.terrain.SIZE
	return Vector2((p.x + s * 0.5) / s * MM, (p.z + s * 0.5) / s * MM)

func _mm_fog() -> void:
	var f = main.get("fog")
	if f == null or _mm_base == null:
		return
	var img: Image = _mm_base.duplicate()
	var t: Node3D = main.terrain
	var dark := Color(0.11, 0.13, 0.17)
	for j in MM:
		for i in MM:
			var x: float = (i + 0.5) / MM * t.SIZE - t.SIZE * 0.5
			var z: float = (j + 0.5) / MM * t.SIZE - t.SIZE * 0.5
			if not f.is_explored(x, z):
				img.set_pixel(i, j, img.get_pixel(i, j).lerp(dark, 0.85))
	(minimap.texture as ImageTexture).update(img)

func _mm_draw() -> void:
	var f = main.get("fog")
	_mm_fog_t -= 1.0
	if _mm_fog_t <= 0.0:
		_mm_fog_t = 3.0
		_mm_fog()
	var m: Node3D = main.military
	var cols: Array = m.OWNER_COL
	# Gebiet als feine Punkte
	var step := 3
	for j in range(0, m.n, step):
		for i in range(0, m.n, step):
			var o: int = m.owner_grid[j * m.n + i]
			if o >= 0:
				var p := Vector2((i + 0.5) / m.n * MM, (j + 0.5) / m.n * MM)
				if o != 0 and f and not f.is_explored(p.x / MM * main.terrain.SIZE - main.terrain.SIZE * 0.5, p.y / MM * main.terrain.SIZE - main.terrain.SIZE * 0.5):
					continue
				_mm_overlay.draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color(cols[o], 0.55))
	for b in main.economy.buildings:
		_mm_overlay.draw_rect(Rect2(_to_mm(b.pos) - Vector2(2, 2), Vector2(4, 4)), Color(1, 1, 1))
	for ai in m.ais:
		if ai.alive:
			for b in ai.buildings:
				if f and not f.is_explored(b.pos.x, b.pos.z):
					continue
				_mm_overlay.draw_rect(Rect2(_to_mm(b.pos) - Vector2(2, 2), Vector2(4, 4)), cols[ai.id])
	_mm_overlay.draw_circle(_to_mm(Vector3.ZERO), 3.5, Color(1, 0.85, 0.3))
	var rig: Node3D = main.get_node("Kamera")
	var c := _to_mm(rig.target)
	var r: float = rig.dist / main.terrain.SIZE * MM * 0.9
	_mm_overlay.draw_rect(Rect2(c - Vector2(r, r * 0.6), Vector2(r * 2, r * 1.2)), Color(1, 1, 1, 0.9), false, 1.5)

func _mm_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		var s: float = main.terrain.SIZE
		var rig: Node3D = main.get_node("Kamera")
		rig.target.x = e.position.x / MM * s - s * 0.5
		rig.target.z = e.position.y / MM * s - s * 0.5
		minimap.accept_event()

# ---------- Fenster: Statistik & Produktionsketten ----------
func open_window(kind: String) -> void:
	if _win:
		_win.queue_free()
		_win = null
		if _win_kind == kind:
			_win_kind = ""
			return
	_win_kind = kind
	_win = PanelContainer.new()
	_panel_style(_win, 14)
	_win.anchor_left = 1.0
	_win.anchor_right = 1.0
	_win.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_win.offset_right = -14
	_win.offset_top = 86
	var wide := kind == "chains"
	_win.custom_minimum_size = Vector2(760 if wide else 460, 0)
	layer.add_child(_win)
	UiIcons.draggable(_win)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	_win.add_child(outer)
	var rx := RegEx.create_from_string("\\s*\\([A-Z]\\)$")
	UiIcons.title_bar(outer, ("🔗 " + tr("UI_CHAINS")) if wide else ("🔔 " + rx.sub(tr("UI_NEWS"), "")), func(): open_window(kind))
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(740 if wide else 440, 560 if wide else 460)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(sc)
	var vb := VBoxContainer.new()
	vb.name = "Inhalt"
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	sc.add_child(vb)
	_fill_window()

func _lbl(vb: Control, txt: String, size := 14, col := Color(0.96, 0.9, 0.78)) -> Control:
	# RichTextLabel, damit Warenbilder ([img]) direkt im Text stehen können
	var l := RichTextLabel.new()
	l.bbcode_enabled = true
	l.fit_content = true
	l.scroll_active = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.custom_minimum_size = Vector2(300, 0)
	l.add_theme_font_size_override("normal_font_size", size)
	l.add_theme_color_override("default_color", col)
	l.text = txt
	vb.add_child(l)
	return l

func _fill_window() -> void:
	var vb: VBoxContainer = _win.find_child("Inhalt", true, false)
	for c in vb.get_children():
		c.queue_free()
	var e: Node = main.economy
	var gold := Color(0.91, 0.77, 0.42)
	if _win_kind == "news":
		if news.is_empty():
			_lbl(vb, tr("NEWS_EMPTY"), 13)
		for i in range(news.size() - 1, -1, -1):
			_lbl(vb, "[color=#c9a24a]%s[/color]  %s" % [news[i][0], news[i][1]], 13)
		_unread = 0
		_bell.text = "🔔"
		return
	if _win_kind == "stats":
		_lbl(vb, "📊 " + tr("UI_STATS"), 20, gold)
		var people: int = main.settlers.workers.filter(func(w): return not w.role in ["kind", "dorf"] and not w.get("dead", false)).size()
		var sold: int = main.military.soldiers.filter(func(s): return s.owner == 0).size()
		_lbl(vb, "👥 %s %d   ⚔️ %s %d   🏠 %s %d" % [tr("ST_SETTLERS"), people, tr("ST_SOLDIERS"), sold, tr("ST_BUILDINGS"), e.buildings.size()])
		_lbl(vb, tr("ST_TABLE_HEAD"), 13, gold)
		for k in e.data.items:
			var made: int = e.stats.prod.get(k, 0)
			var used: int = e.stats.use.get(k, 0)
			if e.stock.get(k, 0) == 0 and made == 0 and used == 0:
				continue
			_lbl(vb, "%s %s  [b]%d[/b]   [color=#9f9]+%d[/color]  [color=#f99]−%d[/color]" % [UiIcons.bb(k, 20), tr("ITEM_" + k.to_upper()), e.stock[k], made, used], 13)
	else:
		_fill_chains(vb, e, gold)


# ---------- Produktionsketten im modernen Stil: je Kette eine Karte, je Gebäude eine Zeile ----------
func _ch_card(par: Control, col := Color(0, 0, 0, 0.25)) -> VBoxContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10; sb.content_margin_right = 10; sb.content_margin_top = 6; sb.content_margin_bottom = 8
	pc.add_theme_stylebox_override("panel", sb)
	par.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	pc.add_child(v)
	return v

func _ch_text(par: Control, t: String, sz := 13, col := Color(0.96, 0.9, 0.78), w := 0.0) -> Label:
	var l := Label.new()
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if w > 0.0:
		l.custom_minimum_size.x = w
	par.add_child(l)
	return l

func _ch_pill(par: Control, t: String, bg: Color) -> void:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 8; sb.content_margin_right = 8; sb.content_margin_top = 1; sb.content_margin_bottom = 1
	pc.add_theme_stylebox_override("panel", sb)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	par.add_child(pc)
	_ch_text(pc, t, 12, Color.WHITE)

func _fill_chains(vb: Control, e: Node, gold: Color) -> void:
	var sc: ScrollContainer = vb.get_parent()
	var keep := sc.scroll_vertical
	var lg := HBoxContainer.new()
	lg.add_theme_constant_override("separation", 8)
	vb.add_child(lg)
	_ch_pill(lg, "● " + tr("CH_RUNS"), Color(0.25, 0.5, 0.2, 0.85))
	_ch_pill(lg, "● " + tr("CH_MISSING"), Color(0.6, 0.35, 0.1, 0.85))
	_ch_pill(lg, "○ " + tr("CH_NOT_BUILT"), Color(0.3, 0.27, 0.24, 0.85))
	_ch_text(lg, tr("CH_CLICK"), 12, Color(0.8, 0.72, 0.58))
	for grp in CHAINS:
		var types: Array = grp[1].filter(func(t): return e.data.types.has(t))
		if types.is_empty():
			continue
		var built := types.filter(func(t): return e.buildings.any(func(b): return b.type == t and int(b.get("owner", 0)) == 0 and not b.get("removed", false))).size()
		var card := _ch_card(vb)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8)
		card.add_child(head)
		_ch_text(head, tr(grp[0]), 16, gold)
		var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL; head.add_child(sp)
		_ch_text(head, tr("CH_BUILT") % [built, types.size()], 12, Color(0.75, 0.7, 0.62))
		var flow := HFlowContainer.new()   # kurze Abschnitte teilen sich eine Zeile
		flow.add_theme_constant_override("h_separation", 22)
		flow.add_theme_constant_override("v_separation", 8)
		card.add_child(flow)
		var row: HBoxContainer = null
		var prev := ""
		var hints: Array = []
		for t in types:
			var live: Array = e.buildings.filter(func(b): return b.type == t and int(b.get("owner", 0)) == 0 and not b.get("removed", false) and b.build >= 1.0)
			var work: int = live.filter(func(b): return b.get("running", false) or String(b.get("status", "")) == "ST_WORKING").size()
			var ins: Array = e.inputs(t)
			var miss: Array = []
			for need in ins:
				var any := false
				for alt in String(need).split("|"):
					if e.stock.get(alt, 0) > 0:
						any = true
				if not any:
					miss.append(String(need).split("|")[0])
			# hängt dieser Betrieb an der Ware des vorigen? dann in derselben Reihe weiter, sonst neue Reihe
			var link := ""
			if prev != "":
				for o in e.outputs(prev):
					for need in ins:
						if String(o) in String(need).split("|"):
							link = String(o)
			if row == null or link == "":
				if row != null:
					_ch_out(row, e, prev)
				row = HBoxContainer.new()
				row.add_theme_constant_override("separation", 5)
				flow.add_child(row)
			else:
				_ch_arrow(row, [link])
			var warn: bool = miss.size() > 0 and not live.is_empty()
			_ch_node(row, t, live, work, warn)
			if warn:
				for k in miss:
					var who := _ch_producer(e, String(k))
					hints.append([t, String(k), who])
			prev = t
		if row != null:
			_ch_out(row, e, prev)
		for h in hints:
			var hr := HBoxContainer.new()
			hr.add_theme_constant_override("separation", 6)
			card.add_child(hr)
			_ch_pill(hr, "✖ " + tr("CH_WAITS") % [tr("BLD_" + String(h[0]).to_upper()), tr("ITEM_" + String(h[1]).to_upper())], Color(0.6, 0.15, 0.1, 0.85))
			if h[2] != "":
				_ch_text(hr, "→ " + tr("CH_FROM") % tr("BLD_" + String(h[2]).to_upper()), 12, gold)
	await get_tree().process_frame
	if is_instance_valid(sc):
		sc.scroll_vertical = keep

# welches Gebäude stellt die Ware her?
func _ch_producer(e: Node, item: String) -> String:
	for t in e.data.io:
		if item in e.outputs(t) and e.data.types.has(t):
			return t
	return ""

# Pfeil mit den Waren, die weitergereicht werden
func _ch_arrow(row: Control, items: Array) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(v)
	var ib := HBoxContainer.new()
	ib.alignment = BoxContainer.ALIGNMENT_CENTER
	ib.add_theme_constant_override("separation", 0)
	v.add_child(ib)
	for k in items:
		ib.add_child(UiIcons.icon_rect(String(k), 20))
	var a := _ch_text(v, "➜", 13, Color(0.8, 0.72, 0.58))
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

# Ende einer Reihe: Pfeil, erzeugte Waren und ihr Bestand im Lager
func _ch_out(row: Control, e: Node, t: String) -> void:
	var outs: Array = e.outputs(t)
	if outs.is_empty():
		return
	_ch_arrow(row, outs)
	var n := 0
	for k in outs:
		n += int(e.stock.get(k, 0))
	_ch_text(row, str(n), 16, Color(0.55, 0.94, 0.44) if n > 0 else Color(1, 0.48, 0.4))

# ein Betrieb als Karte: Bild, Name, Zustand – Klick springt zum Gebäude
func _ch_node(row: Control, t: String, live: Array, work: int, warn: bool) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(92, 84)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.165, 0.11, 0.067, 0.92)
	sb.border_color = Color(1, 0.69, 0.29) if warn else Color(0.36, 0.26, 0.16)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	b.add_theme_stylebox_override("normal", sb)
	var sh: StyleBoxFlat = sb.duplicate()
	sh.bg_color = Color(0.3, 0.2, 0.1, 0.95)
	sh.border_color = Color(0.91, 0.77, 0.42, 0.9)
	b.add_theme_stylebox_override("hover", sh if not live.is_empty() else sb)
	b.add_theme_stylebox_override("pressed", sh if not live.is_empty() else sb)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.modulate.a = 0.5 if live.is_empty() else 1.0
	b.tooltip_text = main.economy.tip_of(t)
	row.add_child(b)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var bi := TextureRect.new()
	bi.texture = UiIcons.bld_tex(t)
	bi.custom_minimum_size = Vector2(34, 34)
	bi.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bi.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	bi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bi)
	var nl := _ch_text(v, tr("BLD_" + t.to_upper()), 11)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.clip_text = true
	nl.custom_minimum_size.x = 88
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pw := CenterContainer.new()
	pw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pw)
	if live.is_empty():
		_ch_pill(pw, tr("CH_NOT_BUILT_SHORT"), Color(0.3, 0.27, 0.24, 0.85))
	elif warn or work == 0:
		_ch_pill(pw, tr("CH_WAIT") % live.size(), Color(0.6, 0.35, 0.1, 0.85) if warn else Color(0.3, 0.27, 0.24, 0.85))
	else:
		_ch_pill(pw, tr("CH_RUN") % live.size(), Color(0.25, 0.5, 0.2, 0.85))
	if not live.is_empty():
		b.pressed.connect(func():
			# der Reihe nach durch alle Gebäude dieser Art springen
			var i := int(b.get_meta("i", 0)) % live.size()
			b.set_meta("i", i + 1)
			var rig = main.get_node_or_null("Kamera")
			if rig and is_instance_valid(live[i].node):
				rig.target = live[i].pos)


# ---------- Wirtschaftsbilanz: Erzeugung und Verbrauch je Minute ----------
func _fill_balance(vb: Control, e: Node, gold: Color) -> void:
	_lbl(vb, "📈 " + tr("UI_BALANCE"), 20, gold)
	var mins: float = maxf(1.0, _game_time / 60.0)
	_lbl(vb, tr("BAL_HINT") % int(mins), 12)
	var rows: Array = []
	for k in e.data.items:
		var made: float = e.stats.prod.get(k, 0) / mins
		var used: float = e.stats.use.get(k, 0) / mins
		if made == 0.0 and used == 0.0:
			continue
		rows.append([k, made, used, made - used])
	rows.sort_custom(func(a, b): return a[3] < b[3])
	if rows.is_empty():
		_lbl(vb, tr("BAL_EMPTY"), 13)
	for r in rows:
		var net: float = r[3]
		var col := "#9f9" if net > 0.05 else ("#f88" if net < -0.05 else "#ddd")
		_lbl(vb, "%s %s   [color=#9f9]+%.1f[/color]  [color=#f99]−%.1f[/color]  →  [color=%s][b]%+.1f[/b][/color] %s" % [UiIcons.bb(r[0], 20), tr("ITEM_" + String(r[0]).to_upper()), r[1], r[2], col, net, tr("BAL_PER_MIN")], 13)

# ---------- Militär-Übersicht ----------
func _fill_military(vb: Control, e: Node, gold: Color) -> void:
	var m: Node = main.military
	_lbl(vb, "⚔️ " + tr("UI_MILITARY"), 20, gold)
	if m.peace():
		_lbl(vb, tr("MSG_PEACE"), 14)
	var own: Array = m.soldiers.filter(func(s): return s.owner == 0)
	var towers: Array = e.buildings.filter(func(b): return m.is_military(b.type) and b.build >= 1.0)
	_lbl(vb, tr("MIL_OWN") % [own.size(), m.count_available(0), towers.size(), int(m.land_share(0) * 100.0)], 14)
	for b in towers:
		_lbl(vb, "  [img=20]res://icons/buildings/%s.png[/img] %s – %s %d" % [b.type, tr("BLD_" + String(b.type).to_upper()), tr("MIL_GARRISON"), int(b.get("garrison", 0))], 13)
	var tot := 0.0
	for s in own:
		tot += m.strength(s)
	_lbl(vb, tr("MIL_FIGHTERS") % [own.size(), int(tot)], 16, gold)
	for s in own:
		_lbl(vb, "  %s [b]%s[/b] · %s %d%s" % ["🏹" if s.kind == "bogen" else "⚔️", tr(m.RANKS[s.kind][s.rank]), tr("MIL_STRENGTH"), int(m.strength(s)), (" · [color=#ff8a6a]" + tr("MIL_HUNGRY") + "[/color]") if s.get("hungry", false) else ""], 13)
	_lbl(vb, tr("MIL_RANKS_HELP") % [" → ".join(m.RANKS.schwert.map(func(k): return tr(k))), " → ".join(m.RANKS.bogen.map(func(k): return tr(k)))], 12)
	_lbl(vb, tr("MIL_ENEMIES"), 16, gold)
	if m.ais.is_empty():
		_lbl(vb, tr("MIL_NONE"), 13)
	for ai in m.ais:
		var st: String = tr("MIL_DEFEATED") if not ai.get("alive", true) else ("🕊️ " + tr("AI_PEACEFUL") if ai.get("peaceful", false) else "⚔️ " + tr("AI_AGGRESSIVE"))
		var sold: int = m.soldiers.filter(func(s): return s.owner == ai.id).size()
		_lbl(vb, "[b]%s[/b]\n   %s · %s · %s %d · %s %d · %s %d %%" % [tr(ai.name), tr("DIFF_" + String(ai.diff).to_upper()), st, tr("ST_BUILDINGS"), ai.buildings.size(), tr("ST_SOLDIERS"), sold, tr("MIL_LAND"), int(m.land_share(ai.id) * 100.0)], 13)

# ---------- Meldungen ----------
func _log_news(text: String) -> void:
	# Meldungen mit Spielzeit seit Start (Minuten:Sekunden), keine Uhrzeit
	news.append(["%d:%02d" % [int(_game_time / 60.0), int(fmod(_game_time, 60.0))], text])
	if news.size() > 60:
		news.pop_front()
	if _win_kind == "news":
		_fill_window()
		return
	_unread += 1
	_bell.text = "🔔%d" % _unread

# ---------- Ton an/aus ----------
func toggle_sound() -> void:
	var muted := not AudioServer.is_bus_mute(0)
	AudioServer.set_bus_mute(0, muted)
	_sound_btn.text = "🔇" if muted else "🔊"

# ---------- Gebäude-Schilder ----------
func toggle_labels() -> void:
	labels_on = not labels_on
	_update_labels()

# Gebäudeschilder als gut lesbare Tafeln (2D, immer scharf): Name + Status in Farbe.
# Gestoppte Produktion zeigt immer – auch ohne Schilder – ein rotes Pause-Zeichen über dem Haus.
var _plates := {}     # Gebäude-Schlüssel -> {panel, name, status, pause}
var _plate_layer: Control

func _update_labels() -> void:
	pass   # Inhalt wird in _update_plates() jedes Bild aktualisiert

func _make_plate() -> Dictionary:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.09, 0.06, 0.88)
	sb.border_color = Color(0.72, 0.55, 0.3, 0.9)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 3
	sb.content_margin_bottom = 4
	pc.add_theme_stylebox_override("panel", sb)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(vb)
	var nm := Label.new()
	nm.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	nm.add_theme_font_size_override("font_size", 15)
	nm.add_theme_color_override("font_color", Color(1, 0.86, 0.5))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(nm)
	var st := Label.new()
	st.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	st.add_theme_font_size_override("font_size", 12)
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(st)
	_plate_layer.add_child(pc)
	# Pause-Zeichen: roter Kreis mit ⏸
	var pz := PanelContainer.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.78, 0.16, 0.12, 0.95)
	ps.border_color = Color(1, 0.9, 0.8)
	ps.set_border_width_all(2)
	ps.set_corner_radius_all(18)
	ps.content_margin_left = 7
	ps.content_margin_right = 7
	ps.content_margin_top = 2
	ps.content_margin_bottom = 2
	pz.add_theme_stylebox_override("panel", ps)
	pz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pl := Label.new()
	pl.text = "⏸"
	pl.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	pl.add_theme_font_size_override("font_size", 20)
	pl.add_theme_color_override("font_color", Color.WHITE)
	pz.add_child(pl)
	_plate_layer.add_child(pz)
	# Warnzeichen: rotes, hüpfendes Ausrufezeichen (Einwohner oder Werkzeug fehlt)
	var wz := Label.new()
	wz.text = "!"
	wz.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	wz.add_theme_font_size_override("font_size", 64)
	wz.add_theme_color_override("font_color", Color(0.95, 0.12, 0.08))
	wz.add_theme_color_override("font_outline_color", Color(1, 0.95, 0.85))
	wz.add_theme_constant_override("outline_size", 12)
	wz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate_layer.add_child(wz)
	return {"panel": pc, "name": nm, "status": st, "pause": pz, "warn": wz}

const WARN_ST := ["ST_NO_PEOPLE", "ST_NO_TOOL"]

func _status_col(st: String, b: Dictionary) -> Color:
	if b.get("paused", false):
		return Color(1, 0.45, 0.38)
	if st in ["ST_WORKING", "ST_BUILDING", "ST_HOUSE_OK", "ST_HK_TRAIN", "ST_SEARCHING"] or st.begins_with("ST_TRAIN"):
		return Color(0.6, 0.95, 0.5)
	if st in ["ST_MISSING", "ST_NO_PEOPLE", "ST_OUT_FULL", "ST_HOUSE_MISSING", "ST_NOTHING_FOUND"] or st.begins_with("SITE_WAIT"):
		return Color(1, 0.75, 0.35)
	return Color(0.9, 0.86, 0.78)

func _update_plates() -> void:
	if _plate_layer == null:
		_plate_layer = Control.new()
		_plate_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		_plate_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_plate_layer)
		layer.move_child(_plate_layer, 0)   # unter allen Fenstern
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var seen := {}
	var vs := get_viewport().get_visible_rect().size
	for b in main.economy.buildings:
		if b.get("removed", false) or not is_instance_valid(b.node) or int(b.get("owner", 0)) != 0:
			continue
		var key := str(b.node.get_instance_id())
		var paused: bool = b.get("paused", false)
		var warn: bool = not paused and b.build >= 1.0 and String(b.get("status", "")) in WARN_ST
		if not labels_on and not paused and not warn:
			continue
		seen[key] = true
		if not _plates.has(key):
			_plates[key] = _make_plate()
		var P: Dictionary = _plates[key]
		var top: Vector3 = b.pos + Vector3(0, 5.2, 0)
		var dist: float = cam.global_position.distance_to(b.pos)
		var vis: bool = not cam.is_position_behind(top) and dist < 140.0
		var sp: Vector2 = cam.unproject_position(top)
		vis = vis and sp.x > -100 and sp.x < vs.x + 100 and sp.y > -60 and sp.y < vs.y + 60
		var fade := clampf((140.0 - dist) / 30.0, 0.0, 1.0)
		var pc: PanelContainer = P.panel
		pc.visible = vis and labels_on
		if pc.visible:
			var st: String = String(b.get("status", ""))
			P.name.text = tr("BLD_" + String(b.type).to_upper())
			P.status.text = (tr("ST_PAUSED") if paused else tr(st)) if (st != "" or paused) else ""
			P.status.visible = P.status.text != ""
			P.status.add_theme_color_override("font_color", _status_col(st, b))
			pc.reset_size()
			pc.position = (sp - Vector2(pc.size.x * 0.5, pc.size.y)).round()
			pc.modulate.a = fade
		var pz: PanelContainer = P.pause
		pz.visible = vis and paused
		if pz.visible:
			pz.reset_size()
			var off := Vector2(0, pc.size.y + 6) if pc.visible else Vector2.ZERO
			pz.position = (sp - Vector2(pz.size.x * 0.5, pz.size.y) - off).round()
			pz.modulate.a = maxf(0.6, fade)
		var wz: Label = P.warn
		wz.visible = vis and warn
		if wz.visible:
			var tt := Time.get_ticks_msec() * 0.001
			var hop := absf(sin(tt * 4.0)) * 10.0          # hüpft
			var pulse := 1.0 + 0.15 * sin(tt * 8.0)        # pulsiert
			wz.reset_size()
			wz.pivot_offset = wz.size * 0.5
			wz.scale = Vector2.ONE * pulse
			var off2 := Vector2(0, pc.size.y + 4) if pc.visible else Vector2.ZERO
			wz.position = (sp - Vector2(wz.size.x * 0.5, wz.size.y + hop) - off2).round()
			wz.modulate.a = maxf(0.7, fade)
	for key in _plates.keys():
		if not seen.has(key):
			_plates[key].panel.queue_free()
			_plates[key].pause.queue_free()
			_plates[key].warn.queue_free()
			_plates.erase(key)
