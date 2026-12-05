extends Node
## Wirtschaft (Etappe 4): alle Gebäude, Waren und Warenketten aus der Browser-Version.
## Die Daten stehen in res://data/game.json (aus der Browser-Version übernommen).

signal changed
signal message(text: String)
signal house_level_changed(b: Dictionary)
signal unlocked(tier: int)   # neue Gebäudestufe frei (Banner, NEU-Schilder)

# Wohnhäuser: Stufen und Bedürfnisse wie in der Browser-Version
# Wohnhaus-Stufen: am Anfang genügsam, erst ab dem Fachwerkhaus anspruchsvoller
const HOUSE_LV := [
	{"needs": ["wasser"], "tax": 0.0},                                                     # Hütte
	{"needs": ["*food", "wasser"], "tax": 0.0},                                            # Bauernhaus
	{"needs": ["*food", "wasser", "bier"], "tax": 0.1},                                    # Fachwerkhaus
	{"needs": ["*food", "wasser", "bier", "kleidung"], "tax": 0.2},                        # Bürgerhaus (+ 2 Ziegel)
	{"needs": ["*food", "wasser", "bier", "kleidung", "wein", "kuchen", "schmuck"], "tax": 0.4},   # Herrenhaus (+ 4 Ziegel, 2 Bretter)
]
const UPCOST := {3: {"ziegel": 2}, 4: {"ziegel": 4, "bretter": 2}}
const FOODS := ["brot", "fisch", "schinken"]
const FINE := []   # Wurst und Räucherfisch vorerst aus dem Spiel (im Hinterkopf)
var HOUSE_TICK := 90.0
const USE_EVERY := {"*food": 2, "wasser": 2, "bier": 3, "wein": 3, "kleidung": 4, "schmuck": 4, "kuchen": 4}
# Einwohner: Haupthaus bietet Platz für BASE_HOMES, jedes Wohnhaus je nach Stufe mehr.
# Alle Berufe, Träger, Baumeister und Soldaten kommen aus diesem Vorrat.
const BASE_HOMES := 20   # Platz im Haupthaus
const HOUSE_PEOPLE := [3, 5, 7, 9, 12]   # Bewohner je Stufe
const GROW_TIME := 45.0
var residents := 20   # Start: das Haupthaus ist voll bewohnt
var _grow_t := 0.0
var pop_src = null   # Siedler-Verwaltung (zählt, wer schon eine Aufgabe hat)
var builders_n := 2   # Baumeister zu Beginn (mehr nur über die Handwerkskammer)
const HQ_CARRIERS := 10   # wohnen fest im Haupthaus, zählen nicht als Einwohner
var carriers_n := 0   # zusätzliche Träger aus den Einwohnern (über die Handwerkskammer)
const TRAIN_TIME := 0.0   # Zunfthaus bildet sofort aus (Kingman, 03.12.; vorher 5 Minuten)
var unl := 0     # Freischalt-Stufe (steigt mit zufriedenen Wohnhäusern)

var BUILD_TIME := 8.0
var WORK_TIME := 10.0
# Diese Berufe arbeiten draußen in der Welt (siehe settlers.gd)
# Diese Gebäude brauchen kein Werkzeug für ihren Arbeiter – so kommt man nie in eine Sackgasse
const TOOL_FREE := ["holzfaeller", "saegewerk", "steinmetz", "foerster", "rutengaenger", "steinmine", "kohlemine", "eisenmine", "koehler", "schmelze", "schmied", "brunnen"]
const FIELD_WORKERS := ["holzfaeller", "steinmetz", "foerster", "rutengaenger", "bauernhof", "schweinezucht", "kuhstall", "schaefer", "brunnen"]
# Diese Gebäude produzieren (noch) keine Waren
const NO_PRODUCTION := ["umschlag", "handwerkskammer", "wohnhaus", "denkmal", "kaserne", "wirtshaus", "lager", "markt", "burg", "wachturm", "wachstube", "wehrturm"]
# Mengen, die von 1 abweichen
const AMOUNT := {"saegewerk": {"bretter": 2}, "bogenbauer": {"pfeile": 5}, "imker": {"honig": 2}}

var data: Dictionary
var stock := {}
var stats := {"prod": {}, "use": {}}
var terrain: Node3D
var buildings: Array = []

func _init() -> void:
	var f := FileAccess.open("res://data/game.json", FileAccess.READ)
	data = JSON.parse_string(f.get_as_text())
	for k in data.items:
		stock[k] = int(round(int(data.start.get(k, 0)) * {"wenig": 0.5, "normal": 1.0, "viel": 2.0}.get(String(Session.cfg.get("start", "normal")), 1.0)))
	var tk: float = {"gemuetlich": 1.8, "normal": 1.4, "schnell": 0.7}.get(String(Session.cfg.get("tempo", "normal")), 1.4)
	WORK_TIME = 10.0 * tk
	HOUSE_TICK = 90.0 * {"gemuetlich": 1.8, "normal": 1.4, "schnell": 0.5}.get(String(Session.cfg.get("tempo", "normal")), 1.4)
	BUILD_TIME = 8.0 * tk

func type_info(t: String) -> Dictionary:
	return data.types[t]

func icon(item: String) -> String:
	return data.items[item].icon if data.items.has(item) else ""

# Kosten wie costOf im Browser: jedes weitere Lagerhaus braucht 3 Dachziegel, sobald der Töpfer freigeschaltet ist
func cost_of(t: String) -> Dictionary:
	var c: Dictionary = data.types[t].cost.duplicate()
	if t == "lager" and buildings.any(func(b): return b.type == "lager" and not b.get("removed", false) and b.get("owner", 0) == 0) and is_unlocked("toepfer"):
		c["ziegel"] = 3
	return c

