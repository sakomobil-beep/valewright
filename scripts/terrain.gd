extends Node3D
## Gelände von Valewright: Hügel, Berge, ein Fluss, Seen und Wald.
## Etappe 1 des Umzugs aus der Browser-Version.

var SIZE := 360.0            # Kantenlänge der Karte (Meter) – Kartengenerator: 260 / 360 / 480
var RES := 180               # Gitterzellen pro Kante
const RIVER_X := 34.0        # mittlere Lage des Flusses
const WATER_Y := -0.6        # Wasserspiegel

var world_seed := 4711
# Kartengenerator (wie in der Browser-Version)
var gen := {"size": "mittel", "terrain": "gemischt", "water": "normal", "forest": "normal", "res": "normal"}
var hill_amp := 6.0
var hgrid := PackedFloat32Array()   # Höhen des Bodennetzes (schneller Zugriff)
var gmask := PackedByteArray()      # 1 = hier darf Gras wachsen
var river_w := 1.0
var forest_k := 0.05
var deposits_per_mountain := 14
var noise := FastNoiseLite.new()
var detail := FastNoiseLite.new()
var mountains: Array = []   # einzelne Gipfel {p, r, h, rg}
var ranges: Array = []      # Gebirgszüge: Listen von Gipfel-Indizes (vorderer Ausläufer zuerst)
var lakes: Array = []
var trees: Array = []   # {pos, mm, i, t, alive}
var rocks: Array = []   # {pos, i, t, left}
var rock_mm: MultiMesh
var bridges: Array = []   # {a, b, y}
var deposits: Array = []  # {pos, kind, found, node}
const DEPOSIT_KINDS := ["stein", "kohle", "eisenerz", "gold"]

func _init() -> void:
	noise.frequency = 0.008
	noise.fractal_octaves = 4
	detail.frequency = 0.05

# Karte aus Kartennummer und Einstellungen erzeugen
func prepare(cfg: Dictionary) -> void:
	for k in gen:
		gen[k] = String(cfg.get(k, gen[k]))
	world_seed = int(cfg.get("seed", 4711))
	mtn_v = int(cfg.get("mtn_v", 1))
	dep_v = int(cfg.get("dep_v", 1))
	ai_count = int(cfg.get("ais", 0))
	range_style = []
	noise.seed = world_seed
	detail.seed = world_seed + 88
	# Kartengröße in Metern: neue Spiele geben map_m mit (360/480/640/800),
	# ältere Spielstände und Missionen ohne map_m behalten die alten Maße
	if cfg.has("map_m"):
		SIZE = float(cfg.map_m)
	else:
		SIZE = {"klein": 260.0, "mittel": 360.0, "gross": 480.0, "riesig": 640.0}.get(gen.size, 360.0)
	RES = int(SIZE / 2.0)
	var sc := SIZE / 360.0
	hill_amp = {"flach": 2.0, "huegel": 9.0, "gebirge": 7.0, "gemischt": 6.0}.get(gen.terrain, 6.0)
	river_w = {"wenig": 0.75, "normal": 1.0, "viel": 1.3}.get(gen.water, 1.0)
	forest_k = {"licht": 0.3, "normal": 0.05, "dicht": -0.15}.get(gen.forest, 0.05)
	deposits_per_mountain = {"knapp": 8, "normal": 14, "reich": 20}.get(gen.res, 14)   # je Gebirgszug
	if String(cfg.get("mode", "")) == "test":
		# Testkarte: klein und übersichtlich – ein Gebirgszug mit allen Erzen, ein See, der Fluss
		SIZE = 220.0
		RES = int(SIZE / 2.0)
		hill_amp = 2.5
		forest_k = 0.3
		deposits_per_mountain = 20
		mountains = []
		ranges = []
		_add_range([{"p": Vector2(-48, -44), "r": 16.0, "h": 14.0}, {"p": Vector2(-66, -64), "r": 22.0, "h": 20.0},
			{"p": Vector2(-84, -40), "r": 19.0, "h": 17.0}])
		lakes = [{"p": Vector2(-52, 58), "r": 14.0}]
		return
	var classic: bool = world_seed == 4711 and gen.size == "mittel" and gen.terrain == "gemischt" and gen.water == "normal"
	_classic = classic
	# Gebirgszüge wie bei Siedler: mehrere Gipfel hintereinander, der vordere Ausläufer reicht nah ans Startgebiet
	mountains = []
	ranges = []
	if classic:
		for chain in [
			[[-45, -43, 17, 10], [-72, -68, 24, 15], [-84, -78, 28, 18], [-114, -96, 33, 26], [-146, -118, 27, 21]],
			[[-92, 96, 20, 11], [-116, 118, 26, 17], [-140, 144, 24, 15]],
			[[92, 78, 21, 12], [116, 100, 29, 20], [140, 128, 25, 17]],
		]:
			_add_range(chain.map(func(c): return {"p": Vector2(c[0], c[1]), "r": float(c[2]), "h": float(c[3])}))
		lakes = [{"p": Vector2(-55, 60), "r": 16.0}, {"p": Vector2(85, -70), "r": 12.0}]
		if SIZE <= 380.0:
			return
		# größere Karte: der bekannte Kern bleibt, außen kommen weitere Gebirge und Seen dazu
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed * 7 + 13
	var rsc := minf(sc, 1.15)   # Berge/Seen nicht riesig aufblasen – lieber mehr davon
	var area := pow(SIZE / 360.0, 1.7)   # mehr Fläche → mehr Gebirgszüge und Seen
	var nm: int = int(round({"flach": 1, "huegel": 2, "gebirge": 4, "gemischt": 3}.get(gen.terrain, 3) * area))
	if classic:
		nm = maxi(0, nm - 3)
	var big := 1.2 if gen.terrain == "gebirge" else 1.0
	# Verteilung: der erste Gebirgszug liegt so nah am Start, dass ihn schon die erste
	# Erweiterung mit einem Militärgebäude erreicht (Bergfuß ca. 36–50 m vom Haupthaus);
	# die übrigen bekommen je einen eigenen Himmelsrichtungs-Sektor, damit Berge und
	# freie Flächen gleichmäßig über die Karte verteilt sind
	var sector0 := rng.randf() * TAU
	for i in nm:
		var near := i == 0 and not classic
		for tries in (300 if near else 120):
			var ang: float
			var dist: float
			if near:
				ang = rng.randf() * TAU
				dist = rng.randf_range(56.0, 64.0)
			else:
				var slot := (i - (0 if classic else 1)) if nm > 1 else 0
				var cnt := maxi(1, nm - (0 if classic else 1))
				ang = sector0 + TAU * (slot + 0.5) / cnt + rng.randf_range(-0.42, 0.42) * TAU / cnt
				if tries > 60:
					ang = rng.randf() * TAU   # Sektor voll: irgendwo Platz suchen
				dist = rng.randf_range(175.0 if classic else 105.0 * rsc, SIZE * 0.42)
			var start := Vector2(cos(ang), sin(ang)) * dist
			var dir := start.normalized().rotated(rng.randf_range(-0.7, 0.7))
			var n: int = rng.randi_range(3, 5) + (1 if gen.terrain == "gebirge" else 0)
			var chain: Array = []
			var p := start
			for k in n:
				var r: float = (rng.randf_range(15.0, 19.0) if k == 0 else rng.randf_range(22.0, 34.0)) * (1.0 if near and k == 0 else rsc) * big
				var h: float = (rng.randf_range(12.0, 15.0) if k == 0 else rng.randf_range(15.0, 26.0)) * big
				chain.append({"p": p, "r": r, "h": h})
				dir = dir.rotated(rng.randf_range(-0.45, 0.45))
				p += dir * r * 0.95
			var ok := true
			for c in chain:
				if absf(c.p.x) > SIZE * 0.46 or absf(c.p.y) > SIZE * 0.46:
					ok = false   # nicht über den Kartenrand
				if absf(c.p.x - river_x(c.p.y)) < c.r * 1.2 + 10.0:
					ok = false   # den Fluss nicht zuschütten
				if c.p.length() - c.r * 1.3 < 34.0:
					ok = false   # Startgebiet (30 m) frei lassen
				for m in mountains:
					if m.p.distance_to(c.p) < (m.r + c.r) * (1.1 if m.rg == c.get("rg", -1) else 1.7):
						ok = false   # Gebirgszüge mit Abstand, damit freie Flächen dazwischen bleiben
			if not ok:
				continue
			_add_range(chain)
			break
	var nl: int = int(round({"wenig": 0, "normal": 2, "viel": 4}.get(gen.water, 2) * area))
	if not classic:
		lakes = []
	for i in nl:
		for tries in 50:
			var p := Vector2(rng.randf_range(-0.38, 0.38), rng.randf_range(-0.38, 0.38)) * SIZE
			if p.length() < 50.0 * sc or mountains.any(func(m): return m.p.distance_to(p) < m.r * 1.8 + 20.0):
				continue
			lakes.append({"p": p, "r": rng.randf_range(10.0, 17.0) * rsc})
			break
	if dep_v >= 2 and not classic:
		_plan_enemy_starts()

func river_x(z: float) -> float:
	return RIVER_X + sin(z * 0.018) * 22.0 + sin(z * 0.047) * 7.0

# Berge als Terrassen: niedriger, mit runden, ebenen Absätzen für Bergwerke
var terraces := true
const TERRACE_STEP := 2.8
const MOUNT_MAX := 11.0

# Jeder Gebirgszug hat seinen eigenen Charakter (Kingman, 02.12.: „die Gebirgszüge sehen immer ähnlich aus“):
#  Tafelberg – niedrig, breite ebene Stufen · Kammgebirge – lang und schmal, hoher zerfurchter Grat ·
#  Kuppen – runde, weiche Buckel ohne Stufen · Zackengebirge – hoch, viele schmale Stufen, schroff
# Nur für neue Spiele (mtn_v 2) – ältere Spielstände behalten ihre Berge.
var mtn_v := 1
# Verteilung der Vorkommen: 1 = gemischt wie bisher, 2 = Zonen (jede Bergkuppe hat eine Hauptsorte) – nur neue freie Spiele
var dep_v := 1
var ai_count := 0
var _classic := false
var range_style: Array = []
const MTN_TYPES := [
	{"max": 8.5, "step": 3.0, "flat": 0.8, "ridge": 2.5, "rfreq": 1.6, "narrow": 1.0, "spike": 0.0},     # Tafelberg (bleibt grün und bewaldet)
	{"max": 14.5, "step": 3.4, "flat": 0.55, "ridge": 13.0, "rfreq": 2.6, "narrow": 1.45, "spike": 4.0},  # Kammgebirge
	{"max": 10.5, "step": 0.0, "flat": 0.7, "ridge": 4.0, "rfreq": 1.2, "narrow": 1.0, "spike": 1.2},    # Kuppen
	{"max": 15.5, "step": 2.2, "flat": 0.6, "ridge": 10.0, "rfreq": 3.4, "narrow": 1.12, "spike": 5.5},   # Zackengebirge
]
# mtn_v 3 (Kingman, 02.12.: „nicht die Berge anders machen – nur die Formen“): Höhe, Stufen und Oberfläche genau
# wie bei den bisherigen Bergen, nur der Grundriss wechselt je Gebirgszug.
const MTN_FORMS := [
	{"narrow": 1.0, "warp": 0.10, "wfreq": 1.0},    # rundlich, wie bisher
	{"narrow": 1.55, "warp": 0.14, "wfreq": 1.3},   # lang und schmal
	{"narrow": 1.1, "warp": 0.42, "wfreq": 0.9},    # gelappt: breite Buchten und Ausläufer
	{"narrow": 1.25, "warp": 0.30, "wfreq": 2.3},   # zerklüfteter Rand mit vielen kleinen Spornen
]
func _mountain_v2(x: float, z: float) -> float:
	var total := 0.0
	for ri in ranges.size():
		var st: Dictionary = range_style[ri]
		var raw := 0.0
		for mi in ranges[ri]:
			var m: Dictionary = mountains[mi]
			var ox: float = x - m.p.x
			var oz: float = z - m.p.y
			var along: float = ox * st.dir.x + oz * st.dir.y
			var across: float = (-ox * st.dir.y + oz * st.dir.x) * st.narrow
			var d := sqrt(along * along + across * across)
			if st.get("warp", 0.0) > 0.0:   # Umriss verbiegen: Buchten und Ausläufer statt glattem Oval
				d *= 1.0 + st.warp * noise.get_noise_2d(x * st.wfreq * 2.0 + 800.0 + ri * 61.0, z * st.wfreq * 2.0 - 500.0) * 2.0
			var rr: float = m.r * 1.6
			if d < rr:
				var k := 1.0 - d / rr
				var shape := k * k * (3.0 - 2.0 * k)
				var ridge := 1.0 - absf(noise.get_noise_2d(x * st.rfreq + 400.0 + ri * 37.0, z * st.rfreq))
				raw += m.h * shape * (0.82 + 0.18 * noise.get_noise_2d(x * 0.9, z * 0.9)) + ridge * ridge * ridge * st.ridge * shape
		if raw <= 0.0:
			continue
		var h: float = st.max * (1.0 - exp(-raw / 9.0))
		if terraces and st.step > 0.0:
			var t: float = h / st.step
			var fl := floorf(t)
			var e := clampf((t - fl - st.flat) / (1.0 - st.flat), 0.0, 1.0)
			e = e * e * (3.0 - 2.0 * e)
			h = lerpf(h, (fl + e) * st.step, smoothstep(0.6, 2.4, h))
		if st.get("spike", 0.0) > 0.0:   # Gipfel und Grate oben auf dem Zug – kein flacher Deckel
			var pk := 1.0 - absf(noise.get_noise_2d(x * st.rfreq * 1.7 - 90.0 + ri * 53.0, z * st.rfreq * 1.7 + 30.0))
			h += pk * pk * pk * st.spike * smoothstep(0.45, 0.9, h / st.max)
		total += h
	return total

