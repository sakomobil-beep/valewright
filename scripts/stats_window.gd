extends Node
## Statistik-Fenster: Überblick mit Kennzahlen und Verlaufskurven, Waren-Tabelle mit
## Verlauf je Ware, Gebäude-Übersicht. Verlaufsdaten werden alle 20 s aufgezeichnet.

const SAMPLE := 20.0
const MAXS := 180          # 180 × 20 s = 1 Stunde Verlauf
const GOLD := Color(0.91, 0.77, 0.42)
const TEXT := Color(0.96, 0.9, 0.78)
const DIM := Color(0.75, 0.68, 0.55)
const GREEN := Color(0.55, 0.85, 0.45)
const RED := Color(0.95, 0.5, 0.4)
const BLUE := Color(0.45, 0.7, 0.95)

var main: Node3D
var layer: CanvasLayer
var hist: Array = []       # {t, pop, car, sold, bld, land, stock{}, prod{}, use{}}
var _t := 0.0
var _time := 0.0
var win: Control
var tab := 0
var mode := "stats"        # "stats" oder "balance"
var span := 5.0            # Bilanz-Zeitraum in Minuten (0 = seit Spielbeginn)
var sel_item := "bretter"
var _body: VBoxContainer
var _refresh_t := 0.0

func _process(dt: float) -> void:
	_time += dt
	_t += dt
	if _t >= SAMPLE or hist.is_empty():
		_t = 0.0
		_sample()
	if win and is_instance_valid(win) and win.visible:
		_refresh_t += dt
		if _refresh_t > 3.0:
			_refresh_t = 0.0
			_fill()

func _sample() -> void:
	var e: Node = main.economy
	var s := {"t": _time, "pop": _people(), "car": _carriers(), "sold": _soldiers(), "bld": _own_buildings().size(),
		"land": main.military.land_share(0) * 100.0, "stock": e.stock.duplicate(), "prod": e.stats.prod.duplicate(), "use": e.stats.use.duplicate()}
	hist.append(s)
	if hist.size() > MAXS:
		hist.pop_front()

func _people() -> int:
	return main.settlers.workers.filter(func(w): return not w.role in ["kind", "dorf", "soldat"] and not w.get("dead", false)).size()

func _carriers() -> int:
	return main.settlers.workers.filter(func(w): return w.role == "traeger" and not w.get("dead", false)).size()

func _soldiers() -> int:
	return main.military.soldiers.filter(func(s): return s.owner == 0).size()

func _own_buildings() -> Array:
	return main.economy.buildings.filter(func(b): return not b.get("removed", false) and b.get("owner", 0) == 0)

# ---------- Fenster ----------
func toggle(m := "stats") -> void:
	if win and is_instance_valid(win):
		win.queue_free()
		win = null
		if mode == m:
			return
	if mode != m:
		tab = 0
	mode = m
	_sample()
	win = PanelContainer.new()
	win.add_theme_stylebox_override("panel", UiIcons.wood(14))
	win.set_anchors_preset(Control.PRESET_CENTER)
	win.grow_horizontal = Control.GROW_DIRECTION_BOTH
	win.grow_vertical = Control.GROW_DIRECTION_BOTH
	win.custom_minimum_size = Vector2(820, 580)
	layer.add_child(win)
	UiIcons.draggable(win)
	# dunkler, fast deckender Hintergrund, damit Zahlen gut lesbar sind
	var inner := PanelContainer.new()
	var ib := StyleBoxFlat.new()
	ib.bg_color = Color(0, 0, 0, 0)   # der neue Fensterrahmen ist selbst dunkel und deckend
	ib.set_content_margin_all(2)
	inner.add_theme_stylebox_override("panel", ib)
	win.add_child(inner)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	inner.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := Label.new()
	var tt: String = tr("UI_STATS") if mode == "stats" else tr("UI_BALANCE")
	var rx := RegEx.create_from_string("\\s*\\([A-Z]\\)$")
	if mode == "military":
		tt = tr("UI_MILITARY")
	title.text = {"stats": "📊 ", "balance": "📈 ", "military": "⚔️ "}[mode] + rx.sub(tt, "")
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.94, 0.77, 0.36))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var tabs := HBoxContainer.new()
	tabs.name = "Tabs"
	tabs.add_theme_constant_override("separation", 6)
	head.add_child(tabs)
	for i in (5 if mode == "stats" else 3):
		var b := Button.new()
		b.text = tr({"stats": ["STW_OVERVIEW", "STW_GOODS", "STW_BUILDINGS", "STW_UNLOCKS", "STW_PEOPLE"], "balance": ["BLW_TABLE", "BLW_BOTTLENECKS", "BLW_HISTORY"], "military": ["STW_OVERVIEW", "MLW_FIGHTERS", "MLW_TOWERS"]}[mode][i])
		b.toggle_mode = true
		b.button_pressed = i == tab
		b.custom_minimum_size = Vector2(120, 34)
		b.pressed.connect(func():
			tab = i
			for k in tabs.get_child_count():
				tabs.get_child(k).button_pressed = k == i
			_fill())
		tabs.add_child(b)
	head.add_child(UiIcons.close_btn(func(): toggle(mode)))
	var line := ColorRect.new()
	line.color = Color(0.72, 0.54, 0.23, 0.6)
	line.custom_minimum_size = Vector2(0, 2)
	vb.add_child(line)
	var sc := ScrollContainer.new()
	sc.name = "Scroll"
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(sc)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	sc.add_child(_body)
	_fill()

func _fill() -> void:
	if _body == null or not is_instance_valid(_body):
		return
	var sc: ScrollContainer = _body.get_parent()
	var keep := sc.scroll_vertical
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	var tabs = win.find_child("Tabs", true, false)
	if tabs:
		for k in tabs.get_child_count():
			tabs.get_child(k).button_pressed = k == tab
	if mode == "military":
		match tab:
			0: _mil_overview()
			1: _mil_fighters()
			2: _mil_towers()
	elif mode == "balance":
		match tab:
			0: _bal_table()
			1: _bal_bottlenecks()
			2: _bal_history()
	else:
		match tab:
			0: _overview()
			1: _goods()
			2: _buildings()
			3: _unlocks()
			4: _residents()
	await get_tree().process_frame
	if is_instance_valid(sc):
		sc.scroll_vertical = keep