func can_afford(t: String) -> bool:
	var c: Dictionary = cost_of(t)
	var o := site_outstanding()
	for k in c:
		if int(stock.get(k, 0)) - int(o.get(k, 0)) < int(c[k]):
			return false
	return true

func pay(t: String) -> void:
	var c: Dictionary = data.types[t].cost
	for k in c:
		stock[k] -= int(c[k])
		note("use", k, int(c[k]))
	changed.emit()

func cost_text(t: String) -> String:
	var s := ""
	var c: Dictionary = data.types[t].cost
	for k in c:
		s += "%d%s " % [int(c[k]), icon(k)]
	return s.strip_edges()

func add(k: String, n: int) -> void:
	stock[k] = stock.get(k, 0) + n
	note("prod", k, n)
	changed.emit()

func note(kind: String, k: String, n: int) -> void:
	stats[kind][k] = stats[kind].get(k, 0) + n

func produces(t: String) -> bool:
	return data.io.has(t) and not t in NO_PRODUCTION and not t in FIELD_WORKERS

func inputs(t: String) -> Array:
	return data.io[t][0] if data.io.has(t) else []

func outputs(t: String) -> Array:
	var out: Array = []
	if data.io.has(t):
		for o in data.io[t][1]:
			if data.items.has(o):
				out.append(o)
	return out

# ======================================================================
# Wirtschaft wie in der Browser-Version: jedes Gebäude hat ein Eingangslager (in),
# einen Ausgang (out); Träger bringen Waren direkt vom Erzeuger zum Verbraucher,
# Überschüsse ins Lager, und vom Lager zu Gebäuden, die etwas brauchen.
# ======================================================================
const RECIPE_IN := {"goldschmied": {"golderz": 1, "kohle": 1}, "kelterei": {"trauben": 2}, "bogenbauer": {"bretter": 2, "sehne": 1, "eisenbarren": 1}, "raeucherei": {"fisch": 1, "bretter": 1}, "kuhstall": {"getreide": 1, "wasser": 1}, "kaeserei": {"milch": 2}, "konditorei": {"mehl": 1, "milch": 1, "honig": 1}, "brauerei": {"getreide": 1, "hopfen": 1, "wasser": 1}, "wirtshaus": {"bier": 2}, "weberei": {"wolle": 1}, "schneider": {"stoff": 1}, "toepfer": {"lehm": 1}, "koehler": {"stamm": 2}, "saegewerk": {"stamm": 1}, "muehle": {"getreide": 1}, "baeckerei": {"mehl": 1, "wasser": 1}, "schmelze": {"eisenerz": 1, "kohle": 1}, "waffenschnitzer": {"bretter": 1}, "metzger": {"schwein": 1}, "schmied": {"eisenbarren": 1}, "muenzpraege": {"golderz": 2, "kohle": 1}, "schweinezucht": {"getreide": 1, "wasser": 1}, "schaefer": {"getreide": 1, "wasser": 1}, "seilerei": {"flachs": 1}, "wagner": {"bretter": 2, "eisenbarren": 1}}
const MINEFOOD := ["brot", "fisch", "schinken"]
const MINES := ["steinmine", "eisenmine", "kohlemine", "goldmine"]
const WS_REC := {"schwert": [{"eisenbarren": 1, "kohle": 1}, 1, 7], "schild": [{"bretter": 1, "eisenbarren": 1}, 1, 6]}

# Eingangslager = Rezeptmenge × in_mul (Schweinezucht doppelt so groß)
func in_mul(t: String) -> int:
	return 4 if t in ["schweinezucht", "schaefer", "kuhstall"] else 2

# größte Menge, die von einer Ware auf dem Bringplatz liegen kann (für die Palettengröße)
func in_max(t: String) -> int:
	var m := 0
	for k in RECIPE_IN.get(t, {}):
		m = maxi(m, int(RECIPE_IN[t][k]) * in_mul(t))
	return m

# ---------- Begrenzte Vorkommen (Kingman, 03.12.) ----------
# Eisen, Kohle und Gold haben je Vorkommen einen Vorrat. Ist er aufgebraucht, bleibt eine „Restader“:
# die Mine fördert weiter, aber nur noch mit einem Viertel der Geschwindigkeit. Stein ist unbegrenzt.
const DEP_START := {"gold": 120, "eisenerz": 300, "kohle": 300}
const LEAN_REST := 3.0   # Ruhezeit nach einem Durchgang als Vielfaches seiner Dauer → ein Viertel Tempo

func mine_dep(b: Dictionary):
	if terrain == null or not data.types.has(b.type):
		return null
	var kind = data.types[b.type].get("mine")
	if kind == null or not DEP_START.has(String(kind)):
		return null
	if b.get("dep") != null and int(b.get("owner", 0)) != 0:   # Gegner merken sich ihr Vorkommen selbst
		return terrain.deposits[int(b.dep)] if int(b.dep) < terrain.deposits.size() else null
	if not b.has("dep_i"):
		var best := -1
		var bd := 9.0
		for i in terrain.deposits.size():
			var d: Dictionary = terrain.deposits[i]
			var dd := Vector2(d.pos.x - b.pos.x, d.pos.z - b.pos.z).length()
			if d.kind == kind and dd < bd:
				bd = dd
				best = i
		b.dep_i = best
	return terrain.deposits[int(b.dep_i)] if int(b.dep_i) >= 0 and int(b.dep_i) < terrain.deposits.size() else null

func dep_left(d: Dictionary) -> int:
	if not d.has("left"):
		d["left"] = int(DEP_START.get(d.kind, 0))
	return int(d.left)

# Rest des Vorkommens in Prozent (−1 = dieses Gebäude hat kein begrenztes Vorkommen)
func dep_pct(b: Dictionary) -> int:
	var d = mine_dep(b)
	if d == null:
		return -1
	return int(ceil(100.0 * dep_left(d) / float(DEP_START[d.kind])))