func mountain(x: float, z: float) -> float:
	if mtn_v >= 2:
		return _mountain_v2(x, z)
	var raw := _mountain_raw(x, z)
	if not terraces or raw <= 0.0:
		return raw
	var h := MOUNT_MAX * (1.0 - exp(-raw / 9.0))   # Spitzen abflachen, Stufen über den ganzen Berg verteilt
	var t := h / TERRACE_STEP
	var fl := floorf(t)
	var e := clampf((t - fl - 0.7) / 0.3, 0.0, 1.0)   # 70 % eben, 30 % runde Kante
	e = e * e * (3.0 - 2.0 * e)
	var ter := (fl + e) * TERRACE_STEP
	return lerpf(h, ter, smoothstep(0.6, 2.4, h))      # am Fuß sanft auslaufend

func _mountain_raw(x: float, z: float) -> float:
	var h := 0.0
	for m in mountains:
		var d: float = Vector2(x, z).distance_to(m.p)
		var rr: float = m.r * 1.6
		if d < rr:
			var k := 1.0 - d / rr
			var shape := k * k * (3.0 - 2.0 * k)
			var ridge := 1.0 - absf(noise.get_noise_2d(x * 2.2 + 400.0, z * 2.2))
			h += m.h * shape * (0.82 + 0.18 * noise.get_noise_2d(x * 0.9, z * 0.9)) + ridge * ridge * ridge * 7.0 * shape
	return h

# eingeebnete Bauplätze (wie im Browser): k = 0 Urgelände … 1 ganz eben
var flats: Array = []

func height(x: float, z: float) -> float:
	var h := height0(x, z)
	for f in flats:
		if f.k <= 0.0:
			continue
		if f.has("ux"):   # rechteckiger Bauplatz (ganze Grundfläche des Gebäudes, Kingman 03.12.)
			var rx: float = x - f.x
			var rz: float = z - f.z
			var px: float = absf(rx * f.ux + rz * f.uz) - f.hx
			var pz: float = absf(-rx * f.uz + rz * f.ux) - f.hz
			var o := Vector2(maxf(px, 0.0), maxf(pz, 0.0)).length()
			if o < f.fall:
				h += (f.y - h) * (1.0 - smoothstep(0.0, f.fall, o)) * f.k
			continue
		var d := Vector2(x - f.x, z - f.z).length()
		if d > f.r + f.fall:
			continue
		h += (f.y - h) * (1.0 - smoothstep(f.r, f.r + f.fall, d)) * f.k
	for sl in slopes:   # geglättete Hänge (Weinberg): gleichmäßig schräge Ebene im Rechteck, weicher Rand
		var dx: float = x - sl.cx
		var dz: float = z - sl.cz
		var lx: float = dx * sl.ux + dz * sl.uz
		var lz: float = -dx * sl.uz + dz * sl.ux
		var ox := maxf(absf(lx) - sl.hx, 0.0)
		var oz := maxf(absf(lz) - sl.hz, 0.0)
		var o := sqrt(ox * ox + oz * oz)
		if o >= sl.fall:
			continue
		h += (maxf(sl.y0 + sl.gx * dx + sl.gz * dz, sl.floor) - h) * (1.0 - smoothstep(0.0, sl.fall, o))   # nie tiefer als der Hausplatz: vorn eben, dann bergauf
	return h

# geglättete Hänge (z. B. Weinberg am Berg): Rechteck um (cx, cz), gedreht um rot, halbe Kantenlängen hx/hz.
# Die Schräge folgt dem Berg (Ausgleichsebene durch das Urgelände) und wird so verschoben,
# dass sie am Ankerpunkt (ax, az) genau die Höhe ay hat – dort schließt sie an den Hausplatz an.
var slopes: Array = []
func add_slope(cx: float, cz: float, rot: float, hx: float, hz: float, fall: float, ax: float, az: float, ay: float) -> Dictionary:
	var ux := cos(rot)
	var uz := -sin(rot)
	var sxx := 0.0; var szz := 0.0; var sxz := 0.0; var sxh := 0.0; var szh := 0.0; var sh := 0.0; var n := 0.0
	for i in 9:
		for j in 9:
			var lx := lerpf(-hx, hx, i / 8.0)
			var lz := lerpf(-hz, hz, j / 8.0)
			var dx := lx * ux - lz * uz
			var dz := lx * uz + lz * ux
			var hh := height0(cx + dx, cz + dz)
			sxx += dx * dx; szz += dz * dz; sxz += dx * dz; sxh += dx * hh; szh += dz * hh; sh += hh; n += 1.0
	var det := sxx * szz - sxz * sxz
	var gx := 0.0
	var gz := 0.0
	if absf(det) > 1e-6:
		gx = (sxh * szz - szh * sxz) / det
		gz = (szh * sxx - sxh * sxz) / det
	var y0: float = ay - gx * (ax - cx) - gz * (az - cz)
	var sl := {"cx": cx, "cz": cz, "ux": ux, "uz": uz, "hx": hx, "hz": hz, "fall": fall, "gx": gx, "gz": gz, "y0": y0,
		"x": cx, "z": cz, "r": sqrt(hx * hx + hz * hz), "k": 1.0, "floor": ay}
	slopes.append(sl)
	update_flat(sl)
	return sl

# Weinberg des Winzers: Hang rechts hinter dem Haus glätten (Rebzeilen bleiben am Berg) und freiräumen
const VINEYARD_RECT := [2.85, -1.7, 1.4, 1.8]   # Mitte x, z und halbe Kanten im Modellmaß (Rebzeilen + Rand)
func add_vineyard(pos: Vector3, rot: float, s: float, house_y: float) -> Dictionary:
	var c := (Vector3(VINEYARD_RECT[0], 0, VINEYARD_RECT[1]) * s).rotated(Vector3.UP, rot)
	var a := (Vector3(VINEYARD_RECT[0] - VINEYARD_RECT[2], 0, VINEYARD_RECT[1]) * s).rotated(Vector3.UP, rot)   # Hausseite
	var sl := add_slope(pos.x + c.x, pos.z + c.z, rot, VINEYARD_RECT[2] * s, VINEYARD_RECT[3] * s, 1.5, pos.x + a.x, pos.z + a.z, house_y)
	clear_slope(sl)
	return sl

func remove_slope(sl: Dictionary) -> void:
	slopes.erase(sl)
	update_flat(sl)

# alles, was im Rechteck eines geglätteten Hangs steht, verschwindet: Bäume, Büsche, Farne, Felsen, Bergdeko
func clear_slope(sl: Dictionary, margin := 0.6) -> void:
	var inside := func(x: float, z: float) -> bool:
		var dx: float = x - sl.cx
		var dz: float = z - sl.cz
		return absf(dx * sl.ux + dz * sl.uz) < sl.hx + margin and absf(-dx * sl.uz + dz * sl.ux) < sl.hz + margin
	for t in trees:
		if inside.call(t.pos.x, t.pos.z):
			if t.alive:
				fell_tree(t, null, true)
			t.blocked = true   # Förster pflanzt hier nicht wieder
			if t.has("stump"):
				_show_stump(t, false)
	for k in rocks:
		if not k.get("gone", false) and inside.call(k.pos.x, k.pos.z):
			_rock_remove(k)
	for c in get_children():
		if not (c is MultiMeshInstance3D):
			continue
		var nm := String(c.name)
		if not (nm == "Buesche" or nm == "Farne" or nm.begins_with("Alp_")):
			continue
		var mm: MultiMesh = (c as MultiMeshInstance3D).multimesh
		for i in mm.instance_count:
			var tr: Transform3D = mm.get_instance_transform(i)
			if inside.call(tr.origin.x, tr.origin.z):
				mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), tr.origin))

func height0(x: float, z: float) -> float:
	var h := 1.6 + absf(noise.get_noise_2d(x, z)) * hill_amp + detail.get_noise_2d(x, z) * 0.4
	# Startplatz flach halten
	var c := Vector2(x, z).length()
	if c < 30.0:
		h = lerp(1.6, h, smoothstep(14.0, 30.0, c))
	h += mountain(x, z)
	# Fluss sanft eingraben (keine steilen Ufer)
	var dr := absf(x - river_x(z)) / river_w
	if dr < 16.0:
		h = lerp(-2.2, h, smoothstep(3.0, 16.0, dr))
	for l in lakes:
		var dl: float = Vector2(x, z).distance_to(l.p)
		if dl < l.r * 1.8:
			h = lerp(-2.0, h, smoothstep(l.r * 0.6, l.r * 1.8, dl))
	return h

func _ready() -> void:
	_build_ground()
	Laden.step("LS_WATER")   # Ladebildschirm: nächster Schritt (zeichnet sofort)
	_build_water()
	Laden.step("LS_FOREST")
	_build_trees()
	_build_stumps()
	_build_undergrowth()
	Laden.step("LS_MOUNTAINS")
	_build_rocks()
	Laden.sub(0.2)
	_build_shore()
	Laden.sub(0.4)
	_build_alpine()
	Laden.sub(0.55)
	_make_deposits()
	Laden.sub(0.65)
	_snap_decor()

# große Wiesenflecken: -1 = satt/dunkel … +1 = hell/trocken (auch das Gras richtet seine Farbe danach)
func meadow_shade(x: float, z: float) -> float:
	return clampf(detail.get_noise_2d(x * 0.24 + 300.0, z * 0.24 - 170.0) * 2.6, -1.0, 1.0)

# kahle Erdstellen in der Wiese (0 … 1), selten und klein
func earth_k(x: float, z: float) -> float:
	return smoothstep(0.44, 0.53, detail.get_noise_2d(x * 2.3 - 90.0, z * 2.3 + 410.0))

func _ground_color(x: float, z: float, h: float, steep: float) -> Color:
	var v := clampf(detail.get_noise_2d(x * 0.6, z * 0.6) + 0.5, 0.0, 1.0)
	# Wiesenfarben wie im Browser (0x8fae4e / 0xb3b552): warmes Gelbgrün
	# saftigeres Wiesengrün (Wunsch Kingman: grüner, passt besser zum Flair)
	var grass := Color("74a644").lerp(Color("9cb84c"), v)
	# Boden lebendiger (Kingman, 02.12.): große hellere und dunklere Wiesenflecken, dunkler Waldboden,
	# ein paar erdige Stellen und ein Erdstreifen zwischen Ufersand und Wiese
	var sh := meadow_shade(x, z)
	grass = grass.lerp(Color("5c9438"), clampf(-sh, 0.0, 1.0) * 0.75)   # satte, dunklere Flecken
	grass = grass.lerp(Color("b6c45e"), clampf(sh, 0.0, 1.0) * 0.7)     # helle, trockenere Flecken
	grass = grass.lerp(Color("6a9a40"), clampf((h - 4.0) / 8.0, 0.0, 0.5))
	var wood := smoothstep(forest_k - 0.06, forest_k + 0.16, noise.get_noise_2d(x * 3.0 + 50.0, z * 3.0 - 20.0))
	grass = grass.lerp(Color("587c34").lerp(Color("6e6a3c"), v * 0.6), wood * 0.7)   # Waldboden: moosig bis erdig
	grass = grass.lerp(Color("94804e"), earth_k(x, z) * 0.8)   # kahle Erdstellen
	var c := grass
	if h < WATER_Y + 1.7:
		c = c.lerp(Color("8c7c4c"), clampf((WATER_Y + 1.7 - h) / 0.7, 0.0, 1.0) * (0.45 + 0.3 * v))   # feuchte Erde über dem Sand
	if h < WATER_Y + 0.9:
		c = c.lerp(Color(0.8, 0.72, 0.52), clampf((WATER_Y + 0.9 - h) / 0.8, 0.0, 1.0))   # Sand am Ufer
	var mh := mountain(x, z)
	# Höhenstufen am Berg: Bergwald → Almwiese (saftig) → Kalkfels mit Geröllrinnen
	if mh > 1.5:
		var alm := Color("5f9a3a").lerp(Color("7fae48"), v)
		c = c.lerp(alm, clampf((mh - 1.5) / 2.0, 0.0, 1.0))
	var kalk := Color(0.74, 0.73, 0.69).lerp(Color(0.84, 0.83, 0.79), v)
	# mehr nackter Fels (02.12.): Kuppen ab ~5 m über dem Bergfuß und alle steileren Flanken zeigen Gestein,
	# mit ausgefranstem Rand statt glatter Höhenlinie
	var rock_k := clampf((mh - 5.2 + (v - 0.5) * 2.4) / 2.2, 0.0, 1.0)
	rock_k = maxf(rock_k, smoothstep(0.28, 0.55, steep) * clampf((mh - 1.8) / 1.6, 0.0, 1.0))
	# Geröllzungen: helle Streifen hangabwärts
	var scree := detail.get_noise_2d(x * 0.35 + z * 0.9, z * 0.35 - x * 0.9) + 0.5
	if mh > 3.0 and scree > 0.78:
		rock_k = maxf(rock_k, clampf((scree - 0.78) * 6.0, 0.0, 0.85))
	c = c.lerp(kalk, rock_k)
	if mh > 4.0:
		c = c.darkened(clampf((mh - 4.0) / 30.0, 0.0, 0.18))   # leicht dunkler mit der Höhe
	var snow_line := 23.0 + detail.get_noise_2d(x * 1.5, z * 1.5) * 3.0
	if mh > snow_line and steep < 0.55:
		c = c.lerp(Color(0.9, 0.92, 0.95), clampf((mh - snow_line) / 3.0, 0.0, 0.9))  # Schnee nur auf flacheren Kuppen
	# Alpha = 1: Shader legt keine Felsbänder darüber (z. B. Schnee, Sand)
	c.a = 1.0 if (mh > snow_line and steep < 0.55) else 0.0
	return c

const CHUNK := 15
var _chunks := {}
var _ground_mat: ShaderMaterial

func _build_ground() -> void:
	var step := SIZE / RES
	var half := SIZE * 0.5
	var W := RES + 1
	hgrid = PackedFloat32Array()
	hgrid.resize(W * W)
	gmask = PackedByteArray()
	gmask.resize(W * W)
	for j in W:
		for i in W:
			hgrid[j * W + i] = height(-half + i * step, -half + j * step)
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = load("res://shaders/ground.gdshader")
	var nc := int(ceil(float(RES) / CHUNK))
	for cj in nc:
		for ci in nc:
			_build_chunk(ci, cj)