# ---------- Bausteine ----------
func _label(parent: Control, txt: String, size := 15, col := TEXT, w := 0.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = txt
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.horizontal_alignment = align
	if w > 0:
		l.custom_minimum_size.x = w
		l.clip_text = true
	parent.add_child(l)
	return l

func _section(txt: String) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	_body.add_child(hb)
	_label(hb, txt, 17, GOLD)
	var line := ColorRect.new()
	line.color = Color(0.79, 0.64, 0.29, 0.3)
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(line)

func _tile(parent: Control, icon: String, value: String, name: String, delta := "") -> void:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.24)
	sb.set_corner_radius_all(9)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	_label(top, icon + " " + value, 24, TEXT)
	if delta != "":
		_label(top, delta, 13, GREEN if not delta.begins_with("−") else RED)
	_label(v, name, 12, DIM)

# Liniendiagramm mit mehreren Kurven
func _chart(series: Array, h := 170.0, title := "") -> void:
	var box := VBoxContainer.new()
	_body.add_child(box)
	if title != "" or series.size() > 1:
		var leg := HBoxContainer.new()
		leg.add_theme_constant_override("separation", 14)
		box.add_child(leg)
		if title != "":
			_label(leg, title, 14, TEXT)
		for s in series:
			_label(leg, "● " + s.name, 13, s.col)
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(c)
	var font := ThemeDB.fallback_font
	c.draw.connect(func():
		var W: float = c.size.x
		var H: float = c.size.y
		c.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.25))
		var mx := 1.0
		for s in series:
			for v in s.data:
				mx = maxf(mx, float(v))
		mx = ceilf(mx * 1.1 / 4.0) * 4.0
		var L := 40.0
		var B := 18.0
		for g in 5:
			var y := H - B - (H - B - 8) * g / 4.0
			c.draw_line(Vector2(L, y), Vector2(W - 6, y), Color(1, 1, 1, 0.08))
			c.draw_string(font, Vector2(4, y + 4), str(int(mx * g / 4.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
		var n: int = hist.size()
		if n >= 2:
			var mins: float = (hist[-1].t - hist[0].t) / 60.0
			c.draw_string(font, Vector2(L, H - 3), tr("STW_AGO") % int(ceilf(mins)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
			c.draw_string(font, Vector2(W - 50, H - 3), tr("STW_NOW"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
		for s in series:
			var d: Array = s.data
			if d.size() < 2:
				continue
			var pts := PackedVector2Array()
			for i in d.size():
				pts.append(Vector2(L + (W - 6 - L) * i / float(d.size() - 1), H - B - (H - B - 8) * float(d[i]) / mx))
			var fill := pts.duplicate()
			fill.append(Vector2(pts[-1].x, H - B))
			fill.append(Vector2(pts[0].x, H - B))
			var fc: Color = s.col
			fc.a = 0.12
			c.draw_colored_polygon(fill, fc)
			c.draw_polyline(pts, s.col, 2.0, true)
			c.draw_circle(pts[-1], 3.5, s.col))

func _series(key: String) -> Array:
	return hist.map(func(s): return float(s.get(key, 0)))

func _rate(item: String, kind: String, minutes := 5.0) -> float:
	# Menge pro Minute über die letzten Minuten (0 = seit Spielbeginn)
	if minutes <= 0.0:
		return float(main.economy.stats[kind].get(item, 0)) / maxf(1.0, _time / 60.0)
	if hist.size() < 2:
		return 0.0
	var now: Dictionary = hist[-1]
	var old: Dictionary = hist[0]
	for s in hist:
		if now.t - s.t <= minutes * 60.0:
			old = s
			break
	var dtm: float = maxf(0.5, (now.t - old.t) / 60.0)
	var cur: float = float(main.economy.stats[kind].get(item, 0))
	return (cur - float(old[kind].get(item, 0))) / dtm

# ---------- Reiter: Überblick ----------
func _overview() -> void:
	var e: Node = main.economy
	var own := _own_buildings()
	var happy := own.filter(func(b): return b.type == "wohnhaus" and int(b.get("sat", 0)) >= 1).size()
	var houses := own.filter(func(b): return b.type == "wohnhaus" and b.build >= 1.0).size()
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_body.add_child(grid)
	var d := func(key: String) -> String:
		if hist.size() < 4:
			return ""
		var old: float = float(hist[maxi(0, hist.size() - 16)].get(key, 0))
		var v: float = float(hist[-1].get(key, 0)) - old
		return "" if absf(v) < 0.5 else ("+%d" % int(v) if v > 0 else "−%d" % int(-v))
	_tile(grid, "🏠", str(own.size()), tr("ST_BUILDINGS"), d.call("bld"))
	_tile(grid, "🚩", "%d %%" % int(main.military.land_share(0) * 100.0), tr("MIL_LAND"), "")
	_tile(grid, "🪙", str(int(e.stock.get("muenzen", 0))), tr("ITEM_MUENZEN"), "")
	_tile(grid, "😊", "%d / %d" % [happy, houses], tr("STW_HAPPY"), "")
	var total := 0
	for k in e.stock:
		if k != "muenzen":
			total += int(e.stock[k])
	_tile(grid, "📦", str(total), tr("STW_STOCK_TOTAL"), "")
	_pop_houses()
	_section(tr("STW_GROWTH"))
	_chart([{"name": tr("ST_SETTLERS"), "data": _series("pop"), "col": GREEN}, {"name": tr("STW_CARRIERS"), "data": _series("car"), "col": GOLD},
		{"name": tr("ST_SOLDIERS"), "data": _series("sold"), "col": RED}, {"name": tr("ST_BUILDINGS"), "data": _series("bld"), "col": BLUE}])
	_section(tr("STW_TOP"))
	var rows: Array = []
	for k in e.data.items:
		var r := _rate(k, "prod")
		if r > 0.01:
			rows.append([k, r, _rate(k, "use")])
	rows.sort_custom(func(a, b): return a[1] > b[1])
	if rows.is_empty():
		_label(_body, tr("STW_NO_PROD"), 13, DIM)
	for r in rows.slice(0, 8):
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		_body.add_child(hb)
		hb.add_child(UiIcons.icon_rect(r[0], 22))
		_label(hb, tr("ITEM_" + String(r[0]).to_upper()), 14, TEXT, 160)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = rows[0][1]
		bar.value = r[1]
		bar.custom_minimum_size = Vector2(320, 14)
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var fs := StyleBoxFlat.new()
		fs.bg_color = GREEN.darkened(0.2)
		fs.set_corner_radius_all(4)
		bar.add_theme_stylebox_override("fill", fs)
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(0, 0, 0, 0.3)
		bs.set_corner_radius_all(4)
		bar.add_theme_stylebox_override("background", bs)
		hb.add_child(bar)
		_label(hb, tr("STW_PER_MIN") % snappedf(r[1], 0.1), 13, GREEN, 120)

# Bevölkerung, Wohnhäuser je Stufe, was für den Aufstieg fehlt, Probleme
func _pop_houses() -> void:
	var e: Node = main.economy
	var st = main.settlers
	_section(tr("STW_POP"))
	var g := GridContainer.new()
	g.columns = 6
	g.add_theme_constant_override("h_separation", 8)
	_body.add_child(g)
	var work := 0
	for w in st.workers:
		if not w.get("dead", false) and not w.role in ["traeger", "soldat", "kind", "dorf", "bauarbeiter"]:
			work += 1
	_tile(g, "🏠", "%d/%d" % [e.residents, e.home_cap()], tr("POP_FREE"))
	_tile(g, "🧑", str(maxi(0, e.free_people())), tr("POP_IDLE"))
	_tile(g, "👥", str(work), tr("POP_WORKERS"))
	_tile(g, "🧺", str(_carriers()), tr("POP_CARRIERS"))
	_tile(g, "👷", str(int(e.builders_n)), tr("POP_BUILDERS"))
	_tile(g, "⚔️", str(_soldiers()), tr("POP_SOLDIERS"))
	var houses := _own_buildings().filter(func(b): return b.type == "wohnhaus" and b.build >= 1.0)
	_section(tr("STW_HOUSES"))
	var g2 := GridContainer.new()
	g2.columns = 5
	g2.add_theme_constant_override("h_separation", 8)
	_body.add_child(g2)
	var need := {}
	for lv in 5:
		var n := houses.filter(func(b): return int(b.get("lvl", 0)) == lv).size()
		_tile(g2, ["🛖", "🏡", "🏠", "🏛️", "🏰"][lv], str(n), tr("HOUSE_%d" % lv))
	for b in houses:
		for k in b.get("miss", []):
			need[k] = int(need.get(k, 0)) + 1
	if need.is_empty():
		_label(_body, tr("STW_HOUSES_OK"), 13, GREEN)
	else:
		_label(_body, tr("STW_NEXT_NEED"), 13, DIM)
		var keys := need.keys()
		keys.sort_custom(func(a, b): return need[a] > need[b])
		for k in keys:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 8)
			_body.add_child(hb)
			hb.add_child(UiIcons.icon_rect(k, 22))
			_label(hb, tr("ITEM_" + String(k).to_upper()), 14, TEXT, 160)
			_label(hb, tr("STW_HOUSES_WAIT") % need[k], 13, GOLD)
	_section(tr("STW_PROBLEMS"))
	var own := _own_buildings()
	var np := own.filter(func(b): return b.build >= 1.0 and String(b.get("status", "")) == "ST_NO_PEOPLE").size()
	var nt := own.filter(func(b): return b.build >= 1.0 and String(b.get("status", "")) == "ST_NO_TOOL").size()
	var nm := own.filter(func(b): return b.build >= 1.0 and String(b.get("status", "")) == "ST_MISSING").size()
	var waiting := 0
	for b in e.buildings:
		waiting += e.out_total(b)
	var any := false
	for row in [[np, "STW_P_PEOPLE"], [nt, "STW_P_TOOL"], [nm, "STW_P_MISSING"], [waiting if waiting > 12 else 0, "STW_P_WAITING"]]:
		if int(row[0]) > 0:
			any = true
			_label(_body, "❗ " + tr(row[1]) % int(row[0]), 14, Color(1, 0.5, 0.4))
	if not any:
		_label(_body, tr("STW_P_NONE"), 13, GREEN)

# ---------- Reiter: Waren ----------
func _goods() -> void:
	var e: Node = main.economy
	_label(_body, tr("STW_GOODS_HINT"), 12, DIM)
	# ausgewählte Ware mit Verlauf
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 8)
	_body.add_child(sh)
	sh.add_child(UiIcons.icon_rect(sel_item, 28))
	_label(sh, tr("ITEM_" + sel_item.to_upper()), 18, GOLD)
	_label(sh, "  %s %d · %s" % [tr("STW_IN_STOCK"), int(e.stock.get(sel_item, 0)), tr("STW_PER_MIN") % snappedf(_rate(sel_item, "prod") - _rate(sel_item, "use"), 0.1)], 14, TEXT)
	_chart([{"name": tr("STW_STOCK"), "data": hist.map(func(s): return float(s.stock.get(sel_item, 0))), "col": GOLD}], 130.0)
	# Tabelle
	var head := HBoxContainer.new()
	_body.add_child(head)
	for c in [[tr("STW_COL_ITEM"), 210], [tr("STW_COL_STOCK"), 80], [tr("STW_COL_MADE"), 100], [tr("STW_COL_USED"), 100], [tr("STW_COL_NET"), 120], [tr("STW_COL_TREND"), 130]]:
		_label(head, c[0], 13, GOLD, c[1], HORIZONTAL_ALIGNMENT_LEFT if c[0] == tr("STW_COL_ITEM") else (HORIZONTAL_ALIGNMENT_CENTER if c[0] == tr("STW_COL_TREND") else HORIZONTAL_ALIGNMENT_RIGHT))
	var groups: Array = preload("res://scripts/resbar.gd").GROUPS
	for g in groups:
		var any := false
		for k in g[1]:
			if e.data.items.has(k) and (int(e.stock.get(k, 0)) > 0 or e.stats.prod.has(k) or e.stats.use.has(k)):
				any = true
		if not any:
			continue
		_label(_body, tr(g[0]), 14, GOLD)
		var odd := false
		for k in g[1]:
			if not e.data.items.has(k):
				continue
			var st := int(e.stock.get(k, 0))
			var made := int(e.stats.prod.get(k, 0))
			var used := int(e.stats.use.get(k, 0))
			if st == 0 and made == 0 and used == 0:
				continue
			odd = not odd
			var row := Button.new()
			row.flat = true
			row.custom_minimum_size = Vector2(0, 30)
			var rs := StyleBoxFlat.new()
			rs.bg_color = Color(1, 1, 1, 0.04 if odd else 0.0) if k != sel_item else Color(0.91, 0.77, 0.42, 0.18)
			rs.set_corner_radius_all(4)
			row.add_theme_stylebox_override("normal", rs)
			var rh: StyleBoxFlat = rs.duplicate()
			rh.bg_color = Color(0.91, 0.77, 0.42, 0.12)
			row.add_theme_stylebox_override("hover", rh)
			row.pressed.connect(func(): sel_item = k; _fill())
			_body.add_child(row)
			var hb := HBoxContainer.new()
			hb.set_anchors_preset(Control.PRESET_FULL_RECT)
			hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(hb)
			var ic := UiIcons.icon_rect(k, 22)
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(ic)
			_label(hb, tr("ITEM_" + k.to_upper()), 14, TEXT, 184)
			_label(hb, str(st), 15, TEXT, 80, HORIZONTAL_ALIGNMENT_RIGHT)
			_label(hb, "+%d" % made, 14, GREEN, 100, HORIZONTAL_ALIGNMENT_RIGHT)
			_label(hb, "−%d" % used, 14, RED, 100, HORIZONTAL_ALIGNMENT_RIGHT)
			var net := _rate(k, "prod") - _rate(k, "use")
			_label(hb, ("%+.1f" % net) if absf(net) >= 0.05 else "±0", 14, GREEN if net > 0.05 else (RED if net < -0.05 else DIM), 120, HORIZONTAL_ALIGNMENT_RIGHT)
			hb.add_child(_spark(hist.map(func(s): return float(s.stock.get(k, 0)))))
			for ch in hb.get_children():
				ch.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _spark(d: Array) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(130, 26)
	c.draw.connect(func():
		c.draw_rect(Rect2(10, 3, 120, 20), Color(0, 0, 0, 0.2))
		if d.size() < 2:
			return
		var mn: float = d.min()
		var mx: float = maxf(d.max(), mn + 1.0)
		var pts := PackedVector2Array()
		for i in d.size():
			pts.append(Vector2(10 + 120.0 * i / (d.size() - 1), 21 - 16.0 * (float(d[i]) - mn) / (mx - mn)))
		var up: bool = d[-1] >= d[0]
		c.draw_polyline(pts, GREEN if up else RED, 1.5, true))
	return c

# ---------- Reiter: Gebäude ----------
# ---------- Freischaltungen: alle Stufen, gesperrte als Schatten ----------
func _unlocks() -> void:
	var e: Node = main.economy
	var all_free: bool = String(Session.cfg.get("unlock", "normal")) == "alle"
	for tier in 6:
		var ok: bool = all_free or tier <= int(e.unl)
		var head_txt: String = tr("UNL_START") if tier == 0 else tr("LOCK_%d" % (tier - 1))
		_section(("✅ " if ok else "🔒 ") + head_txt)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		_body.add_child(flow)
		for t in e.types_of_tier(tier):
			var vb := VBoxContainer.new()
			vb.custom_minimum_size = Vector2(96, 0)
			flow.add_child(vb)
			var tr_ := TextureRect.new()
			tr_.texture = UiIcons.bld_tex("lagerhaus" if t == "lager" else t)
			tr_.custom_minimum_size = Vector2(64, 64)
			tr_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr_.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			if not ok:
				tr_.modulate = Color(0.15, 0.13, 0.12, 0.85)   # Schatten
			vb.add_child(tr_)
			var l := _label(vb, tr("BLD_" + t.to_upper()) if ok else "?", 12, TEXT if ok else Color(0.6, 0.55, 0.5), 96, HORIZONTAL_ALIGNMENT_CENTER)
			l.clip_text = false
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.add_theme_font_size_override("font_size", 11)
			l.tooltip_text = e.tip_of(t) if ok else ""
			l.mouse_filter = Control.MOUSE_FILTER_PASS

# ---------- Bewohner: alle Siedler mit Namen, Favoriten oben ----------
var favs := {}
func _residents() -> void:
	var st: Node3D = main.settlers
	var list: Array = st.workers.filter(func(w): return is_instance_valid(w.node))
	list.sort_custom(func(a, b):
		var fa := favs.has(People.name_of(a))
		var fb := favs.has(People.name_of(b))
		if fa != fb:
			return fa
		return People.name_of(a) < People.name_of(b))
	_label(_body, tr("STW_PEOPLE_HINT") % list.size(), 13, Color(0.8, 0.75, 0.65))
	for w in list:
		var nm := People.name_of(w)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		_body.add_child(hb)
		var star := Button.new()
		star.text = "⭐" if favs.has(nm) else "☆"
		star.flat = true
		star.custom_minimum_size = Vector2(30, 0)
		star.pressed.connect(func():
			if favs.has(nm): favs.erase(nm)
			else: favs[nm] = true
			_fav_star(w, favs.has(nm))
			_fill())
		hb.add_child(star)
		var role := String(w.get("role", "traeger"))
		_label(hb, nm, 14, GOLD if favs.has(nm) else TEXT, 200)
		_label(hb, People.role_name(w), 13, TEXT, 150)
		_label(hb, People.thought(w, main.economy), 12, Color(0.8, 0.75, 0.65), 330)
		var go := Button.new()
		go.text = "📍"
		go.tooltip_text = tr("UI_P_FOLLOW")
		go.pressed.connect(func():
			var rig = main.get_node_or_null("Kamera")
			if rig and "follow_node" in rig:
				rig.follow_node = w.node
			main.builder.person = w
			main.builder._person_refresh()
			main.builder.person_panel.visible = true
			main.builder.info_panel.visible = false)
		hb.add_child(go)

# goldenes Sternchen über dem Kopf von Lieblings-Siedlern
func _fav_star(w: Dictionary, on: bool) -> void:
	var n: Node3D = w.node
	var s: Label3D = n.get_node_or_null("Fav")
	if on and s == null:
		s = Label3D.new()
		s.name = "Fav"
		s.text = "⭐"
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.font_size = 64
		s.pixel_size = 0.004
		s.position = Vector3(0, 2.3, 0)
		n.add_child(s)
	elif not on and s:
		s.queue_free()

func _buildings() -> void:
	var e: Node = main.economy
	var own := _own_buildings()
	var head := HBoxContainer.new()
	_body.add_child(head)
	for c in [[tr("STW_COL_BLD"), 250], [tr("STW_COL_COUNT"), 80], [tr("STW_COL_WORK"), 110], [tr("STW_COL_WAIT"), 110], [tr("STW_COL_SITE"), 110]]:
		_label(head, c[0], 13, GOLD, c[1], HORIZONTAL_ALIGNMENT_LEFT if c[1] == 250 else HORIZONTAL_ALIGNMENT_RIGHT)
	for cat in e.data.cats:
		var types: Array = cat.types.filter(func(t): return own.any(func(b): return b.type == t))
		if types.is_empty():
			continue
		_label(_body, String(cat.icon) + " " + tr(cat.key), 14, GOLD)
		for t in types:
			var list: Array = own.filter(func(b): return b.type == t)
			var built: Array = list.filter(func(b): return b.build >= 1.0)
			var working := built.filter(func(b): return b.get("running", false) or String(b.get("status", "")) in ["ST_WORKING", "ST_HARVEST", "ST_SOW", "ST_FEED", "ST_DRAW_WATER", "ST_PUB"]).size()
			var hb := HBoxContainer.new()
			_body.add_child(hb)
			var tr_ := TextureRect.new()
			tr_.texture = UiIcons.bld_tex("lagerhaus" if t == "lager" else t)
			tr_.custom_minimum_size = Vector2(28, 28)
			tr_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr_.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			hb.add_child(tr_)
			_label(hb, tr("BLD_" + t.to_upper()), 14, TEXT, 222)
			_label(hb, str(list.size()), 15, TEXT, 80, HORIZONTAL_ALIGNMENT_RIGHT)
			var noprod: bool = t in ["wohnhaus", "lager", "markt", "denkmal", "bruecke", "wachstube", "wachturm", "wehrturm", "burg"]
			_label(hb, "–" if noprod else str(working), 14, GREEN, 110, HORIZONTAL_ALIGNMENT_RIGHT)
			_label(hb, "–" if noprod else str(built.size() - working), 14, RED if built.size() - working > 0 and not noprod else DIM, 110, HORIZONTAL_ALIGNMENT_RIGHT)
			_label(hb, str(list.size() - built.size()), 14, DIM, 110, HORIZONTAL_ALIGNMENT_RIGHT)


# ======================= Wirtschaftsbilanz =======================
func _span_bar() -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	_body.add_child(hb)
	_label(hb, tr("BLW_SPAN"), 14, DIM)
	for o in [[5.0, "BLW_5"], [15.0, "BLW_15"], [0.0, "BLW_ALL"]]:
		var b := Button.new()
		b.text = tr(o[1])
		b.toggle_mode = true
		b.button_pressed = span == o[0]
		b.custom_minimum_size = Vector2(110, 30)
		b.pressed.connect(func(): span = o[0]; _fill())
		hb.add_child(b)

func _bal_rows() -> Array:
	var e: Node = main.economy
	var rows: Array = []
	for k in e.data.items:
		var made := _rate(k, "prod", span)
		var used := _rate(k, "use", span)
		if made < 0.01 and used < 0.01:
			continue
		rows.append({"k": k, "made": made, "used": used, "net": made - used, "stock": int(e.stock.get(k, 0))})
	return rows

func _bal_table() -> void:
	_span_bar()
	var rows := _bal_rows()
	var pos := rows.filter(func(r): return r.net > 0.05).size()
	var neg := rows.filter(func(r): return r.net < -0.05).size()
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	_body.add_child(grid)
	var tp := 0.0
	var tu := 0.0
	for r in rows:
		tp += r.made
		tu += r.used
	_tile(grid, "⬆️", str(pos), tr("BLW_SURPLUS"), "")
	_tile(grid, "⬇️", str(neg), tr("BLW_DEFICIT"), "")
	_tile(grid, "⚖️", "%.1f / %.1f" % [tp, tu], tr("BLW_TOTAL"), "")
	if rows.is_empty():
		_label(_body, tr("BAL_EMPTY"), 13, DIM)
		return
	_bal_need_box(rows)
	var top := 0.1
	for r in rows:
		top = maxf(top, maxf(r.made, r.used))
	var head := HBoxContainer.new()
	_body.add_child(head)
	for c in [[tr("STW_COL_ITEM"), 170, 0], ["", 110, 0], [tr("BLW_COL_MADE"), 110, 2], [tr("BLW_COL_USED"), 100, 2], [tr("STW_COL_NET"), 100, 2], [tr("STW_COL_STOCK"), 60, 2], [tr("BLW_COL_LASTS"), 120, 2]]:
		_label(head, c[0], 13, GOLD, c[1], HORIZONTAL_ALIGNMENT_LEFT if c[2] == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
	rows.sort_custom(func(a, b): return a.net < b.net)
	var odd := false
	for r in rows:
		odd = not odd
		var bg := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.04) if odd else Color(0, 0, 0, 0)
		if r.net < -0.05 and r.stock > 0 and r.stock / -r.net < 10.0:
			sb.bg_color = Color(0.9, 0.3, 0.2, 0.16)
		sb.set_corner_radius_all(4)
		bg.add_theme_stylebox_override("panel", sb)
		_body.add_child(bg)
		var hb := HBoxContainer.new()
		bg.add_child(hb)
		hb.add_child(UiIcons.icon_rect(r.k, 22))
		_label(hb, tr("ITEM_" + String(r.k).to_upper()), 14, TEXT, 144)
		hb.add_child(_two_bars(r.made / top, r.used / top))
		_label(hb, "+%.1f" % r.made, 14, GREEN, 110, HORIZONTAL_ALIGNMENT_RIGHT)
		_label(hb, "−%.1f" % r.used, 14, RED, 100, HORIZONTAL_ALIGNMENT_RIGHT)
		_label(hb, ("%+.1f" % r.net) if absf(r.net) >= 0.05 else "±0", 16, GREEN if r.net > 0.05 else (RED if r.net < -0.05 else DIM), 100, HORIZONTAL_ALIGNMENT_RIGHT)
		_label(hb, str(r.stock), 14, TEXT, 60, HORIZONTAL_ALIGNMENT_RIGHT)
		var lasts := "–"
		var lc := DIM
		if r.net < -0.05:
			var m: float = r.stock / -r.net
			lasts = tr("BLW_EMPTY_NOW") if r.stock <= 0 else tr("BLW_MIN") % int(ceilf(m))
			lc = RED if m < 10.0 else Color(1, 0.8, 0.4)
		elif r.net > 0.05:
			lasts = tr("BLW_GROWS")
			lc = GREEN
		_label(hb, lasts, 14, lc, 120, HORIZONTAL_ALIGNMENT_RIGHT)

# zwei kleine Balken übereinander: oben Erzeugung (grün), unten Verbrauch (rot), Anteil 0..1
func _two_bars(a: float, b: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(110, 24)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		c.draw_rect(Rect2(4, 5, 100, 6), Color(1, 1, 1, 0.07))
		c.draw_rect(Rect2(4, 14, 100, 6), Color(1, 1, 1, 0.07))
		c.draw_rect(Rect2(4, 5, 100.0 * clampf(a, 0.0, 1.0), 6), Color(0.36, 0.75, 0.29))
		c.draw_rect(Rect2(4, 14, 100.0 * clampf(b, 0.0, 1.0), 6), Color(0.88, 0.38, 0.3)))
	return c

# roter Kasten ganz oben: die drei Waren, die am schnellsten ausgehen – mit Tipp, was zu bauen ist
func _bal_need_box(rows: Array) -> void:
	var bad: Array = rows.filter(func(r): return r.net < -0.05)
	if bad.is_empty():
		return
	bad.sort_custom(func(a, b): return a.stock / -a.net < b.stock / -b.net)
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.29, 0.11, 0.08, 0.9)
	sb.border_color = Color(1, 0.48, 0.4, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(9)
	sb.set_content_margin_all(10)
	p.add_theme_stylebox_override("panel", sb)
	_body.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	_label(v, tr("BLW_NEED_T"), 15, Color(1, 0.6, 0.53))
	for r in bad.slice(0, 3):
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		v.add_child(hb)
		hb.add_child(UiIcons.icon_rect(r.k, 22))
		_label(hb, tr("ITEM_" + String(r.k).to_upper()), 14, TEXT, 130)
		_label(hb, tr("BLW_NEED_RATE") % ("%.1f" % -r.net), 14, RED, 110)
		_label(hb, tr("BLW_EMPTY_NOW") if r.stock <= 0 else tr("BLW_LASTS") % int(ceilf(r.stock / -r.net)), 13, TEXT, 190)
		var who := _producer_of(r.k)
		if who != "":
			_label(hb, "→ " + tr("BLW_BUILD_MORE") % tr("BLD_" + who.to_upper()), 13, GOLD)

func _bal_bottlenecks() -> void:
	var e: Node = main.economy
	_label(_body, tr("BLW_BN_HINT"), 12, DIM)
	# welche Ware fehlt welchen Gebäuden?
	var miss := {}
	for b in e.buildings:
		if b.get("removed", false) or b.get("owner", 0) != 0 or b.build < 1.0:
			continue
		if String(b.get("status", "")) == "ST_MISSING" and b.get("missing", "") != "":
			var k: String = b.missing
			if not miss.has(k):
				miss[k] = []
			miss[k].append(b.type)
	if miss.is_empty():
		_section(tr("BLW_BN_NONE_T"))
		_label(_body, tr("BLW_BN_NONE"), 14, GREEN)
	else:
		_section(tr("BLW_BN_MISSING"))
		var ks: Array = miss.keys()
		ks.sort_custom(func(a, b): return miss[a].size() > miss[b].size())
		for k in ks:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 8)
			_body.add_child(hb)
			hb.add_child(UiIcons.icon_rect(k, 26))
			_label(hb, tr("ITEM_" + k.to_upper()), 15, TEXT, 160)
			_label(hb, tr("BLW_WAITING") % miss[k].size(), 14, RED, 150)
			var names := {}
			for t in miss[k]:
				names[t] = int(names.get(t, 0)) + 1
			_label(hb, ", ".join(names.keys().map(func(t): return ("%d× " % names[t] if names[t] > 1 else "") + tr("BLD_" + String(t).to_upper()))), 13, DIM)
			var who := _producer_of(k)
			if who != "":
				_label(_body, "      → " + tr("BLW_BUILD_MORE") % tr("BLD_" + who.to_upper()), 13, GOLD)
	# Waren, die bald ausgehen
	var soon: Array = _bal_rows().filter(func(r): return r.net < -0.05 and r.stock > 0)
	soon.sort_custom(func(a, b): return a.stock / -a.net < b.stock / -b.net)
	_section(tr("BLW_SOON"))
	if soon.is_empty():
		_label(_body, tr("BLW_SOON_NONE"), 14, GREEN)
	for r in soon.slice(0, 8):
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		_body.add_child(hb)
		hb.add_child(UiIcons.icon_rect(r.k, 24))
		_label(hb, tr("ITEM_" + String(r.k).to_upper()), 14, TEXT, 160)
		var m: float = r.stock / -r.net
		_label(hb, tr("BLW_LASTS") % int(ceilf(m)), 14, RED if m < 10.0 else Color(1, 0.8, 0.4), 260)
		var who := _producer_of(r.k)
		if who != "":
			_label(hb, "→ " + tr("BLW_BUILD_MORE") % tr("BLD_" + who.to_upper()), 13, GOLD)
	# Träger
	var waiting := 0
	for b in e.buildings:
		waiting += e.out_total(b)
	_section(tr("BLW_TRANSPORT"))
	_label(_body, tr("BLW_TRANSPORT_T") % [_carriers(), waiting], 14, RED if waiting > 12 else TEXT)

func _producer_of(item: String) -> String:
	var e: Node = main.economy
	for t in e.data.io:
		if item in e.outputs(t) and e.data.types.has(t):
			return t
	return ""

func _bal_history() -> void:
	# Herstellung und Verbrauch aller Waren pro Minute über die Zeit
	var made: Array = []
	var used: Array = []
	for i in range(1, hist.size()):
		var a: Dictionary = hist[i - 1]
		var b: Dictionary = hist[i]
		var dtm: float = maxf(0.1, (b.t - a.t) / 60.0)
		var pm := 0.0
		var um := 0.0
		for k in b.prod:
			pm += float(b.prod[k]) - float(a.prod.get(k, 0))
		for k in b.use:
			um += float(b.use[k]) - float(a.use.get(k, 0))
		made.append(pm / dtm)
		used.append(um / dtm)
	_section(tr("BLW_HIST_ALL"))
	_chart([{"name": tr("BLW_COL_MADE"), "data": made, "col": GREEN}, {"name": tr("BLW_COL_USED"), "data": used, "col": RED}], 190.0)
	_section(tr("BLW_HIST_COINS"))
	_chart([{"name": tr("ITEM_MUENZEN"), "data": hist.map(func(s): return float(s.stock.get("muenzen", 0))), "col": GOLD}, {"name": tr("MIL_LAND") + " %", "data": _series("land"), "col": BLUE}], 150.0)


# ======================= Militär =======================
func _ai_strength(ai: Dictionary) -> float:
	var n := int(ai.lager.get("garrison", 0))
	for b in ai.buildings:
		if main.military.GARRISON.has(b.type) and not b.get("destroyed", false):
			n += int(b.get("garrison", 0))
	var rk: int = 0 if ai.diff == "leicht" else (1 if ai.diff == "mittel" else 2)
	return n * 10.0 * (1.0 + rk * 0.6)

func _own_strength() -> float:
	var t := 0.0
	for s in main.military.soldiers:
		if s.owner == 0:
			t += main.military.strength(s)
	return t

func _bar(parent: Control, value: float, mx: float, col: Color, w := 360.0) -> void:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = maxf(1.0, mx)
	bar.value = value
	bar.custom_minimum_size = Vector2(w, 16)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fs := StyleBoxFlat.new()
	fs.bg_color = col
	fs.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fs)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0, 0, 0, 0.3)
	bs.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bs)
	parent.add_child(bar)