func dep_take(b: Dictionary, n: int) -> void:
	var d = mine_dep(b)
	if d == null:
		return
	var mx := int(DEP_START[d.kind])
	var before := dep_left(d)
	d.left = maxi(0, before - n)
	if int(d.left) <= 0:
		b.lean_until = gtime + LEAN_REST * maxf(8.0, gtime - float(b.get("start_gt", gtime)))
	if int(b.get("owner", 0)) != 0:
		return
	var item: String = tr("ITEM_" + ("GOLDERZ" if d.kind == "gold" else String(d.kind).to_upper()))
	if before > 0 and int(d.left) <= 0:
		message.emit(tr("MSG_DEP_EMPTY") % item)
	elif before * 5 > mx and int(d.left) * 5 <= mx:
		message.emit(tr("MSG_DEP_LOW") % item)

func bufs(b: Dictionary) -> void:
	if not b.has("in"):
		b["in"] = {}
		b["inc"] = {}
		b["out"] = {}
		b["out_res"] = {}

func prio(b: Dictionary) -> float:
	return 0.25 if b.get("prio", false) else 1.0

func put_out(b: Dictionary, item: String, n: int) -> void:
	bufs(b)
	b.out[item] = int(b.out.get(item, 0)) + n
	note("prod", item, n)
	changed.emit()

func has_in(b: Dictionary, inp: Dictionary) -> bool:
	bufs(b)
	for k in inp:
		if int(b["in"].get(k, 0)) < int(inp[k]):
			return false
	return true

func take_in(b: Dictionary, inp: Dictionary) -> void:
	for k in inp:
		b["in"][k] = int(b["in"].get(k, 0)) - int(inp[k])
		note("use", k, int(inp[k]))

func out_total(b: Dictionary) -> int:
	bufs(b)
	var n := 0
	for k in b.out:
		n += int(b.out[k])
	return n

func _have(b: Dictionary, k: String) -> int:
	return int(b["in"].get(k, 0)) + int(b.inc.get(k, 0))

func is_active(b: Dictionary) -> bool:
	return b.build >= 1.0 and not b.get("removed", false) and not b.get("paused", false) and (b.get("worker") != null or b.type == "kaserne")

# Was braucht das Gebäude noch? [[ware, anzahl], …]  (wie wantsOf im Browser)
func wants_of(b: Dictionary) -> Array:
	bufs(b)
	if b.get("removed", false) or b.get("owner", 0) != 0:
		return []
	if b.build < 1.0:
		if not b.has("site_need"):
			return []
		var r: Array = []
		for k in b.site_need:
			var m: int = int(b.site_need[k]) - int(b.site_in.get(k, 0)) - int(b.site_inc.get(k, 0))
			if m > 0:
				r.append([k, m])
		return r
	if b.has("reno_need"):   # Umbau geplant: Träger bringen das Material aus dem Lager
		var rr: Array = []
		for k in b.reno_need:
			var mm: int = int(b.reno_need[k]) - _have(b, k)
			if mm > 0:
				rr.append([k, mm])
		if not rr.is_empty():
			return rr
	if b.type == "wohnhaus":
		return house_wants(b)
	if not is_active(b):
		return []
	var res: Array = []
	if b.type in MINES:
		var have := 0
		for f in MINEFOOD:
			have += _have(b, f)
		if have < 2:
			res.append(["*mfood", 2 - have])
		return res
	if b.type == "waffenschmied":
		var need := {}
		for p in b.get("wo", {}):
			if int(b.wo[p]) > 0 and WS_REC.has(p):
				for k in WS_REC[p][0]:
					need[k] = maxi(int(need.get(k, 0)), int(WS_REC[p][0][k]) * 2)
		for k in need:
			if _have(b, k) < need[k]:
				res.append([k, need[k] - _have(b, k)])
		return res
	if b.type == "kaserne":
		var need2 := {}
		if int(b.get("trS", 0)) > 0:
			need2.schwert = 1
			need2.schild = 1
		if Military.ARCHERS and int(b.get("trB", 0)) > 0:
			need2.bogen = 1
			need2.pfeile = 5
		if int(b.get("promo", 0)) > 0:
			need2.muenzen = 3
		for k in need2:
			if _have(b, k) < need2[k]:
				res.append([k, need2[k] - _have(b, k)])
		return res
	if not RECIPE_IN.has(b.type):
		return res
	if b.type == "wagner" and int(b.get("orders", 0)) <= 0:
		return res
	var rc: Dictionary = RECIPE_IN[b.type]
	var mul: int = in_mul(b.type)   # Schweinezucht: größeres Eingangslager (4 Getreide + 4 Wasser)
	for k in rc:
		if _have(b, k) < int(rc[k]) * mul:
			res.append([k, int(rc[k]) * mul - _have(b, k)])
	return res

func matches_want(want: String, item: String) -> bool:
	return want == item or (want == "*mfood" and item in MINEFOOD) or (want == "*food" and item in FOODS) or (want == "*fine" and item in FINE)

func best_consumer(item: String, pos: Vector3, except = null):
	var best = null
	var bk := 1e9
	for b in buildings:
		if b == except:
			continue
		for wv in wants_of(b):
			if matches_want(wv[0], item):
				var k: float = prio(b) * 400.0 + Vector2(b.pos.x - pos.x, b.pos.z - pos.z).length()
				if k < bk:
					bk = k
					best = b
				break
	return best