# Ein Geländestück neu aufbauen (nach dem Einebnen eines Bauplatzes)
func _build_chunk(ci: int, cj: int) -> void:
	var step := SIZE / RES
	var half := SIZE * 0.5
	var W := RES + 1
	var i0 := ci * CHUNK
	var j0 := cj * CHUNK
	var i1 := mini(RES, i0 + CHUNK)
	var j1 := mini(RES, j0 + CHUNK)
	var hgt := func(i: int, j: int) -> float: return hgrid[clampi(j, 0, RES) * W + clampi(i, 0, RES)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cw := i1 - i0 + 1
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var x := -half + i * step
			var z := -half + j * step
			var y: float = hgrid[j * W + i]
			var n := Vector3(hgt.call(i - 1, j) - hgt.call(i + 1, j), 2.0 * step, hgt.call(i, j - 1) - hgt.call(i, j + 1)).normalized()
			st.set_color(_ground_color(x, z, y, 1.0 - n.y))
			gmask[j * W + i] = 1 if (y > WATER_Y + 0.8 and n.y > 0.8 and mountain(x, z) < 5.0 and Vector2(x, z).length() > 6.0) else 0   # nur die Grundfläche des Haupthauses bleibt frei
			st.set_normal(n)
			st.add_vertex(Vector3(x, y, z))
	for j in range(j1 - j0):
		for i in range(i1 - i0):
			var a := j * cw + i
			st.add_index(a); st.add_index(a + 1); st.add_index(a + cw + 1)
			st.add_index(a); st.add_index(a + cw + 1); st.add_index(a + cw)
	var key := Vector2i(ci, cj)
	var mi: MeshInstance3D = _chunks.get(key)
	if mi == null:
		mi = MeshInstance3D.new()
		mi.material_override = _ground_mat
		mi.name = "Boden_%d_%d" % [ci, cj]
		add_child(mi)
		_chunks[key] = mi
	mi.mesh = st.commit()

# Bauplatz anlegen: mittlere Höhe des Platzes wie im Browser
func add_flat(x: float, z: float, r: float, k: float) -> Dictionary:
	var sum := 0.0
	var n := 0
	for a in 8:
		for rr in [0.0, r * 0.6, r]:
			sum += height(x + cos(a) * rr, z + sin(a) * rr)
			n += 1
	var f := {"x": x, "z": z, "r": r + 0.6, "fall": 3.75, "y": sum / n, "k": k}
	flats.append(f)
	if k > 0.0:
		update_flat(f)
	return f

# Bauplatz als Rechteck: (cx, cz) Mitte, rot Drehung, hx/hz halbe Kantenlängen (Welt-Meter).
# Eingeebnet wird auf die mittlere Höhe der Fläche – Höheres wird abgetragen, Tieferes aufgefüllt.
func add_flat_rect(cx: float, cz: float, rot: float, hx: float, hz: float, k: float) -> Dictionary:
	var ux := cos(rot)
	var uz := -sin(rot)
	var sum := 0.0
	var n := 0
	for i in 7:
		for j in 7:
			var lx := (i / 3.0 - 1.0) * hx
			var lz := (j / 3.0 - 1.0) * hz
			sum += height(cx + lx * ux - lz * uz, cz + lx * uz + lz * ux)
			n += 1
	var f := {"x": cx, "z": cz, "ux": ux, "uz": uz, "hx": hx, "hz": hz, "r": Vector2(hx, hz).length(), "fall": 3.0, "y": sum / n, "k": k}
	flats.append(f)
	if k > 0.0:
		update_flat(f)
	return f

# Höhenspanne über einem Rechteck (für die Bauplatz-Prüfung): [niedrigste, höchste] Urgelände-Höhe
func rect_span(cx: float, cz: float, rot: float, hx: float, hz: float) -> Vector2:
	var ux := cos(rot)
	var uz := -sin(rot)
	var lo := 1e9
	var hi := -1e9
	for i in 5:
		for j in 5:
			var lx := (i / 2.0 - 1.0) * hx
			var lz := (j / 2.0 - 1.0) * hz
			var hh := height(cx + lx * ux - lz * uz, cz + lx * uz + lz * ux)
			lo = minf(lo, hh)
			hi = maxf(hi, hh)
	return Vector2(lo, hi)

func remove_flat(f: Dictionary) -> void:
	flats.erase(f)
	update_flat(f)

# Höhenraster und betroffene Geländestücke neu berechnen
func update_flat(f: Dictionary) -> void:
	var step := SIZE / RES
	var half := SIZE * 0.5
	var W := RES + 1
	var R: float = f.r + f.fall + step
	var i0 := maxi(0, int(floor((f.x - R + half) / step)))
	var i1 := mini(RES, int(ceil((f.x + R + half) / step)))
	var j0 := maxi(0, int(floor((f.z - R + half) / step)))
	var j1 := mini(RES, int(ceil((f.z + R + half) / step)))
	# Deko (Bäume, Büsche, Farne, Steine, Blumen …) im Bereich merken: alte Bodenhöhe an jeder Stelle
	var moved: Array = []
	for c in get_children():
		if not (c is MultiMeshInstance3D):
			continue
		var mm: MultiMesh = (c as MultiMeshInstance3D).multimesh
		if mm == null:
			continue
		for k in mm.instance_count:
			var o: Vector3 = mm.get_instance_transform(k).origin
			if absf(o.x - f.x) < R and absf(o.z - f.z) < R:
				moved.append([mm, k, mesh_height(o.x, o.z)])
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			hgrid[j * W + i] = height(-half + i * step, -half + j * step)
	# … und um die Höhenänderung mitverschieben, damit nichts schwebt oder im Boden steckt
	for e in moved:
		var mm: MultiMesh = e[0]
		var t: Transform3D = mm.get_instance_transform(e[1])
		var dy: float = mesh_height(t.origin.x, t.origin.z) - float(e[2])
		if absf(dy) > 0.001:
			t.origin.y += dy
			mm.set_instance_transform(e[1], t)
	var done := {}
	for j in range(maxi(0, j0 - 1), mini(RES, j1 + 1) + 1, 1):
		for i in range(maxi(0, i0 - 1), mini(RES, i1 + 1) + 1, 1):
			var key := Vector2i(mini(i / CHUNK, int(ceil(float(RES) / CHUNK)) - 1), mini(j / CHUNK, int(ceil(float(RES) / CHUNK)) - 1))
			if not done.has(key):
				done[key] = true
				_build_chunk(key.x, key.y)

func _build_water() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(SIZE, SIZE)
	plane.subdivide_width = 60
	plane.subdivide_depth = 60
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.position.y = WATER_Y
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/water.gdshader")
	mi.material_override = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Wasser"
	add_child(mi)

func _free_spot(x: float, z: float) -> bool:
	var h := height(x, z)
	return h > WATER_Y + 0.6 and Vector2(x, z).length() > 22.0 and mountain(x, z) < 12.0

func _build_trees() -> void:
	# Bäume wie in der Browser-Version: Eiche, Birke, Tanne, Kiefer, tote Bäume –
	# mehrere Varianten je Art (Kronenklumpen, Etagen, Herbstfarben), als MultiMesh
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 3
	var groups := {}       # Variante -> Liste von Transforms
	var order: Array = []  # [Variante, Index] je Baum in Erzeugungsreihenfolge
	var half := SIZE * 0.5 - 4.0
	for k in int(9000 * (SIZE / 360.0) * (SIZE / 360.0)):
		var x := rng.randf_range(-half, half)
		var z := rng.randf_range(-half, half)
		var dens := noise.get_noise_2d(x * 3.0 + 50.0, z * 3.0 - 20.0)
		if dens < forest_k or not _free_spot(x, z):
			continue
		if mountain(x, z) > 6.5 + noise.get_noise_2d(x * 2.0, z * 2.0) * 1.5:
			continue   # Baumgrenze: darüber nur Latschen, Almwiese und Fels
		# Odenwald-Mischwald: Buche häufigste Art, dazu Eiche, Ahorn, Birke; Fichte und Kiefer v. a. am Berg
		var conifer := mountain(x, z) > 1.5 or rng.randf() > 0.62
		var sp: String
		if conifer:
			sp = "fichte" if rng.randf() > 0.3 else "pine"
		else:
			var r := rng.randf()
			sp = "buche" if r < 0.42 else ("eiche" if r < 0.66 else ("ahorn" if r < 0.84 else "birch"))
		if rng.randf() < 0.025:
			sp = "dead"
		var key := "%s%d" % [sp, rng.randi() % TREE_VARIANTS[sp]]
		var sc := rng.randf_range(0.7, 1.3)
		var bas := Basis(Vector3.UP, rng.randf() * TAU)
		bas = Basis(Vector3(1, 0, 0), rng.randf_range(-0.06, 0.06)) * bas
		bas = bas.scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.2), sc))
		var t := Transform3D(bas, Vector3(x, height(x, z) - 0.05, z))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(t)
		order.append([key, groups[key].size() - 1])
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/tree.gdshader")
	var mms := {}
	var mms2 := {}
	for key in groups:
		var sp: String = key.rstrip("0123456789")
		var vi := int(key.substr(sp.length()))
		# Detailstufen: nah das neue, detaillierte Modell – ab LOD_DIST das einfache (spart Leistung)
		var near := _tree_mesh_hd(sp, vi)
		var far := _tree_mesh(FAR_OF.get(sp, sp), vi if sp != "ahorn" or vi % 4 != 3 else 3)
		for pair in [[near, mms, 0.0, LOD_DIST], [far, mms2, LOD_DIST, 0.0]]:
			var mesh: ArrayMesh = pair[0]
			mesh.surface_set_material(0, mat)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = mesh
			mm.instance_count = groups[key].size()
			var trng := RandomNumberGenerator.new()
			trng.seed = hash(key)
			for i in groups[key].size():
				mm.set_instance_transform(i, groups[key][i])
				var tint := trng.randf_range(0.9, 1.08)
				mm.set_instance_color(i, Color(tint, tint, tint))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.name = "Baeume_" + key + ("_nah" if pair[1] == mms else "_fern")
			mmi.visibility_range_begin = pair[2]
			mmi.visibility_range_end = pair[3]
			mmi.visibility_range_begin_margin = 6.0
			mmi.visibility_range_end_margin = 6.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED   # Überblenden ließ Bäume weiß aufblitzen
			add_child(mmi)
			pair[1][key] = mm
	for o in order:
		var t: Transform3D = groups[o[0]][o[1]]
		trees.append({"pos": t.origin, "mm": mms[o[0]], "mm2": mms2[o[0]], "i": o[1], "t": t, "alive": true})
	_tree_mms = mms
	_tree_mms2 = mms2
	base_tree_n = trees.size()

# ---------- Neuer Wald: der Förster pflanzt auch auf freier Fläche ----------
const NEW_POOL := 400            # Plätze je Baumart für neu gepflanzte Bäume
const NEW_KEYS := ["buche0", "eiche0", "ahorn0", "fichte0", "buche1", "eiche1"]
const GROW_NEW := 150.0          # Sekunden vom Setzling zum fällbaren Baum
var _tree_mms := {}
var _tree_mms2 := {}
var _pools := {}                 # key -> {mm, mm2, used}
var base_tree_n := 0
var new_trees: Array = []        # für den Spielstand: [key, x, z, yaw, sc]

func _pool(key: String):
	if _pools.has(key):
		return _pools[key]
	if not _tree_mms.has(key):
		return null
	var pl := {"used": 0}
	for pair in [[_tree_mms, "mm", 0.0, LOD_DIST], [_tree_mms2, "mm2", LOD_DIST, 0.0]]:
		var src: MultiMesh = pair[0][key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = src.mesh
		mm.instance_count = NEW_POOL
		for i in NEW_POOL:
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
			mm.set_instance_color(i, Color(1, 1, 1))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.name = "Neuwald_" + key + "_" + pair[1]
		mmi.visibility_range_begin = pair[2]
		mmi.visibility_range_end = pair[3]
		mmi.visibility_range_begin_margin = 6.0
		mmi.visibility_range_end_margin = 6.0
		add_child(mmi)
		pl[pair[1]] = mm
	_pools[key] = pl
	return pl

# legt einen neuen Baum an (unsichtbar, noch nicht gepflanzt); null wenn kein Platz mehr frei
func new_tree(x: float, z: float, key := "", yaw := -1.0, sc := -1.0):
	if key == "":
		key = NEW_KEYS[randi() % NEW_KEYS.size()]
		if mountain(x, z) > 1.5:
			key = "fichte0"
	var pl = _pool(key)
	if pl == null or int(pl.used) >= NEW_POOL:
		return null
	if yaw < 0.0:
		yaw = randf() * TAU
	if sc < 0.0:
		sc = randf_range(0.8, 1.2)
	var bas := Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc))
	var xf := Transform3D(bas, Vector3(x, mesh_height(x, z) - 0.05, z))
	var t := {"pos": xf.origin, "mm": pl.mm, "mm2": pl.mm2, "i": int(pl.used), "t": xf, "alive": false, "new": true}
	pl.used = int(pl.used) + 1
	trees.append(t)
	new_trees.append([key, snappedf(x, 0.01), snappedf(z, 0.01), snappedf(yaw, 0.001), snappedf(sc, 0.001)])
	return t

# freie Stelle für einen neuen Baum: kein Wasser, nicht zu steil, Abstand zu Bäumen; Gebäude prüft der Aufrufer
func free_for_tree(x: float, z: float) -> bool:
	if not _free_spot(x, z):
		return false
	for t in trees:
		if (t.alive or t.has("stump")) and absf(t.pos.x - x) < 2.4 and absf(t.pos.z - z) < 2.4:
			return false
	return true

const LOD_DIST := 75.0

# Sichtweite der detaillierten Bäume (Einstellungen → Grafik)
func set_tree_dist(d: float) -> void:
	for c in get_children():
		if c is MultiMeshInstance3D and String(c.name).begins_with("Baeume_"):
			if String(c.name).ends_with("_nah"):
				c.visibility_range_end = d
			elif String(c.name).ends_with("_fern"):
				c.visibility_range_begin = d
const FAR_OF := {"buche": "oak", "eiche": "oak", "ahorn": "oak", "fichte": "fir"}