func _mil_overview() -> void:
	var m: Node = main.military
	if m.peace():
		_label(_body, tr("MSG_PEACE"), 15, GOLD)
	var own: Array = m.soldiers.filter(func(s): return s.owner == 0)
	var towers: Array = _own_buildings().filter(func(b): return m.is_military(b.type) and b.build >= 1.0)
	var hungry := own.filter(func(s): return s.get("hungry", false)).size()
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_body.add_child(grid)
	_tile(grid, "⚔️", str(own.filter(func(s): return s.kind != "bogen").size()), tr("MLW_SWORD"), "")
	_tile(grid, "💪", str(int(_own_strength())), tr("MLW_POWER"), "")
	_tile(grid, "🚶", str(m.count_available(0)), tr("MLW_FREE"), "")
	_tile(grid, "🏰", str(towers.size()), tr("MLW_TOWER_N"), "")
	_tile(grid, "🚩", "%d %%" % int(m.land_share(0) * 100.0), tr("MIL_LAND"), "")
	_tile(grid, "🍞", str(hungry), tr("MIL_HUNGRY"), "")
	_tile(grid, "🛡️", str(int(main.economy.stock.get("kampfstock", 0))), tr("ITEM_KAMPFSTOCK"), "")
	_section(tr("MIL_GARRISON"))
	var posts: Array = towers.filter(func(b): return m.POSTS.has(b.type))
	if posts.is_empty():
		_label(_body, tr("MLW_NO_TOWERS"), 14, DIM)
	for b in posts:
		var cap := 0
		for kind in m.POSTS[b.type]:
			if kind == "schwert" or m.ARCHERS:
				cap += int(m.POSTS[b.type][kind])
		var have: int = m.soldiers.filter(func(x): return x.get("home") == b and x.state == "garrison").size()
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		_body.add_child(hb)
		var ic := TextureRect.new()
		ic.texture = UiIcons.bld_tex(b.type)
		ic.custom_minimum_size = Vector2(28, 28)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hb.add_child(ic)
		_label(hb, tr("BLD_" + String(b.type).to_upper()), 14, TEXT, 190)
		_bar(hb, have, cap, Color(0.36, 0.75, 0.29) if have >= cap else Color(1, 0.69, 0.29), 200)
		_label(hb, "%d / %d" % [have, cap], 15, TEXT if have >= cap else Color(1, 0.69, 0.29), 70, HORIZONTAL_ALIGNMENT_RIGHT)
		var go := Button.new()
		go.text = "📍"
		go.tooltip_text = tr("MLW_JUMP")
		go.pressed.connect(func():
			var rig = main.get_node_or_null("Kamera")
			if rig:
				rig.target = b.pos)
		hb.add_child(go)
	_section(tr("MLW_BY_RANK"))
	if own.is_empty():
		_label(_body, tr("MLW_NO_FIGHTERS"), 14, DIM)
	else:
		var ranks := {}
		for s in own:
			var rk: String = tr(m.RANKS[s.kind][s.rank])
			if not ranks.has(rk):
				ranks[rk] = {"n": 0, "str": m.strength(s), "hungry": 0, "rank": int(s.rank)}
			ranks[rk].n += 1
			if s.get("hungry", false):
				ranks[rk].hungry += 1
		var rh := HBoxContainer.new()
		_body.add_child(rh)
		for c in [[tr("MLW_COL_RANK"), 230, 0], [tr("STW_COL_COUNT"), 90, 2], [tr("MLW_EACH"), 150, 2]]:
			_label(rh, c[0], 13, GOLD, c[1], HORIZONTAL_ALIGNMENT_LEFT if c[2] == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
		var names: Array = ranks.keys()
		names.sort_custom(func(a, b): return ranks[a].rank < ranks[b].rank)
		for rk in names:
			var hb := HBoxContainer.new()
			_body.add_child(hb)
			_label(hb, "⚔️ " + rk, 14, TEXT, 230)
			_label(hb, str(ranks[rk].n), 15, TEXT, 90, HORIZONTAL_ALIGNMENT_RIGHT)
			_label(hb, str(int(ranks[rk].str)), 14, TEXT, 150, HORIZONTAL_ALIGNMENT_RIGHT)
			if ranks[rk].hungry > 0:
				_label(hb, "   %d %s" % [ranks[rk].hungry, tr("MIL_HUNGRY")], 13, Color(1, 0.69, 0.29))
	_section(tr("MLW_COMPARE"))
	var rows: Array = [[tr("MLW_YOU"), _own_strength(), m.land_share(0) * 100.0, Color(0.4, 0.7, 1.0), true]]
	for ai in m.ais:
		rows.append([tr(ai.name), _ai_strength(ai) if ai.get("alive", true) else 0.0, m.land_share(ai.id) * 100.0, m.OWNER_COL[ai.id], ai.get("alive", true)])
	var mx := 1.0
	for r in rows:
		mx = maxf(mx, r[1])
	for r in rows:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		_body.add_child(hb)
		_label(hb, r[0], 14, r[3] if r[4] else DIM, 220)
		_bar(hb, r[1], mx, r[3])
		_label(hb, ("%s %d" % [tr("MIL_STRENGTH"), int(r[1])]) if r[4] else tr("MIL_DEFEATED"), 13, TEXT, 110)
		_label(hb, "%s %d %%" % [tr("MIL_LAND"), int(r[2])], 13, DIM, 90)
	_section(tr("MLW_GROWTH"))
	_chart([{"name": tr("ST_SOLDIERS"), "data": _series("sold"), "col": RED}, {"name": tr("MIL_LAND") + " %", "data": _series("land"), "col": BLUE}], 150.0)

func _mil_fighters() -> void:
	var m: Node = main.military
	var own: Array = m.soldiers.filter(func(s): return s.owner == 0)
	if m.ARCHERS:
		_label(_body, tr("MIL_RANKS_HELP") % [" → ".join(m.RANKS.schwert.map(func(k): return tr(k))), " → ".join(m.RANKS.bogen.map(func(k): return tr(k)))], 12, DIM)
	else:   # solange es nur Schwertkampf gibt, keine Bogenschützen-Zeile
		_label(_body, tr("MIL_RANKS_HELP_S") % " → ".join(m.RANKS.schwert.map(func(k): return tr(k))), 12, DIM)
	if own.is_empty():
		_label(_body, tr("MLW_NO_FIGHTERS"), 14, DIM)
		return
	var head := HBoxContainer.new()
	_body.add_child(head)
	for c in [[tr("MLW_COL_KIND"), 70], [tr("MLW_COL_RANK"), 190], [tr("MIL_STRENGTH"), 90], [tr("MLW_COL_XP"), 150], [tr("MLW_COL_WHERE"), 200], [tr("MLW_COL_STATE"), 100]]:
		_label(head, c[0], 13, GOLD, c[1])
	own.sort_custom(func(a, b): return m.strength(a) > m.strength(b))
	var odd := false
	for s in own:
		odd = not odd
		var bg := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.04) if odd else Color(0, 0, 0, 0)
		sb.set_corner_radius_all(4)
		bg.add_theme_stylebox_override("panel", sb)
		_body.add_child(bg)
		var hb := HBoxContainer.new()
		bg.add_child(hb)
		_label(hb, "🏹" if s.kind == "bogen" else ("🏏" if s.get("militia", false) else "⚔️"), 16, TEXT, 70)
		var stars := "★".repeat(s.rank + 1) + "☆".repeat(m.max_rank(s.kind) - s.rank)
		_label(hb, tr(m.RANKS[s.kind][s.rank]) + "  " + stars, 14, TEXT, 190)
		_label(hb, str(int(m.strength(s))), 15, TEXT, 90)
		var xpbox := HBoxContainer.new()
		xpbox.custom_minimum_size.x = 150
		hb.add_child(xpbox)
		if s.rank < mini(2, m.max_rank(s.kind)):
			_bar(xpbox, float(s.get("xp", 0.0)), 1.0, GOLD, 120)
		else:
			_label(xpbox, tr("MLW_COINS_ONLY") if s.rank < m.max_rank(s.kind) else tr("MLW_MAX"), 12, DIM)
		var where: String = tr("MLW_FREE_STATE")
		if s.state == "garrison" and s.get("home") != null:
			where = tr("BLD_" + String(s.home.type).to_upper())
		elif s.state in ["attack", "arrived", "fight"]:
			where = tr("MLW_ATTACKING")
		elif s.state == "moving":
			where = tr("MLW_ON_WAY")
		_label(hb, where, 14, TEXT, 200)
		_label(hb, tr("MIL_HUNGRY") if s.get("hungry", false) else tr("MLW_FED"), 13, RED if s.get("hungry", false) else GREEN, 100)