# Baustellen ziehen ihr Material erst beim Liefern aus dem Lager – das noch Fehlende ist reserviert
func site_outstanding() -> Dictionary:
	var o := {}
	for b in buildings:
		if b.get("removed", false) or b.build >= 1.0 or not b.has("site_need"):
			continue
		for k in b.site_need:
			o[k] = int(o.get(k, 0)) + maxi(0, int(b.site_need[k]) - int(b.site_in.get(k, 0)) - int(b.site_inc.get(k, 0)))
	return o

var _food_note := false
var _chk_t := 0.0
# Hinweise bei Problemen (wie checkProblems im Browser)
func _check_problems(dt: float) -> void:
	_chk_t += dt
	if _chk_t < 3.0:
		return
	_chk_t = 0.0
	var mine := buildings.any(func(b): return b.type in MINES and b.build >= 1.0 and not b.get("removed", false))
	var low: bool = mine and FOODS.all(func(f): return int(stock.get(f, 0)) <= 0) and not buildings.any(func(b): return b.type in MINES and MINEFOOD.any(func(f): return int(b.get("in", {}).get(f, 0)) > 0))
	if low and not _food_note:
		_food_note = true
		message.emit(tr("NOTE_NO_FOOD"))
	if not low:
		_food_note = false
	# Werkzeug aus (Kingman 05.12.): Hinweis, wie man wieder welches bekommt – höchstens alle 5 Minuten
	_tool_t = maxf(0.0, _tool_t - 3.0)
	if int(stock.get("werkzeug", 0)) <= 0 and _tool_t <= 0.0 and buildings.any(func(b): return String(b.get("status", "")) == "ST_NO_TOOL" and not b.get("removed", false)):
		_tool_t = 300.0
		var has_chain: bool = buildings.any(func(b): return b.type == "schmied" and b.build >= 1.0 and not b.get("removed", false))
		message.emit(tr("NOTE_NO_TOOLS_SMITH") if has_chain else tr("NOTE_NO_TOOLS"))

var _tool_t := 0.0

func home_cap() -> int:
	var n := BASE_HOMES
	for b in buildings:
		if b.type == "wohnhaus" and b.build >= 1.0 and not b.get("removed", false) and int(b.get("owner", 0)) == 0:
			n += HOUSE_PEOPLE[clampi(int(b.get("lvl", 0)), 0, 4)]
	return n

func used_people() -> int:
	return pop_src.used_people() if pop_src else 0

# Ausgebildete Arbeiter ohne Betrieb warten im Haupthaus (Kingman, 05.12.): Beruf -> Anzahl.
# Sie behalten Ausbildung und Werkzeug und nehmen die nächste Stelle ihres Berufs ohne neues Werkzeug an.
var trained := {}
func trained_n() -> int:
	var n := 0
	for k in trained:
		n += int(trained[k])
	return n

func add_trained(job: String) -> void:
	trained[job] = int(trained.get(job, 0)) + 1
	changed.emit()

func take_trained(job: String) -> bool:
	if int(trained.get(job, 0)) < 1:
		return false
	trained[job] = int(trained[job]) - 1
	if int(trained[job]) <= 0:
		trained.erase(job)
	changed.emit()
	return true

# Niemand frei: der Fachmann mit den meisten Wartenden wird umgeschult
func retrain() -> bool:
	var best := ""
	for k in trained:
		if best == "" or int(trained[k]) > int(trained[best]):
			best = k
	return best != "" and take_trained(best)

func free_people() -> int:
	return residents - used_people()

# Für eine Einstellung: ist jemand frei? Wenn nicht, wird ein zweiter Nachbarschaftshelfer abgerufen.
func take_person() -> bool:
	if free_people() >= 1:
		return true
	return pop_src != null and pop_src.has_method("release_helper") and pop_src.release_helper()

func _grow(dt: float) -> void:
	_grow_t += dt
	if _grow_t < GROW_TIME * tf():
		return
	_grow_t = 0.0
	if residents >= home_cap():
		return
	var happy := buildings.any(func(b): return b.type == "wohnhaus" and b.build >= 1.0 and int(b.get("sat", 0)) > 0 and not b.get("removed", false))
	if residents < BASE_HOMES or happy:
		residents += 1
		changed.emit()

var gtime := 0.0   # Spielzeit in Sekunden (für kurze Abstände, unabhängig von Bildrate)
func _process(dt: float) -> void:
	gtime += dt
	_check_problems(dt)
	_grow(dt)
	for b in buildings:
		if b.build < 1.0 or b.get("removed", false):
			continue
		bufs(b)
		if b.type == "handwerkskammer":
			_train(b, dt)
		elif b.type == "wohnhaus":
			_house(b, dt)
		elif produces(b.type) and b.get("worker_inside", false):
			_produce(b, dt)
		elif b.type == "wirtshaus" and b.get("worker") != null:
			plan_rec(b)   # Status „Schenkt Bier aus“ / „Bier fehlt“

# Handwerkskammer: Warteschlange abarbeiten (Werkzeug wurde beim Auftrag bezahlt)
func _train(b: Dictionary, dt: float) -> void:
	var q: Array = b.get("tq", [])
	if q.is_empty():
		b.status = "ST_HK_IDLE"
		return
	b.tq_t = float(b.get("tq_t", 0.0)) + dt
	b.status = "ST_HK_TRAIN"
	if b.tq_t >= TRAIN_TIME:
		if not take_person():
			b.status = "ST_NO_PEOPLE"
			b.tq_t = TRAIN_TIME
			return
		b.tq_t = 0.0
		var k: String = q.pop_front()
		if k == "bau":
			builders_n += 1
			message.emit(tr("MSG_HK_BUILDER") % builders_n)
		else:
			carriers_n += 1
			message.emit(tr("MSG_HK_CARRIER") % (HQ_CARRIERS + carriers_n))
		changed.emit()