# ---------- Detaillierte Bäume (nah) ----------
# Stamm mit Wurzelansatz und Rinde (Längsrillen), sichtbare Äste, Krone aus vielen Laubklumpen
func _hd_trunk(st: SurfaceTool, h: float, r0: float, c: Color, rng: RandomNumberGenerator, rough: float, spots := false, lean := Vector3.ZERO) -> void:
	var n := 10
	var rings := 6
	for r in rings:
		var u0 := float(r) / rings
		var u1 := float(r + 1) / rings
		for i in n:
			var a0 := i * TAU / n
			var a1 := (i + 1) * TAU / n
			var pts := []
			for uv in [[u0, a0], [u0, a1], [u1, a1], [u1, a0]]:
				var u: float = uv[0]
				var a: float = uv[1]
				var rad := r0 * lerpf(1.0, 0.42, u)
				if u == 0.0:
					rad *= 1.55 + 0.45 * maxf(0.0, sin(a * 5.0 + 0.7))   # Wurzelanläufe
				elif u < 0.2:
					rad *= 1.12
				rad *= 1.0 + rough * 0.08 * sin(a * n * 0.5 * 2.0)   # Rindenrillen
				pts.append(Vector3(cos(a) * rad, u * h, sin(a) * rad) + lean * u * u * h)
			var shade := (0.8 if i % 2 == 0 else 1.0) if rough > 0.0 else 1.0
			var col := c * shade * (0.75 + u0 * 0.35) * rng.randf_range(0.93, 1.07)
			if spots and u0 > 0.15 and rng.randf() < 0.3:
				col = Color(0.12, 0.11, 0.1)
			col.a = 1.0
			var cy := Vector3(0, (u0 + u1) * 0.5 * h, 0) + lean * ((u0 + u1) * 0.5) * ((u0 + u1) * 0.5) * h
			var t := Transform3D(Basis(), cy)
			_tri(st, t, pts[0] - cy, pts[3] - cy, pts[2] - cy, col, col, col)
			_tri(st, t, pts[0] - cy, pts[2] - cy, pts[1] - cy, col, col, col)

func _hd_branch(st: SurfaceTool, from: Vector3, to: Vector3, r: float, c: Color) -> void:
	var d := to - from
	var up := d.normalized()
	var side := up.cross(Vector3(0.3, 0, 1).normalized()).normalized()
	var fwd := up.cross(side).normalized()
	var n := 6
	for i in n:
		var a0 := i * TAU / n
		var a1 := (i + 1) * TAU / n
		var A := from + (side * cos(a0) + fwd * sin(a0)) * r
		var B := from + (side * cos(a1) + fwd * sin(a1)) * r
		var C := to + (side * cos(a1) + fwd * sin(a1)) * r * 0.45
		var D := to + (side * cos(a0) + fwd * sin(a0)) * r * 0.45
		var col := c * (0.85 if i % 2 == 0 else 1.0)
		col.a = 1.0
		var m := (from + to) * 0.5
		var t := Transform3D(Basis(), m)
		_tri(st, t, A - m, D - m, C - m, col, col, col)
		_tri(st, t, A - m, C - m, B - m, col, col, col)

# Laubklumpen: Ikosaeder mit leicht verbeulten Ecken (wirkt weicher, buschiger)
func _clump(st: SurfaceTool, p: Vector3, size: Vector3, c: Color, rng: RandomNumberGenerator) -> void:
	var bas := Basis.from_euler(Vector3(rng.randf() * 0.6, rng.randf() * TAU, rng.randf() * 0.4)).scaled(size)
	_add_ico(st, Transform3D(bas, p), c.lightened(rng.randf_range(-0.05, 0.06)))

func _tree_mesh_hd(sp: String, vi: int) -> ArrayMesh:
	if sp == "dead":
		return _tree_mesh(sp, vi)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sp) + vi * 131
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match sp:
		"buche":
			# glatter, silbergrauer Stamm, hohe ovale Krone, frisches Grün
			var bark := Color("8f8b80")
			var h := 3.0 + rng.randf() * 0.6
			_hd_trunk(st, h, 0.24, bark, rng, 0.0)
			var leaf: Color = [Color("5f9638"), Color("6fa23c"), Color("58902f"), Color("c0812c")][vi % 4]
			_crown(st, rng, bark, leaf, h, 1.6, 2.4, 5, 13, 0.75, 0.62)
		"eiche":
			# dunkle, stark gefurchte Rinde, kurzer dicker Stamm, breite ausladende Krone
			var bark := Color("5e4632")
			var h := 2.2 + rng.randf() * 0.4
			_hd_trunk(st, h, 0.32, bark, rng, 1.0)
			var leaf: Color = [Color("4c7a2e"), Color("557f30"), Color("466f2b"), Color("a8752a")][vi % 4]
			_crown(st, rng, bark, leaf, h, 2.3, 1.7, 6, 15, 0.85, 0.32)
		"ahorn":
			# grau-brauner Stamm, runde dichte Krone; manche Ahorne schon herbstlich rot
			var bark := Color("6e6354")
			var h := 2.6 + rng.randf() * 0.5
			_hd_trunk(st, h, 0.26, bark, rng, 0.5)
			var leaf: Color = [Color("5a8c34"), Color("66953a"), Color("e08a2a"), Color("c4452a")][vi % 4]
			_crown(st, rng, bark, leaf, h, 1.9, 2.0, 5, 14, 0.8, 0.5)
		"birch":
			var h := 4.0 + rng.randf() * 0.6
			_hd_trunk(st, h, 0.15, Color("efece4"), rng, 0.0, true, Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05)))
			var leaf: Color = [Color("9cbf4a"), Color("a9c650"), Color("d8c050")][vi % 3]
			_crown(st, rng, Color("d9d5cc"), leaf, h * 0.7, 1.1, 2.4, 4, 11, 0.55, 0.8)
		"fichte":
			# schlanker Stamm, 9 hängende Astetagen mit gezackten Rändern, dunkles Grün
			var h := 5.6 + rng.randf() * 1.2
			_hd_trunk(st, h, 0.2, Color("5a4434"), rng, 0.6)
			var c: Color = [Color("2f5c36"), Color("36643c"), Color("2b5432")][vi % 3]
			var tiers := 9
			for k in tiers:
				var u := float(k) / (tiers - 1)
				var y := 1.2 + u * (h - 1.0)
				var rad := lerpf(1.7, 0.25, u) * rng.randf_range(0.92, 1.08)
				_tier(st, y, rad, 0.75 - u * 0.25, c * lerpf(0.85, 1.12, u), rng, 11)
			_tier(st, h + 0.55, 0.18, 0.7, c * 1.15, rng, 6)
		"pine":
			# Kiefer: hoher, rötlicher Stamm, schirmförmige Krone oben
			var h := 4.6 + rng.randf() * 0.8
			_hd_trunk(st, h, 0.2, Color("806250"), rng, 0.7)
			var c: Color = [Color("3f6b34"), Color("4a7838")][vi % 2]
			for k in 4:
				var a := k * TAU / 4.0 + rng.randf() * 0.6
				_hd_branch(st, Vector3(0, h * 0.75, 0), Vector3(cos(a) * 1.1, h + 0.2, sin(a) * 1.1), 0.07, Color("6e5544"))
				_clump(st, Vector3(cos(a) * 1.2, h + 0.35, sin(a) * 1.2), Vector3(0.75, 0.38, 0.75), c, rng)
			_clump(st, Vector3(0, h + 0.6, 0), Vector3(0.9, 0.45, 0.9), c * 1.05, rng)
	return st.commit()

# Krone für Laubbäume: Hauptäste vom Stamm zu den Laubklumpen, darum viele kleinere Klumpen
func _crown(st: SurfaceTool, rng: RandomNumberGenerator, bark: Color, leaf: Color, h: float, spread: float, tall: float, branches: int, clumps: int, csize: float, up: float) -> void:
	var tips: Array = []
	for k in branches:
		var a := k * TAU / branches + rng.randf() * 0.7
		var start := Vector3(0, h * rng.randf_range(0.6, 0.95), 0)
		var tip := Vector3(cos(a) * spread * rng.randf_range(0.55, 0.85), h + tall * rng.randf_range(0.25, 0.6) * (0.6 + up), sin(a) * spread * rng.randf_range(0.55, 0.85))
		_hd_branch(st, start, tip, 0.09, bark)
		tips.append(tip)
	var center := Vector3(0, h + tall * 0.5, 0)
	for i in clumps:
		var p: Vector3
		if i < tips.size():
			p = tips[i] + Vector3(0, 0.25, 0)
		else:
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * spread * 0.75
			p = center + Vector3(cos(a) * r, rng.randf_range(-0.45, 0.55) * tall, sin(a) * r)
		var sz := csize * rng.randf_range(0.75, 1.15)
		var shade := lerpf(0.85, 1.12, clampf((p.y - h) / maxf(tall, 0.1), 0.0, 1.0))   # oben heller
		_clump(st, p, Vector3(sz, sz * 0.82, sz), leaf * shade, rng)

# eine hängende Fichten-Etage: Kegel mit gezacktem, nach unten hängendem Rand
func _tier(st: SurfaceTool, y: float, rad: float, hgt: float, c: Color, rng: RandomNumberGenerator, n: int) -> void:
	var top := Vector3(0, y + hgt, 0)
	var rim: Array = []
	for i in n:
		var a := i * TAU / n + rng.randf() * 0.1
		var rr := rad * (1.0 if i % 2 == 0 else 0.72)
		var dy := -0.12 if i % 2 == 0 else 0.05
		rim.append(Vector3(cos(a) * rr, y + dy, sin(a) * rr))
	for i in n:
		var p0: Vector3 = rim[i]
		var p1: Vector3 = rim[(i + 1) % n]
		var tf := Transform3D(Basis(), Vector3(0, y, 0))
		_tri(st, tf, p0 - Vector3(0, y, 0), p1 - Vector3(0, y, 0), top - Vector3(0, y, 0), c * 0.8, c * 0.8, c * 1.1)
		_tri(st, tf, p1 - Vector3(0, y, 0), p0 - Vector3(0, y, 0), Vector3(0, 0.05, 0), c * 0.45, c * 0.45, c * 0.5)

const TREE_VARIANTS := {"oak": 10, "birch": 4, "fir": 4, "pine": 4, "dead": 2, "buche": 8, "eiche": 8, "ahorn": 8, "fichte": 6}
const LEAF_COLS := [Color("3f6b34"), Color("557a35"), Color("6f8a2e"), Color("c9822e"), Color("b4532a")]
const FIR_COLS := [Color("4f8a58"), Color("579460"), Color("477f50")]   # etwas heller als im Browser, wegen anderer Beleuchtung
const BIRCH_COLS := [Color("9cbf4a"), Color("d8c050"), Color("b8c84a")]