func _mil_towers() -> void:
	var m: Node = main.military
	var towers: Array = _own_buildings().filter(func(b): return m.POSTS.has(b.type) and b.build >= 1.0)
	_section(tr("MLW_OWN_TOWERS"))
	if towers.is_empty():
		_label(_body, tr("MLW_NO_TOWERS"), 14, DIM)
	for b in towers:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		_body.add_child(hb)
		var ic := TextureRect.new()
		ic.texture = UiIcons.bld_tex(b.type)
		ic.custom_minimum_size = Vector2(30, 30)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hb.add_child(ic)
		_label(hb, tr("BLD_" + String(b.type).to_upper()), 14, TEXT, 150)
		var P: Dictionary = m.POSTS[b.type]
		var here: Array = m.soldiers.filter(func(x): return x.get("home") == b and x.state == "garrison")
		for kind in (["schwert", "bogen"] if m.ARCHERS else ["schwert"]):
			var cap := int(P.get(kind, 0))
			var have := here.filter(func(x): return x.get("kind", "schwert") == kind and not x.get("militia", false)).size()
			if kind == "schwert":
				have += here.filter(func(x): return x.get("militia", false)).size()
			var txt := ("⚔️ " if kind == "schwert" else "🏹 ") + ("●".repeat(have) + "○".repeat(maxi(0, cap - have)) if cap > 0 else "–")
			_label(hb, txt, 15, GREEN if have >= cap and cap > 0 else (RED if have == 0 and cap > 0 else TEXT), 170)
		var send := Button.new()
		send.text = tr("MLW_SEND")
		send.tooltip_text = tr("ORD_POST")
		send.disabled = not m.soldiers.any(func(c): return c.owner == 0 and c.state == "idle" and m.slot_free(b, c))
		send.pressed.connect(func():
			m.send_to_post(b)
			_fill())
		hb.add_child(send)
	_section(tr("MIL_ENEMIES"))
	if m.ais.is_empty():
		_label(_body, tr("MIL_NONE"), 14, DIM)
	for ai in m.ais:
		var p := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0.28)
		sb.border_color = m.OWNER_COL[ai.id]
		sb.border_width_left = 4
		sb.set_corner_radius_all(6)
		sb.set_content_margin_all(10)
		p.add_theme_stylebox_override("panel", sb)
		_body.add_child(p)
		var v := VBoxContainer.new()
		p.add_child(v)
		var alive: bool = ai.get("alive", true)
		_label(v, tr(ai.name), 16, m.OWNER_COL[ai.id] if alive else DIM)
		var st: String = tr("MIL_DEFEATED") if not alive else (tr("AI_PEACEFUL") if ai.get("peaceful", false) else tr("AI_AGGRESSIVE"))
		var tw: int = ai.buildings.filter(func(b): return m.GARRISON.has(b.type) and not b.get("destroyed", false)).size()
		_label(v, "%s · %s · %s %d · %s %d · %s %d · %s %d %%%s" % [tr("DIFF_" + String(ai.diff).to_upper()), st, tr("ST_BUILDINGS"), ai.buildings.size(), tr("MLW_TOWER_N"), tw, tr("MIL_STRENGTH"), int(_ai_strength(ai)), tr("MIL_LAND"), int(m.land_share(ai.id) * 100.0), ("  · 😠 " + tr("MLW_ANGRY")) if ai.get("angry", false) and alive else ""], 13, TEXT)