# Rezepte wie planNext im Browser: [Eingang, Ware, Menge, Sekunden]
const REC := {"goldschmied": [{"golderz": 1, "kohle": 1}, "schmuck", 1, 8], "winzer": [{}, "trauben", 1, 7], "kelterei": [{"trauben": 2}, "wein", 1, 7], "raeucherei": [{"fisch": 1, "bretter": 1}, "raeucherfisch", 2, 7], "kuhstall": [{"getreide": 1, "wasser": 1}, "milch", 2, 6], "kaeserei": [{"milch": 2}, "kaese", 1, 10], "konditorei": [{"mehl": 1, "milch": 1, "honig": 1}, "kuchen", 2, 7], "hopfenbauer": [{}, "hopfen", 1, 6], "schaefer": [{"getreide": 1, "wasser": 1}, "wolle", 1, 6], "weberei": [{"wolle": 1}, "stoff", 1, 10], "schneider": [{"stoff": 1}, "kleidung", 1, 6], "imker": [{}, "honig", 2, 7], "lehmgrube": [{}, "lehm", 1, 5], "toepfer": [{"lehm": 1}, "kruege", 1, 6], "koehler": [{"stamm": 2}, "kohle", 1, 9], "brauerei": [{"getreide": 1, "hopfen": 1, "wasser": 1}, "bier", 2, 6], "saegewerk": [{"stamm": 1}, "bretter", 2, 4], "muehle": [{"getreide": 1}, "mehl", 1, 4], "baeckerei": [{"mehl": 1, "wasser": 1}, "brot", 2, 5], "steinmine": [{}, "stein", 1, 6], "eisenmine": [{}, "eisenerz", 1, 6], "kohlemine": [{}, "kohle", 1, 6], "goldmine": [{}, "golderz", 1, 9], "schmelze": [{"eisenerz": 1, "kohle": 1}, "eisenbarren", 1, 6], "waffenschnitzer": [{"bretter": 1}, "kampfstock", 1, 5], "muenzpraege": [{"golderz": 2, "kohle": 1}, "muenzen", 1, 8], "metzger": [{"schwein": 1}, "schinken", 2, 10], "wagner": [{"bretter": 2, "eisenbarren": 1}, "karren", 1, 9], "flachsbauer": [{}, "flachs", 1, 6], "seilerei": [{"flachs": 1}, "sehne", 1, 5], "schmied": [{"eisenbarren": 1}, "werkzeug", 1, 6], "brunnen": [{}, "wasser", 2, 2.4], "bauernhof": [{}, "getreide", 2, 9], "schweinezucht": [{"getreide": 1, "wasser": 1}, "schwein", 1, 8]}

func tf() -> float:
	return {"gemuetlich": 1.8, "normal": 1.4, "schnell": 0.5}.get(String(Session.cfg.get("tempo", "normal")), 1.4)

func _sv(k: String) -> int:
	return int(stock.get(k, 0))

# nächstes Rezept wählen (Alternativen wie im Browser)
func plan_rec(b: Dictionary):
	var T: String = b.type
	if T == "wirtshaus":
		b.status = "ST_PUB" if int(b["in"].get("bier", 0)) > 0 else "ST_MISSING"
		b.missing = "bier"
		return null
	if T == "waffenschmied":
		for p in WS_REC:
			if int(b.get("wo", {}).get(p, 0)) > 0 and has_in(b, WS_REC[p][0]):
				b.wo[p] -= 1
				return [WS_REC[p][0], p, WS_REC[p][1], WS_REC[p][2]]
		b.status = "ST_WAIT_ORDER" if not b.get("wo", {}).values().any(func(n): return int(n) > 0) else "ST_MISSING"
		return null
	var r = REC.get(T)
	if r == null:
		var o := outputs(T)
		if o.is_empty():
			return null
		var inp := {}
		for need in inputs(T):
			inp[String(need).split("|")[0]] = 1
		r = [inp, o[0], int(AMOUNT.get(T, {}).get(o[0], 1)), 8]
	r = r.duplicate(true)
	match T:
		"metzger":
			r[1] = "schinken"   # Wurst vorerst raus
		"toepfer":
			r[1] = "ziegel"   # Krüge vorerst aus dem Spiel (später evtl. wieder)
		"brauerei":
			pass   # Met vorerst aus dem Spiel – die Brauerei braut nur Bier
		"bogenbauer":
			var needB := _sv("bogen") < 6
			var needP := _sv("pfeile") < 30
			if not needB and not needP:
				b.status = "ST_ENOUGH"
				return null
			var canB := has_in(b, {"bretter": 2, "sehne": 1})
			var canP := has_in(b, {"bretter": 1, "eisenbarren": 1})
			var bog: bool = (needB and canB and (not needP or not canP or _sv("bogen") * 5 <= _sv("pfeile"))) or not (needP and canP) and needB
			r = [{"bretter": 2, "sehne": 1}, "bogen", 1, 7] if bog else [{"bretter": 1, "eisenbarren": 1}, "pfeile", 5, 6]
	if T in MINES:
		# Vorkommen aufgebraucht → „Restader“: nach jedem Durchgang ruht die Mine, sie fördert nur noch ein Viertel
		var dp = mine_dep(b)
		if dp != null and dep_left(dp) <= 0 and gtime < float(b.get("lean_until", 0.0)):
			b.status = "ST_LEAN"
			return null
	if T in MINES:
		var food := ""
		for f in MINEFOOD:
			if int(b["in"].get(f, 0)) > 0:
				food = f
				break
		if food == "":
			b.status = "ST_MISSING"
			b.missing = "brot"
			return null
		r[0] = {food: 1}
	if T == "wagner" and int(b.get("orders", 0)) <= 0:
		b.status = "ST_WAIT_ORDER"
		return null
	if stock_full(r[1]):
		b.status = "ST_STOCK_FULL"   # genug im Lager – Arbeiter und Träger werden für anderes frei
		_full_icon(b, true)
		return null
	_full_icon(b, false)
	if int(b.out.get(r[1], 0)) >= 8:
		b.status = "ST_OUT_FULL"
		return null
	if not has_in(b, r[0]):
		b.status = "ST_MISSING"
		for k in r[0]:
			if int(b["in"].get(k, 0)) < int(r[0][k]):
				b.missing = k
				break
		return null
	take_in(b, r[0])
	if T == "wagner":
		b.orders -= 1
	return r