# Ein Baum-Modell (eine Fläche mit Vertexfarben, kantig schattiert)
func _tree_mesh(sp: String, vi: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(sp) + vi * 101
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk_col := Color("f2efe6") if sp == "birch" else (Color("7a7064") if sp == "dead" else Color("7a5a3a"))
	var tsc: Vector3 = {"birch": Vector3(0.65, 2.0, 0.65), "fir": Vector3(1, 1.3, 1), "dead": Vector3(0.9, 1.9, 0.9)}.get(sp, Vector3(1.1, 1.15, 1.1))
	_add_trunk(st, Transform3D(Basis().scaled(tsc), Vector3.ZERO), trunk_col, sp == "birch", rng)
	match sp:
		"fir":
			var c: Color = FIR_COLS[vi % 3]
			for k in 6:
				var u := k / 5.0
				var r := 1.0 - u * 0.72
				_add_cone(st, Transform3D(Basis(Vector3.UP, k * 0.9).scaled(Vector3(r, 1.25 - u * 0.3, r)), Vector3(0, 1.5 + u * 3.2, 0)), c * rng.randf_range(0.92, 1.08))
		"pine":
			var c: Color = LEAF_COLS[vi % 2]
			for k in 4:
				var u := k / 3.0
				var r := 1.15 - u * 0.55
				_add_cone(st, Transform3D(Basis(Vector3.UP, k * 0.7).scaled(Vector3(r, 1.05, r)), Vector3(0, 1.6 + u * 1.9, 0)), c * rng.randf_range(0.92, 1.08))
		"oak", "birch":
			var c: Color = BIRCH_COLS[vi % 3] if sp == "birch" else LEAF_COLS[vi % 5]
			for k in 4:
				var a := k / 4.0 * TAU + rng.randf() * 1.2
				var rr := 0.0 if k == 0 else 0.45 + rng.randf() * 0.35
				var p: Vector3
				var sz: float
				if sp == "birch":
					p = Vector3(cos(a) * rr * 0.6, 2.4 + k * 0.42, sin(a) * rr * 0.6)
					sz = 0.55 + rng.randf() * 0.2
				else:
					p = Vector3(cos(a) * rr, 2.0 + (0.55 if k == 0 else rng.randf() * 0.6), sin(a) * rr)
					sz = 1.0 if k == 0 else 0.7 + rng.randf() * 0.25
				var bas := Basis.from_euler(Vector3(rng.randf() * 0.5, rng.randf() * 6.0, 0)).scaled(Vector3(sz, sz * (1.35 if sp == "birch" else 0.9), sz))
				var cc := c.lightened(rng.randf_range(-0.04, 0.04))
				_add_ico(st, Transform3D(bas, p), cc)
		"dead":
			for k in 3:
				var bas := Basis.from_euler(Vector3(0.9 - k * 0.15, k * 2.1, 0), EULER_ORDER_YXZ).scaled(Vector3(1, 1 - k * 0.2, 1))
				_add_branch(st, Transform3D(bas, Vector3(0, 1.3 + k * 0.45, 0)))
	return st.commit()

# Farbverlauf: unten dunkler, oben heller (wie gradGeo im Browser)
func _grad(c: Color, y01: float, lo: float, hi: float) -> Color:
	var f := lerpf(lo, hi, clampf(y01, 0.0, 1.0))
	return Color(c.r * f, c.g * f, c.b * f)

func _tri(st: SurfaceTool, t: Transform3D, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	# eigene Vertices je Dreieck -> kantige Low-Poly-Schattierung; Normale zeigt immer nach außen
	var A := t * a
	var B := t * b
	var C := t * c
	var n := (B - A).cross(C - A).normalized()
	if n.dot((A + B + C) / 3.0 - t.origin) < 0.0:
		n = -n
		var tmp := B
		B = C
		C = tmp
		var tc := cb
		cb = cc
		cc = tc
	st.set_normal(n)
	st.set_color(ca); st.add_vertex(A)
	st.set_color(cc); st.add_vertex(C)
	st.set_color(cb); st.add_vertex(B)

func _add_cone(st: SurfaceTool, t: Transform3D, c: Color) -> void:
	var n := 7
	var top := Vector3(0, 0.7, 0)
	for i in n:
		var a0 := i * TAU / n
		var a1 := (i + 1) * TAU / n
		var p0 := Vector3(cos(a0), -0.7, sin(a0))
		var p1 := Vector3(cos(a1), -0.7, sin(a1))
		_tri(st, t, p0, p1, top, _grad(c, 0, 0.55, 1.12), _grad(c, 0, 0.55, 1.12), _grad(c, 1, 0.55, 1.12))
		_tri(st, t, p1, p0, Vector3(0, -0.7, 0), c * 0.5, c * 0.5, c * 0.5)

const _ICO_V := [Vector3(-1, 1.618, 0), Vector3(1, 1.618, 0), Vector3(-1, -1.618, 0), Vector3(1, -1.618, 0),
	Vector3(0, -1, 1.618), Vector3(0, 1, 1.618), Vector3(0, -1, -1.618), Vector3(0, 1, -1.618),
	Vector3(1.618, 0, -1), Vector3(1.618, 0, 1), Vector3(-1.618, 0, -1), Vector3(-1.618, 0, 1)]
const _ICO_F := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
	[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]

func _add_ico(st: SurfaceTool, t: Transform3D, c: Color) -> void:
	for f in _ICO_F:
		var v: Array = []
		var cols: Array = []
		for idx in f:
			var p: Vector3 = _ICO_V[idx].normalized()
			v.append(p)
			cols.append(_grad(c, p.y * 0.5 + 0.5, 0.6, 1.15))
		_tri(st, t, v[0], v[2], v[1], cols[0], cols[2], cols[1])

func _add_trunk(st: SurfaceTool, t: Transform3D, c: Color, spots: bool, rng: RandomNumberGenerator) -> void:
	var n := 7
	var rings := [[0.0, 0.2], [0.43, 0.173], [0.87, 0.147], [1.3, 0.12]]
	for r in 3:
		var y0: float = rings[r][0]
		var y1: float = rings[r + 1][0]
		for i in n:
			var a0 := i * TAU / n
			var a1 := (i + 1) * TAU / n
			var f0 := 1.5 + 0.35 * sin(a0 * 3.0) if r == 0 else 1.0
			var f1 := 1.5 + 0.35 * sin(a1 * 3.0) if r == 0 else 1.0
			var r0: float = rings[r][1]
			var r1: float = rings[r + 1][1]
			var A := Vector3(cos(a0) * r0 * f0, y0, sin(a0) * r0 * f0)
			var B := Vector3(cos(a1) * r0 * f1, y0, sin(a1) * r0 * f1)
			var C := Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			var D := Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var g := 0.75 + (y0 + y1) * 0.1
			var col := c * g
			if spots and y0 > 0.2 and rng.randf() < 0.28:
				col = c * 0.12
			col.a = 1.0
			_tri(st, t, A, D, C, col, col, col)
			_tri(st, t, A, C, B, col, col, col)

func _add_branch(st: SurfaceTool, t: Transform3D) -> void:
	var c := Color("6a6258")
	var n := 5
	for i in n:
		var a0 := i * TAU / n
		var a1 := (i + 1) * TAU / n
		var A := Vector3(cos(a0) * 0.07, 0, sin(a0) * 0.07)
		var B := Vector3(cos(a1) * 0.07, 0, sin(a1) * 0.07)
		var C := Vector3(cos(a1) * 0.03, 1.1, sin(a1) * 0.03)
		var D := Vector3(cos(a0) * 0.03, 1.1, sin(a0) * 0.03)
		_tri(st, t, A, D, C, c, c, c)
		_tri(st, t, A, C, B, c, c, c)

# Uferpflanzen (Kingman, 02.12.): Schilf und Rohrkolben in Büscheln am Ufer, Seerosen im flachen Wasser
func _build_shore() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	# Schilfbüschel: 7 schmale, hohe Halme
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	for k in 7:
		var a := k * TAU / 7.0 + 0.3
		var base := Vector3(cos(a), 0, sin(a)) * 0.07 * (1 + k % 3)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.022
		var h := 0.8 + 0.14 * (k % 4)
		var lean := Vector3(cos(a), 0, sin(a)) * 0.1
		st.add_vertex(base - side); st.add_vertex(base + side); st.add_vertex(base + lean * 0.5 + Vector3(0, h * 0.55, 0) + side * 0.7)
		st.add_vertex(base - side); st.add_vertex(base + lean * 0.5 + Vector3(0, h * 0.55, 0) + side * 0.7); st.add_vertex(base + lean * 0.5 + Vector3(0, h * 0.55, 0) - side * 0.7)
		st.add_vertex(base + lean * 0.5 + Vector3(0, h * 0.55, 0) - side * 0.7); st.add_vertex(base + lean * 0.5 + Vector3(0, h * 0.55, 0) + side * 0.7); st.add_vertex(base + lean + Vector3(0, h, 0))
	var reed := st.commit()
	# Rohrkolben: drei braune Kolben auf Stielhöhe
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 3:
		var a := k * TAU / 3.0 + 1.0
		var c := Vector3(cos(a) * 0.12, 0.78 + 0.1 * k, sin(a) * 0.12)
		for q in 4:   # schlanke Raute um die Hochachse
			var a0 := q * TAU / 4.0
			var a1 := (q + 1) * TAU / 4.0
			var p0 := c + Vector3(cos(a0) * 0.032, 0, sin(a0) * 0.032)
			var p1 := c + Vector3(cos(a1) * 0.032, 0, sin(a1) * 0.032)
			st2.set_normal(Vector3(cos(a0 + 0.78), 0.2, sin(a0 + 0.78)))
			st2.add_vertex(p0); st2.add_vertex(p1); st2.add_vertex(c + Vector3(0, 0.13, 0))
			st2.add_vertex(p1); st2.add_vertex(p0); st2.add_vertex(c - Vector3(0, 0.13, 0))
	var heads := st2.commit()
	var gsh: Shader = load("res://shaders/grass.gdshader")
	var rm := ShaderMaterial.new(); rm.shader = gsh
	var hm := ShaderMaterial.new(); hm.shader = gsh
	for m in [rm, hm]:
		m.set_shader_parameter("fade_near", 90000.0)   # Schilf blendet nicht mit der Wiese aus
		m.set_shader_parameter("fade_far", 99000.0)
		m.set_shader_parameter("strength", 0.06)
	hm.set_shader_parameter("gradient", false)
	reed.surface_set_material(0, rm)
	heads.surface_set_material(0, hm)
	# Seerosenblatt (flache Scheibe mit Kerbe) und Blüte
	var st3 := SurfaceTool.new()
	st3.begin(Mesh.PRIMITIVE_TRIANGLES)
	st3.set_normal(Vector3.UP)
	for q in 9:   # 9 von 10 Segmenten → Kerbe
		var a0 := q * TAU / 10.0
		var a1 := (q + 1) * TAU / 10.0
		st3.add_vertex(Vector3.ZERO); st3.add_vertex(Vector3(cos(a1), 0, sin(a1)) * 0.34); st3.add_vertex(Vector3(cos(a0), 0, sin(a0)) * 0.34)
		st3.add_vertex(Vector3.ZERO); st3.add_vertex(Vector3(cos(a0), 0, sin(a0)) * 0.34); st3.add_vertex(Vector3(cos(a1), 0, sin(a1)) * 0.34)   # von beiden Seiten sichtbar
	var pad := st3.commit()
	var fl := SphereMesh.new(); fl.radius = 0.07; fl.height = 0.09; fl.radial_segments = 6; fl.rings = 3
	var fsh: Shader = load("res://shaders/fogged.gdshader")
	var pm := ShaderMaterial.new(); pm.shader = fsh; pm.set_shader_parameter("use_instance_color", true)
	pad.surface_set_material(0, pm)
	fl.material = pm
	var reeds: Array = []      # [Transform3D, Color]
	var cat: Array = []
	var pads: Array = []
	var blooms: Array = []
	var half := SIZE * 0.5 - 3.0
	for k in 110000:
		var x0 := rng.randf_range(-half, half)
		var z0 := rng.randf_range(-half, half)
		var h0 := height(x0, z0)
		if h0 > WATER_Y + 0.22 or h0 < WATER_Y - 0.85:
			continue
		var patch := detail.get_noise_2d(x0 * 1.6 + 700.0, z0 * 1.6 - 300.0)   # nur stellenweise, nicht das ganze Ufer
		var is_reed: bool = h0 > WATER_Y - 0.3
		if is_reed and (patch < 0.08 or mountain(x0, z0) > 1.0):
			continue
		if not is_reed and (patch > -0.16 or rng.randf() > 0.3 or absf(x0 - river_x(z0)) < 7.0):
			continue   # Seerosen: ruhiges, flaches Wasser abseits des Flusses
		for j in (rng.randi_range(4, 7) if is_reed else rng.randi_range(3, 5)):   # in Büscheln bzw. Teppichen
			var x := x0 + (rng.randf_range(-1.1, 1.1) if j > 0 else 0.0) * (1.0 if is_reed else 1.4)
			var z := z0 + (rng.randf_range(-1.1, 1.1) if j > 0 else 0.0) * (1.0 if is_reed else 1.4)
			var h := height(x, z)
			if is_reed:
				if h > WATER_Y + 0.25 or h < WATER_Y - 0.4:
					continue
				var sc := rng.randf_range(0.85, 1.45)
				var tr := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.3), sc)), Vector3(x, maxf(h, WATER_Y - 0.3) - 0.03, z))
				reeds.append([tr, Color.from_hsv(0.2 + rng.randf() * 0.05, 0.5, 0.5 + rng.randf() * 0.14).srgb_to_linear()])
				if rng.randf() < 0.4:
					cat.append([tr, Color(0.33, 0.2, 0.1).srgb_to_linear()])
			else:
				if h > WATER_Y - 0.25:
					continue
				var ps := rng.randf_range(0.7, 1.35)
				pads.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(ps, 1, ps)), Vector3(x, WATER_Y + PAD_Y, z)), Color.from_hsv(0.3 + rng.randf() * 0.04, 0.6, 0.42 + rng.randf() * 0.1).srgb_to_linear()])
				if rng.randf() < 0.3:
					blooms.append([Transform3D(Basis(), Vector3(x, WATER_Y + PAD_Y + 0.04, z)), (Color(1, 1, 1) if rng.randf() < 0.6 else Color(0.98, 0.72, 0.8)).srgb_to_linear()])
	for set in [[reed, reeds, "Schilf"], [heads, cat, "Rohrkolben"], [pad, pads, "Seerosen"], [fl, blooms, "Seerosenblueten"]]:
		var list: Array = set[1]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = set[0]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i][0])
			mm.set_instance_color(i, list[i][1])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.name = set[2]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	print("Ufer: ", reeds.size(), " Schilf, ", cat.size(), " Rohrkolben, ", pads.size(), " Seerosen")

# Steinvorkommen (Kingman, 02.12.): Felsgruppen aus mehreren kantigen Blöcken mit Geröll am Fuß statt einzelner
# glatter Brocken. Jede Gruppe reicht für ROCK_HITS Schläge; beim Abbau verschwindet Block für Block,
# am Ende bleibt nur das Geröll liegen.
const ROCK_HITS := 100
const PAD_Y := 0.1   # Seerosen liegen knapp über den Wellen
func _rock_mesh() -> ArrayMesh:
	var sp := SphereMesh.new()
	sp.radius = 0.6
	sp.height = 1.1
	sp.radial_segments = 7
	sp.rings = 3
	var arr := sp.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var rng := RandomNumberGenerator.new()
	for i in v.size():
		var q := v[i]
		rng.seed = hash(Vector3i(int(round(q.x * 50.0)), int(round(q.y * 50.0)), int(round(q.z * 50.0))))   # gleiche Ecke → gleicher Versatz (keine Risse)
		q.x *= rng.randf_range(0.72, 1.25)
		q.z *= rng.randf_range(0.72, 1.25)
		q.y = clampf(q.y * rng.randf_range(0.85, 1.3), -0.34, 0.4 + rng.randf() * 0.08)   # oben und unten abgeflacht → Blockform
		v[i] = q + Vector3(0, 0.3, 0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in idx:
		st.add_vertex(v[i])   # ohne gemeinsame Ecken: jede Fläche bekommt ihre eigene Richtung → kantig
	st.generate_normals()
	return st.commit()

func _build_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var rock := _rock_mesh()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/fogged.gdshader")
	mat.set_shader_parameter("use_instance_color", true)
	mat.set_shader_parameter("rocky", true)
	rock.surface_set_material(0, mat)
	var half := SIZE * 0.5 - 6.0
	var n := 0
	# Steinfelder wie bei „Die Siedler“ (Kingman, 02.12.): die Felsgruppen stehen gebündelt in wenigen Feldern
	# statt überall verstreut. Zwei Felder liegen sicher in Reichweite des Startplatzes.
	var fields: Array = []   # Vector2 Mittelpunkte
	var ok_spot := func(x: float, z: float) -> bool:
		return absf(x) < half and absf(z) < half and height(x, z) > WATER_Y + 0.8 and Vector2(x, z).length() > 24.0 and absf(x - river_x(z)) > 9.0
	var a0 := rng.randf() * TAU
	for want in 2:
		for tries in 60:
			var a := a0 + want * PI + rng.randf_range(-0.9, 0.9)
			var d := rng.randf_range(30.0, 52.0)
			var fx := cos(a) * d
			var fz := sin(a) * d
			if ok_spot.call(fx, fz) and mountain(fx, fz) < 1.0:
				fields.append(Vector2(fx, fz))
				break
	var cell := 72.0
	var gx := -half
	while gx < half:
		var gz := -half
		while gz < half:
			if rng.randf() < 0.8:
				for tries in 12:
					var fx := gx + rng.randf_range(8.0, cell - 8.0)
					var fz := gz + rng.randf_range(8.0, cell - 8.0)
					if not ok_spot.call(fx, fz):
						continue
					var far := true
					for f: Vector2 in fields:
						if f.distance_to(Vector2(fx, fz)) < 40.0:
							far = false
					if far:
						fields.append(Vector2(fx, fz))
						break
			gz += cell
		gx += cell
	var spots: Array = []   # Vector2: Mittelpunkte der einzelnen Felsgruppen
	for f: Vector2 in fields:
		var cnt := rng.randi_range(5, 9)
		var mine: Array = []
		for tries in 80:
			if mine.size() >= cnt:
				break
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * (1.6 + sqrt(float(cnt)) * 1.45)
			var q: Vector2 = f + Vector2(cos(a), sin(a)) * d
			if height(q.x, q.y) < WATER_Y + 0.5:
				continue
			var free := true
			for o: Vector2 in mine:
				if o.distance_to(q) < 2.5:
					free = false
			if free:
				mine.append(q)
		spots.append_array(mine)
	for sp: Vector2 in spots:
		var x: float = sp.x
		var z: float = sp.y
		var s := rng.randf_range(0.8, 1.25)
		var tone := rng.randf_range(0.56, 0.66)
		var warm := rng.randf_range(-0.02, 0.03)
		var parts: Array = []
		var nb := rng.randi_range(4, 7)
		for j in nb:
			var off := Vector3.ZERO
			var bs := s * rng.randf_range(1.05, 1.3)
			if j > 0:
				var a := rng.randf() * TAU
				off = Vector3(cos(a), 0, sin(a)) * s * rng.randf_range(0.55, 1.05)
				bs = s * rng.randf_range(0.45, 0.85)
			var bx := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized(), rng.randf_range(-0.22, 0.22))
			bx = bx.scaled(Vector3(bs, bs * rng.randf_range(0.75, 1.25), bs))
			var px := x + off.x
			var pz := z + off.z
			var c := tone + rng.randf_range(-0.05, 0.06)
			parts.append({"i": n, "t": Transform3D(bx, Vector3(px, height(px, pz) - 0.08 * bs, pz)), "c": Color(c + warm, c, c - warm * 0.6).srgb_to_linear()})
			n += 1
		var rubble: Array = []
		for j in rng.randi_range(9, 13):
			var a := rng.randf() * TAU
			var d := s * rng.randf_range(0.2, 1.7)
			var px := x + cos(a) * d
			var pz := z + sin(a) * d
			var ps := rng.randf_range(0.2, 0.42)
			var c := tone + rng.randf_range(0.0, 0.1)
			rubble.append({"i": n, "t": Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(ps, ps * 0.7, ps)), Vector3(px, height(px, pz) - 0.05, pz)), "c": Color(c + warm, c, c - warm * 0.6).srgb_to_linear()})
			n += 1
		rocks.append({"pos": Vector3(x, height(x, z), z), "r": s * 1.35, "i": rocks.size(), "left": ROCK_HITS, "max": ROCK_HITS, "parts": parts, "rubble": rubble})
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = rock
	mm.instance_count = n
	rock_mm = mm
	for k in rocks:
		for q in k.parts + k.rubble:
			mm.set_instance_color(q.i, q.c)
		_rock_show(k)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.name = "Felsen"
	add_child(mmi)