# Werkstätten mit Arbeitsablauf: die Ware zählt erst, wenn der Arbeiter sie ablegt
# Imker: jeder der 3 Kästen ist ein eigener Durchgang; nach der Ernte ruht der Kasten (Workshops.HIVE_REST)
func _pick_hive(b: Dictionary) -> bool:
	var ready: Array = b.get("hive_ready", [0.0, 0.0, 0.0])
	b.hive_ready = ready
	var best := -1
	for k in 3:
		if gtime >= float(ready[k]) and (best < 0 or float(ready[k]) < float(ready[best])):
			best = k
	if best < 0:
		return false
	b.hive_cur = best
	return true

# Feldbetriebe (Hopfen, Flachs, Wein): alles wächst gemeinsam (Workshops.CROP_GROW); erst wenn alles reif ist,
# wird Einheit für Einheit geerntet (je ein Durchgang mit Ware); danach neu pflanzen bzw. nachwachsen (Kingman, 30.11.)
func _pick_crop(b: Dictionary) -> bool:
	var ph := String(b.get("crop", ""))
	if ph == "":
		ph = "plant" if b.type in Workshops.CROP_PLANT else "grow"
		b.crop = ph
		b.crop_ready = gtime + Workshops.grow_time(b.type)
	if ph == "plant":
		b.unit_cur = -1   # Pflanzrunde ohne Ware
		return true
	if ph == "grow":
		if gtime < float(b.get("crop_ready", 0.0)):
			return false
		b.crop = "harvest"
		b.units_done = []
	if b.type in Workshops.HARVEST_ALL:   # Hopfen: alle Reben in einer Runde ernten
		b.unit_cur = 0
		return true
	var done: Array = b.get("units_done", [])
	b.units_done = done
	for k in int(Workshops.UNITS[b.type]):
		if not (k in done):
			b.unit_cur = k
			return true
	return false

# Ende eines Feld-Durchgangs: gibt true zurück, wenn dabei keine Ware entsteht (Pflanzrunde)
func _crop_end(b: Dictionary) -> bool:
	if not (b.type in Workshops.UNITS) or not b.has("crop"):
		return false
	b.erase("ws_i")   # letzter Schritt (z. B. „bündeln“) darf nicht auf die nächste Einheit übergehen – sonst wirkt sie kurz abgeerntet
	if String(b.crop) == "plant":
		b.crop = "grow"
		b.crop_ready = gtime + Workshops.grow_time(b.type)
		return true
	if String(b.crop) == "harvest":
		var u := int(b.get("unit_cur", 0))
		if not (u in b.units_done):
			b.units_done.append(u)
		if b.units_done.size() >= int(Workshops.UNITS[b.type]):
			b.units_done = []
			if b.type in Workshops.CROP_PLANT:
				b.crop = "plant"
			else:
				b.crop = "grow"
				b.crop_ready = gtime + Workshops.grow_time(b.type)
	return false

func _hive_rest(b: Dictionary) -> void:
	if b.type == "imker" and b.has("hive_ready"):
		b.hive_ready[int(b.get("hive_cur", 1))] = gtime + Workshops.HIVE_REST

func sync_out(t: String) -> bool:
	return Workshops.has(t)

# vom Arbeiter aufgerufen, sobald er die fertige Ware am Abholplatz ablegt
func finish_cycle(b: Dictionary) -> void:
	if not b.get("running", false) or not b.has("cur"):
		return
	_hive_rest(b)
	var no_ware := _crop_end(b)
	b.running = false
	b.t = 0.0
	b.fin_gt = gtime
	b.idle_t = 0.0   # gleich den nächsten Durchgang beginnen
	var r: Array = b.cur
	if no_ware:
		return
	dep_take(b, int(r[2]))
	b.cyc = int(b.get("cyc", 0)) + 1
	put_out(b, r[1], int(r[2]))
	# kleine Meilensteine mit Namen („Anna Becker hat 100× Brot gemacht!“)
	if int(b.get("owner", 0)) == 0 and String(b.get("wname", "")) != "" and b.cyc in [25, 100, 250, 500, 1000]:
		message.emit(tr("MSG_P_MILESTONE") % [b.wname, b.cyc, tr("ITEM_" + String(r[1]).to_upper())])