# Zeigt ein Vorkommen passend zum Rest: Block 0 (der große in der Mitte) geht zuletzt, die äußeren zuerst.
func _rock_show(k: Dictionary) -> void:
	var gone: bool = k.get("gone", false)
	var np: int = k.parts.size()
	var stage: float = clampf(float(k.left) / float(k.max), 0.0, 1.0) * np
	for j in np:
		var q: Dictionary = k.parts[j]
		var f := 1.0
		if gone or j >= ceili(stage):
			f = 0.0001
		elif j == int(stage):
			f = 0.4 + 0.6 * (stage - int(stage))
		rock_mm.set_instance_transform(q.i, Transform3D(q.t.basis.scaled(Vector3.ONE * f), q.t.origin))
	for q in k.rubble:
		rock_mm.set_instance_transform(q.i, Transform3D(q.t.basis.scaled(Vector3.ONE * (0.0001 if gone else 1.0)), q.t.origin))

# Vorkommen ganz entfernen (Bauplatz) – auch das Geröll
func _rock_remove(k: Dictionary) -> void:
	k.left = 0
	k.gone = true
	_rock_show(k)

## --- Rohstoffe für die Wirtschaft ---
func nearest_tree(p: Vector3, r: float, alive := true):
	var best = null
	var bd := r
	for t in trees:
		if t.alive != alive or t.get("blocked", false) or (alive and t.get("young", false)):
			continue
		var d := Vector2(t.pos.x - p.x, t.pos.z - p.z).length()
		if d < bd:
			bd = d
			best = t
	return best

# Baum in beiden Detailstufen (nah/fern) gleich setzen
func _tree_set(t: Dictionary, xf: Transform3D) -> void:
	t.mm.set_instance_transform(t.i, xf)
	if t.get("mm2") != null:
		t.mm2.set_instance_transform(t.i, xf)

func fell_tree(t: Dictionary, from = null, instant := false) -> void:
	t.alive = false
	t.erase("young")
	if t.has("tw") and is_instance_valid(t.tw):
		t.tw.kill()   # Wachsen abbrechen – sonst setzt die laufende Animation den Baum wieder hin
	t.erase("tw")
	_show_stump(t, true)
	if instant:
		_tree_set(t, Transform3D(Basis().scaled(Vector3.ONE * 0.001), t.pos))
		return
	# Baum kippt vom Holzfäller weg um (wie im Browser) und verschwindet dann
	var away := Vector3(0, 0, 1)
	if from is Vector3:
		away = (t.pos - from)
		away.y = 0
		away = away.normalized() if away.length() > 0.01 else Vector3(0, 0, 1)
	var axis := Vector3.UP.cross(away).normalized()
	var base: Basis = t.t.basis
	var tw := create_tween()
	tw.tween_method(func(k: float):
		var ang := k * k * 1.5
		_tree_set(t, Transform3D(Basis(axis, ang) * base, t.pos)), 0.0, 1.0, 1.6)
	tw.tween_interval(0.6)
	tw.tween_method(func(k: float):
		_tree_set(t, Transform3D((Basis(axis, 1.5) * base).scaled(Vector3.ONE * maxf(1.0 - k, 0.001)), t.pos)), 0.0, 1.0, 0.5)

func plant_tree(t: Dictionary, grow := -1.0) -> void:
	if t.get("blocked", false):
		return   # hier steht inzwischen ein Gebäude
	t.alive = true
	_show_stump(t, false)
	var dur: float = grow if grow >= 0.0 else (GROW_NEW if t.get("new", false) else 20.0)
	if dur <= 0.0:
		_tree_set(t, t.t)
		return
	t.young = true   # Setzling – Holzfäller warten, bis er ausgewachsen ist
	var tw := create_tween()
	t.tw = tw
	tw.tween_method(func(k): _tree_set(t, Transform3D(t.t.basis.scaled(Vector3.ONE * maxf(k, 0.001)), t.pos)), 0.05, 1.0, dur)
	tw.tween_callback(func(): t.erase("young"))

# ---------- Baumstümpfe ----------
var stump_mm: MultiMesh
var _stump_next := 0

func _build_stumps() -> void:
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 0.26
	cm.height = 0.3
	cm.radial_segments = 7
	cm.rings = 0
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.54, 0.42, 0.28)
	mat.roughness = 1.0
	cm.material = mat
	stump_mm = MultiMesh.new()
	stump_mm.transform_format = MultiMesh.TRANSFORM_3D
	stump_mm.mesh = cm
	stump_mm.instance_count = 2000
	for i in 2000:
		stump_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = stump_mm
	mi.name = "Stuempfe"
	add_child(mi)

func _show_stump(t: Dictionary, on: bool) -> void:
	if not stump_mm:
		return
	if on:
		if not t.has("stump"):
			t.stump = _stump_next % 2000
			_stump_next += 1
		var s: float = t.t.basis.get_scale().x
		stump_mm.set_instance_transform(t.stump, Transform3D(Basis(Vector3.UP, t.pos.x).scaled(Vector3.ONE * s), t.pos + Vector3(0, 0.15 * s, 0)))
	elif t.has("stump"):
		stump_mm.set_instance_transform(t.stump, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3(0, -50, 0)))
		t.erase("stump")

# Baumstümpfe unter einem neuen Gebäude entfernen (wie clearStumps im Browser)
func clear_stumps(p: Vector3, r: float) -> void:
	for t in trees:
		if t.alive and Vector2(t.pos.x - p.x, t.pos.z - p.z).length() < r:
			fell_tree(t, null, true)   # Bäume unter dem Bauplatz verschwinden (clearTrees)
		if Vector2(t.pos.x - p.x, t.pos.z - p.z).length() < r:
			t.blocked = true   # Förster pflanzt hier nicht wieder
		if t.has("stump") and Vector2(t.pos.x - p.x, t.pos.z - p.z).length() < r:
			_show_stump(t, false)
	clear_undergrowth(p, r)

# Felsen unter einem Bauplatz verschwinden wie die Bäume (Kingman, 02.12.: sonst liegen sie im Marktplatz oder im Hausgarten).
# Nur die Grundfläche – Felsen daneben bleiben für den Steinmetz.
func clear_rocks(p: Vector3, r: float) -> void:
	for k in rocks:
		if not k.get("gone", false) and Vector2(k.pos.x - p.x, k.pos.z - p.z).length() < r + 0.8:
			_rock_remove(k)

# Büsche und Farne unter einem Bauplatz ausblenden (sonst wachsen sie durch Plätze und Böden)
func clear_undergrowth(p: Vector3, r: float) -> void:
	for nm in ["Buesche", "Farne"]:
		var mi: MultiMeshInstance3D = get_node_or_null(nm)
		if mi == null:
			continue
		var mm: MultiMesh = mi.multimesh
		for i in mm.instance_count:
			var tr: Transform3D = mm.get_instance_transform(i)
			if Vector2(tr.origin.x - p.x, tr.origin.z - p.z).length() < r:
				mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.0001), tr.origin))

# ---------- Unterholz: Büsche & Farne (wie im Browser) ----------
func _build_undergrowth() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 77
	var bush: Array = []
	var fern: Array = []
	for t in trees:
		if rng.randf() > 0.55:
			continue
		for k in rng.randi_range(1, 2):
			var a := rng.randf() * TAU
			var r := rng.randf_range(1.2, 3.5)
			var x: float = t.pos.x + cos(a) * r
			var z: float = t.pos.z + sin(a) * r
			if not _free_spot(x, z):
				continue
			var sc := rng.randf_range(0.7, 1.3)
			var tr := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.8, 1.2), sc)), Vector3(x, height(x, z) - 0.05, z))
			if rng.randf() < 0.45:
				bush.append(tr)
			else:
				fern.append(tr)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/tree.gdshader")
	# Busch: Ikosaeder mit Farbverlauf
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_ico(st, Transform3D(Basis().scaled(Vector3.ONE * 0.55), Vector3(0, 0.35, 0)), Color("4a7a3a"))
	var bm := st.commit()
	bm.surface_set_material(0, mat)
	# Farn: 6 Wedel aus je 4 Dreiecken
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fc := Color("5f8f3e")
	for k in 6:
		var a := k / 6.0 * TAU
		var c := cos(a)
		var sn := sin(a)
		var w := 0.09
		var A := Vector3(-sn * w, 0.02, c * w)
		var B := Vector3(sn * w, 0.02, -c * w)
		var C := Vector3(c * 0.55, 0.38, sn * 0.55)
		var D := Vector3(c * 0.95, 0.12, sn * 0.95)
		for tri in [[A, B, C], [C, B, D]]:
			for v in tri:
				st2.set_normal(Vector3.UP)
				st2.set_color(fc * (1.05 if v.y > 0.2 else 0.55))
				st2.add_vertex(v)
	var fm := st2.commit()
	var fmat := ShaderMaterial.new()
	fmat.shader = mat.shader
	fmat.render_priority = 0
	fm.surface_set_material(0, fmat)
	for pair in [[bm, bush, "Buesche"], [fm, fern, "Farne"]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = pair[0]
		var list: Array = pair[1]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
			var tint := rng.randf_range(0.85, 1.15)
			mm.set_instance_color(i, Color(tint, tint * rng.randf_range(0.95, 1.05), tint))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.name = pair[2]
		add_child(mi)

func nearest_rock(p: Vector3, r: float):
	var best = null
	var bd := r
	for k in rocks:
		if k.left <= 0:
			continue
		var d := Vector2(k.pos.x - p.x, k.pos.z - p.z).length()
		if d < bd:
			bd = d
			best = k
	return best

func mine_rock(k: Dictionary) -> void:
	k.left = maxi(0, k.left - 1)
	_rock_show(k)

## --- Brücken ---
func walk_height(x: float, z: float) -> float:
	var h := height(x, z)
	for br in bridges:
		var p := Vector2(x, z)
		var a := Vector2(br.a.x, br.a.z)
		var b := Vector2(br.b.x, br.b.z)
		var t := clampf((p - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		if p.distance_to(a.lerp(b, t)) < 1.3:
			h = maxf(h, br.y + sin(t * PI) * 0.6)
	return h

# Sucht über Wasser die kürzeste Überquerung (in x- oder z-Richtung)
func bridge_span(p: Vector3):
	if height(p.x, p.z) > WATER_Y:
		return null
	var best = null
	for dir in [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(1, 0, 1).normalized(), Vector3(1, 0, -1).normalized()]:
		var ends := []
		for sgn in [-1.0, 1.0]:
			var found = null
			for i in 60:
				var q: Vector3 = p + dir * sgn * (i * 0.5)
				if height(q.x, q.z) > WATER_Y + 0.4:
					found = q
					break
			ends.append(found)
		if ends[0] == null or ends[1] == null:
			continue
		var L: float = ends[0].distance_to(ends[1])
		if L > 30.0:
			continue
		if best == null or L < best.len:
			var a: Vector3 = ends[0] - dir * 1.0
			var b: Vector3 = ends[1] + dir * 1.0
			best = {"a": a, "b": b, "len": L, "y": maxf(height(a.x, a.z), height(b.x, b.z)) + 0.2}
	return best

func bridge_mesh(span: Dictionary) -> Node3D:
	var g := Node3D.new()
	var a: Vector3 = span.a
	var b: Vector3 = span.b
	var L := Vector2(b.x - a.x, b.z - a.z).length()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.34, 0.2)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.32, 0.21, 0.12)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.62, 0.36, 0.28)
	var n := int(ceil(L / 0.5))
	for i in n:
		var t := (i + 0.5) / n
		var plank := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(2.2, 0.12, 0.45)
		plank.mesh = bx
		plank.material_override = wood if i % 2 == 0 else dark
		plank.position = Vector3(0, span.y + sin(t * PI) * 0.6, -L / 2 + t * L)
		plank.rotation.x = -cos(t * PI) * PI * 0.6 / L
		g.add_child(plank)
		if i % 4 == 0:
			for sx in [-1.05, 1.05]:
				var post := MeshInstance3D.new()
				var pb := BoxMesh.new()
				pb.size = Vector3(0.12, 0.8, 0.12)
				post.mesh = pb
				post.material_override = dark
				post.position = plank.position + Vector3(sx, 0.4, 0)
				g.add_child(post)
	for sx in [-1.05, 1.05]:
		var rail := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.1, 0.1, L)
		rail.mesh = rb
		rail.material_override = dark
		rail.position = Vector3(sx, span.y + 0.95, 0)
		g.add_child(rail)
	# Steinpfeiler im Wasser
	for t in [0.33, 0.66]:
		var pil := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.45
		c.bottom_radius = 0.6
		c.height = 4.0
		pil.mesh = c
		pil.material_override = stone
		pil.position = Vector3(0, span.y - 2.0, -L / 2 + t * L)
		g.add_child(pil)
	g.position = Vector3((a.x + b.x) / 2, 0, (a.z + b.z) / 2)
	g.rotation.y = atan2(b.x - a.x, b.z - a.z)
	return g

## --- Bodenschätze in den Bergen (der Rutengänger findet sie) ---
func _add_range(chain: Array) -> void:
	var idx: Array = []
	for c in chain:
		c.rg = ranges.size()
		idx.append(mountains.size())
		mountains.append(c)
	# Charakter dieses Zugs: reihum ein anderer Typ (Start je Karte verschieden), dazu etwas Streuung
	var ri := ranges.size()
	var rs := RandomNumberGenerator.new()
	rs.seed = world_seed * 31 + ri * 977 + 5
	var st: Dictionary
	if mtn_v >= 3:
		# nur der Grundriss wechselt – Höhe (11 m gedeckelt), Stufen (2,8 m, 70 % eben) und Grate wie bei den alten Bergen
		st = MTN_FORMS[(absi(world_seed) + ri) % MTN_FORMS.size()].duplicate()
		st.merge({"max": MOUNT_MAX, "step": TERRACE_STEP, "flat": 0.7, "ridge": 7.0, "rfreq": 2.2, "spike": 0.0})
		st.narrow *= rs.randf_range(0.92, 1.1)
	else:
		st = MTN_TYPES[(absi(world_seed) + ri) % MTN_TYPES.size()].duplicate()
		st.max *= rs.randf_range(0.9, 1.12)
		st.ridge *= rs.randf_range(0.8, 1.25)
	var dv: Vector2 = chain[-1].p - chain[0].p
	st.dir = dv.normalized() if dv.length() > 1.0 else Vector2(1, 0)
	range_style.append(st)
	ranges.append(idx)

# ---------- Vorkommen in Zonen (Kingman, 03.12.) ----------
# Jede Bergkuppe hat eine Hauptsorte (nur Kohle, nur Eisen oder nur Stein). Jeder Gebirgszug hat Kohle und Eisen.
# Gold liegt nur auf wenigen Kuppen – dort, wo es von allen Spielern am weitesten weg ist. Der Startberg bleibt
# gemischt (1 Stein, 2 Kohle, 2 Eisen, 1 Gold). „Rohstoffe knapp / normal / reich“ = 3 / 5 / 7 Vorkommen je Kuppe.
var zones := {}   # Kuppen-Index → "start" | "kohle" | "eisenerz" | "stein" | "gold"

# ---------- Startplätze der Gegner mit Berg in Reichweite (Kingman, 03.12.) ----------
# Bisher wurden die Gegner gesetzt, ohne auf Berge zu achten – mancher saß 120 m vom nächsten Berg entfernt.
# Jetzt: Plätze mit Bergfuß in höchstens ENEMY_REACH Metern werden bevorzugt; gibt es keinen, entsteht dort eine
# kleine eigene Kuppe. military.gd übernimmt diese Plätze (nur neue freie Spiele, dep_v 2).
const ENEMY_REACH := 50.0
var enemy_starts: Array = []   # Vector2

func _foot_dist(p: Vector2) -> float:
	var d := 1e9
	for m in mountains:
		d = minf(d, (m.p as Vector2).distance_to(p) - float(m.r))
	return d

func _enemy_spot_ok(p: Vector2) -> bool:
	var half := SIZE * 0.5
	if absf(p.x) > half - 18 or absf(p.y) > half - 18:
		return false
	for a in 8:
		var q := p + Vector2(cos(a * TAU / 8), sin(a * TAU / 8)) * 7.0
		var h: float = height(q.x, q.y)
		if h < WATER_Y + 0.5 or mountain(q.x, q.y) > 1.0 or absf(h - height(p.x, p.y)) > 1.5:
			return false
	return p.x <= river_x(p.y) - 14.0   # gleiche Flussseite wie der Spieler, damit man sich erreicht

func _plan_enemy_starts() -> void:
	enemy_starts = []
	if ai_count <= 0:
		return
	var half := SIZE * 0.5
	var near: Array = []
	var far: Array = []
	for base in [0.78, 0.62, 0.55]:
		for k in 72:
			var ang := k * TAU / 72.0 * 7.0
			var r: float = half * (base + (k % 3) * 0.05)
			var p := Vector2(cos(ang) * r, sin(ang) * r)
			if not _enemy_spot_ok(p):
				continue
			if _foot_dist(p) <= ENEMY_REACH:
				near.append(p)
			elif base > 0.6:
				far.append(p)
	for list in [near, far]:
		for p in list:
			if enemy_starts.size() >= ai_count:
				break
			if enemy_starts.all(func(q): return q.distance_to(p) >= 110.0):
				enemy_starts.append(p)
	# kein Berg in Reichweite → kleine eigene Kuppe daneben (nicht im Fluss, See, Startgebiet oder auf einem Nachbarn)
	for p in enemy_starts:
		if _foot_dist(p) <= ENEMY_REACH:
			continue
		var out_dir: float = p.angle()
		for i in 16:
			var ang: float = out_dir + (i / 2 + (i % 2)) * (1.0 if i % 2 == 0 else -1.0) * 0.4
			var c: Vector2 = p + Vector2(cos(ang), sin(ang)) * 42.0
			var cr := 15.0
			if absf(c.x) > SIZE * 0.46 or absf(c.y) > SIZE * 0.46:
				continue
			if absf(c.x - river_x(c.y)) < cr * 1.2 + 10.0 or c.length() - cr * 1.3 < 60.0:
				continue
			if lakes.any(func(l): return (l.p as Vector2).distance_to(c) < float(l.r) + cr + 8.0):
				continue
			if mountains.any(func(m): return (m.p as Vector2).distance_to(c) < float(m.r) + cr + 14.0):
				continue
			if enemy_starts.any(func(q): return q != p and q.distance_to(c) < 45.0):
				continue
			_add_range([{"p": c, "r": cr, "h": 12.0}])
			break

# sichere Vorkommen an der Seite einer Kuppe, die zu einem Startplatz zeigt
func _side_deposits(rng: RandomNumberGenerator, m: Dictionary, toward: Vector2, kinds: Array) -> void:
	var ta: float = (toward - (m.p as Vector2)).angle()
	for kind in kinds:
		for tries in 120:
			var ang: float = ta + rng.randf_range(-1.0, 1.0) * (1.0 if tries < 80 else 2.4)
			var r: float = rng.randf_range(0.25, 0.85) * float(m.r)
			var x: float = m.p.x + cos(ang) * r
			var z: float = m.p.y + sin(ang) * r
			if mountain(x, z) < 1.2 or height(x, z) < WATER_Y + 1.0:
				continue
			if terraces and tries < 40 and not _flat_spot(x, z, "stein"):
				continue
			if deposits.any(func(d): return Vector2(d.pos.x - x, d.pos.z - z).length() < 6.0):
				continue
			deposits.append({"pos": Vector3(x, height(x, z), z), "kind": kind, "found": false, "node": null, "starter": true})
			break

func _make_deposits_zones() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed * 7 + 314
	zones = {}
	_starter_deposits(rng)
	# Startberg: vorderste Kuppe des nächsten Gebirgszugs
	var start_r := 0
	var bd := 1e9
	for i in ranges.size():
		var d0: float = mountains[ranges[i][0]].p.length()
		if d0 < bd:
			bd = d0
			start_r = i
	for ri in ranges.size():
		var rg: Array = ranges[ri]
		var cyc: Array = ["kohle", "eisenerz", "stein", "kohle", "eisenerz"] if ri % 2 == 0 else ["eisenerz", "kohle", "stein", "kohle", "eisenerz"]
		if ri == start_r:
			cyc = ["start", "kohle", "eisenerz", "stein", "kohle"]
		for k in rg.size():
			zones[rg[k]] = cyc[k % cyc.size()]
	var enemy_k := {}
	# Gegner-Startberg: die Kuppe, die dem Gegner am nächsten liegt – dort sichere Vorkommen auf seiner Seite
	for ep in enemy_starts:
		var best := -1
		var bdist := 1e9
		for gi in mountains.size():
			var dd: float = (mountains[gi].p as Vector2).distance_to(ep) - float(mountains[gi].r)
			if dd < bdist and String(zones.get(gi, "")) != "start":
				bdist = dd
				best = gi
		if best >= 0 and bdist <= ENEMY_REACH + 20.0 and not enemy_k.has(best):
			enemy_k[best] = true   # die Kuppe behält ihre Hauptsorte, die sicheren Vorkommen kommen dazu
			_side_deposits(rng, mountains[best], ep, ["stein", "kohle", "eisenerz", "eisenerz", "kohle"])
	# Gold: hinterste Kuppe der Gebirgszüge, die von allen Spielern am weitesten entfernt sind
	var players: Array = [Vector2.ZERO]
	players.append_array(enemy_starts)
	var cand: Array = []
	# zuerst nur die hintersten Kuppen, die keinem Spieler als Startberg dienen; gibt es keine (ein einziger
	# Gebirgszug), dann jede andere freie Kuppe, zuletzt auch eine Gegner-Kuppe
	for step in 3:
		if not cand.is_empty():
			break
		for ri in ranges.size():
			for k in ranges[ri].size():
				var gi: int = ranges[ri][k]
				if zones[gi] == "start" or (step == 0 and k != ranges[ri].size() - 1) or (step < 2 and enemy_k.has(gi)):
					continue
				var md := 1e9
				for pl in players:
					md = minf(md, (mountains[gi].p as Vector2).distance_to(pl))
				cand.append([md, gi])
	cand.sort_custom(func(a, b): return a[0] > b[0])
	var gold_n: int = clampi(int(round(ranges.size() * 0.4)), 1, maxi(1, cand.size()))
	var small: bool = mountains.size() <= 4   # sehr kleine Karten: der Goldberg behält auch seine Grundsorte
	var mixed_gold := {}
	for k in mini(gold_n, cand.size()):
		var gi: int = cand[k][1]
		if small:
			mixed_gold[gi] = zones[gi]
		zones[gi] = "gold"
	# jede Karte hat mindestens eine Kohle- und eine Eisen-Kuppe (sonst die Grundsorte am Goldberg mitführen)
	for need in ["kohle", "eisenerz"]:
		if not zones.values().has(need) and not mixed_gold.values().has(need):
			for gi in zones:
				if zones[gi] == "gold" and not mixed_gold.has(gi):
					mixed_gold[gi] = need
					break
	var per: int = 3 if deposits_per_mountain <= 8 else (5 if deposits_per_mountain <= 14 else 7)
	for gi in mountains.size():
		var z := String(zones.get(gi, "kohle"))
		if z == "start":
			continue   # die sicheren Start-Vorkommen liegen schon dort
		var kinds: Array = []
		if z == "gold":
			for k in maxi(2, per - 2):
				kinds.append("gold")
			if mixed_gold.has(gi):
				for k in 2:
					kinds.append(String(mixed_gold[gi]))
		else:
			for k in per:
				kinds.append(z)
		var m: Dictionary = mountains[gi]
		for kind in kinds:
			for tries in 60:
				var ang := rng.randf() * TAU
				var r: float = rng.randf_range(0.15, 0.85) * m.r
				var x: float = m.p.x + cos(ang) * r
				var zz: float = m.p.y + sin(ang) * r
				if tries < 40:
					# Stelle muss zu dieser Kuppe gehören, nicht zur Nachbarkuppe
					var mine := true
					for oj in mountains.size():
						if oj != gi and Vector2(x, zz).distance_to(mountains[oj].p) / float(mountains[oj].r) < r / float(m.r):
							mine = false
							break
					if not mine:
						continue
				if terraces and tries < 30 and not _flat_spot(x, zz, kind):
					continue
				if mountain(x, zz) < 1.2 or height(x, zz) < WATER_Y + 1.0:
					continue
				if deposits.any(func(d): return Vector2(d.pos.x - x, d.pos.z - zz).length() < (6.5 if tries < 40 else 5.0)):
					continue
				deposits.append({"pos": Vector3(x, height(x, zz), zz), "kind": kind, "found": false, "node": null})
				break