func _produce(b: Dictionary, dt: float) -> void:
	if b.get("paused", false):
		b.running = false
		b.status = "ST_PAUSED"
		return
	if not b.get("running", false):
		b.idle_t = float(b.get("idle_t", 0.0)) - dt
		if b.idle_t > 0.0:
			return
		b.idle_t = 2.0
		if out_total(b) >= 6:   # Platz vor dem Haus voll: warten, bis abgeholt wird
			b.status = "ST_OUT_FULL"
			return
		if b.type in Workshops.UNITS and not _pick_crop(b):
			b.status = "ST_GRAPES_RIPEN" if b.type == "winzer" else "ST_CROP_GROW"   # alles wächst noch
			return
		if b.type == "imker" and not _pick_hive(b):
			b.status = "ST_BEES_REST"   # alle drei Kästen ruhen – die Bienen sammeln erst wieder Honig
			return
		var r = plan_rec(b)
		if r == null:
			return
		if b.type in Workshops.HARVEST_ALL and String(b.get("crop", "")) == "harvest":
			r = [r[0], r[1], int(Workshops.HARVEST_ALL[b.type]), r[3]]   # ganze Ernte auf einmal
		b.cur = r
		b.running = true
		b.start_gt = gtime
		b.t = 0.0
		b.dur = float(r[3]) * 2.5 * tf()
		b.status = "ST_WORKING"
		changed.emit()
		return
	b.t += dt
	# Sägewerk/Mühle: fertig erst, wenn der Arbeiter die Ware am Abholplatz ablegt (finish_cycle) – Rückfall nach 3× Laufzeit
	if sync_out(b.type) and b.t < maxf(float(b.get("dur", WORK_TIME)) * 3.0, float(b.get("seq_t", 0.0)) * 2.5):
		return
	if b.t >= float(b.get("dur", WORK_TIME)):
		b.running = false
		b.t = 0.0
		var r: Array = b.cur
		dep_take(b, int(r[2]))
		_hive_rest(b)
		if not _crop_end(b):
			put_out(b, r[1], int(r[2]))

# ---------- Wohnhäuser (Waren werden ins Haus geliefert, Bier im Wirtshaus) ----------
func near_pub(b: Dictionary):
	var best = null
	var bd := 50.0   # Einzugsbereich eines Wirtshauses (vorher 37,5 – zu knapp für normale Siedlungen)
	for p in buildings:
		if p.type != "wirtshaus" or p.build < 1.0 or p.get("removed", false) or p.get("paused", false) or p.get("worker") == null:
			continue
		bufs(p)
		if int(p["in"].get("bier", 0)) <= 0:
			continue
		var d := Vector2(p.pos.x - b.pos.x, p.pos.z - b.pos.z).length()
		if d < bd:
			bd = d
			best = p
	return best

func need_ok(b: Dictionary, k: String) -> bool:
	bufs(b)
	if k == "*food":
		return FOODS.any(func(f): return int(b["in"].get(f, 0)) > 0)
	if k == "*fine":
		return FINE.any(func(f): return int(b["in"].get(f, 0)) > 0)
	return int(b["in"].get(k, 0)) > 0

func house_wants(b: Dictionary) -> Array:
	if b.build < 1.0 or b.get("removed", false):
		return []
	var lv: int = int(b.get("lvl", 0))
	var L: Dictionary = HOUSE_LV[lv]
	var res: Array = []
	for k in L.needs:
		if k == "*fine" or k == "*food":
			var have := 0
			for f in (FINE if k == "*fine" else FOODS):
				have += _have(b, f)
			if have < 2:
				res.append([k, 2 - have])
			continue
		if _have(b, k) < 2:
			res.append([k, 2 - _have(b, k)])
	var uc: Dictionary = UPCOST.get(lv + 1, {})
	if int(b.get("sat", 0)) >= 1:
		for k in uc:
			if int(stock.get(k, 0)) > 0 and _have(b, k) < int(uc[k]):
				res.append([k, int(uc[k]) - _have(b, k)])
	if lv < 4:
		var nx: Dictionary = HOUSE_LV[lv + 1]
		for k in nx.needs:
			if k in L.needs:
				continue
			if k == "*fine" or k == "*food":
				# Essen für die nächste Stufe schon vorab liefern (sonst kann die Hütte nie aufsteigen)
				var grp: Array = FINE if k == "*fine" else FOODS
				var hv := 0
				for f in grp:
					hv += _have(b, f)
				if hv < 1 and grp.any(func(f): return int(stock.get(f, 0)) > 0):
					res.append([k, 1 - hv])
				continue
			if int(stock.get(k, 0)) <= 0:
				continue
			if _have(b, k) < 1:
				res.append([k, 1 - _have(b, k)])
	return res

# ---------- Freischalten ----------
# Lager-Obergrenze: ist genug da, pausiert der Erzeuger (sonst schleppen Träger nur noch Wasser & Co. ins Lager)
# Lagergrenzen (Haupthaus/Lager): automatisch nach Bedarf – Grundvorrat + was offene Baustellen noch brauchen.
# Im Haupthaus-Fenster (Reiter „Grenzen“) kann man je Ware eine eigene Grenze festlegen (stock_limit).
const BUILD_GOODS := ["stamm", "bretter", "stein", "ziegel"]
var stock_limit := {}   # Ware -> feste Grenze vom Spieler (fehlt = automatisch)
func auto_limit(item: String) -> int:
	var base := 50 if item in BUILD_GOODS else 60
	var need := 0
	if item in BUILD_GOODS:
		for b in buildings:
			if b.build < 1.0 and b.has("site_need") and int(b.get("owner", 0)) == 0:
				need += maxi(0, int(b.site_need.get(item, 0)) - int(b.get("site_in", {}).get(item, 0)))
	return base + need
var test_mode := false
var instant_build := false   # Testmodus: Baustellen sofort fertig   # Testmodus: keine Lagergrenzen (Betriebe pausieren nie wegen vollem Lager)
func limit_of(item: String) -> int:
	if test_mode:
		return 999999
	return int(stock_limit[item]) if stock_limit.has(item) else auto_limit(item)
func stock_full(item) -> bool:
	if item == null or not (item is String) or not stock.has(item):
		return false
	return int(stock.get(item, 0)) >= limit_of(item)

func tip_of(t: String) -> String:
	var k := "TIP_" + t.to_upper()
	if tr(k) != k:
		return tr(k)
	if not data.io.has(t):
		return tr(String(data.types[t].get("desc", ""))) if data.types.has(t) else ""
	var ins: Array = data.io[t][0]
	var outs: Array = data.io[t][1]
	var a := " + ".join(ins.map(func(x): return " / ".join(Array(String(x).split("|")).map(func(y): return tr("ITEM_" + y.to_upper())))))
	var o := ", ".join(outs.map(func(x): return tr("ITEM_" + String(x).to_upper())))
	return (a + " → " + o) if a != "" else ("→ " + o)