func _make_deposits() -> void:
	if dep_v >= 2 and not _classic and ranges.size() > 0:
		_make_deposits_zones()
		return
	# Über den ganzen Gebirgszug verteilt: vorne Stein, Kohle und Eisen, Gold nur weiter hinten (wie bei Siedler)
	var rng := RandomNumberGenerator.new()
	rng.seed = 314
	_starter_deposits(rng)
	for rg in ranges:
		var n: int = int(round(deposits_per_mountain * maxf(1.0, SIZE / 480.0)))   # große Karten: mehr Vorkommen je Gebirgszug
		var fi := 0   # Zähler für den vorderen Ausläufer, damit dort Stein, Kohle UND Eisen liegen
		for k in n:
			var gi: int = rg[k % rg.size()]
			var m: Dictionary = mountains[gi]
			var front: bool = rg.find(gi) == 0
			var kind: String
			if k == n - 1:
				kind = "gold"   # jeder Gebirgszug hat mindestens ein Goldvorkommen
			elif k < 4 and not front:
				kind = DEPOSIT_KINDS[k]
			elif front:
				kind = ["kohle", "eisenerz", "stein"][fi % 3]
				fi += 1
			else:
				kind = DEPOSIT_KINDS[rng.randi() % DEPOSIT_KINDS.size()]
			if kind == "gold" and rg.find(gi) < 2 and rg.size() > 2:
				gi = rg[rg.size() - 1]   # Gold liegt tief im Gebirge
				m = mountains[gi]
			for tries in 40:
				var ang := rng.randf() * TAU
				var r: float = rng.randf_range(0.3, 0.9) * m.r
				var x: float = m.p.x + cos(ang) * r
				var z: float = m.p.y + sin(ang) * r
				if terraces and not _flat_spot(x, z, kind) and tries < 30:
					continue   # nach 30 Versuchen reicht auch eine andere Stelle
				if height(x, z) < WATER_Y + 1.0 or deposits.any(func(d): return Vector2(d.pos.x - x, d.pos.z - z).length() < 7.0):
					continue
				deposits.append({"pos": Vector3(x, height(x, z), z), "kind": kind, "found": false, "node": null})
				break

# Am vorderen Ausläufer des nächsten Gebirgszugs, auf der Seite zum Start hin:
# je ein Vorkommen Stein, Kohle und Eisen – erreichbar mit der ersten Wachstube
func _starter_deposits(rng: RandomNumberGenerator) -> void:
	if ranges.is_empty():
		return
	var best := -1
	var bd := 1e9
	for i in ranges.size():
		var mm: Dictionary = mountains[ranges[i][0]]
		if mm.p.length() < bd:
			bd = mm.p.length(); best = i
	var m: Dictionary = mountains[ranges[best][0]]
	var toward: float = (-m.p).angle()
	var lim: float = 56.0 * maxf(1.0, SIZE / 360.0)   # Suchradius wächst mit der Kartengröße
	for kind in ["stein", "kohle", "eisenerz", "eisenerz", "kohle", "gold"]:   # je 2× Eisen und Kohle + 1× Gold sicher in Startnähe (Münzen für die Beförderung)
		var ok := false
		for tries in 80:
			var ang := toward + rng.randf_range(-1.0, 1.0)
			var r: float = rng.randf_range(0.25, 0.85) * m.r
			var x: float = m.p.x + cos(ang) * r
			var z: float = m.p.y + sin(ang) * r
			if Vector2(x, z).length() > lim or mountain(x, z) < 1.2:
				continue
			if terraces and tries < 40 and not _flat_spot(x, z, "stein"):
				continue
			if deposits.any(func(d): return Vector2(d.pos.x - x, d.pos.z - z).length() < 6.0):
				continue
			deposits.append({"pos": Vector3(x, height(x, z), z), "kind": kind, "found": false, "node": null, "starter": true})
			ok = true
			break
		if not ok:
			# Rückfall: nächstgelegene Bergstelle zum Start suchen (spiralförmig nach außen)
			for i in 3000:
				var a := i * 2.39996
				var rr := 20.0 + sqrt(float(i)) * 3.0
				var x2 := cos(a) * rr
				var z2 := sin(a) * rr
				if mountain(x2, z2) < 1.2 or height(x2, z2) < WATER_Y + 1.0:
					continue
				if deposits.any(func(d): return Vector2(d.pos.x - x2, d.pos.z - z2).length() < 6.0):
					continue
				deposits.append({"pos": Vector3(x2, height(x2, z2), z2), "kind": kind, "found": false, "node": null, "starter": true})
				break

# ebene Terrassenstelle, passend zur Höhe: Stein/Kohle unten, Eisen Mitte, Gold oben
func _flat_spot(x: float, z: float, kind: String) -> bool:
	var h0 := height(x, z)
	for a in 8:
		var q := Vector2(cos(a * TAU / 8.0), sin(a * TAU / 8.0)) * 2.6
		if absf(height(x + q.x, z + q.y) - h0) > 0.6:
			return false
	var lv := int(floorf(mountain(x, z) / TERRACE_STEP + 0.15))
	match kind:
		"gold": return lv >= 3
		"eisenerz": return lv >= 1
		_: return mountain(x, z) > 1.5 and lv <= 2

func deposit_near(p: Vector3, kind: String, r: float):
	for d in deposits:
		if d.found and d.kind == kind and Vector2(d.pos.x - p.x, d.pos.z - p.z).length() < r:
			return d
	return null

const DEPOSIT_COL := {"stein": Color(0.7, 0.7, 0.7), "kohle": Color(0.12, 0.12, 0.12), "eisenerz": Color(0.62, 0.32, 0.2), "gold": Color(1.0, 0.82, 0.2)}

func reveal_deposit(d: Dictionary) -> void:
	d.found = true
	var g := Node3D.new()
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.05
	pm.bottom_radius = 0.05
	pm.height = 2.0
	pole.mesh = pm
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.4, 0.28, 0.16)
	pole.material_override = wood
	pole.position.y = 1.0
	g.add_child(pole)
	var flag := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.7, 0.45, 0.04)
	flag.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = DEPOSIT_COL[d.kind]
	fmat.emission_enabled = d.kind == "gold"
	fmat.emission = Color(0.6, 0.45, 0.05)
	flag.material_override = fmat
	flag.position = Vector3(0.38, 1.75, 0)
	g.add_child(flag)
	g.position = d.pos
	add_child(g)
	d.node = g


# schnelle Höhe aus dem Bodennetz (für Gras)
# Höhe genau so, wie der Boden gezeichnet wird (Dreiecke des Höhenrasters, Diagonale (i,j)–(i+1,j+1)).
# height() ist die exakte Rauschhöhe – am steilen Berg liegt die gezeichnete Fläche bis ~1 m daneben.
func mesh_height(x: float, z: float) -> float:
	var step := SIZE / RES
	var fx := clampf((x + SIZE * 0.5) / step, 0.0, RES - 0.001)
	var fz := clampf((z + SIZE * 0.5) / step, 0.0, RES - 0.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var W := RES + 1
	var h00: float = hgrid[j * W + i]
	var h10: float = hgrid[j * W + i + 1]
	var h01: float = hgrid[(j + 1) * W + i]
	var h11: float = hgrid[(j + 1) * W + i + 1]
	if u >= v:
		return h00 + u * (h10 - h00) + v * (h11 - h10)
	return h00 + v * (h01 - h00) + u * (h11 - h01)

# Deko auf den gezeichneten Boden setzen (sonst schweben Büsche, Steine und Blumen am Berg oder stecken im Hang)
func _snap_decor() -> void:
	for c in get_children():
		if not (c is MultiMeshInstance3D):
			continue
		var mm: MultiMesh = (c as MultiMeshInstance3D).multimesh
		if mm == null:
			continue
		for k in mm.instance_count:
			var t: Transform3D = mm.get_instance_transform(k)
			if t.origin.y < -20.0:
				continue
			var dy := mesh_height(t.origin.x, t.origin.z) - height(t.origin.x, t.origin.z)
			if absf(dy) > 0.001:
				t.origin.y += dy
				mm.set_instance_transform(k, t)
	for l in [trees, rocks]:
		for r in l:
			var dy := mesh_height(r.pos.x, r.pos.z) - height(r.pos.x, r.pos.z)
			r.pos.y += dy
			if r.has("t"):
				r.t.origin.y += dy
			if r.has("parts"):   # Felsgruppe: jeden Block und jedes Geröllstück auf den gezeichneten Boden setzen
				for q in r.parts + r.rubble:
					q.t.origin.y += mesh_height(q.t.origin.x, q.t.origin.z) - height(q.t.origin.x, q.t.origin.z)
				_rock_show(r)
	for d in deposits:
		d.pos.y = mesh_height(d.pos.x, d.pos.z)

func fast_height(x: float, z: float) -> float:
	var step := SIZE / RES
	var fx := clampf((x + SIZE * 0.5) / step, 0.0, RES - 0.001)
	var fz := clampf((z + SIZE * 0.5) / step, 0.0, RES - 0.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var W := RES + 1
	var h0: float = lerpf(hgrid[j * W + i], hgrid[j * W + i + 1], u)
	var h1: float = lerpf(hgrid[(j + 1) * W + i], hgrid[(j + 1) * W + i + 1], u)
	return lerpf(h0, h1, v)

func grass_ok(x: float, z: float) -> bool:
	var step := SIZE / RES
	var i := int(round((x + SIZE * 0.5) / step))
	var j := int(round((z + SIZE * 0.5) / step))
	if i < 0 or j < 0 or i > RES or j > RES:
		return false
	return gmask[j * (RES + 1) + i] == 1 and absf(x - river_x(z)) > 4.5


# ── Alpenflora: Latschen, Alpenrosen, Blumen (Enzian, Arnika, Edelweiß, Küchenschelle), Geröll ──
func _alp_mesh(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in parts:
		_add_ico(st, p[0], p[1])
	var m := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/tree.gdshader")
	m.surface_set_material(0, mat)
	return m

func _flower_mesh(bloom: Color, n: int, bs: float, rng: RandomNumberGenerator) -> ArrayMesh:
	var parts: Array = []
	for k in n:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.0, 0.35)
		var hgt := rng.randf_range(0.12, 0.28)
		var o := Vector3(cos(a) * r, 0, sin(a) * r)
		parts.append([Transform3D(Basis().scaled(Vector3(0.06, 0.05, 0.06)), o + Vector3(0, 0.03, 0)), Color("4f8a34")])
		parts.append([Transform3D(Basis().scaled(Vector3(0.012, hgt * 0.5, 0.012)), o + Vector3(0, hgt * 0.5, 0)), Color("4f8a34")])
		parts.append([Transform3D(Basis().scaled(Vector3(bs, bs * 0.7, bs)), o + Vector3(0, hgt, 0)), bloom])
	return _alp_mesh(parts)

func _build_alpine() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed + 912
	var meshes := {
		"latsche": _alp_mesh([[Transform3D(Basis().scaled(Vector3(0.9, 0.38, 0.8)), Vector3(0, 0.25, 0)), Color("2f5a2c")],
			[Transform3D(Basis().scaled(Vector3(0.6, 0.32, 0.6)), Vector3(0.55, 0.2, 0.3)), Color("355f2f")],
			[Transform3D(Basis().scaled(Vector3(0.55, 0.3, 0.6)), Vector3(-0.5, 0.18, -0.25)), Color("29502a")]]),
		"alpenrose": _alp_mesh([[Transform3D(Basis().scaled(Vector3(0.42, 0.3, 0.42)), Vector3(0, 0.22, 0)), Color("3e6a33")],
			[Transform3D(Basis().scaled(Vector3.ONE * 0.07), Vector3(0.2, 0.45, 0.1)), Color("d8416a")],
			[Transform3D(Basis().scaled(Vector3.ONE * 0.07), Vector3(-0.15, 0.44, -0.15)), Color("e0507a")],
			[Transform3D(Basis().scaled(Vector3.ONE * 0.06), Vector3(0.0, 0.5, -0.05)), Color("cc3a60")],
			[Transform3D(Basis().scaled(Vector3.ONE * 0.06), Vector3(-0.25, 0.36, 0.2)), Color("d8416a")]]),
		"enzian": _flower_mesh(Color("2440c8"), 9, 0.1, rng),
		"arnika": _flower_mesh(Color("f2b41c"), 8, 0.1, rng),
		"edelweiss": _flower_mesh(Color("f4f2ea"), 8, 0.11, rng),
		"schelle": _flower_mesh(Color("e9dde8"), 5, 0.13, rng),
		"geroell": _alp_mesh([[Transform3D(Basis().scaled(Vector3(0.35, 0.14, 0.28)), Vector3(0, 0.05, 0)), Color("9a978f")],
			[Transform3D(Basis().scaled(Vector3(0.22, 0.1, 0.25)), Vector3(0.4, 0.04, 0.2)), Color("b0ada4")],
			[Transform3D(Basis().scaled(Vector3(0.18, 0.08, 0.16)), Vector3(-0.3, 0.03, 0.3)), Color("8c8a83")]]),
	}
	var lists := {}
	for k in meshes:
		lists[k] = []
	var half := SIZE * 0.5 - 4.0
	for m in mountains:
		var rr: float = m.r * 1.6
		var cnt := int(rr * rr * 0.9)
		for i in cnt:
			var a := rng.randf() * TAU
			var d := sqrt(rng.randf()) * rr
			var x: float = m.p.x + cos(a) * d
			var z: float = m.p.y + sin(a) * d
			if absf(x) > half or absf(z) > half:
				continue
			var mh := mountain(x, z)
			if mh < 1.2:
				continue
			var y := height(x, z)
			if y < WATER_Y + 0.6:
				continue
			var steep := clampf(Vector2(height(x + 0.6, z) - height(x - 0.6, z), height(x, z + 0.6) - height(x, z - 0.6)).length() / 1.2, 0.0, 2.0)
			var patch := noise.get_noise_2d(x * 4.0 + 900.0, z * 4.0) + 0.5   # Pflanzen wachsen in Gruppen
			var r := rng.randf()
			var kind := ""
			if steep > 0.9:
				kind = "geroell" if r < 0.25 else ""
			elif mh < 4.0:
				if patch > 0.55 and r < 0.35: kind = "latsche"
				elif r < 0.06: kind = "arnika"
			elif mh < 7.5:
				if patch > 0.6 and r < 0.4: kind = "latsche"
				elif patch < 0.35 and r < 0.18: kind = "alpenrose"
				elif r < 0.16: kind = ["enzian", "arnika", "schelle", "enzian"][rng.randi() % 4]
				elif r < 0.19: kind = "geroell"
			else:
				if r < 0.12: kind = "geroell"
				elif r < 0.17: kind = "edelweiss"
				elif r < 0.20: kind = "enzian"
				elif patch > 0.65 and r < 0.26: kind = "latsche"
			if kind == "":
				continue
			var sc := rng.randf_range(0.75, 1.3)
			lists[kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.85, 1.15), sc)), Vector3(x, y - 0.04, z)))
	for k in meshes:
		var list: Array = lists[k]
		if list.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = meshes[k]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
			var tint := rng.randf_range(0.88, 1.12)
			mm.set_instance_color(i, Color(tint, tint, tint))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.name = "Alp_" + k
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k == "latsche" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if k != "latsche":
			mi.visibility_range_end = 90.0
		add_child(mi)