func types_of_tier(tier: int) -> Array:
	var out: Array = []
	for c in data.cats:
		for t in c.types:
			if int(data.unlock.get(t, 0)) == tier:
				out.append(t)
	return out

func is_unlocked(t: String) -> bool:
	if String(Session.cfg.get("unlock", "normal")) == "alle":
		return true
	return int(data.unlock.get(t, 0)) <= unl

func need_item(k: String) -> String:
	return "brot" if k == "*food" else ("raeucherfisch" if k == "*fine" else k)

func _house(b: Dictionary, dt: float) -> void:
	if not b.has("lvl"):
		b.lvl = 0
		b.sat = 0
		b.bad = 0
		b.ht = HOUSE_TICK - 5.0
		b.tax = 0.0
		b.status = "ST_HOUSE_MISSING"
		b.miss = []
	b.ht += dt
	if b.ht < HOUSE_TICK:
		return
	b.ht = 0.0
	bufs(b)
	var L: Dictionary = HOUSE_LV[b.lvl]
	var miss: Array = L.needs.filter(func(k): return not need_ok(b, k))
	# verbrauchen, was im Haus ist (Bier im Wirtshaus) – je Ware in eigenem Takt:
	# Essen/Wasser alle 2 Prüfungen (3 Min.), Bier/Wein alle 3 (4½ Min.), Kleidung/Schmuck/Kuchen alle 4 (6 Min.)
	if not b.has("use_n"):
		b.use_n = {}
	for k in L.needs:
		var every: int = USE_EVERY.get(k, 2)
		b.use_n[k] = int(b.use_n.get(k, 0)) + 1
		if int(b.use_n[k]) < every:
			continue
		b.use_n[k] = 0
		if k == "*food" or k == "*fine":
			for f in (FOODS if k == "*food" else FINE):
				if int(b["in"].get(f, 0)) > 0:
					b["in"][f] -= 1
					note("use", f, 1)
					break
		elif int(b["in"].get(k, 0)) > 0:
			b["in"][k] -= 1
			note("use", k, 1)
	if miss.is_empty():
		b.sat = mini(3, b.sat + 1)
		b.bad = 0
		b.tax += L.tax
		if b.tax >= 1.0:
			b.tax -= 1.0
			stock.muenzen = stock.get("muenzen", 0) + 1
			note("prod", "muenzen", 1)
		b.status = "ST_HOUSE_OK"
		b.miss = []
		if b.lvl + 1 > unl:
			unl = b.lvl + 1
			if String(Session.cfg.get("unlock", "normal")) != "alle" and int(b.get("owner", 0)) == 0:
				var names: Array = types_of_tier(unl).map(func(t): return tr("BLD_" + t.to_upper()))
				if not names.is_empty():
					message.emit(tr("MSG_UNLOCKED_LIST") % [tr("HOUSE_%d" % b.lvl), ", ".join(names)])
				unlocked.emit(unl)
				for t in types_of_tier(unl):   # Tipp-Kärtchen: wofür ist das neue Gebäude da?
					message.emit("💡 " + tr("BLD_" + t.to_upper()) + ": " + tip_of(t))
		# Aufstieg
		if b.lvl < 4 and b.sat >= 3 and not b.has("reno_save"):
			var nx: Dictionary = HOUSE_LV[b.lvl + 1]
			var up: Dictionary = UPCOST.get(b.lvl + 1, {})
			var ok: bool = nx.needs.all(func(k): return need_ok(b, k))
			for k in up:
				if int(b["in"].get(k, 0)) < up[k]:
					ok = false
			if ok:
				for k in up:
					b["in"][k] -= up[k]
				b.sat = 0
				if int(b.get("owner", 0)) == 0:
					# Aufstieg als Umbau: ein Baumeister baut das Haus um, erst danach gilt die neue Stufe (Kingman, 03.12.)
					b.reno_save = {"kind": "house", "lvl": b.lvl + 1, "paid": true}
					message.emit(tr("MSG_HOUSE_RENO") % tr("HOUSE_%d" % (b.lvl + 1)))
					house_level_changed.emit(b)
				else:
					b.lvl += 1
					house_level_changed.emit(b)
					message.emit(tr("MSG_HOUSE_UP") % tr("HOUSE_%d" % b.lvl))
			else:
				b.miss = nx.needs.filter(func(k): return not need_ok(b, k)).map(func(k): return need_item(k))
				for k in up:
					if int(b["in"].get(k, 0)) < up[k]:
						b.miss.append(k)
				if not b.miss.is_empty():
					b.status = "ST_HOUSE_NEXT"
	else:
		b.sat = 0
		b.bad += 1
		b.status = "ST_HOUSE_MISSING"
		b.miss = miss.map(func(k): return need_item(k))
		# Kein Abstieg mehr: ein unzufriedenes Haus behält seine Stufe,
		# zahlt aber keine Steuern, bis wieder alle Waren da sind.
	changed.emit()


# kleines Schild über dem Dach, solange der Betrieb wegen vollem Lager pausiert
func _full_icon(b: Dictionary, on: bool) -> void:
	var n = b.get("node")
	if n == null or not is_instance_valid(n):
		return
	var l: Label3D = n.get_node_or_null("LagerVoll")
	if not on:
		if l:
			l.visible = false
		return
	if l == null:
		l = Label3D.new()
		l.name = "LagerVoll"
		l.text = "📦 ⏸"
		l.font_size = 64
		l.pixel_size = 0.006
		l.outline_size = 12
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.position = Vector3(0, 5.2, 0)
		n.add_child(l)
	l.visible = true
