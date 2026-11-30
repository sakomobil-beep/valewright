class_name Tools3D
# Detailgetreue Arbeitsgeräte der Betriebe (Bauplan-Liste, Zentrale „📐 Baupläne“).
# Wie Goods3D: viele kleine Teile → je Material eine Fläche in EINEM Mesh. Maße in Metern (Weltgröße, Siedler ≈ 1,7 m).
# Gruppe 1: Schmiede-Satz – Esse mit Blasebalg, Amboss, Löschtrog, Schleifstein, Werkzeugwand, Rennofen, Schmelztiegel, Prägestock.

static var _cache: Dictionary = {}
const KINDS := ["esse", "amboss", "loeschtrog", "schleifstein", "werkzeugwand", "rennofen", "schmelztiegel", "tiegelofen", "praegestock",
	"backofen", "backtrog", "sudkessel", "gaerbottich", "kuehlschiff", "kaesekessel", "kaesepresse", "raeucherofen", "spiessbank", "schlachttisch", "rauchkammer", "ruehrtisch",
	"spinnrad", "webstuhl", "waschzuber", "zuschneidetisch", "naehbank", "schneiderpuppe", "hechelbank", "seilerrad", "schnitzbank", "tillerbrett", "radbock",
	"spindelkelter", "traubenbottich", "fasslager",
	"hunt", "huntwagen", "scheidebank", "felswand", "dreibock", "steinbank", "quaderstapel",
	"meilerstapel", "meiler", "kohlenplatz",
	"hackklotz", "saegebock", "pflanzgarten", "netzgestell", "garbenhocke", "kartentisch"]

# "<gerät>_w" = Werkstatt-Fassung: ohne die Teile, die im Spiel beweglich nachgebaut werden (Paddel, Fische, Tür, Schüssel …)
static var _w := false

static func has(k: String) -> bool:
	return k.trim_suffix("_w") in KINDS

static func mesh(k: String) -> ArrayMesh:
	if _cache.has(k):
		return _cache[k]
	if not has(k):
		return null
	var base := k.trim_suffix("_w")
	var K := Goods3D.Kit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(base)
	_w = k.ends_with("_w")
	Callable(Tools3D, "_" + base).call(K, rng)
	_w = false
	var am := K.commit()
	_cache[k] = am
	return am

static func make(k: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(k)
	mi.name = k
	return mi

# ---------- Hilfen ----------
static func _box(x: float, y: float, z: float) -> BoxMesh: return Goods3D.box(x, y, z)
static func _cyl(t: float, b: float, h: float, seg := 14) -> CylinderMesh: return Goods3D.cyl(t, b, h, seg)
static func _sph(r: float, seg := 14) -> SphereMesh: return Goods3D.sph(r, seg)
static func _tor(ri: float, ro: float, seg := 18) -> TorusMesh: return Goods3D.tor(ri, ro, seg)
static func _prism(x: float, y: float, z: float) -> PrismMesh: return Goods3D.prism(x, y, z)

# Stab (Zylinder) von a nach b
static func _rod(K: Goods3D.Kit, m: String, a: Vector3, b: Vector3, r: float, seg := 8, r2 := -1.0) -> void:
	var v := b - a
	var L := v.length()
	if L < 0.0001:
		return
	var y := v / L
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.95 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var t := Transform3D(Basis(x, y, z), (a + b) * 0.5)
	K.tools[m][0].append_from(_cyl(r if r2 < 0.0 else r2, r, L, seg), 0, t)

# Holz-Materialien mit leichter Farbstreuung
static func _woods(K: Goods3D.Kit) -> Array:
	return [K.mat(Color(0.5, 0.34, 0.2), 0.88), K.mat(Color(0.44, 0.29, 0.17), 0.88), K.mat(Color(0.56, 0.39, 0.23), 0.88)]

# =====================================================================
# Esse: gemauerter Schmiedeherd aus Bruchstein, Feuermulde mit glühender Kohle, Rauchfang aus Lehmfachwerk,
# Kamin, Ledergebläse (Blasebalg) mit Hebelbaum, Kohlenkasten, Schürhaken und Kohlenschaufel
static func _esse(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var stones := [K.mat(Color(0.42, 0.38, 0.34), 0.95), K.mat(Color(0.36, 0.33, 0.3), 0.95), K.mat(Color(0.47, 0.42, 0.36), 0.95)]
	var mortar := K.mat(Color(0.5, 0.47, 0.42), 1.0)
	var soot := K.mat(Color(0.13, 0.12, 0.11), 0.95)
	var coal := K.mat(Color(0.08, 0.08, 0.09), 0.4, 0.1)
	var glow := K.mat(Color(1.0, 0.42, 0.08), 0.6, 0.0, 3.0)
	var glow2 := K.mat(Color(1.0, 0.72, 0.25), 0.6, 0.0, 4.0)
	var iron := K.mat(Color(0.28, 0.28, 0.3), 0.5, 0.3)
	var leather := K.mat(Color(0.42, 0.25, 0.13), 0.75)
	var leather2 := K.mat(Color(0.34, 0.2, 0.1), 0.75)
	var clay := K.mat(Color(0.5, 0.4, 0.3), 0.95)
	var W := _woods(K)
	# Herd: Mörtelkern + Bruchsteine rundherum (Herdhöhe 0,75 m, 1,3 × 1,0 m)
	K.add(_box(1.26, 0.72, 0.96), mortar, Vector3(0, 0.36, 0))
	for row in 4:
		var y := 0.09 + row * 0.18
		var off := 0.11 if row % 2 else 0.0
		for i in 6:   # Vorder- und Rückseite
			for sz in [-1, 1]:
				var x := -0.55 + i * 0.22 + off
				if x > 0.6: continue
				K.add(_box(0.2, 0.16, 0.08), stones[(i + row) % 3], Vector3(x, y, sz * 0.47), Vector3(0, rng.randf_range(-0.05, 0.05), rng.randf_range(-0.04, 0.04)), Vector3(1, rng.randf_range(0.9, 1.05), 1))
		for i in 4:   # Seiten
			for sx in [-1, 1]:
				var z := -0.36 + i * 0.24 + off * 0.5
				if z > 0.4: continue
				K.add(_box(0.08, 0.16, 0.21), stones[(i + row + 1) % 3], Vector3(sx * 0.62, y, z), Vector3(0, 0, rng.randf_range(-0.04, 0.04)))
	K.add(_box(1.34, 0.07, 1.04), stones[2], Vector3(0, 0.76, 0))   # Herdplatte (Deckplatten)
	for i in 5:
		K.add(_box(0.006, 0.072, 1.04), mortar, Vector3(-0.54 + i * 0.27, 0.761, 0))
	# Feuermulde mit Kohle und Glut
	K.add(_cyl(0.3, 0.24, 0.06, 20), soot, Vector3(0.05, 0.79, 0.05))
	for i in 34:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.27
		var hot := r < 0.15
		K.add(_sph(rng.randf_range(0.028, 0.045), 5), glow if hot and i % 3 else (glow2 if hot else coal), Vector3(0.05 + cos(a) * r, 0.82 + (0.27 - r) * 0.18, 0.05 + sin(a) * r), Vector3(rng.randf(), rng.randf(), rng.randf()), Vector3(1, 0.75, 1))
	# Windform (Eisendüse) von hinten in die Mulde
	_rod(K, iron, Vector3(0.05, 0.84, -0.52), Vector3(0.05, 0.84, -0.18), 0.035, 10)
	# Rauchfang: Lehmhaube auf zwei Holzpfosten, oben Kamin aus Bruchstein
	for sx in [-1, 1]:
		_rod(K, W[1], Vector3(sx * 0.6, 0.79, -0.42), Vector3(sx * 0.6, 1.75, -0.42), 0.05, 8)
	K.add(_box(1.36, 0.08, 0.86), W[0], Vector3(0, 1.75, -0.1))   # Rähm
	K.add(_cyl(0.28, 0.68, 0.7, 4), clay, Vector3(0, 2.13, -0.1), Vector3(0, PI / 4, 0), Vector3(1.25, 1, 0.85))
	K.add(_cyl(0.3, 0.7, 0.04, 4), soot, Vector3(0, 1.79, -0.1), Vector3(0, PI / 4, 0), Vector3(1.25, 1, 0.85))
	for i in 3:   # Fachwerkstreben in der Haube
		K.add(_box(0.05, 0.62, 0.05), W[2], Vector3(-0.45 + i * 0.45, 2.1, 0.47 - absf(i - 1) * 0.02), Vector3(-0.55, 0, (i - 1) * 0.35))
	for row in 6:   # Kamin
		for sx in [-1, 1]:
			K.add(_box(0.12, 0.13, 0.42), stones[row % 3], Vector3(sx * 0.17, 2.55 + row * 0.14, -0.1))
		for sz in [-1, 1]:
			K.add(_box(0.24, 0.13, 0.1), stones[(row + 1) % 3], Vector3(0, 2.55 + row * 0.14, -0.1 + sz * 0.16))
	K.add(_box(0.48, 0.05, 0.5), stones[2], Vector3(0, 3.4, -0.1))
	# Blasebalg hinter dem Herd: zwei birnenförmige Bretter, Lederfalten dazwischen, Düse zur Windform,
	# Hebelbaum quer dahinter auf einem Drehpfosten
	var bx := -0.1
	var bz := -0.95
	for k in 2:
		var y := 0.62 + k * 0.32
		K.add(_box(0.8, 0.04, 0.44), W[k], Vector3(bx, y, bz))
		K.add(_cyl(0.22, 0.22, 0.04, 18), W[k], Vector3(bx - 0.4, y, bz))
	for f in 5:   # Lederfalten
		var y := 0.66 + f * 0.06
		var g := (2 - absf(f - 2)) * 0.04
		K.add(_box(0.82, 0.05, 0.46 + g), leather if f % 2 else leather2, Vector3(bx, y, bz))
		K.add(_cyl(0.24 + g * 0.5, 0.24 + g * 0.5, 0.05, 18), leather if f % 2 else leather2, Vector3(bx - 0.4, y, bz))
	_rod(K, iron, Vector3(bx + 0.4, 0.77, bz), Vector3(0.05, 0.84, -0.52), 0.03, 8, 0.045)
	for sx in [-0.28, 0.28]:   # Bock unter dem Balg
		_rod(K, W[1], Vector3(bx + sx, 0.0, bz), Vector3(bx + sx, 0.6, bz), 0.04, 6)
	_rod(K, W[1], Vector3(bx + 0.55, 0.0, bz - 0.25), Vector3(bx + 0.55, 1.38, bz - 0.25), 0.045, 8)   # Drehpfosten
	_rod(K, W[2], Vector3(bx - 0.75, 1.28, bz - 0.25), Vector3(bx + 0.75, 1.45, bz - 0.25), 0.035, 8)   # Hebelbaum
	_rod(K, K.mat(Color(0.75, 0.66, 0.48), 0.95), Vector3(bx - 0.4, 1.3, bz - 0.25), Vector3(bx - 0.4, 0.96, bz), 0.012, 5)   # Seil zum Balg
	_rod(K, K.mat(Color(0.75, 0.66, 0.48), 0.95), Vector3(bx + 0.72, 1.44, bz - 0.25), Vector3(bx + 0.72, 1.0, bz - 0.25), 0.012, 5)
	K.add(_box(0.06, 0.08, 0.06), iron, Vector3(bx + 0.72, 0.98, bz - 0.25))   # Zuggriff
	# Kohlenkasten rechts mit Kohle und Schaufel, Schürhaken an der Herdkante
	var cx := 0.92
	K.add(_box(0.46, 0.04, 0.42), W[1], Vector3(cx, 0.02, 0.15))
	for sz in [-1, 1]:
		K.add(_box(0.46, 0.3, 0.03), W[0], Vector3(cx, 0.17, 0.15 + sz * 0.2))
	for sx in [-1, 1]:
		K.add(_box(0.03, 0.3, 0.42), W[2], Vector3(cx + sx * 0.22, 0.17, 0.15))
	for i in 18:
		K.add(_sph(rng.randf_range(0.03, 0.045), 5), coal, Vector3(cx + rng.randf_range(-0.17, 0.17), 0.28 + rng.randf_range(0, 0.06), 0.15 + rng.randf_range(-0.15, 0.15)), Vector3(rng.randf(), rng.randf(), 0))
	_rod(K, W[2], Vector3(cx - 0.1, 0.33, 0.25), Vector3(cx + 0.25, 0.9, 0.42), 0.015, 6)   # Schaufelstiel
	K.add(_box(0.16, 0.012, 0.2), iron, Vector3(cx - 0.12, 0.31, 0.22), Vector3(0.3, 0, 0.2))
	_rod(K, iron, Vector3(0.62, 0.82, 0.3), Vector3(0.66, 0.05, 0.58), 0.012, 6)   # Schürhaken
	_rod(K, iron, Vector3(0.62, 0.82, 0.3), Vector3(0.52, 0.86, 0.28), 0.012, 6)

# Amboss auf Eichenklotz: Hornamboss mit Bahn, Horn, Hardyloch, Fuß; Klotz mit Rinde und Eisenband
static func _amboss(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var steel := K.mat(Color(0.3, 0.31, 0.33), 0.45, 0.35)
	var face := K.mat(Color(0.55, 0.56, 0.58), 0.25, 0.4)
	var bark := K.mat(Color(0.33, 0.23, 0.15), 0.95)
	var wood := K.mat(Color(0.62, 0.47, 0.3), 0.85)
	var ring := K.mat(Color(0.5, 0.36, 0.22), 0.85)
	var iron := K.mat(Color(0.25, 0.25, 0.27), 0.5, 0.3)
	# Klotz
	K.add(_cyl(0.24, 0.27, 0.5, 18), bark, Vector3(0, 0.25, 0))
	for i in 9:
		var a := i * TAU / 9.0 + rng.randf_range(-0.1, 0.1)
		K.add(_box(0.04, rng.randf_range(0.3, 0.45), 0.03), K.mat(Color(0.27, 0.19, 0.12), 0.95), Vector3(cos(a) * 0.255, 0.24, sin(a) * 0.255), Vector3(0, -a, 0))
	K.add(_cyl(0.235, 0.235, 0.012, 18), wood, Vector3(0, 0.505, 0))
	for j in 3:
		K.add(_tor(0.05 + j * 0.06, 0.056 + j * 0.06, 18), ring, Vector3(0, 0.511, 0), Vector3.ZERO, Vector3(1, 0.1, 1))
	K.add(_tor(0.245, 0.27, 20), iron, Vector3(0, 0.42, 0), Vector3.ZERO, Vector3(1, 0.5, 1))   # Eisenband
	# Amboss: Fuß (4 Füße), Taille, Körper, Bahn, Horn, Schwanz mit Löchern
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			K.add(_cyl(0.035, 0.06, 0.08, 4), steel, Vector3(sx * 0.13, 0.55, sz * 0.08), Vector3(0, PI / 4, 0))
	K.add(_box(0.3, 0.05, 0.18), steel, Vector3(0, 0.58, 0))
	K.add(_cyl(0.07, 0.11, 0.1, 4), steel, Vector3(0, 0.65, 0), Vector3(0, PI / 4, 0), Vector3(1.6, 1, 0.8))   # Taille
	K.add(_box(0.38, 0.09, 0.13), steel, Vector3(0.0, 0.745, 0))   # Körper
	K.add(_box(0.4, 0.018, 0.12), face, Vector3(-0.02, 0.798, 0))   # Bahn (blank)
	# Horn: sich verjüngender Kegel nach +x, leicht nach unten gekrümmt
	_rod(K, steel, Vector3(0.19, 0.76, 0), Vector3(0.3, 0.765, 0), 0.055, 12, 0.04)
	_rod(K, steel, Vector3(0.3, 0.765, 0), Vector3(0.4, 0.76, 0), 0.04, 12, 0.02)
	_rod(K, steel, Vector3(0.4, 0.76, 0), Vector3(0.46, 0.75, 0), 0.02, 10, 0.006)
	K.add(_box(0.06, 0.035, 0.11), face, Vector3(0.2, 0.79, 0))   # Absatz
	# Schwanz mit Hardy- und Lochloch
	K.add(_box(0.1, 0.06, 0.1), steel, Vector3(-0.26, 0.765, 0))
	K.add(_box(0.022, 0.025, 0.022), K.mat(Color(0.05, 0.05, 0.05), 0.9), Vector3(-0.26, 0.797, 0.015))
	K.add(_cyl(0.008, 0.008, 0.025, 8), K.mat(Color(0.05, 0.05, 0.05), 0.9), Vector3(-0.23, 0.797, -0.025))
	# Hammer und Zange liegen auf der Bahn bzw. lehnen am Klotz
	var handle := K.mat(Color(0.66, 0.5, 0.31), 0.8)
	_rod(K, handle, Vector3(-0.05, 0.825, 0.03), Vector3(-0.38, 0.825, 0.16), 0.014, 8)
	K.add(_box(0.05, 0.05, 0.11), iron, Vector3(-0.03, 0.83, 0.02), Vector3(0, 0.37, 0))
	_rod(K, iron, Vector3(0.18, 0.02, 0.3), Vector3(0.12, 0.48, 0.24), 0.01, 6)   # Zange am Klotz
	_rod(K, iron, Vector3(0.22, 0.02, 0.29), Vector3(0.13, 0.48, 0.25), 0.01, 6)
	K.add(_box(0.025, 0.05, 0.02), iron, Vector3(0.12, 0.51, 0.245))

# Löschtrog: Wasserbottich aus Eichenbohlen mit Eisenbändern, Wasser, darin eine Zange
static func _loeschtrog(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var iron := K.mat(Color(0.25, 0.25, 0.27), 0.5, 0.3)
	var water := K.mat(Color(0.18, 0.3, 0.38), 0.05)
	var L := 1.0
	var D := 0.5
	K.add(_box(L, 0.05, D), W[1], Vector3(0, 0.08, 0))
	for k in 3:   # Seitenbohlen
		for sz in [-1, 1]:
			K.add(_box(L, 0.15, 0.05), W[(k + 1) % 3], Vector3(0, 0.14 + k * 0.15, sz * (D * 0.5)))
	for sx in [-1, 1]:
		K.add(_box(0.06, 0.48, D + 0.06), W[0], Vector3(sx * (L * 0.5), 0.3, 0))
		K.add(_box(0.12, 0.08, D + 0.12), W[2], Vector3(sx * (L * 0.5 - 0.05), 0.04, 0))   # Kufen
	for x in [-0.3, 0.3]:   # Eisenbänder
		K.add(_box(0.05, 0.5, D + 0.07), iron, Vector3(x, 0.3, 0))
	K.add(_box(L - 0.05, 0.02, D - 0.05), water, Vector3(0, 0.5, 0))
	K.add(_box(0.3, 0.021, 0.04), K.mat(Color(0.55, 0.7, 0.78), 0.02), Vector3(0.15, 0.501, 0.05), Vector3(0, 0.4, 0))   # Glanz
	_rod(K, iron, Vector3(-0.2, 0.3, 0.05), Vector3(-0.55, 0.85, 0.12), 0.011, 6)   # Zange im Wasser
	_rod(K, iron, Vector3(-0.17, 0.3, 0.08), Vector3(-0.53, 0.85, 0.15), 0.011, 6)

# Schleifstein: Sandsteinrad auf Eisenachse in Holzgestell, Kurbel, Wassertrog darunter
static func _schleifstein(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var stone := K.mat(Color(0.52, 0.47, 0.4), 0.95)
	var stone2 := K.mat(Color(0.44, 0.4, 0.34), 0.95)
	var iron := K.mat(Color(0.25, 0.25, 0.27), 0.5, 0.3)
	var water := K.mat(Color(0.25, 0.32, 0.35), 0.05)
	# Gestell: zwei A-Böcke, Längsholme
	for sz in [-1, 1]:
		_rod(K, W[0], Vector3(-0.35, 0.0, sz * 0.22), Vector3(0.0, 0.72, sz * 0.22), 0.04, 8)
		_rod(K, W[0], Vector3(0.35, 0.0, sz * 0.22), Vector3(0.0, 0.72, sz * 0.22), 0.04, 8)
		_rod(K, W[2], Vector3(-0.25, 0.2, sz * 0.22), Vector3(0.25, 0.2, sz * 0.22), 0.03, 6)
		K.add(_box(0.1, 0.06, 0.08), W[1], Vector3(0, 0.74, sz * 0.22))   # Lager
	_rod(K, W[1], Vector3(-0.3, 0.12, -0.24), Vector3(-0.3, 0.12, 0.24), 0.03, 6)
	_rod(K, W[1], Vector3(0.3, 0.12, -0.24), Vector3(0.3, 0.12, 0.24), 0.03, 6)
	# Trog
	K.add(_box(0.56, 0.04, 0.24), W[2], Vector3(0, 0.22, 0))
	for sz in [-1, 1]:
		K.add(_box(0.56, 0.14, 0.03), W[1], Vector3(0, 0.29, sz * 0.12))
	for sx in [-1, 1]:
		K.add(_box(0.03, 0.14, 0.24), W[1], Vector3(sx * 0.28, 0.29, 0))
	K.add(_box(0.52, 0.01, 0.2), water, Vector3(0, 0.34, 0))
	# Stein mit Achse
	K.add(_cyl(0.36, 0.36, 0.13, 32), stone, Vector3(0, 0.74, 0), Vector3(PI / 2, 0, 0))
	for sz in [-1, 1]:
		K.add(_cyl(0.3, 0.3, 0.005, 32), stone2, Vector3(0, 0.74, sz * 0.066), Vector3(PI / 2, 0, 0))
		K.add(_cyl(0.09, 0.09, 0.012, 6), iron, Vector3(0, 0.74, sz * 0.07), Vector3(PI / 2, 0, 0))   # Flansch
	_rod(K, iron, Vector3(0, 0.74, -0.34), Vector3(0, 0.74, 0.32), 0.022, 8)
	_rod(K, iron, Vector3(0, 0.74, 0.32), Vector3(0, 0.56, 0.32), 0.016, 6)   # Kurbel
	_rod(K, W[2], Vector3(0, 0.56, 0.32), Vector3(0, 0.56, 0.44), 0.022, 8)   # Griff

# Werkzeugwand: Brettwand mit Zangen, Hämmern, Feilen, Durchschlägen und Gesenk, darunter Werkbank mit Schraubstock
static func _werkzeugwand(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var iron := K.mat(Color(0.28, 0.28, 0.3), 0.45, 0.35)
	var iron2 := K.mat(Color(0.45, 0.46, 0.48), 0.35, 0.35)
	var handle := K.mat(Color(0.66, 0.5, 0.31), 0.8)
	# Werkbank
	K.add(_box(1.3, 0.07, 0.5), W[0], Vector3(0, 0.82, 0.2))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_rod(K, W[1], Vector3(sx * 0.58, 0.0, 0.2 + sz * 0.19), Vector3(sx * 0.58, 0.8, 0.2 + sz * 0.19), 0.035, 6)
	K.add(_box(1.2, 0.04, 0.4), W[2], Vector3(0, 0.25, 0.2))   # Ablage unten
	# Schraubstock links
	K.add(_box(0.08, 0.18, 0.12), iron, Vector3(-0.45, 0.94, 0.4))
	K.add(_box(0.08, 0.14, 0.04), iron2, Vector3(-0.45, 0.98, 0.48))
	_rod(K, iron, Vector3(-0.45, 0.96, 0.44), Vector3(-0.45, 0.96, 0.6), 0.012, 6)
	_rod(K, iron, Vector3(-0.53, 0.96, 0.6), Vector3(-0.37, 0.96, 0.6), 0.008, 6)
	# Brettwand
	for i in 7:
		K.add(_box(0.2, 1.3, 0.03), W[i % 3], Vector3(-0.6 + i * 0.2, 1.5, -0.04))
	K.add(_box(1.4, 0.08, 0.05), W[1], Vector3(0, 1.0, -0.01))
	K.add(_box(1.4, 0.08, 0.05), W[1], Vector3(0, 2.0, -0.01))
	# Hängende Zangen (je zwei Schenkel, gekreuzt am Niet, Maul oben)
	for i in 4:
		var x := -0.5 + i * 0.14
		var top := Vector3(x, 1.9, 0.03)
		_rod(K, iron, top + Vector3(-0.02, -0.08, 0), top + Vector3(-0.04, -0.6, 0), 0.008, 5)
		_rod(K, iron, top + Vector3(0.02, -0.08, 0), top + Vector3(0.04, -0.6, 0), 0.008, 5)
		_rod(K, iron2, top + Vector3(-0.02, -0.08, 0), top + Vector3(0.01, 0.0, 0), 0.012, 5)
		_rod(K, iron2, top + Vector3(0.02, -0.08, 0), top + Vector3(-0.01, 0.0, 0), 0.012, 5)
		K.add(_cyl(0.012, 0.012, 0.02, 6), iron2, top + Vector3(0, -0.08, 0.012), Vector3(PI / 2, 0, 0))
	# Hämmer (Kopf oben, Stiel nach unten) in verschiedenen Größen
	for i in 4:
		var x := 0.12 + i * 0.15
		var s := 1.0 + i * 0.15
		_rod(K, handle, Vector3(x, 1.15, 0.04), Vector3(x, 1.75, 0.04), 0.014 * s, 6)
		K.add(_box(0.11 * s, 0.045 * s, 0.045 * s), iron, Vector3(x, 1.78, 0.04))
		K.add(_box(0.006, 0.04 * s, 0.04 * s), iron2, Vector3(x + 0.055 * s, 1.78, 0.04))
	# Feilen und Durchschläge auf der Bank
	for i in 4:
		_rod(K, iron2, Vector3(0.0 + i * 0.07, 0.86, 0.05), Vector3(0.02 + i * 0.07, 0.86, 0.3), 0.008, 4)
		_rod(K, handle, Vector3(0.02 + i * 0.07, 0.86, 0.3), Vector3(0.02 + i * 0.07, 0.86, 0.38), 0.013, 6)
	# Gesenk (Formblock) und Hufeisen-/Werkstückkiste
	K.add(_box(0.16, 0.1, 0.16), iron, Vector3(0.45, 0.9, 0.25))
	K.add(_cyl(0.03, 0.03, 0.012, 10), K.mat(Color(0.08, 0.08, 0.08), 0.9), Vector3(0.45, 0.951, 0.25))
	for i in 4:
		K.add(_tor(0.035, 0.05, 12), iron, Vector3(-0.15 + i * 0.09, 0.3, 0.2), Vector3(0, rng.randf() * PI, 0), Vector3(1, 0.4, 1.2))

# Rennofen: Schachtofen aus Lehm (1,6 m), Gichtöffnung oben, Ofenbrust mit Windform und Abstichloch,
# glühende Schlacke rinnt in die Grube, Blasebalg, Erz- und Kohlehaufen, Holzgerüst mit Gichtbühne
static func _rennofen(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var clay := K.mat(Color(0.5, 0.35, 0.24), 0.95)
	var clay2 := K.mat(Color(0.44, 0.3, 0.2), 0.95)
	var burnt := K.mat(Color(0.3, 0.2, 0.15), 0.95)
	var glow := K.mat(Color(1.0, 0.4, 0.07), 0.6, 0.0, 3.5)
	var slag := K.mat(Color(1.0, 0.55, 0.12), 0.4, 0.0, 4.0)
	var slag2 := K.mat(Color(0.2, 0.17, 0.16), 0.6, 0.1)
	var coal := K.mat(Color(0.08, 0.08, 0.09), 0.4, 0.1)
	var ore := [K.mat(Color(0.5, 0.33, 0.25), 0.9), K.mat(Color(0.42, 0.36, 0.33), 0.9)]
	var W := _woods(K)
	var leather := K.mat(Color(0.42, 0.25, 0.13), 0.75)
	# Schacht: gestapelte Lehmringe, nach oben enger, unregelmäßige Wülste
	for i in 9:
		var y := 0.1 + i * 0.17
		var r := 0.5 - i * 0.028
		K.add(_cyl(r - 0.012, r, 0.18, 20), clay if i % 2 else clay2, Vector3(0, y, 0), Vector3(0, i * 0.4, 0))
		for k in 4:   # Streichspuren und Risse im Lehm
			var a := rng.randf() * TAU
			K.add(_box(0.012, 0.14, 0.05), burnt if k == 0 else clay2, Vector3(cos(a) * (r - 0.004), y, sin(a) * (r - 0.004)), Vector3(0, -a, rng.randf_range(-0.3, 0.3)))
	K.add(_tor(0.17, 0.27, 20), burnt, Vector3(0, 1.62, 0), Vector3.ZERO, Vector3(1, 0.7, 1))   # Gichtrand
	K.add(_cyl(0.18, 0.18, 0.02, 16), glow, Vector3(0, 1.6, 0))   # Glut oben
	for i in 6:
		K.add(_sph(0.03, 5), coal, Vector3(rng.randf_range(-0.12, 0.12), 1.62, rng.randf_range(-0.12, 0.12)))
	# Ofenbrust vorne (+z): Abstichloch mit glühender Schlacke, Rinne in die Grube
	K.add(_box(0.3, 0.28, 0.12), burnt, Vector3(0, 0.18, 0.47))
	K.add(_cyl(0.07, 0.07, 0.13, 12), slag, Vector3(0, 0.12, 0.5), Vector3(PI / 2, 0, 0))
	for i in 6:
		K.add(_sph(0.06 - i * 0.004, 8), slag if i < 3 else slag2, Vector3(rng.randf_range(-0.03, 0.03), 0.05 - i * 0.004, 0.62 + i * 0.1), Vector3.ZERO, Vector3(1.4, 0.35, 1.6))
	K.add(_cyl(0.3, 0.26, 0.06, 16), burnt, Vector3(0, -0.01, 1.05), Vector3.ZERO, Vector3(1.2, 1, 1))   # Schlackengrube
	for i in 7:
		K.add(_sph(0.07, 6), slag2, Vector3(rng.randf_range(-0.25, 0.25), 0.03, 1.05 + rng.randf_range(-0.2, 0.2)), Vector3(rng.randf(), rng.randf(), 0), Vector3(1.3, 0.5, 1))
	# Windform seitlich + Blasebalg
	_rod(K, burnt, Vector3(0.62, 0.3, 0.0), Vector3(0.4, 0.28, 0.0), 0.045, 10)
	K.add(_box(0.6, 0.03, 0.32), W[0], Vector3(1.0, 0.32, 0))
	K.add(_box(0.6, 0.03, 0.32), W[1], Vector3(1.0, 0.5, 0))
	for f in 3:
		K.add(_box(0.62, 0.05, 0.34 + (1 - absf(f - 1)) * 0.04), leather, Vector3(1.0, 0.37 + f * 0.05, 0))
	_rod(K, W[2], Vector3(1.3, 0.52, 0), Vector3(1.5, 0.95, 0), 0.025, 6)   # Griff
	for sx in [-0.22, 0.22]:
		_rod(K, W[1], Vector3(1.0 + sx, 0.0, -0.12), Vector3(1.0 + sx, 0.3, -0.12), 0.03, 6)
		_rod(K, W[1], Vector3(1.0 + sx, 0.0, 0.12), Vector3(1.0 + sx, 0.3, 0.12), 0.03, 6)
	# Gichtbühne: Leiter und Podest hinten
	for sx in [-1, 1]:
		_rod(K, W[0], Vector3(sx * 0.35, 0.0, -0.95), Vector3(sx * 0.35, 1.2, -0.95), 0.045, 6)
		_rod(K, W[0], Vector3(sx * 0.35, 0.0, -0.55), Vector3(sx * 0.35, 1.2, -0.55), 0.045, 6)
	K.add(_box(0.82, 0.05, 0.52), W[2], Vector3(0, 1.22, -0.75))
	for i in 4:
		K.add(_box(0.82, 0.02, 0.12), W[i % 3], Vector3(0, 1.25, -0.95 + i * 0.13))
	for sx in [-0.18, 0.18]:   # Leiter
		_rod(K, W[1], Vector3(sx, 0.0, -1.5), Vector3(sx, 1.25, -1.0), 0.025, 6)
	for r in 5:
		var t := (r + 1) / 6.0
		_rod(K, W[2], Vector3(-0.18, t * 1.25, -1.5 + t * 0.5), Vector3(0.18, t * 1.25, -1.5 + t * 0.5), 0.018, 6)
	# Erz- und Kohlehaufen
	for i in 20:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.3
		K.add(_sph(rng.randf_range(0.05, 0.08), 5), ore[i % 2], Vector3(-0.95 + cos(a) * r, 0.04 + (0.3 - r) * 0.5, 0.35 + sin(a) * r), Vector3(rng.randf(), rng.randf(), 0))
		K.add(_sph(rng.randf_range(0.045, 0.07), 5), coal, Vector3(-0.95 + cos(a) * r, 0.04 + (0.3 - r) * 0.5, -0.4 + sin(a) * r), Vector3(rng.randf(), 0, rng.randf()))

# Schmelztiegel: kleiner Tiegelofen aus Lehm mit Glut, Graphittiegel mit flüssigem Gold, Tiegelzange, Gießform (Ingot + Ringform)
static func _tiegelofen(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	_tiegel(K, rng, false)

static func _schmelztiegel(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	_tiegel(K, rng, true)

static func _tiegel(K: Goods3D.Kit, rng: RandomNumberGenerator, with_cru: bool) -> void:
	var clay := K.mat(Color(0.5, 0.36, 0.25), 0.95)
	var burnt := K.mat(Color(0.28, 0.2, 0.15), 0.95)
	var glow := K.mat(Color(1.0, 0.45, 0.08), 0.6, 0.0, 3.0)
	var gold := K.mat(Color(1.0, 0.78, 0.25), 0.3, 0.3, 2.5)
	var cruc := K.mat(Color(0.2, 0.19, 0.2), 0.7)
	var iron := K.mat(Color(0.27, 0.27, 0.29), 0.5, 0.3)
	var W := _woods(K)
	K.add(_cyl(0.3, 0.34, 0.45, 18), clay, Vector3(0, 0.225, 0))   # Ofen
	K.add(_tor(0.2, 0.31, 18), burnt, Vector3(0, 0.45, 0), Vector3.ZERO, Vector3(1, 0.5, 1))
	K.add(_cyl(0.21, 0.21, 0.02, 16), glow, Vector3(0, 0.44, 0))
	K.add(_box(0.14, 0.1, 0.06), burnt, Vector3(0, 0.1, 0.32))   # Luftloch
	K.add(_box(0.1, 0.06, 0.02), glow, Vector3(0, 0.1, 0.35))
	if with_cru:
		K.add(_cyl(0.085, 0.06, 0.16, 14), cruc, Vector3(0, 0.52, 0))   # Tiegel
		K.add(_cyl(0.075, 0.075, 0.01, 14), gold, Vector3(0, 0.6, 0))
	_rod(K, iron, Vector3(0.09, 0.56, 0) if with_cru else Vector3(0.32, 0.46, 0.05), Vector3(0.6, 0.75, 0.05), 0.011, 6)   # Tiegelzange
	_rod(K, iron, Vector3(0.09, 0.53, 0.02) if with_cru else Vector3(0.32, 0.43, 0.09), Vector3(0.6, 0.72, 0.09), 0.011, 6)
	# Gießbank mit Formen
	K.add(_box(0.5, 0.05, 0.3), W[0], Vector3(0.65, 0.4, -0.25))
	for sx in [-1, 1]:
		_rod(K, W[1], Vector3(0.65 + sx * 0.2, 0, -0.25), Vector3(0.65 + sx * 0.2, 0.38, -0.25), 0.03, 6)
	K.add(_box(0.18, 0.05, 0.08), iron, Vector3(0.58, 0.45, -0.25))   # Barrenform
	K.add(_box(0.14, 0.01, 0.04), K.mat(Color(0.08, 0.08, 0.08), 0.9), Vector3(0.58, 0.476, -0.25))
	K.add(_cyl(0.06, 0.06, 0.05, 14), iron, Vector3(0.78, 0.45, -0.25))   # Ringform
	K.add(_tor(0.022, 0.034, 14), K.mat(Color(0.98, 0.78, 0.28), 0.3, 0.3), Vector3(0.78, 0.477, -0.25), Vector3.ZERO, Vector3(1, 0.4, 1))

# Prägestock: Eichenblock mit eingelassenem Unterstempel, Oberstempel, schwerer Prägehammer, Schrötlinge, Blechschere, Zählbrett
static func _praegestock(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var bark := K.mat(Color(0.33, 0.23, 0.15), 0.95)
	var iron := K.mat(Color(0.3, 0.3, 0.32), 0.45, 0.35)
	var iron2 := K.mat(Color(0.5, 0.51, 0.53), 0.3, 0.4)
	var gold := K.mat(Color(0.98, 0.78, 0.28), 0.3, 0.3)
	var handle := K.mat(Color(0.66, 0.5, 0.31), 0.8)
	K.add(_cyl(0.22, 0.25, 0.7, 16), bark, Vector3(0, 0.35, 0))
	K.add(_cyl(0.21, 0.21, 0.012, 16), K.mat(Color(0.62, 0.47, 0.3), 0.85), Vector3(0, 0.705, 0))
	K.add(_tor(0.23, 0.26, 18), iron, Vector3(0, 0.6, 0), Vector3.ZERO, Vector3(1, 0.5, 1))
	K.add(_cyl(0.04, 0.045, 0.06, 12), iron2, Vector3(0, 0.73, 0))   # Unterstempel
	K.add(_cyl(0.026, 0.026, 0.006, 16), gold, Vector3(0, 0.763, 0))   # Schrötling darauf
	K.add(_cyl(0.035, 0.035, 0.16, 12), iron, Vector3(0, 0.85, 0))   # Oberstempel
	K.add(_cyl(0.042, 0.035, 0.03, 12), iron2, Vector3(0, 0.94, 0))   # Pilzkopf
	# Prägehammer lehnt am Block
	_rod(K, handle, Vector3(0.3, 0.0, 0.15), Vector3(0.2, 0.6, 0.12), 0.02, 8)
	K.add(_box(0.09, 0.15, 0.09), iron, Vector3(0.18, 0.66, 0.115), Vector3(0, 0, -0.16))
	# Schrötlinge in Schale, Schere, Zählbrett mit Münzstapeln
	K.add(_cyl(0.11, 0.08, 0.05, 16), W[1], Vector3(-0.42, 0.72, 0.0))
	for i in 10:
		K.add(_cyl(0.026, 0.026, 0.006, 12), gold, Vector3(-0.42 + rng.randf_range(-0.06, 0.06), 0.75 + i * 0.002, rng.randf_range(-0.06, 0.06)), Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)))
	K.add(_box(0.5, 0.05, 0.36), W[0], Vector3(-0.42, 0.67, 0.0))   # Tisch
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_rod(K, W[2], Vector3(-0.42 + sx * 0.2, 0, sz * 0.14), Vector3(-0.42 + sx * 0.2, 0.65, sz * 0.14), 0.025, 6)
	_rod(K, iron, Vector3(-0.6, 0.71, 0.1), Vector3(-0.38, 0.71, 0.14), 0.008, 5)   # Blechschere
	_rod(K, iron, Vector3(-0.6, 0.71, 0.13), Vector3(-0.38, 0.71, 0.11), 0.008, 5)
	for s in 3:
		for i in 4 + s * 2:
			K.add(_cyl(0.026, 0.026, 0.006, 12), gold, Vector3(-0.3 + s * 0.0, 0.698 + i * 0.0065, -0.1 + s * 0.07))

# =====================================================================
# Gruppe 2: Feuer und Kessel – Bäckerei, Brauerei, Käserei, Räucherei, Metzger, Konditorei
# =====================================================================

# Fass-Helfer: Dauben-Fass liegend oder stehend
static func _barrel(K: Goods3D.Kit, pos: Vector3, h: float, r: float, lying: bool, W: Array, iron: String) -> void:
	# erst stehend gedacht, dann als Ganzes gedreht (liegend: um z gekippt)
	var B := Basis.from_euler(Vector3(0, 0, PI / 2)) if lying else Basis.IDENTITY
	for i in 14:
		var a := i * TAU / 14.0
		for sg in [-1, 0, 1]:
			var rr: float = r if sg == 0 else r * 0.92
			var lp := Vector3(sin(a) * rr, sg * h * 0.3, cos(a) * rr)
			var lb := Basis.from_euler(Vector3(-sg * 0.1, a, 0))
			K.add(_box(r * 0.45, h * 0.36, 0.02), W[i % 3], pos + B * lp, (B * lb).get_euler())
	for y in [-0.42, -0.15, 0.15, 0.42]:
		var rr: float = r * (1.0 - absf(y) * 0.18)
		K.add(_tor(rr - 0.004, rr + 0.012, 22), iron, pos + B * Vector3(0, y * h, 0), B.get_euler(), Vector3(1, 1, 1))
	for sgn in [-1, 1]:
		K.add(_cyl(r * 0.88, r * 0.88, 0.02, 18), W[1], pos + B * Vector3(0, sgn * h * 0.48, 0), B.get_euler())

# Backofen: gewölbter Holzbackofen aus Lehm auf gemauertem Sockel, Ofenmund mit Eisentür, Rauchloch,
# Holzschuppen-Dach, Glut im Ofen, Brotschieber und Ofenbesen angelehnt, Holzstapel
static func _backofen(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var stones := [K.mat(Color(0.42, 0.38, 0.34), 0.95), K.mat(Color(0.36, 0.33, 0.3), 0.95), K.mat(Color(0.47, 0.42, 0.36), 0.95)]
	var clay := K.mat(Color(0.6, 0.44, 0.3), 0.95)
	var clay2 := K.mat(Color(0.52, 0.37, 0.25), 0.95)
	var soot := K.mat(Color(0.12, 0.11, 0.1), 0.95)
	var glow := K.mat(Color(1.0, 0.45, 0.1), 0.6, 0.0, 3.0)
	var iron := K.mat(Color(0.25, 0.25, 0.27), 0.5, 0.3)
	var W := _woods(K)
	# Sockel aus Bruchstein (1,6 × 1,4 × 0,8)
	K.add(_box(1.56, 0.78, 1.36), stones[1], Vector3(0, 0.39, 0))
	for row in 4:
		for i in 7:
			var x := -0.68 + i * 0.23 + (0.11 if row % 2 else 0.0)
			if x > 0.72: continue
			K.add(_box(0.21, 0.17, 0.06), stones[(i + row) % 3], Vector3(x, 0.1 + row * 0.19, 0.69), Vector3(0, 0, rng.randf_range(-0.04, 0.04)))
	K.add(_box(1.64, 0.06, 1.44), stones[2], Vector3(0, 0.8, 0))
	# Kuppel aus Lehm (Halbkugel, leicht gestreckt), Streichspuren
	K.add(_sph(0.7, 22), clay, Vector3(0, 0.82, -0.05), Vector3.ZERO, Vector3(1.05, 0.78, 0.95))
	for i in 10:
		var a := rng.randf() * PI
		K.add(_box(0.015, 0.3, 0.06), clay2, Vector3(cos(a) * 0.62, 1.0 + rng.randf_range(0, 0.2), -0.05 - sin(a) * 0.5), Vector3(rng.randf_range(-0.4, 0.4), -a, 0))
	# Ofenmund vorne: Gewölbebogen aus Ziegeln, dunkle Öffnung, Glut, Eisentür angelehnt
	for i in 9:
		var a := PI * i / 8.0
		K.add(_box(0.1, 0.07, 0.12), K.mat(Color(0.58, 0.26, 0.16), 0.9), Vector3(cos(a) * 0.26, 0.86 + sin(a) * 0.24, 0.62), Vector3(0, 0, a + PI / 2))
	K.add(_cyl(0.22, 0.22, 0.1, 16), soot, Vector3(0, 0.86, 0.6), Vector3(PI / 2, 0, 0), Vector3(1, 1, 1))
	K.add(_box(0.44, 0.02, 0.3), soot, Vector3(0, 0.84, 0.55))
	for i in 8:
		K.add(_sph(0.035, 5), glow, Vector3(rng.randf_range(-0.15, 0.15), 0.86, 0.45 + rng.randf_range(-0.05, 0.05)))
	if not _w:   # Ofentür angelehnt (im Spiel beweglich)
		K.add(_box(0.38, 0.4, 0.03), iron, Vector3(0.45, 0.4 + 0.42, 0.74), Vector3(0, 0.2, 0.08))
		K.add(_box(0.06, 0.03, 0.04), iron, Vector3(0.45, 0.85, 0.77))
	# Rauchloch oben vorne mit kleinem Kamin
	K.add(_cyl(0.07, 0.09, 0.25, 10), clay2, Vector3(0, 1.4, 0.35))
	K.add(_tor(0.05, 0.08, 10), soot, Vector3(0, 1.53, 0.35))
	# Schutzdach auf vier Pfosten
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_rod(K, W[1], Vector3(sx * 0.95, 0, sz * 0.85), Vector3(sx * 0.95, 1.75, sz * 0.85), 0.05, 8)
	for sx in [-1, 1]:
		K.add(_box(1.0, 0.04, 2.0), W[0], Vector3(sx * 0.5, 1.95, 0), Vector3(0, 0, -sx * 0.38))
		for i in 8:
			K.add(_box(1.02, 0.02, 0.02), W[2], Vector3(sx * 0.5, 1.98, -0.9 + i * 0.26), Vector3(0, 0, -sx * 0.38))
	K.add(_box(0.06, 0.08, 2.05), W[1], Vector3(0, 2.15, 0))
	# Brotschieber (lang) und Ofenbesen lehnen am Pfosten
	_rod(K, W[2], Vector3(-0.92, 0.02, 1.0), Vector3(-0.98, 2.0, 0.85), 0.016, 6)
	K.add(_box(0.3, 0.012, 0.28), W[0], Vector3(-0.91, 0.18, 1.0), Vector3(PI / 2 - 0.05, 0, 0))
	_rod(K, W[1], Vector3(-0.78, 0.02, 1.0), Vector3(-0.86, 1.7, 0.86), 0.014, 6)
	for i in 8:
		_rod(K, K.mat(Color(0.62, 0.55, 0.32), 0.95), Vector3(-0.78, 0.02, 1.0), Vector3(-0.72 + i * 0.012 - 0.04, 0.3, 0.98), 0.006, 3)
	# Holzstapel seitlich
	for row in 3:
		for i in 5 - row:
			_rod(K, W[i % 3], Vector3(1.15 + row * 0.0, 0.07 + row * 0.12, -0.5 + i * 0.13 + row * 0.065), Vector3(1.55, 0.07 + row * 0.12, -0.5 + i * 0.13 + row * 0.065), 0.06, 7)

# Backtrog: Holzmulde auf Beinen mit Teig, Mehlsack daneben, Gärkörbe mit Laiben
static func _backtrog(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var dough := K.mat(Color(0.93, 0.85, 0.68), 0.9)
	var flour := K.mat(Color(0.96, 0.95, 0.9), 1.0)
	var sack := K.mat(Color(0.78, 0.68, 0.5), 1.0)
	var wick := K.mat(Color(0.62, 0.47, 0.28), 0.9)
	# Mulde: schräge Seitenbretter, Boden
	K.add(_box(1.1, 0.04, 0.32), W[1], Vector3(0, 0.7, 0))
	for sz in [-1, 1]:
		K.add(_box(1.14, 0.24, 0.04), W[0], Vector3(0, 0.8, sz * 0.22), Vector3(sz * 0.35, 0, 0))
	for sx in [-1, 1]:
		K.add(_box(0.04, 0.24, 0.5), W[2], Vector3(sx * 0.57, 0.8, 0))
		_rod(K, W[1], Vector3(sx * 0.45, 0, -0.18), Vector3(sx * 0.45, 0.7, -0.12), 0.035, 6)
		_rod(K, W[1], Vector3(sx * 0.45, 0, 0.18), Vector3(sx * 0.45, 0.7, 0.12), 0.035, 6)
	if not _w:
		K.add(_sph(0.24, 12), dough, Vector3(-0.15, 0.76, 0), Vector3.ZERO, Vector3(1.4, 0.4, 0.75))
	K.add(_box(0.3, 0.01, 0.2), flour, Vector3(0.25, 0.73, 0))
	# Mehlsack
	K.add(_sph(0.2, 12), sack, Vector3(0.85, 0.25, 0.1), Vector3.ZERO, Vector3(0.9, 1.3, 0.8))
	K.add(_cyl(0.07, 0.12, 0.12, 10), sack, Vector3(0.85, 0.55, 0.1))
	K.add(_tor(0.06, 0.08, 10), K.mat(Color(0.6, 0.5, 0.3), 0.9), Vector3(0.85, 0.52, 0.1))
	# Gärkörbe auf Brett mit Laiben
	K.add(_box(0.8, 0.04, 0.3), W[2], Vector3(-0.2, 0.35, 0.0))
	for i in 3:
		var p := Vector3(-0.45 + i * 0.25, 0.42, 0.0)
		K.add(_cyl(0.11, 0.09, 0.08, 14), wick, p)
		K.add(_sph(0.09, 10), dough, p + Vector3(0, 0.04, 0), Vector3.ZERO, Vector3(1, 0.45, 1))

# Sudkessel: gemauerter Feuerherd mit großem Kupferkessel (genietet), Rührpaddel, Holzdeckel halb offen, Dampf-Platzhalter, Schöpfkelle
static func _sudkessel(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var stones := [K.mat(Color(0.42, 0.38, 0.34), 0.95), K.mat(Color(0.36, 0.33, 0.3), 0.95), K.mat(Color(0.47, 0.42, 0.36), 0.95)]
	var copper := K.mat(Color(0.72, 0.4, 0.22), 0.35, 0.3)
	var copper2 := K.mat(Color(0.55, 0.32, 0.2), 0.4, 0.3)
	var wort := K.mat(Color(0.55, 0.33, 0.1), 0.15)
	var glow := K.mat(Color(1.0, 0.45, 0.1), 0.6, 0.0, 3.0)
	var soot := K.mat(Color(0.12, 0.11, 0.1), 0.95)
	var W := _woods(K)
	# runder Feuerherd
	for row in 4:
		for i in 12:
			var a := i * TAU / 12.0 + row * 0.26
			K.add(_box(0.24, 0.16, 0.12), stones[(i + row) % 3], Vector3(cos(a) * 0.55, 0.09 + row * 0.17, sin(a) * 0.55), Vector3(0, -a + PI / 2, 0))
	K.add(_box(0.3, 0.25, 0.14), soot, Vector3(0, 0.15, 0.56))   # Feuerloch
	for i in 6:
		K.add(_sph(0.04, 5), glow, Vector3(rng.randf_range(-0.1, 0.1), 0.08, 0.5))
	# Kessel
	K.add(_sph(0.56, 22), copper, Vector3(0, 0.85, 0), Vector3.ZERO, Vector3(1, 0.62, 1))
	K.add(_cyl(0.56, 0.56, 0.22, 24), copper, Vector3(0, 0.98, 0))
	K.add(_tor(0.55, 0.6, 26), copper2, Vector3(0, 1.09, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
	K.add(_cyl(0.54, 0.54, 0.01, 24), wort, Vector3(0, 1.05, 0))
	for i in 16:   # Nieten
		var a := i * TAU / 16.0
		K.add(_sph(0.012, 5), copper2, Vector3(cos(a) * 0.565, 0.98, sin(a) * 0.565))
	# Holzdeckel halb drauf
	K.add(_cyl(0.3, 0.3, 0.04, 16), W[0], Vector3(-0.28, 1.11, -0.05), Vector3(0, 0, 0.05), Vector3(1, 1, 1.6))
	_rod(K, W[2], Vector3(-0.4, 1.14, -0.05), Vector3(-0.16, 1.14, -0.05), 0.02, 6)
	if not _w:   # Rührpaddel im Kessel
		_rod(K, W[1], Vector3(0.18, 0.95, 0.1), Vector3(0.45, 1.9, 0.25), 0.02, 6)
		K.add(_box(0.1, 0.22, 0.02), W[1], Vector3(0.16, 0.95, 0.09), Vector3(0, 0.5, 0.28))
	# Schöpfkelle am Rand
	_rod(K, W[2], Vector3(0.5, 1.12, -0.25), Vector3(0.85, 1.4, -0.4), 0.012, 6)
	K.add(_sph(0.06, 10), copper2, Vector3(0.45, 1.1, -0.22), Vector3.ZERO, Vector3(1, 0.6, 1))
	# Hopfensack und Treppchen
	K.add(_sph(0.18, 12), K.mat(Color(0.7, 0.62, 0.45), 1.0), Vector3(0.85, 0.2, 0.45), Vector3.ZERO, Vector3(0.9, 1.2, 0.8))
	for i in 5:
		K.add(_sph(0.03, 6), K.mat(Color(0.55, 0.7, 0.3), 0.8), Vector3(0.82 + rng.randf_range(-0.05, 0.05), 0.44, 0.45 + rng.randf_range(-0.05, 0.05)), Vector3.ZERO, Vector3(1, 1.3, 1))
	K.add(_box(0.5, 0.3, 0.3), W[1], Vector3(-0.2, 0.15, 0.85))
	K.add(_box(0.5, 0.15, 0.3), W[0], Vector3(-0.2, 0.38, 0.75))

# Gärbottich: großer offener Holzbottich mit Eisenreifen, Schaum, Holzsteg, Zapfhahn, daneben Fasslager
static func _gaerbottich(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var iron := K.mat(Color(0.25, 0.25, 0.27), 0.5, 0.3)
	var foam := K.mat(Color(0.96, 0.92, 0.8), 0.9)
	var beer := K.mat(Color(0.75, 0.48, 0.12), 0.2)
	var brass := K.mat(Color(0.78, 0.6, 0.3), 0.4, 0.3)
	for i in 22:
		var a := i * TAU / 22.0
		K.add(_box(0.17, 0.95, 0.04), W[i % 3], Vector3(sin(a) * 0.55, 0.5, cos(a) * 0.55), Vector3(0.05, a, 0))
	for y in [0.15, 0.5, 0.85]:
		var rr: float = 0.55 + y * 0.03
		K.add(_tor(rr, rr + 0.025, 26), iron, Vector3(0, y, 0), Vector3.ZERO, Vector3(1, 1.6, 1))
	K.add(_cyl(0.56, 0.56, 0.01, 22), beer, Vector3(0, 0.92, 0))
	for i in 26:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.5
		K.add(_sph(rng.randf_range(0.04, 0.07), 7), foam, Vector3(cos(a) * r, 0.93, sin(a) * r), Vector3.ZERO, Vector3(1, 0.45, 1))
	_rod(K, brass, Vector3(0, 0.15, 0.56), Vector3(0, 0.15, 0.7), 0.02, 8)   # Zapfhahn
	K.add(_box(0.03, 0.06, 0.02), brass, Vector3(0, 0.19, 0.69))
	# Holzsteg zum Hineinschauen
	K.add(_box(0.5, 0.05, 0.3), W[2], Vector3(-0.85, 0.5, 0))
	for sx in [-1, 1]:
		_rod(K, W[1], Vector3(-0.85 + sx * 0.2, 0, 0), Vector3(-0.85 + sx * 0.2, 0.48, 0), 0.03, 6)
	# Fasslager daneben: zwei liegende Fässer auf Bock
	K.add(_box(0.12, 0.12, 1.0), W[1], Vector3(0.95, 0.06, -0.1))
	K.add(_box(0.12, 0.12, 1.0), W[1], Vector3(1.35, 0.06, -0.1))
	for i in 2:
		_barrel(K, Vector3(1.15, 0.38, -0.38 + i * 0.56), 0.55, 0.24, true, W, iron)

# Maischbottich + Kühlschiff (Deko der Brauerei)
static func _kuehlschiff(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var iron := K.mat(Color(0.25, 0.25, 0.27), 0.5, 0.3)
	var wort := K.mat(Color(0.55, 0.33, 0.1), 0.15)
	# flache Kühlwanne auf Böcken
	K.add(_box(1.6, 0.04, 0.9), W[1], Vector3(0, 0.62, 0))
	for sz in [-1, 1]:
		K.add(_box(1.6, 0.14, 0.04), W[0], Vector3(0, 0.69, sz * 0.45))
	for sx in [-1, 1]:
		K.add(_box(0.04, 0.14, 0.9), W[0], Vector3(sx * 0.8, 0.69, 0))
		for sz in [-1, 1]:
			_rod(K, W[2], Vector3(sx * 0.65, 0, sz * 0.35), Vector3(sx * 0.65, 0.6, sz * 0.35), 0.04, 6)
	K.add(_box(1.54, 0.01, 0.84), wort, Vector3(0, 0.7, 0))
	# Maischbottich daneben mit Maischholz
	var mx := -1.25
	for i in 16:
		var a := i * TAU / 16.0
		K.add(_box(0.14, 0.7, 0.04), W[i % 3], Vector3(mx + sin(a) * 0.38, 0.36, cos(a) * 0.38), Vector3(0, a, 0))
	for y in [0.12, 0.6]:
		K.add(_tor(0.38, 0.4, 20), iron, Vector3(mx, y, 0), Vector3.ZERO, Vector3(1, 1.6, 1))
	K.add(_cyl(0.37, 0.37, 0.01, 18), K.mat(Color(0.82, 0.68, 0.42), 0.8), Vector3(mx, 0.66, 0))
	_rod(K, W[2], Vector3(mx + 0.05, 0.6, 0.05), Vector3(mx + 0.35, 1.5, 0.2), 0.02, 6)
	K.add(_box(0.12, 0.25, 0.03), W[2], Vector3(mx + 0.03, 0.6, 0.04), Vector3(0, 0.5, 0.3))

# Käsekessel: Kupferkessel am Schwenkgalgen über offenem Feuer, Käseharfe, Bruch im Kessel
static func _kaesekessel(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var stones := [K.mat(Color(0.42, 0.38, 0.34), 0.95), K.mat(Color(0.36, 0.33, 0.3), 0.95)]
	var copper := K.mat(Color(0.72, 0.4, 0.22), 0.35, 0.3)
	var copper2 := K.mat(Color(0.55, 0.32, 0.2), 0.4, 0.3)
	var milk := K.mat(Color(0.97, 0.95, 0.86), 0.5)
	var curd := K.mat(Color(0.98, 0.92, 0.7), 0.8)
	var glow := K.mat(Color(1.0, 0.45, 0.1), 0.6, 0.0, 3.0)
	var iron := K.mat(Color(0.25, 0.25, 0.27), 0.5, 0.3)
	var W := _woods(K)
	for i in 10:   # Feuerstelle (Steinkranz)
		var a := i * TAU / 10.0
		K.add(_sph(0.09, 6), stones[i % 2], Vector3(cos(a) * 0.38, 0.05, sin(a) * 0.38), Vector3(rng.randf(), rng.randf(), 0), Vector3(1.3, 0.8, 1))
	for i in 5:
		_rod(K, W[i % 3], Vector3(cos(i * 1.3) * 0.25, 0.04, sin(i * 1.3) * 0.25), Vector3(-cos(i * 1.3) * 0.05, 0.12, -sin(i * 1.3) * 0.05), 0.03, 6)
	for i in 7:
		K.add(_sph(0.035, 5), glow, Vector3(rng.randf_range(-0.12, 0.12), 0.08, rng.randf_range(-0.12, 0.12)))
	# Schwenkgalgen
	_rod(K, W[1], Vector3(-0.65, 0, 0), Vector3(-0.65, 1.5, 0), 0.06, 8)
	_rod(K, W[2], Vector3(-0.7, 1.42, 0), Vector3(0.1, 1.42, 0), 0.04, 8)
	_rod(K, W[2], Vector3(-0.65, 1.0, 0), Vector3(-0.3, 1.42, 0), 0.03, 6)
	_rod(K, iron, Vector3(0.0, 1.42, 0), Vector3(0.0, 1.05, 0), 0.01, 5)
	# Kessel am Bügel
	K.add(_sph(0.38, 20), copper, Vector3(0, 0.55, 0), Vector3.ZERO, Vector3(1, 0.75, 1))
	K.add(_cyl(0.38, 0.38, 0.18, 22), copper, Vector3(0, 0.66, 0))
	K.add(_tor(0.37, 0.41, 22), copper2, Vector3(0, 0.75, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
	K.add(_cyl(0.36, 0.36, 0.01, 20), milk, Vector3(0, 0.72, 0))
	for i in 14:
		K.add(_box(0.05, 0.03, 0.05), curd, Vector3(rng.randf_range(-0.25, 0.25), 0.735, rng.randf_range(-0.25, 0.25)), Vector3(0, rng.randf(), 0))
	K.add(_tor(0.36, 0.38, 22), iron, Vector3(0, 0.95, 0), Vector3(PI / 2, 0, 0), Vector3(1, 1, 0.75))   # Bügel
	# Käseharfe (Rahmen mit Drähten) lehnt am Galgen
	var hp := Vector3(-0.55, 0.0, 0.3)
	_rod(K, W[2], hp, hp + Vector3(0.05, 1.3, 0), 0.015, 6)
	K.add(_box(0.3, 0.02, 0.02), W[2], hp + Vector3(0.12, 0.25, 0))
	K.add(_box(0.3, 0.02, 0.02), W[2], hp + Vector3(0.12, 0.65, 0))
	K.add(_box(0.02, 0.42, 0.02), W[2], hp + Vector3(0.27, 0.45, 0))
	for i in 6:
		_rod(K, iron, hp + Vector3(0.03 + i * 0.045, 0.25, 0), hp + Vector3(0.03 + i * 0.045, 0.65, 0), 0.003, 3)

# Käsepresse + Reifebrett: Hebelpresse mit Stein-Gewicht über zwei Käseformen, Regal mit reifenden Laiben
static func _kaesepresse(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var cheese := K.mat(Color(0.95, 0.8, 0.4), 0.7)
	var rind := K.mat(Color(0.85, 0.58, 0.2), 0.6)
	var stone := K.mat(Color(0.5, 0.47, 0.42), 0.95)
	var cloth := K.mat(Color(0.92, 0.9, 0.82), 1.0)
	# Pressbank
	K.add(_box(1.0, 0.08, 0.45), W[0], Vector3(0, 0.6, 0))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_rod(K, W[1], Vector3(sx * 0.42, 0, sz * 0.17), Vector3(sx * 0.42, 0.58, sz * 0.17), 0.04, 6)
	K.add(_box(0.08, 0.8, 0.08), W[1], Vector3(-0.55, 0.95, 0))   # Säule
	_rod(K, W[2], Vector3(-0.58, 1.1, 0), Vector3(0.55, 0.88, 0), 0.04, 8)   # Pressbaum
	K.add(_box(0.24, 0.2, 0.24), stone, Vector3(0.5, 0.75, 0), Vector3(0, 0.3, 0))   # Gewicht
	_rod(K, K.mat(Color(0.75, 0.66, 0.48), 0.95), Vector3(0.5, 0.88, 0), Vector3(0.5, 0.86, 0), 0.01, 4)
	for i in 2:   # Formen mit Tuch und Pressdeckel
		var x := -0.15 + i * 0.32
		K.add(_cyl(0.13, 0.13, 0.14, 16), W[2], Vector3(x, 0.71, 0))
		K.add(_cyl(0.135, 0.135, 0.03, 16), cloth, Vector3(x, 0.79, 0))
		K.add(_cyl(0.11, 0.11, 0.03, 14), W[1], Vector3(x, 0.82, 0))
		_rod(K, W[1], Vector3(x, 0.83, 0), Vector3(x, 0.96 - i * 0.07, 0), 0.025, 6)
	# Reifebrett-Regal dahinter
	for sx in [-1, 1]:
		_rod(K, W[1], Vector3(sx * 0.55, 0, -0.55), Vector3(sx * 0.55, 1.6, -0.55), 0.035, 6)
	for k in 3:
		K.add(_box(1.15, 0.03, 0.3), W[k], Vector3(0, 0.45 + k * 0.5, -0.55))
		for i in 4:
			var p := Vector3(-0.39 + i * 0.26, 0.52 + k * 0.5, -0.55)
			K.add(_cyl(0.11, 0.11, 0.1, 16), rind, p)
			K.add(_cyl(0.1, 0.1, 0.002, 14), cheese if (i + k) % 3 == 0 else rind, p + Vector3(0, 0.051, 0))

# Räucherofen: gemauerte Räucherkammer mit Holztür, Fischspieße auf Stangen sichtbar durch offene Klappe, Rauch-Kamin, Feuerloch unten
static func _raeucherofen(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var stones := [K.mat(Color(0.42, 0.38, 0.34), 0.95), K.mat(Color(0.36, 0.33, 0.3), 0.95), K.mat(Color(0.47, 0.42, 0.36), 0.95)]
	var soot := K.mat(Color(0.1, 0.09, 0.08), 0.95)
	var glow := K.mat(Color(1.0, 0.45, 0.1), 0.6, 0.0, 3.0)
	var fish := K.mat(Color(0.72, 0.46, 0.18), 0.45, 0.1)
	var W := _woods(K)
	var iron := K.mat(Color(0.25, 0.25, 0.27), 0.5, 0.3)
	# Kammer 1,0 × 1,8 × 0,9 (Rückwand + Seiten), Front offen mit Tür
	for row in 9:
		for sx in [-1, 1]:
			K.add(_box(0.12, 0.19, 0.9), stones[(row + (1 if sx > 0 else 0)) % 3], Vector3(sx * 0.5, 0.1 + row * 0.2, 0))
		K.add(_box(1.12, 0.19, 0.12), stones[row % 3], Vector3(0, 0.1 + row * 0.2, -0.45))
	K.add(_box(1.2, 0.08, 1.0), stones[2], Vector3(0, 1.85, 0))   # Deckplatte
	K.add(_cyl(0.12, 0.15, 0.5, 8), stones[1], Vector3(0, 2.12, -0.15))   # Kamin
	K.add(_cyl(0.18, 0.18, 0.04, 8), stones[2], Vector3(0, 2.38, -0.15))
	K.add(_box(0.9, 1.7, 0.02), soot, Vector3(0, 0.95, -0.38))   # verrußte Innenwand
	# Feuerloch unten mit Glut, Buchenholz
	K.add(_box(0.88, 0.3, 0.8), soot, Vector3(0, 0.16, 0.0))
	for i in 9:
		K.add(_sph(0.035, 5), glow, Vector3(rng.randf_range(-0.3, 0.3), 0.12, rng.randf_range(-0.2, 0.25)))
	# Fischstangen mit hängenden Fischen (3 Ebenen)
	for lv in (0 if _w else 3):
		var y := 1.65 - lv * 0.38
		_rod(K, W[2], Vector3(-0.45, y, 0.1), Vector3(0.45, y, 0.1), 0.012, 6)
		for i in 5:
			var x := -0.32 + i * 0.16
			K.add(_sph(0.05, 8), fish, Vector3(x, y - 0.14, 0.1), Vector3.ZERO, Vector3(0.5, 2.4, 0.35))
			K.add(_box(0.06, 0.04, 0.005), fish, Vector3(x, y - 0.025, 0.1))
	if not _w:   # Holztür halb offen
		K.add(_box(0.5, 1.45, 0.04), W[0], Vector3(0.62, 0.95, 0.62), Vector3(0, -1.2, 0))
		for i in 3:
			K.add(_box(0.52, 0.06, 0.05), W[1], Vector3(0.62, 0.45 + i * 0.5, 0.64), Vector3(0, -1.2, 0))
	K.add(_box(0.1, 0.03, 0.03), iron, Vector3(-0.42, 1.0, 0.47))

# Spießbank: Arbeitstisch zum Ausnehmen, Fischkorb, Spieße, Messer, Eimer
static func _spiessbank(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var fish := K.mat(Color(0.55, 0.6, 0.66), 0.3, 0.2)
	var belly := K.mat(Color(0.88, 0.86, 0.8), 0.4)
	var wick := K.mat(Color(0.62, 0.47, 0.28), 0.9)
	var iron := K.mat(Color(0.55, 0.56, 0.58), 0.3, 0.4)
	K.add(_box(1.2, 0.07, 0.5), W[0], Vector3(0, 0.78, 0))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_rod(K, W[1], Vector3(sx * 0.52, 0, sz * 0.2), Vector3(sx * 0.52, 0.76, sz * 0.2), 0.035, 6)
	for i in 3:   # ausgenommene Fische
		K.add(_sph(0.05, 8), fish, Vector3(-0.35 + i * 0.16, 0.84, -0.05), Vector3(0, 0.2 * i, 0), Vector3(3.0, 0.5, 0.8))
		K.add(_box(0.18, 0.004, 0.03), belly, Vector3(-0.35 + i * 0.16, 0.865, -0.05), Vector3(0, 0.2 * i, 0))
	K.add(_box(0.18, 0.006, 0.03), iron, Vector3(0.2, 0.825, 0.12), Vector3(0, 0.5, 0))   # Messer
	_rod(K, W[2], Vector3(0.28, 0.825, 0.17), Vector3(0.36, 0.825, 0.22), 0.012, 6)
	for i in 6:   # Spieße
		_rod(K, W[2], Vector3(0.25, 0.83, -0.18 + i * 0.03), Vector3(0.55, 0.83, -0.2 + i * 0.03), 0.005, 4)
	# Fischkorb und Eimer
	K.add(_cyl(0.22, 0.18, 0.28, 16), wick, Vector3(-0.85, 0.14, 0.1))
	for i in 5:
		K.add(_sph(0.045, 8), fish, Vector3(-0.85 + rng.randf_range(-0.1, 0.1), 0.3, 0.1 + rng.randf_range(-0.1, 0.1)), Vector3(0, rng.randf() * 3, 0), Vector3(3.0, 0.6, 0.9))
	K.add(_cyl(0.14, 0.12, 0.25, 14), W[1], Vector3(0.85, 0.125, 0.05))
	K.add(_cyl(0.13, 0.13, 0.01, 14), K.mat(Color(0.3, 0.32, 0.3), 0.1), Vector3(0.85, 0.23, 0.05))

# Schlachttisch + Pökelfass: schwerer Hackklotz-Tisch mit Beil und Messern, Fleischhaken-Gestell mit Keulen, Pökelfass mit Salz
static func _schlachttisch(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var iron := K.mat(Color(0.55, 0.56, 0.58), 0.3, 0.4)
	var iron2 := K.mat(Color(0.25, 0.25, 0.27), 0.5, 0.3)
	var meat := K.mat(Color(0.75, 0.32, 0.3), 0.6)
	var fat := K.mat(Color(0.95, 0.88, 0.82), 0.7)
	var salt := K.mat(Color(0.97, 0.97, 0.95), 1.0)
	K.add(_box(1.2, 0.14, 0.6), W[0], Vector3(0, 0.78, 0))   # dicke Platte
	for i in 4:
		K.add(_box(1.2, 0.002, 0.003), W[1], Vector3(0, 0.851, -0.25 + i * 0.15))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			K.add(_box(0.12, 0.72, 0.12), W[1], Vector3(sx * 0.5, 0.36, sz * 0.22))
	if not _w:   # Keule und Beil (im Spiel beweglich)
		K.add(_sph(0.15, 12), meat, Vector3(-0.2, 0.9, 0), Vector3(0, 0.3, 0), Vector3(1.5, 0.6, 1))
		K.add(_sph(0.14, 12), fat, Vector3(-0.2, 0.92, 0.04), Vector3(0, 0.3, 0), Vector3(1.4, 0.5, 0.6))
		K.add(_box(0.14, 0.11, 0.01), iron, Vector3(0.3, 0.92, 0.0), Vector3(0, 0, 0))
		_rod(K, W[2], Vector3(0.3, 0.86, 0), Vector3(0.55, 0.86, 0.1), 0.015, 6)
	K.add(_box(0.2, 0.006, 0.03), iron, Vector3(0.15, 0.857, 0.2), Vector3(0, 0.3, 0))   # Messer
	# Hakengestell mit Keulen
	for sx in [-1, 1]:
		_rod(K, W[1], Vector3(sx * 0.55, 0, -0.65), Vector3(sx * 0.55, 1.9, -0.65), 0.04, 6)
	_rod(K, W[2], Vector3(-0.6, 1.85, -0.65), Vector3(0.6, 1.85, -0.65), 0.035, 6)
	for i in 3:
		var x := -0.3 + i * 0.3
		_rod(K, iron2, Vector3(x, 1.85, -0.65), Vector3(x, 1.65, -0.65), 0.008, 4)
		K.add(_sph(0.13, 12), meat, Vector3(x, 1.45, -0.65), Vector3.ZERO, Vector3(0.9, 1.6, 0.8))
		K.add(_sph(0.12, 12), fat, Vector3(x, 1.47, -0.6), Vector3.ZERO, Vector3(0.8, 1.5, 0.5))
	# Pökelfass mit Salz
	_barrel(K, Vector3(0.95, 0.35, 0.1), 0.7, 0.28, false, W, iron2)
	K.add(_cyl(0.25, 0.25, 0.02, 16), salt, Vector3(0.95, 0.68, 0.1))
	K.add(_sph(0.05, 8), meat, Vector3(0.9, 0.7, 0.05), Vector3.ZERO, Vector3(1.6, 0.5, 1))

# Rauchkammer: Holz-Räucherhäuschen mit Schindeldach, offene Tür, Schinken hängen im Rauch, Rauchöffnung
static func _rauchkammer(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var soot := K.mat(Color(0.12, 0.1, 0.09), 0.95)
	var ham := K.mat(Color(0.55, 0.25, 0.15), 0.55)
	var ham2 := K.mat(Color(0.42, 0.2, 0.12), 0.55)
	var glow := K.mat(Color(1.0, 0.45, 0.1), 0.6, 0.0, 3.0)
	var stones := [K.mat(Color(0.42, 0.38, 0.34), 0.95), K.mat(Color(0.36, 0.33, 0.3), 0.95)]
	for i in 6:   # Steinsockel
		for sx in [-1, 1]:
			K.add(_box(0.2, 0.25, 0.2), stones[i % 2], Vector3(sx * 0.45, 0.12, -0.45 + i * 0.18))
	for sx in [-1, 1]:   # Bretterwände
		for i in 6:
			K.add(_box(0.03, 1.5, 0.16), W[i % 3], Vector3(sx * 0.5, 1.0, -0.42 + i * 0.165))
	for i in 7:
		K.add(_box(0.15, 1.5, 0.03), W[i % 3], Vector3(-0.45 + i * 0.15, 1.0, -0.5))
	K.add(_box(1.0, 1.5, 0.02), soot, Vector3(0, 1.0, -0.47))
	for sx in [-1, 1]:   # Satteldach
		K.add(_box(0.7, 0.04, 1.2), W[1], Vector3(sx * 0.32, 1.92, 0), Vector3(0, 0, -sx * 0.6))
		for k in 6:
			K.add(_box(0.72, 0.012, 0.2), W[(k + 1) % 3], Vector3(sx * 0.32, 1.95, -0.5 + k * 0.2), Vector3(0, 0, -sx * 0.6))
	K.add(_box(0.2, 0.15, 0.2), W[0], Vector3(0, 2.18, 0))   # Rauchhaube
	# Schinken an Stange
	_rod(K, W[2], Vector3(-0.45, 1.6, 0.0), Vector3(0.45, 1.6, 0.0), 0.02, 6)
	for i in (0 if _w else 3):
		var x := -0.28 + i * 0.28
		_rod(K, K.mat(Color(0.75, 0.66, 0.48), 0.95), Vector3(x, 1.6, 0), Vector3(x, 1.42, 0), 0.006, 4)
		K.add(_sph(0.12, 12), ham, Vector3(x, 1.2, 0), Vector3.ZERO, Vector3(0.9, 1.7, 0.75))
		K.add(_sph(0.11, 10), ham2, Vector3(x, 1.08, 0.02), Vector3.ZERO, Vector3(0.8, 1.0, 0.7))
	# Glut unten, offene Tür
	for i in 6:
		K.add(_sph(0.03, 5), glow, Vector3(rng.randf_range(-0.25, 0.25), 0.3, rng.randf_range(-0.25, 0.25)))
	K.add(_box(0.5, 1.4, 0.04), W[0], Vector3(0.6, 1.0, 0.65), Vector3(0, -1.3, 0))

# Rührtisch der Konditorei: Tisch mit Rührschüssel und Kochlöffel, Honigtopf, Milchkrug, Eier, Teigrolle, Kuchen auf Gitter
static func _ruehrtisch(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var crock := K.mat(Color(0.78, 0.66, 0.5), 0.6)
	var crock2 := K.mat(Color(0.35, 0.45, 0.6), 0.5)
	var dough := K.mat(Color(0.95, 0.85, 0.6), 0.8)
	var honey := K.mat(Color(0.93, 0.62, 0.12), 0.2)
	var egg := K.mat(Color(0.96, 0.92, 0.85), 0.6)
	var cake := K.mat(Color(0.86, 0.62, 0.34), 0.8)
	var cream := K.mat(Color(0.99, 0.97, 0.92), 0.7)
	K.add(_box(1.3, 0.06, 0.6), W[0], Vector3(0, 0.82, 0))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_rod(K, W[1], Vector3(sx * 0.58, 0, sz * 0.25), Vector3(sx * 0.58, 0.8, sz * 0.25), 0.035, 6)
	K.add(_box(1.2, 0.03, 0.5), W[2], Vector3(0, 0.25, 0))
	if not _w:   # Rührschüssel mit Teig und Löffel
		K.add(_sph(0.18, 16), crock2, Vector3(-0.3, 0.95, 0), Vector3.ZERO, Vector3(1, 0.65, 1))
		K.add(_cyl(0.17, 0.17, 0.01, 16), dough, Vector3(-0.3, 1.0, 0))
		_rod(K, W[2], Vector3(-0.3, 0.98, 0), Vector3(-0.15, 1.3, 0.08), 0.012, 6)
	# Honigtopf, Milchkrug, Eierkorb, Teigrolle
	K.add(_cyl(0.07, 0.08, 0.14, 12), crock, Vector3(0.15, 0.92, -0.15))
	K.add(_cyl(0.065, 0.065, 0.01, 12), honey, Vector3(0.15, 0.995, -0.15))
	K.add(_cyl(0.06, 0.08, 0.2, 12), crock, Vector3(0.35, 0.95, -0.1))
	K.add(_tor(0.03, 0.045, 8), crock, Vector3(0.43, 0.97, -0.1), Vector3(PI / 2, 0, 0))
	K.add(_cyl(0.1, 0.08, 0.07, 12), K.mat(Color(0.62, 0.47, 0.28), 0.9), Vector3(0.25, 0.885, 0.15))
	for i in 4:
		K.add(_sph(0.025, 8), egg, Vector3(0.22 + (i % 2) * 0.05, 0.93, 0.13 + (i / 2) * 0.05), Vector3.ZERO, Vector3(1, 1.3, 1))
	_rod(K, W[1], Vector3(-0.05, 0.87, 0.18), Vector3(0.12, 0.87, 0.2), 0.025, 10)
	# Kuchen auf Gitter
	K.add(_box(0.3, 0.01, 0.3), K.mat(Color(0.3, 0.3, 0.32), 0.5, 0.3), Vector3(0.5, 0.86, 0.12))
	if not _w:
		K.add(_cyl(0.12, 0.12, 0.08, 18), cake, Vector3(0.5, 0.905, 0.12))
		K.add(_cyl(0.12, 0.12, 0.02, 18), cream, Vector3(0.5, 0.955, 0.12))

# =====================================================================
# Gruppe 3: Holz und Fasern – Weberei, Schneiderei, Seilerei, Bogenbauer, Waffenschnitzer, Wagner
# =====================================================================

# Spinnrad: Flügelspinnrad mit Speichenrad, Tritt, Pleuel, Spinnflügel mit Spule, Wollvorrat am Rocken
static func _spinnrad(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var wool := K.mat(Color(0.95, 0.93, 0.86), 1.0)
	var yarn := K.mat(Color(0.88, 0.82, 0.68), 0.9)
	# Bank (schräg) auf drei gedrechselten Beinen
	K.add(_box(0.75, 0.06, 0.22), W[0], Vector3(0, 0.42, 0), Vector3(0, 0, 0.12))
	_rod(K, W[1], Vector3(-0.32, 0, -0.1), Vector3(-0.3, 0.38, -0.05), 0.022, 8)
	_rod(K, W[1], Vector3(-0.32, 0, 0.1), Vector3(-0.3, 0.38, 0.05), 0.022, 8)
	_rod(K, W[1], Vector3(0.38, 0, 0), Vector3(0.33, 0.47, 0), 0.022, 8)
	# Radstützen + Speichenrad
	for sz in [-1, 1]:
		_rod(K, W[2], Vector3(-0.2, 0.42, sz * 0.06), Vector3(-0.2, 0.92, sz * 0.06), 0.02, 8)
	var c := Vector3(-0.2, 0.78, 0)
	if not _w:
		K.add(_tor(0.27, 0.3, 32), W[0], c, Vector3(PI / 2, 0, 0), Vector3(1, 1.6, 1))
		for i in 10:
			var a := i * TAU / 10.0
			_rod(K, W[1], c, c + Vector3(cos(a) * 0.27, sin(a) * 0.27, 0), 0.007, 5)
		K.add(_cyl(0.035, 0.035, 0.08, 12), W[2], c, Vector3(PI / 2, 0, 0))
	# Treibschnur zum Flügel
	_rod(K, yarn, c + Vector3(0, 0.3, 0), Vector3(0.22, 0.75, 0), 0.003, 3)
	_rod(K, yarn, c + Vector3(0, -0.3, 0), Vector3(0.22, 0.69, 0), 0.003, 3)
	# Flügelbock mit Spule
	_rod(K, W[2], Vector3(0.18, 0.47, 0), Vector3(0.18, 0.72, 0), 0.02, 6)
	_rod(K, W[2], Vector3(0.36, 0.47, 0), Vector3(0.36, 0.72, 0), 0.02, 6)
	_rod(K, W[1], Vector3(0.15, 0.72, 0), Vector3(0.42, 0.72, 0), 0.012, 6)
	if not _w:
		K.add(_cyl(0.035, 0.035, 0.1, 12), yarn, Vector3(0.27, 0.72, 0), Vector3(0, 0, PI / 2))
	K.add(_box(0.12, 0.08, 0.01), W[0], Vector3(0.3, 0.72, 0.0))
	# Tritt + Pleuel
	K.add(_box(0.3, 0.02, 0.14), W[1], Vector3(-0.15, 0.06, 0), Vector3(0, 0, 0.12))
	_rod(K, W[2], Vector3(-0.1, 0.08, 0), c + Vector3(0.04, -0.03, 0), 0.008, 5)
	# Rocken mit Wolle
	_rod(K, W[2], Vector3(0.38, 0.47, 0.08), Vector3(0.45, 1.1, 0.12), 0.012, 6)
	if not _w:
		K.add(_sph(0.09, 10), wool, Vector3(0.45, 1.05, 0.12), Vector3.ZERO, Vector3(0.8, 1.4, 0.8))

# Webstuhl: Trittwebstuhl mit Rahmen, Kettbaum, Warenbaum mit Stoff, zwei Schäften, Weblade, Tritten, Bank, Schiffchen
static func _webstuhl(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var warp := K.mat(Color(0.88, 0.84, 0.72), 0.9)
	var cloth := K.mat(Color(0.82, 0.75, 0.6), 0.95)
	var stripe := K.mat(Color(0.32, 0.42, 0.62), 0.95)
	var L := 1.0
	var D := 1.2
	for sx in [-1, 1]:   # Seitenrahmen
		_rod(K, W[0], Vector3(sx * L * 0.5, 0, -D * 0.5), Vector3(sx * L * 0.5, 1.6, -D * 0.5), 0.04, 6)
		_rod(K, W[0], Vector3(sx * L * 0.5, 0, D * 0.5), Vector3(sx * L * 0.5, 1.0, D * 0.5), 0.04, 6)
		_rod(K, W[1], Vector3(sx * L * 0.5, 0.95, -D * 0.5), Vector3(sx * L * 0.5, 0.95, D * 0.5), 0.035, 6)
		_rod(K, W[1], Vector3(sx * L * 0.5, 0.15, -D * 0.5), Vector3(sx * L * 0.5, 0.15, D * 0.5), 0.03, 6)
		_rod(K, W[2], Vector3(sx * L * 0.5, 1.6, -D * 0.5), Vector3(sx * L * 0.5, 1.6, 0.1), 0.03, 6)
	_rod(K, W[2], Vector3(-L * 0.5, 1.6, 0.1), Vector3(L * 0.5, 1.6, 0.1), 0.03, 6)
	# Kettbaum hinten, Brustbaum + Warenbaum vorn
	_rod(K, W[1], Vector3(-L * 0.48, 0.85, -D * 0.5), Vector3(L * 0.48, 0.85, -D * 0.5), 0.06, 12)
	K.add(_cyl(0.075, 0.075, L * 0.8, 14), warp, Vector3(0, 0.85, -D * 0.5), Vector3(0, 0, PI / 2))
	_rod(K, W[1], Vector3(-L * 0.48, 0.95, D * 0.5), Vector3(L * 0.48, 0.95, D * 0.5), 0.035, 8)
	_rod(K, W[1], Vector3(-L * 0.48, 0.55, D * 0.45), Vector3(L * 0.48, 0.55, D * 0.45), 0.05, 12)
	K.add(_cyl(0.07, 0.07, L * 0.8, 14), cloth, Vector3(0, 0.55, D * 0.45), Vector3(0, 0, PI / 2))
	# Kettfäden
	for i in 24:
		var x := -L * 0.38 + i * (L * 0.76 / 23.0)
		_rod(K, warp, Vector3(x, 0.92, -D * 0.5), Vector3(x, 0.93, 0.1), 0.003, 3)
	# gewebter Stoff zwischen Lade und Brustbaum
	K.add(_box(L * 0.78, 0.008, 0.4), cloth, Vector3(0, 0.94, D * 0.5 - 0.22))
	for k in 3:
		K.add(_box(L * 0.78, 0.009, 0.03), stripe, Vector3(0, 0.941, D * 0.5 - 0.1 - k * 0.12))
	# Schäfte (2) am Oberbalken
	for k in 2:
		var z := -0.1 + k * 0.12
		K.add(_box(L * 0.82, 0.04, 0.02), W[2], Vector3(0, 1.15, z))
		K.add(_box(L * 0.82, 0.04, 0.02), W[2], Vector3(0, 0.72, z))
		_rod(K, warp, Vector3(-0.3, 1.17, z), Vector3(-0.3, 1.58, z), 0.004, 3)
		_rod(K, warp, Vector3(0.3, 1.17, z), Vector3(0.3, 1.58, z), 0.004, 3)
	# Weblade (hängend)
	if not _w:
		_rod(K, W[0], Vector3(-L * 0.45, 1.58, 0.15), Vector3(-L * 0.45, 0.88, 0.25), 0.02, 6)
		_rod(K, W[0], Vector3(L * 0.45, 1.58, 0.15), Vector3(L * 0.45, 0.88, 0.25), 0.02, 6)
		K.add(_box(L * 0.92, 0.07, 0.06), W[1], Vector3(0, 0.88, 0.25))
		K.add(_sph(0.03, 8), W[2], Vector3(0.2, 0.945, 0.35), Vector3.ZERO, Vector3(3.5, 0.8, 1))
	# Tritte und Bank
	for k in 2:
		K.add(_box(0.08, 0.03, 0.6), W[1], Vector3(-0.1 + k * 0.2, 0.08, 0.15), Vector3(-0.1, 0, 0))
	K.add(_box(L * 0.9, 0.05, 0.25), W[0], Vector3(0, 0.55, D * 0.5 + 0.35))
	for sx in [-1, 1]:
		_rod(K, W[2], Vector3(sx * 0.38, 0, D * 0.5 + 0.35), Vector3(sx * 0.38, 0.53, D * 0.5 + 0.35), 0.03, 6)

# Waschzuber + Trockenleine: Wolle waschen und trocknen
static func _waschzuber(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var iron := K.mat(Color(0.25, 0.25, 0.27), 0.5, 0.3)
	var water := K.mat(Color(0.35, 0.45, 0.5), 0.05)
	var wool := K.mat(Color(0.95, 0.93, 0.86), 1.0)
	var wool2 := K.mat(Color(0.88, 0.85, 0.76), 1.0)
	for i in 14:
		var a := i * TAU / 14.0
		K.add(_box(0.12, 0.4, 0.03), W[i % 3], Vector3(sin(a) * 0.34, 0.2, cos(a) * 0.34), Vector3(0, a, 0))
	for y in [0.08, 0.32]:
		K.add(_tor(0.34, 0.36, 20), iron, Vector3(0, y, 0), Vector3.ZERO, Vector3(1, 1.5, 1))
	K.add(_cyl(0.33, 0.33, 0.01, 18), water, Vector3(0, 0.34, 0))
	for i in 4:
		K.add(_sph(0.07, 7), wool, Vector3(rng.randf_range(-0.2, 0.2), 0.35, rng.randf_range(-0.2, 0.2)), Vector3.ZERO, Vector3(1.2, 0.5, 1))
	# Leine zwischen zwei Pfosten mit Wollvliesen
	for sx in [0.6, 1.8]:
		_rod(K, W[1], Vector3(sx, 0, 0), Vector3(sx, 1.5, 0), 0.035, 6)
	_rod(K, K.mat(Color(0.75, 0.66, 0.48), 0.95), Vector3(0.6, 1.45, 0), Vector3(1.8, 1.45, 0), 0.006, 4)
	for i in 4:
		var x := 0.78 + i * 0.28
		K.add(_box(0.22, 0.32, 0.05), wool if i % 2 else wool2, Vector3(x, 1.27, 0), Vector3(0, 0, rng.randf_range(-0.05, 0.05)))
		for j in 4:
			K.add(_sph(0.04, 6), wool, Vector3(x + rng.randf_range(-0.09, 0.09), 1.27 + rng.randf_range(-0.13, 0.13), 0.03))

# Zuschneidetisch: großer Tisch mit ausgebreitetem Stoff, Kreidelinien, Schere, Maßband, Stoffballen
static func _zuschneidetisch(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var cloth := K.mat(Color(0.28, 0.4, 0.62), 0.95)
	var cloth2 := K.mat(Color(0.65, 0.22, 0.2), 0.95)
	var chalk := K.mat(Color(0.95, 0.95, 0.92), 1.0)
	var iron := K.mat(Color(0.55, 0.56, 0.58), 0.3, 0.4)
	K.add(_box(1.5, 0.06, 0.8), W[0], Vector3(0, 0.82, 0))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_rod(K, W[1], Vector3(sx * 0.68, 0, sz * 0.33), Vector3(sx * 0.68, 0.8, sz * 0.33), 0.04, 6)
	K.add(_box(1.4, 0.04, 0.7), W[2], Vector3(0, 0.22, 0))
	if not _w:
		K.add(_box(1.0, 0.008, 0.6), cloth, Vector3(-0.1, 0.855, 0))
		for i in 4:   # Kreidelinien (Schnittmuster)
			K.add(_box(0.5, 0.009, 0.006), chalk, Vector3(-0.15, 0.857, -0.2 + i * 0.13), Vector3(0, 0.3 * (i % 2), 0))
		for s in [-1, 1]:   # Schere
			K.add(_box(0.2, 0.006, 0.02), iron, Vector3(0.48, 0.86, 0.1), Vector3(0, s * 0.15, 0))
			K.add(_tor(0.015, 0.025, 8), iron, Vector3(0.6, 0.86, 0.1 + s * 0.02), Vector3.ZERO, Vector3(1, 0.3, 1))
	# Maßband (Holzelle) und Stoffballen unten
	K.add(_box(0.6, 0.01, 0.03), K.mat(Color(0.85, 0.75, 0.5), 0.8), Vector3(0.3, 0.86, -0.3))
	for i in 3:
		K.add(_cyl(0.09, 0.09, 0.6, 14), cloth if i % 2 else cloth2, Vector3(-0.3 + i * 0.22, 0.33, 0), Vector3(PI / 2, 0, 0))

# Nähbank: Bank mit Nähkorb, Garnrollen, halbfertiges Hemd über der Lehne
static func _naehbank(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var shirt := K.mat(Color(0.28, 0.4, 0.62), 0.95)
	var wick := K.mat(Color(0.62, 0.47, 0.28), 0.9)
	K.add(_box(1.0, 0.05, 0.35), W[0], Vector3(0, 0.45, 0))
	for sx in [-1, 1]:
		_rod(K, W[1], Vector3(sx * 0.42, 0, -0.12), Vector3(sx * 0.42, 0.43, -0.12), 0.03, 6)
		_rod(K, W[1], Vector3(sx * 0.42, 0, 0.12), Vector3(sx * 0.42, 0.43, 0.12), 0.03, 6)
		_rod(K, W[2], Vector3(sx * 0.42, 0.45, -0.16), Vector3(sx * 0.42, 0.9, -0.2), 0.025, 6)
	K.add(_box(1.0, 0.12, 0.03), W[2], Vector3(0, 0.82, -0.2))
	# Hemd über der Lehne
	if not _w:
		K.add(_box(0.45, 0.3, 0.02), shirt, Vector3(0.15, 0.75, -0.23))
		K.add(_box(0.45, 0.12, 0.02), shirt, Vector3(0.15, 0.85, -0.17), Vector3(-0.9, 0, 0))
	# Nähkorb mit Garnrollen
	K.add(_cyl(0.14, 0.12, 0.1, 16), wick, Vector3(-0.28, 0.52, 0.02))
	var cols := [Color(0.8, 0.2, 0.2), Color(0.25, 0.4, 0.7), Color(0.9, 0.8, 0.3), Color(0.3, 0.55, 0.3)]
	for i in 4:
		K.add(_cyl(0.025, 0.025, 0.05, 10), K.mat(cols[i], 0.8), Vector3(-0.33 + (i % 2) * 0.09, 0.6, -0.03 + (i / 2) * 0.09))

# Schneiderpuppe: Kleiderpuppe auf Holzständer mit fertiger Tunika und Gürtel
static func _schneiderpuppe(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var linen := K.mat(Color(0.85, 0.8, 0.68), 0.95)
	var tunic := K.mat(Color(0.65, 0.22, 0.2), 0.95)
	var belt := K.mat(Color(0.35, 0.21, 0.11), 0.7)
	for i in 3:
		var a := i * TAU / 3.0
		_rod(K, W[1], Vector3(cos(a) * 0.25, 0, sin(a) * 0.25), Vector3(0, 0.3, 0), 0.025, 6)
	_rod(K, W[0], Vector3(0, 0.3, 0), Vector3(0, 1.0, 0), 0.03, 8)
	K.add(_sph(0.2, 14), linen, Vector3(0, 1.25, 0), Vector3.ZERO, Vector3(1.1, 1.5, 0.75))
	K.add(_cyl(0.05, 0.06, 0.1, 10), W[2], Vector3(0, 1.58, 0))
	K.add(_sph(0.215, 14), tunic, Vector3(0, 1.24, 0), Vector3.ZERO, Vector3(1.12, 1.42, 0.8))
	K.add(_cyl(0.2, 0.26, 0.35, 14), tunic, Vector3(0, 0.95, 0), Vector3.ZERO, Vector3(1, 1, 0.75))
	K.add(_tor(0.19, 0.215, 16), belt, Vector3(0, 1.05, 0), Vector3.ZERO, Vector3(1.05, 1, 0.75))

# Hechelbank: Bank mit Nagelbrett (Hechel), Flachsbündel, ausgekämmte Fasern
static func _hechelbank(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var iron := K.mat(Color(0.45, 0.46, 0.48), 0.35, 0.35)
	var flax := K.mat(Color(0.88, 0.78, 0.5), 0.9)
	var tow := K.mat(Color(0.78, 0.7, 0.5), 1.0)
	K.add(_box(1.2, 0.06, 0.32), W[0], Vector3(0, 0.75, 0))
	for sx in [-1, 1]:
		_rod(K, W[1], Vector3(sx * 0.52, 0, -0.12), Vector3(sx * 0.52, 0.73, -0.12), 0.035, 6)
		_rod(K, W[1], Vector3(sx * 0.52, 0, 0.12), Vector3(sx * 0.52, 0.73, 0.12), 0.035, 6)
	K.add(_box(0.3, 0.04, 0.2), W[2], Vector3(-0.15, 0.8, 0))   # Hechelbrett
	for i in 6:
		for j in 4:
			_rod(K, iron, Vector3(-0.27 + i * 0.045, 0.82, -0.07 + j * 0.045), Vector3(-0.27 + i * 0.045, 0.9, -0.07 + j * 0.045), 0.004, 3)
	# Flachsbündel liegt quer, Werg-Haufen darunter
	if not _w:
		for i in 10:
			_rod(K, flax, Vector3(0.1, 0.8, -0.05 + i * 0.01), Vector3(0.5, 0.82, -0.08 + i * 0.016), 0.006, 3)
		K.add(_tor(0.03, 0.045, 8), K.mat(Color(0.6, 0.45, 0.25), 0.9), Vector3(0.18, 0.81, 0), Vector3(0, 0, PI / 2))
	for i in 5:
		K.add(_sph(0.08, 7), tow, Vector3(-0.2 + rng.randf_range(-0.2, 0.2), 0.05, rng.randf_range(-0.1, 0.1)), Vector3.ZERO, Vector3(1.4, 0.5, 1.1))

# Seilerrad + Seilerbahn: großes Handrad mit Kurbel und Haken, drei Böcke mit gespanntem Seil, Schlitten (Seilerlehre)
static func _seilerrad(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var iron := K.mat(Color(0.3, 0.3, 0.32), 0.45, 0.35)
	var rope := K.mat(Color(0.82, 0.72, 0.48), 0.9)
	# Radgestell
	for sz in [-1, 1]:
		_rod(K, W[0], Vector3(-0.3, 0, sz * 0.15), Vector3(0, 1.2, sz * 0.15), 0.04, 6)
		_rod(K, W[0], Vector3(0.3, 0, sz * 0.15), Vector3(0, 1.2, sz * 0.15), 0.04, 6)
	var c := Vector3(0, 1.0, 0)
	if not _w:
		K.add(_tor(0.42, 0.46, 32), W[1], c, Vector3(PI / 2, 0, 0), Vector3(1, 1.6, 1))
		for i in 8:
			var a := i * TAU / 8.0
			_rod(K, W[2], c, c + Vector3(cos(a) * 0.43, sin(a) * 0.43, 0), 0.015, 5)
		K.add(_cyl(0.06, 0.06, 0.34, 12), W[2], c, Vector3(PI / 2, 0, 0))
		_rod(K, iron, c + Vector3(0, 0, 0.17), c + Vector3(0.0, -0.25, 0.2), 0.012, 6)   # Kurbel
		_rod(K, W[1], c + Vector3(0.0, -0.25, 0.2), c + Vector3(0.0, -0.25, 0.32), 0.02, 8)
	# Schnurlauf zu drei Haken vorn
	K.add(_box(0.06, 0.3, 0.3), W[2], Vector3(0.45, 1.0, 0))
	for i in 3:
		var hp := Vector3(0.5, 0.92 + i * 0.08, -0.08 + i * 0.08)
		_rod(K, iron, hp, hp + Vector3(0.1, 0, 0), 0.008, 5)
		_rod(K, rope, Vector3(0.45, 0.88 + i * 0.1, 0.15), c + Vector3(0.1, 0.4, 0), 0.003, 3)
	# Bahn: drei Böcke mit gespanntem Seil, Seilerlehre (Kegel)
	for b in 3:
		var x := 1.2 + b * 1.0
		_rod(K, W[1], Vector3(x, 0, -0.12), Vector3(x, 1.0, 0), 0.03, 6)
		_rod(K, W[1], Vector3(x, 0, 0.12), Vector3(x, 1.0, 0), 0.03, 6)
		K.add(_box(0.06, 0.04, 0.3), W[2], Vector3(x, 1.0, 0))
		for k in 3:
			_rod(K, iron, Vector3(x, 1.0, -0.1 + k * 0.1), Vector3(x, 1.06, -0.1 + k * 0.1), 0.004, 3)
	if not _w:
		for i in 3:
			_rod(K, rope, Vector3(0.6, 0.92 + i * 0.08, -0.08 + i * 0.08), Vector3(3.3, 1.02, -0.1 + i * 0.1), 0.007, 4)
	K.add(_cyl(0.02, 0.09, 0.22, 10), W[0], Vector3(3.4, 1.0, 0), Vector3(0, 0, -PI / 2))
	_rod(K, W[1], Vector3(3.4, 1.0, 0), Vector3(3.4, 1.5, 0), 0.02, 6)
	# Seilrolle am Boden
	K.add(_tor(0.1, 0.2, 18), rope, Vector3(3.6, 0.1, 0.3), Vector3.ZERO, Vector3(1, 0.6, 1))

# Schnitzbank: Schnitzbock (Heinzelbank) mit Fußhebel und Klemmkopf, eingespanntes Werkstück, Ziehmesser, Hobelspäne
static func _schnitzbank(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var iron := K.mat(Color(0.55, 0.56, 0.58), 0.3, 0.4)
	var shav := K.mat(Color(0.88, 0.72, 0.48), 0.9)
	# lange Sitzbank auf vier gespreizten Beinen
	K.add(_box(1.5, 0.08, 0.26), W[0], Vector3(0, 0.55, 0), Vector3(0, 0, 0.05))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_rod(K, W[1], Vector3(sx * 0.75, 0, sz * 0.22), Vector3(sx * 0.6, 0.53, sz * 0.1), 0.035, 6)
	# schräge Arbeitsrampe
	K.add(_box(0.6, 0.05, 0.22), W[2], Vector3(0.35, 0.72, 0), Vector3(0, 0, 0.35))
	_rod(K, W[1], Vector3(0.12, 0.58, 0), Vector3(0.12, 0.66, 0), 0.03, 6)
	# Klemmkopf (Schwenkarm) und Fußhebel
	_rod(K, W[1], Vector3(0.2, 0.15, 0), Vector3(0.25, 1.0, 0), 0.03, 6)
	K.add(_box(0.12, 0.1, 0.24), W[0], Vector3(0.25, 0.98, 0))
	K.add(_box(0.06, 0.03, 0.28), W[1], Vector3(0.12, 0.16, 0))
	# eingespanntes Werkstück (Bogenrohling/Stab)
	if not _w:
		_rod(K, K.mat(Color(0.72, 0.5, 0.3), 0.7), Vector3(0.0, 0.85, 0.0), Vector3(0.75, 0.99, 0.0), 0.022, 8)
		K.add(_box(0.24, 0.006, 0.03), iron, Vector3(-0.35, 0.6, 0.02))   # Ziehmesser
		for sx in [-1, 1]:
			_rod(K, W[2], Vector3(-0.35 + sx * 0.12, 0.6, 0.02), Vector3(-0.35 + sx * 0.12, 0.6, 0.12), 0.012, 6)
	# Hobelspäne am Boden
	for i in 14:
		K.add(_tor(0.015, 0.022, 6), shav, Vector3(rng.randf_range(-0.2, 0.7), 0.02, rng.randf_range(-0.3, 0.3)), Vector3(rng.randf() * 2, rng.randf() * 3, 0), Vector3(1, 0.4, 1))

# Tillerbrett: Wandbrett mit Kerben, eingespannter Bogen halb gezogen, fertige Bögen und Pfeilbündel im Gestell
static func _tillerbrett(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var yew := K.mat(Color(0.62, 0.36, 0.18), 0.6)
	var str := K.mat(Color(0.92, 0.88, 0.76), 0.7)
	var feath := [K.mat(Color(0.8, 0.2, 0.15), 0.9), K.mat(Color(0.96, 0.94, 0.9), 0.9)]
	# Tillerbrett (senkrecht) mit Kerben
	K.add(_box(0.12, 1.6, 0.05), W[0], Vector3(0, 0.8, 0))
	for i in 8:
		K.add(_box(0.06, 0.02, 0.02), W[2], Vector3(0.03, 0.5 + i * 0.1, 0.03))
	K.add(_box(0.3, 0.06, 0.08), W[1], Vector3(0, 1.55, 0.05))   # Bogenauflage oben
	# Bogen auf dem Brett, gespannt bis zur Kerbe
	var n := 12
	for i in n:
		var t0 := -0.5 + float(i) / n
		var t1 := -0.5 + float(i + 1) / n
		var a := Vector3(t0 * 1.5, 1.6 - t0 * t0 * 1.2, 0.08)
		var b := Vector3(t1 * 1.5, 1.6 - t1 * t1 * 1.2, 0.08)
		_rod(K, yew, a, b, 0.018, 6)
	_rod(K, str, Vector3(-0.75, 1.3, 0.08), Vector3(0, 0.9, 0.08), 0.003, 3)
	_rod(K, str, Vector3(0.75, 1.3, 0.08), Vector3(0, 0.9, 0.08), 0.003, 3)
	# Fußplatte
	K.add(_box(0.5, 0.04, 0.4), W[1], Vector3(0, 0.02, 0.1))
	# Gestell mit fertigen Bögen und Pfeilbündel
	_rod(K, W[1], Vector3(0.7, 0, -0.2), Vector3(0.7, 1.3, -0.2), 0.03, 6)
	_rod(K, W[1], Vector3(1.1, 0, -0.2), Vector3(1.1, 1.3, -0.2), 0.03, 6)
	_rod(K, W[2], Vector3(0.7, 1.2, -0.2), Vector3(1.1, 1.2, -0.2), 0.025, 6)
	for i in 3:
		_rod(K, yew, Vector3(0.78 + i * 0.1, 0.05, -0.15), Vector3(0.75 + i * 0.1, 1.55, -0.22), 0.015, 6)
	for i in 8:
		var x := 0.95 + rng.randf_range(-0.05, 0.05)
		var z := 0.2 + rng.randf_range(-0.05, 0.05)
		_rod(K, K.mat(Color(0.78, 0.62, 0.4), 0.8), Vector3(x, 0.0, z), Vector3(x + rng.randf_range(-0.03, 0.03), 0.75, z), 0.004, 4)
		K.add(_box(0.002, 0.08, 0.016), feath[i % 2], Vector3(x, 0.68, z + 0.008))

# Radbock: Stellmacher-Radbock mit eingespanntem Rad (Nabe, Speichen, halb aufgesetzte Felgen), Speichenhaufen, fertige Räder
static func _radbock(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var iron := K.mat(Color(0.25, 0.25, 0.27), 0.5, 0.3)
	# Radgrube/Bock: zwei Balken mit senkrechter Achse
	K.add(_box(1.0, 0.12, 0.12), W[0], Vector3(0, 0.06, 0))
	K.add(_box(0.12, 0.12, 1.0), W[0], Vector3(0, 0.06, 0))
	_rod(K, iron, Vector3(0, 0.1, 0), Vector3(0, 0.55, 0), 0.025, 8)
	# liegendes Rad in Arbeit
	var c := Vector3(0, 0.5, 0)
	if not _w:
		K.add(_cyl(0.09, 0.11, 0.22, 14), W[1], c)
		for i in 12:
			var a := i * TAU / 12.0
			_rod(K, W[2], c + Vector3(cos(a) * 0.09, 0, sin(a) * 0.09), c + Vector3(cos(a) * 0.48, 0.02, sin(a) * 0.48), 0.018, 6)
		for i in 4:   # Felgensegmente (4 von 6 aufgesetzt)
			var a := i * TAU / 6.0 + TAU / 12.0
			K.add(_box(0.5, 0.07, 0.07), W[0], c + Vector3(cos(a) * 0.5, 0.02, sin(a) * 0.5), Vector3(0, -a - PI / 2, 0))
	# Speichenhaufen und Felgenstücke
	for i in 7:
		_rod(K, W[2], Vector3(0.7, 0.03 + (i % 2) * 0.03, -0.4 + i * 0.05), Vector3(1.15, 0.03 + (i % 2) * 0.03, -0.38 + i * 0.05), 0.017, 5)
	# zwei fertige Räder lehnen an einem Pfosten
	_rod(K, W[1], Vector3(-0.9, 0, -0.4), Vector3(-0.9, 1.2, -0.4), 0.04, 6)
	for k in 2:
		var cc := Vector3(-0.78 + k * 0.08, 0.48, -0.4)
		K.add(_tor(0.4, 0.46, 24), W[k], cc, Vector3(0, 0, PI / 2 - 0.2), Vector3(1, 1.4, 1))
		K.add(_tor(0.45, 0.47, 24), iron, cc, Vector3(0, 0, PI / 2 - 0.2), Vector3(1, 1.6, 1))
		for i in 10:
			var a := i * TAU / 10.0
			_rod(K, W[2], cc, cc + Basis.from_euler(Vector3(0, 0, -0.2)) * Vector3(0, cos(a) * 0.42, sin(a) * 0.42), 0.012, 5)
		K.add(_cyl(0.07, 0.07, 0.18, 12), W[1], cc, Vector3(0, 0, PI / 2 - 0.2))

# =====================================================================
# Gruppe 4: Kelterei – Spindelkelter, Traubenbottich, Fasslager
# =====================================================================

# Spindelkelter: Pressbett mit Rinne und Ausguss, Presskorb aus Latten mit Eisenreifen, zwei Pfosten mit Kopfbalken,
# Holzspindel mit Gewinde und Drehbaum, Pressdeckel mit Klötzen, Auffangzuber vor dem Ausguss
static func _spindelkelter(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var iron := K.mat(Color(0.25, 0.25, 0.27), 0.5, 0.3)
	var stone := K.mat(Color(0.55, 0.52, 0.48), 0.95)
	var stone2 := K.mat(Color(0.47, 0.45, 0.42), 0.95)
	var must := K.mat(Color(0.42, 0.1, 0.25), 0.15)
	var grape := K.mat(Color(0.36, 0.13, 0.33), 0.5)
	# Pressbett (Stein) mit Rand und Ausguss nach +z
	K.add(_box(1.3, 0.3, 1.3), stone, Vector3(0, 0.15, 0))
	for s in [-1, 1]:
		K.add(_box(1.3, 0.08, 0.08), stone2, Vector3(0, 0.34, s * 0.61))
		K.add(_box(0.08, 0.08, 1.3), stone2, Vector3(s * 0.61, 0.34, 0))
	K.add(_box(1.12, 0.01, 1.12), must, Vector3(0, 0.305, 0))
	K.add(_box(0.14, 0.06, 0.3), stone2, Vector3(0, 0.27, 0.78))   # Ausguss
	K.add(_box(0.08, 0.02, 0.3), must, Vector3(0, 0.3, 0.78))
	# Presskorb aus Latten mit zwei Eisenreifen
	var R := 0.42
	for i in 18:
		var a := i * TAU / 18.0
		K.add(_box(0.06, 0.55, 0.03), W[i % 3], Vector3(sin(a) * R, 0.6, cos(a) * R), Vector3(0, a, 0))
	for y in [0.42, 0.78]:
		K.add(_tor(R - 0.01, R + 0.025, 26), iron, Vector3(0, y, 0), Vector3.ZERO, Vector3(1, 1.4, 1))
	if not _w:   # Traubenmaische im Korb + Pressdeckel
		for i in 14:
			K.add(_sph(0.06, 7), grape, Vector3(rng.randf_range(-0.3, 0.3), 0.83, rng.randf_range(-0.3, 0.3)))
		K.add(_cyl(R - 0.03, R - 0.03, 0.06, 20), W[0], Vector3(0, 0.9, 0))
		for i in 2:
			K.add(_box(0.7, 0.1, 0.12), W[1], Vector3(0, 0.98 + i * 0.1, 0), Vector3(0, i * PI / 2, 0))
	# Pfosten + Kopfbalken
	for s in [-1, 1]:
		K.add(_box(0.18, 2.0, 0.22), W[0], Vector3(s * 0.72, 1.0, 0))
		K.add(_box(0.3, 0.1, 0.34), W[2], Vector3(s * 0.72, 0.05, 0))
	K.add(_box(1.75, 0.26, 0.26), W[1], Vector3(0, 1.95, 0))
	K.add(_cyl(0.12, 0.12, 0.27, 14), W[2], Vector3(0, 1.95, 0))   # Mutter im Balken
	for s in [-1, 1]:
		_rod(K, iron, Vector3(s * 0.86, 1.95, -0.14), Vector3(s * 0.86, 1.95, 0.14), 0.015, 5)
	if not _w:   # Spindel mit Gewinde und Drehbaum
		K.add(_cyl(0.07, 0.07, 1.2, 12), W[2], Vector3(0, 1.6, 0))
		for i in 14:
			K.add(_tor(0.065, 0.085, 10), W[0], Vector3(0, 1.4 + i * 0.05, 0), Vector3(0.12, 0, 0))
		K.add(_cyl(0.11, 0.11, 0.16, 12), W[1], Vector3(0, 1.2, 0))
		_rod(K, W[0], Vector3(-0.9, 1.2, 0), Vector3(0.9, 1.2, 0), 0.03, 8)
	# Auffangzuber vor dem Ausguss
	for i in 12:
		var a := i * TAU / 12.0
		K.add(_box(0.11, 0.3, 0.025), W[i % 3], Vector3(sin(a) * 0.22, 0.15, 1.12 + cos(a) * 0.22), Vector3(0, a, 0))
	K.add(_tor(0.22, 0.24, 18), iron, Vector3(0, 0.25, 1.12), Vector3.ZERO, Vector3(1, 1.4, 1))
	if not _w:
		K.add(_cyl(0.21, 0.21, 0.01, 16), must, Vector3(0, 0.22, 1.12))

# Traubenbottich: großer offener Bottich voller Trauben, Traubenstampfer, Rückentrage (Hotte) mit Trauben, Rebmesser
static func _traubenbottich(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var iron := K.mat(Color(0.25, 0.25, 0.27), 0.5, 0.3)
	var grape := [K.mat(Color(0.36, 0.13, 0.33), 0.5), K.mat(Color(0.3, 0.1, 0.28), 0.5)]
	var leaf := K.mat(Color(0.3, 0.5, 0.2), 0.9)
	var must := K.mat(Color(0.42, 0.1, 0.25), 0.15)
	# Bottich (offen, 1,0 m Durchmesser)
	for i in 20:
		var a := i * TAU / 20.0
		K.add(_box(0.16, 0.65, 0.03), W[i % 3], Vector3(sin(a) * 0.5, 0.33, cos(a) * 0.5), Vector3(0, a, 0))
	for y in [0.12, 0.52]:
		K.add(_tor(0.5, 0.53, 26), iron, Vector3(0, y, 0), Vector3.ZERO, Vector3(1, 1.4, 1))
	if not _w:
		K.add(_cyl(0.48, 0.48, 0.02, 20), must, Vector3(0, 0.55, 0))
		for i in 26:
			var rr := sqrt(rng.randf()) * 0.4
			var a := rng.randf() * TAU
			K.add(_sph(0.055, 7), grape[i % 2], Vector3(cos(a) * rr, 0.58 + rng.randf() * 0.04, sin(a) * rr))
		_rod(K, W[1], Vector3(0.15, 0.55, 0.1), Vector3(0.3, 1.3, 0.25), 0.025, 8)   # Stampfer
		K.add(_cyl(0.09, 0.09, 0.08, 10), W[0], Vector3(0.15, 0.56, 0.1))
	# Hotte mit Trauben, angelehnt
	var hp := Vector3(0.85, 0, -0.1)
	K.add(_cyl(0.22, 0.14, 0.7, 12), W[2], hp + Vector3(0, 0.38, 0), Vector3(0.18, 0, 0))
	for i in 8:
		K.add(_sph(0.05, 6), grape[i % 2], hp + Vector3(rng.randf_range(-0.13, 0.13), 0.74, rng.randf_range(-0.2, 0.05)))
	K.add(_box(0.12, 0.01, 0.1), leaf, hp + Vector3(0.05, 0.78, -0.05), Vector3(0.3, 0.4, 0))
	for s in [-1, 1]:
		_rod(K, K.mat(Color(0.35, 0.21, 0.11), 0.7), hp + Vector3(s * 0.1, 0.65, 0.12), hp + Vector3(s * 0.1, 0.2, 0.2), 0.012, 5)
	# zweite Kiste mit Trauben + Rebmesser
	K.add(_box(0.45, 0.22, 0.32), W[0], Vector3(-0.85, 0.11, 0.2))
	for i in 10:
		K.add(_sph(0.05, 6), grape[i % 2], Vector3(-0.85 + rng.randf_range(-0.17, 0.17), 0.24, 0.2 + rng.randf_range(-0.1, 0.1)))
	K.add(_box(0.12, 0.01, 0.025), iron, Vector3(-0.85, 0.27, 0.42), Vector3(0, 0.4, 0))

# Fasslager: zweistöckiges Fassgestell mit liegenden Weinfässern (Spund, Hahn), Trichter, Weinkrug, Becher
static func _fasslager(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var iron := K.mat(Color(0.25, 0.25, 0.27), 0.5, 0.3)
	var clay := K.mat(Color(0.62, 0.4, 0.26), 0.9)
	var brass := K.mat(Color(0.75, 0.6, 0.3), 0.4, 0.6)
	for s in [-1, 1]:   # Gestell: zwei Lagerbalken je Etage
		for lv in 2:
			K.add(_box(1.5, 0.1, 0.1), W[1], Vector3(0, 0.08 + lv * 0.75, s * 0.18))
		for x in [-0.7, 0.7]:
			K.add(_box(0.1, 1.0, 0.1), W[0], Vector3(x, 0.5, s * 0.24))
	for lv in 2:
		for i in 2:
			var p := Vector3(-0.36 + i * 0.72, 0.34 + lv * 0.75, 0)
			_barrel(K, p, 0.65, 0.28, true, W, iron)
	for lv in 2:
		for i in 2:
			var p := Vector3(-0.36 + i * 0.72, 0.34 + lv * 0.75, 0)
			K.add(_cyl(0.015, 0.015, 0.08, 6), brass, p + Vector3(0.33, -0.1, 0), Vector3(0, 0, PI / 2))
			K.add(_cyl(0.03, 0.03, 0.02, 8), W[2], p + Vector3(0, 0.29, 0))   # Spund
	# Trichter + Krug + Becher auf einem Hocker
	var hk := Vector3(1.0, 0, 0.35)
	K.add(_cyl(0.16, 0.16, 0.04, 12), W[0], hk + Vector3(0, 0.45, 0))
	for i in 3:
		var a := i * TAU / 3.0
		_rod(K, W[1], hk + Vector3(cos(a) * 0.13, 0, sin(a) * 0.13), hk + Vector3(cos(a) * 0.08, 0.44, sin(a) * 0.08), 0.018, 5)
	K.add(_cyl(0.05, 0.07, 0.2, 10), clay, hk + Vector3(-0.05, 0.57, 0))
	K.add(_tor(0.03, 0.045, 8), clay, hk + Vector3(0.03, 0.6, 0), Vector3(PI / 2, 0, 0))
	K.add(_cyl(0.035, 0.03, 0.08, 8), clay, hk + Vector3(0.08, 0.51, 0.04))
	K.add(_cyl(0.12, 0.015, 0.16, 12), iron, hk + Vector3(0.0, 0.08, -0.25))

# =====================================================================
# Gruppe 5: Bergbau und Stein – Hunt auf Schienen, Scheidebank, Felswand mit Keilen, Dreibock, Steinmetzbank, Quaderstapel
# =====================================================================

# Grubenhunt: Holzkasten mit Eisenbeschlägen auf vier Spurkranzrädern, Schienenstück auf Schwellen, Erzladung (in _w ohne Ladung)
static func _hunt(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	_hunt_impl(K, rng, true)

# nur der Wagen (ohne Gleis), für Bergwerke mit eigenem Gleis im Modell
static func _huntwagen(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	_hunt_impl(K, rng, false)

static func _hunt_impl(K: Goods3D.Kit, rng: RandomNumberGenerator, gleis: bool) -> void:
	var W := _woods(K)
	var iron := K.mat(Color(0.25, 0.25, 0.27), 0.5, 0.35)
	var rail := K.mat(Color(0.35, 0.3, 0.27), 0.45, 0.5)
	var ore := [K.mat(Color(0.42, 0.3, 0.24), 0.9), K.mat(Color(0.33, 0.27, 0.24), 0.9)]
	# Gleis: Schwellen + zwei Schienen (2,4 m)
	for i in (7 if gleis else 0):
		K.add(_box(0.12, 0.06, 0.7), W[i % 3], Vector3(-1.1 + i * 0.37, 0.03, 0))
	for s in ([-1, 1] if gleis else []):
		K.add(_box(2.4, 0.05, 0.04), rail, Vector3(0, 0.085, s * 0.22))
	# Räder
	for x in [-0.28, 0.28]:
		for s in [-1, 1]:
			K.add(_cyl(0.1, 0.1, 0.04, 14), iron, Vector3(x, 0.2, s * 0.22), Vector3(PI / 2, 0, 0))
			K.add(_cyl(0.12, 0.12, 0.015, 14), iron, Vector3(x, 0.2, s * 0.19), Vector3(PI / 2, 0, 0))
		_rod(K, iron, Vector3(x, 0.2, -0.25), Vector3(x, 0.2, 0.25), 0.02, 6)
	# Kasten (oben breiter)
	K.add(_box(0.85, 0.05, 0.5), W[0], Vector3(0, 0.3, 0))
	for s in [-1, 1]:
		K.add(_box(0.9, 0.42, 0.05), W[1], Vector3(0, 0.52, s * 0.27), Vector3(s * 0.08, 0, 0))
		K.add(_box(0.05, 0.42, 0.56), W[2], Vector3(s * 0.45, 0.52, 0))
		for x in [-0.4, 0, 0.4]:
			K.add(_box(0.04, 0.44, 0.012), iron, Vector3(x, 0.52, s * 0.3), Vector3(s * 0.08, 0, 0))
	for y in [0.33, 0.72]:
		for s in [-1, 1]:
			K.add(_box(0.95, 0.035, 0.012), iron, Vector3(0, y, s * (0.285 + (y - 0.5) * 0.08)))
	# Schiebebügel
	_rod(K, iron, Vector3(-0.47, 0.65, -0.18), Vector3(-0.62, 0.8, -0.18), 0.015, 5)
	_rod(K, iron, Vector3(-0.47, 0.65, 0.18), Vector3(-0.62, 0.8, 0.18), 0.015, 5)
	_rod(K, W[0], Vector3(-0.62, 0.8, -0.2), Vector3(-0.62, 0.8, 0.2), 0.02, 6)
	if not _w:
		K.add(_box(0.82, 0.2, 0.5), ore[0], Vector3(0, 0.62, 0))
		for i in 16:
			K.add(_box(0.11, 0.08, 0.1), ore[i % 2], Vector3(rng.randf_range(-0.35, 0.35), 0.74 + rng.randf() * 0.06, rng.randf_range(-0.2, 0.2)), Vector3(rng.randf(), rng.randf() * 3, rng.randf()))

# Scheidebank: schwerer Tisch, auf dem Erz zerschlagen und sortiert wird – Scheidefäustel, Erzbrocken, zwei Körbe (taub / Erz)
static func _scheidebank(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var iron := K.mat(Color(0.3, 0.3, 0.32), 0.45, 0.4)
	var ore := [K.mat(Color(0.42, 0.3, 0.24), 0.9), K.mat(Color(0.33, 0.27, 0.24), 0.9)]
	var rock := K.mat(Color(0.45, 0.43, 0.41), 0.95)
	var wick := K.mat(Color(0.6, 0.45, 0.26), 0.9)
	K.add(_box(1.2, 0.1, 0.6), W[0], Vector3(0, 0.75, 0))
	K.add(_box(0.5, 0.12, 0.45), rock, Vector3(-0.25, 0.86, 0))   # Scheidestein
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			K.add(_box(0.12, 0.7, 0.12), W[1], Vector3(sx * 0.5, 0.35, sz * 0.22))
	K.add(_box(1.1, 0.06, 0.08), W[2], Vector3(0, 0.15, 0))
	if not _w:
		_rod(K, W[2], Vector3(0.15, 0.82, 0.12), Vector3(0.45, 0.82, 0.18), 0.018, 6)
		K.add(_box(0.06, 0.07, 0.12), iron, Vector3(0.12, 0.84, 0.12))
	for i in 9:
		K.add(_box(0.07, 0.05, 0.06), ore[i % 2], Vector3(0.2 + rng.randf_range(-0.12, 0.25), 0.83, rng.randf_range(-0.2, 0.0)), Vector3(0, rng.randf() * 3, 0))
	for k in 2:   # Körbe
		var c := Vector3(-0.35 + k * 0.75, 0, 0.6)
		K.add(_cyl(0.2, 0.15, 0.3, 14), wick, c + Vector3(0, 0.15, 0))
		K.add(_tor(0.18, 0.21, 16), K.mat(Color(0.5, 0.36, 0.2), 0.9), c + Vector3(0, 0.3, 0), Vector3.ZERO, Vector3(1, 1.5, 1))
		for i in 6:
			K.add(_box(0.07, 0.05, 0.06), rock if k == 0 else ore[i % 2], c + Vector3(rng.randf_range(-0.1, 0.1), 0.3, rng.randf_range(-0.1, 0.1)), Vector3(0, rng.randf() * 3, 0))

# Felswand: geschichteter Fels mit Bohrlöchern, eingeschlagene Eisenkeile, halb abgespaltener Block, Schutt
static func _felswand(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var st := [K.mat(Color(0.47, 0.45, 0.42), 0.95), K.mat(Color(0.4, 0.38, 0.36), 0.95), K.mat(Color(0.53, 0.5, 0.46), 0.95)]
	var iron := K.mat(Color(0.3, 0.3, 0.32), 0.45, 0.4)
	var hole := K.mat(Color(0.2, 0.19, 0.18), 1.0)
	# Wand aus unregelmäßigen Felsschichten (unterschiedlich dick, versetzt, leicht gekippt), nach oben zurückspringend
	var y := 0.0
	for lv in 5:
		var hh := rng.randf_range(0.28, 0.46)
		var d := 0.95 - lv * 0.1
		var x := -1.25 + rng.randf_range(0.0, 0.25)
		while x < 1.15:
			var wd := rng.randf_range(0.35, 0.8)
			K.add(_box(wd, hh * rng.randf_range(0.85, 1.05), d * rng.randf_range(0.8, 1.0)), st[rng.randi() % 3], Vector3(x + wd * 0.5, y + hh * 0.5, -d * 0.5 - lv * 0.07 + rng.randf_range(-0.04, 0.04)), Vector3(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.08, 0.08), rng.randf_range(-0.06, 0.06)))
			x += wd + 0.01
		y += hh
	for i in 4:   # Felsnasen + Grasbüschel oben
		K.add(_sph(rng.randf_range(0.15, 0.28), 6), st[i % 3], Vector3(rng.randf_range(-1.0, 1.0), y + 0.02, -0.5 + rng.randf_range(-0.2, 0.2)), Vector3(rng.randf(), rng.randf(), 0), Vector3(1.3, 0.6, 1))
	var gr := K.mat(Color(0.3, 0.48, 0.2), 0.9)
	for i in 6:
		K.add(_sph(0.1, 6), gr, Vector3(rng.randf_range(-1.1, 1.1), y + 0.05, -0.55 + rng.randf_range(-0.2, 0.2)), Vector3.ZERO, Vector3(1.4, 0.5, 1.2))
	# vorstehende Bank auf dem Boden, Spaltlinie mit Keilen
	K.add(_box(1.3, 0.5, 0.55), st[2], Vector3(-0.3, 0.25, 0.28))
	K.add(_box(1.3, 0.02, 0.012), hole, Vector3(-0.3, 0.5, 0.42))
	for i in 6:
		var x := -0.85 + i * 0.22
		K.add(_box(0.035, 0.05, 0.035), hole, Vector3(x, 0.5, 0.42))
		if not _w or i % 2 == 0:
			K.add(_box(0.03, 0.09, 0.03), iron, Vector3(x, 0.54, 0.42))
	# abgespaltener Block daneben + Schutt
	K.add(_box(0.55, 0.42, 0.42), st[1], Vector3(0.7, 0.21, 0.45), Vector3(0, 0.25, 0.05))
	for i in 12:
		K.add(_box(0.12, 0.08, 0.1), st[i % 3], Vector3(rng.randf_range(-1.0, 1.1), 0.04, rng.randf_range(0.6, 1.0)), Vector3(rng.randf(), rng.randf() * 3, rng.randf()))

# Dreibock: drei Holzbeine mit Kopfbeschlag, Flaschenzug mit Kette und Steinzange, hängender Quader (in _w ohne Quader + Zange)
static func _dreibock(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var iron := K.mat(Color(0.28, 0.28, 0.3), 0.45, 0.45)
	var stone := K.mat(Color(0.53, 0.5, 0.46), 0.95)
	var top := Vector3(0, 2.4, 0)
	for i in 3:
		var a := i * TAU / 3.0 + 0.3
		_rod(K, W[i], Vector3(cos(a) * 0.95, 0, sin(a) * 0.95), top, 0.05, 8)
		K.add(_box(0.14, 0.05, 0.14), W[1], Vector3(cos(a) * 0.95, 0.025, sin(a) * 0.95))
	K.add(_cyl(0.09, 0.09, 0.16, 10), iron, top + Vector3(0, -0.02, 0))
	# Flaschenzug
	K.add(_cyl(0.1, 0.1, 0.05, 14), iron, top + Vector3(0, -0.28, 0), Vector3(PI / 2, 0, 0))
	_rod(K, iron, top + Vector3(0, -0.05, 0), top + Vector3(0, -0.22, 0), 0.015, 5)
	for i in 18:   # Kette
		K.add(_tor(0.012, 0.022, 6), iron, top + Vector3(0.1, -0.33 - i * 0.045, 0), Vector3(0, (i % 2) * PI / 2, PI / 2))
	_rod(K, iron, top + Vector3(-0.1, -0.3, 0), Vector3(-0.1, 1.15, 0), 0.008, 4)
	if not _w:
		var y := 0.75
		K.add(_box(0.6, 0.42, 0.4), stone, Vector3(0, y, 0))
		for s in [-1, 1]:   # Steinzange
			_rod(K, iron, Vector3(0, y + 0.42, 0), Vector3(s * 0.32, y + 0.08, 0), 0.015, 5)
		_rod(K, iron, Vector3(-0.1, 1.15, 0), Vector3(0, y + 0.42, 0), 0.008, 4)
	# Hebel / Brechstange angelehnt
	_rod(K, iron, Vector3(0.8, 0, 0.5), Vector3(0.65, 1.3, 0.35), 0.02, 6)

# Steinmetzbank: schwerer Werkbock mit Quader in Arbeit, Knüpfel, Spitz- und Flacheisen, Winkel, Zahnfläche, Steinstaub
static func _steinbank(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var iron := K.mat(Color(0.5, 0.51, 0.53), 0.35, 0.45)
	var stone := K.mat(Color(0.6, 0.56, 0.5), 0.95)
	var stone2 := K.mat(Color(0.52, 0.49, 0.45), 0.95)
	var dust := K.mat(Color(0.62, 0.6, 0.56), 1.0)
	# zwei schwere Böcke + Bohlen
	for x in [-0.4, 0.4]:
		K.add(_box(0.18, 0.55, 0.7), W[0], Vector3(x, 0.28, 0))
		K.add(_box(0.24, 0.08, 0.76), W[2], Vector3(x, 0.03, 0))
	K.add(_box(1.1, 0.08, 0.6), W[1], Vector3(0, 0.6, 0))
	if not _w:
		K.add(_box(0.7, 0.4, 0.45), stone, Vector3(0, 0.84, 0))
		K.add(_box(0.72, 0.02, 0.47), stone2, Vector3(0, 0.9, 0))   # Randschlag
	# Werkzeug auf der Bohle
	_rod(K, W[2], Vector3(0.5, 0.66, 0.15), Vector3(0.5, 0.66, 0.35), 0.022, 8)   # Knüpfel-Stiel
	K.add(_cyl(0.06, 0.05, 0.12, 10), W[0], Vector3(0.5, 0.7, 0.1), Vector3(PI / 2, 0, 0))
	for i in 3:
		_rod(K, iron, Vector3(-0.5 + i * 0.06, 0.65, 0.14), Vector3(-0.5 + i * 0.06, 0.65, 0.32), 0.008, 5)
	K.add(_box(0.25, 0.01, 0.03), iron, Vector3(-0.32, 0.65, -0.22))   # Winkel
	K.add(_box(0.03, 0.01, 0.18), iron, Vector3(-0.44, 0.65, -0.14))
	# Steinstaub + Splitter am Boden
	K.add(_cyl(0.55, 0.6, 0.012, 18), dust, Vector3(0, 0.006, 0.15))
	for i in 14:
		K.add(_box(0.06, 0.03, 0.05), stone2, Vector3(rng.randf_range(-0.6, 0.6), 0.02, rng.randf_range(-0.3, 0.6)), Vector3(rng.randf(), rng.randf() * 3, 0))

# Quaderstapel: fertige Quader auf Holzrollen und Kanthölzern, Brechstange, Holzschlitten
static func _quaderstapel(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var st := [K.mat(Color(0.6, 0.56, 0.5), 0.95), K.mat(Color(0.55, 0.52, 0.47), 0.95)]
	var iron := K.mat(Color(0.3, 0.3, 0.32), 0.45, 0.4)
	for s in [-1, 1]:
		K.add(_box(1.3, 0.08, 0.1), W[1], Vector3(0, 0.04, s * 0.2))
	for i in 3:
		K.add(_box(0.4, 0.3, 0.38), st[i % 2], Vector3(-0.42 + i * 0.42, 0.23, 0))
	for i in 2:
		K.add(_box(0.4, 0.3, 0.38), st[(i + 1) % 2], Vector3(-0.21 + i * 0.42, 0.53, 0))
	# Block auf Rollen
	for i in 3:
		K.add(_cyl(0.05, 0.05, 0.6, 10), W[i], Vector3(0.95 + i * 0.22, 0.05, 0.6), Vector3(PI / 2, 0, 0))
	K.add(_box(0.6, 0.35, 0.45), st[0], Vector3(1.17, 0.28, 0.6))
	_rod(K, iron, Vector3(0.6, 0.02, 0.95), Vector3(1.6, 0.02, 1.05), 0.02, 6)

# =====================================================================
# Gruppe 6: Köhlerei – Meilerstapel (offen), Meiler (abgedeckt), Kohlenplatz
# =====================================================================

# Meilerstapel: Quandel (Feuerschacht aus drei Stangen mit Weidenringen), darum Scheite schräg in zwei Lagen zum Kegel gestellt
static func _meilerstapel(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var bark := K.mat(Color(0.35, 0.25, 0.16), 0.9)
	var cut := K.mat(Color(0.78, 0.62, 0.4), 0.8)
	var wick := K.mat(Color(0.5, 0.4, 0.22), 0.9)
	for i in 3:   # Quandel
		var a := i * TAU / 3.0
		_rod(K, W[2], Vector3(cos(a) * 0.1, 0, sin(a) * 0.1), Vector3(cos(a) * 0.08, 1.45, sin(a) * 0.08), 0.022, 6)
	for y in [0.4, 0.8, 1.2]:
		K.add(_tor(0.1, 0.125, 10), wick, Vector3(0, y, 0))
	for lv in 2:
		var R := 0.32 + lv * 0.36
		var n := 14 + lv * 10
		for i in n:
			var a := i * TAU / n + lv * 0.1
			var lean := 0.16 + lv * 0.1
			var top := Vector3(cos(a) * R * 0.45, (1.15 - lv * 0.3), sin(a) * R * 0.45)
			var bot := Vector3(cos(a) * (R + 0.08), 0, sin(a) * (R + 0.08))
			_rod(K, bark, bot, top, 0.045 + rng.randf() * 0.01, 6)
			K.add(_cyl(0.045, 0.045, 0.01, 6), cut, top + Vector3(0, 0.005, 0), Vector3(-lean * sin(a), 0, lean * cos(a)))
	# obenauf liegende Scheite (Haube)
	for i in 8:
		var a := i * TAU / 8.0
		_rod(K, bark, Vector3(cos(a) * 0.12, 1.15, sin(a) * 0.12), Vector3(cos(a) * 0.4, 1.0, sin(a) * 0.4), 0.04, 6)

# Meiler: abgedeckter Kegel aus Erde mit Rasensoden, Quandel-Öffnung oben, Ring aus Rauchlöchern, Leiter angelehnt
static func _meiler(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var earth := [K.mat(Color(0.3, 0.23, 0.17), 1.0), K.mat(Color(0.26, 0.2, 0.15), 1.0)]
	var sod := [K.mat(Color(0.26, 0.34, 0.16), 0.95), K.mat(Color(0.3, 0.37, 0.19), 0.95)]
	var dark := K.mat(Color(0.06, 0.05, 0.05), 1.0)
	K.add(_sph(1.0, 20), earth[0], Vector3(0, 0, 0), Vector3.ZERO, Vector3(1.0, 1.25, 1.0))
	K.add(_cyl(1.05, 1.1, 0.12, 22), earth[1], Vector3(0, 0.06, 0))   # Fußkranz
	for i in 26:   # Rasensoden
		var a := rng.randf() * TAU
		var e := rng.randf_range(0.25, 1.05)
		var p := Vector3(cos(a) * sin(e) * 1.0, cos(e) * 1.25, sin(a) * sin(e) * 1.0)
		var n := Vector3(p.x, p.y / 1.25 / 1.25, p.z).normalized()
		var b := Basis.looking_at(n, Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT)
		K.add(_box(0.2, 0.2, 0.03), sod[i % 2], p, (b).get_euler())
	K.add(_cyl(0.12, 0.14, 0.1, 10), dark, Vector3(0, 1.22, 0))   # Quandel-Öffnung
	K.add(_cyl(0.16, 0.16, 0.03, 10), W[0], Vector3(0.14, 1.26, 0.06), Vector3(0, 0, 0.5))   # Deckel halb offen
	for i in 10:   # Rauchlöcher
		var a := i * TAU / 10.0
		var e := 0.95
		K.add(_sph(0.045, 6), dark, Vector3(cos(a) * sin(e) * 1.0, cos(e) * 1.25, sin(a) * sin(e) * 1.0))
	# Leiter angelehnt
	var lb := Vector3(1.45, 0, 0.3)
	var lt := Vector3(0.45, 1.25, 0.15)
	for s in [-1, 1]:
		_rod(K, W[1], lb + Vector3(0, 0, s * 0.18), lt + Vector3(0, 0, s * 0.18), 0.025, 6)
	for i in 6:
		var t := 0.12 + i * 0.15
		_rod(K, W[2], lb.lerp(lt, t) + Vector3(0, 0, -0.18), lb.lerp(lt, t) + Vector3(0, 0, 0.18), 0.018, 5)

# Kohlenplatz: ausgezogene Holzkohle, Kohlenrechen, Schaufel, Löschfass mit Schöpfeimer, zwei Kohlenkörbe
static func _kohlenplatz(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var coal := [K.mat(Color(0.08, 0.08, 0.09), 0.7), K.mat(Color(0.13, 0.12, 0.13), 0.6)]
	var iron := K.mat(Color(0.28, 0.28, 0.3), 0.45, 0.45)
	var water := K.mat(Color(0.25, 0.33, 0.38), 0.05)
	var wick := K.mat(Color(0.55, 0.42, 0.24), 0.9)
	K.add(_cyl(0.75, 0.85, 0.05, 18), K.mat(Color(0.15, 0.13, 0.12), 1.0), Vector3(0, 0.025, 0))   # verrußter Boden
	if not _w:
		for i in 40:
			var rr := sqrt(rng.randf()) * 0.65
			var a := rng.randf() * TAU
			K.add(_box(0.12, 0.06, 0.07), coal[i % 2], Vector3(cos(a) * rr, 0.06 + (0.65 - rr) * 0.2 * rng.randf(), sin(a) * rr), Vector3(rng.randf(), rng.randf() * 3, rng.randf()))
	# Rechen
	_rod(K, W[1], Vector3(-0.2, 0.04, 0.9), Vector3(1.0, 0.04, 0.55), 0.02, 6)
	K.add(_box(0.06, 0.04, 0.5), W[0], Vector3(-0.22, 0.05, 0.9), Vector3(0, -0.28, 0))
	for i in 7:
		_rod(K, W[2], Vector3(-0.24, 0.02, 0.68 + i * 0.07), Vector3(-0.34, 0.0, 0.68 + i * 0.07), 0.008, 4)
	# Schaufel angelehnt an das Fass
	var fp := Vector3(1.1, 0, -0.55)
	_rod(K, W[1], fp + Vector3(-0.35, 0.0, 0.1), fp + Vector3(-0.25, 1.05, 0.0), 0.018, 6)
	K.add(_box(0.2, 0.25, 0.02), iron, fp + Vector3(-0.36, 0.13, 0.11), Vector3(-0.1, 0, 0.1))
	# Löschfass + Eimer
	for i in 14:
		var a := i * TAU / 14.0
		K.add(_box(0.11, 0.6, 0.025), W[i % 3], fp + Vector3(sin(a) * 0.26, 0.3, cos(a) * 0.26), Vector3(0, a, 0))
	for y in [0.1, 0.5]:
		K.add(_tor(0.26, 0.285, 18), iron, fp + Vector3(0, y, 0), Vector3.ZERO, Vector3(1, 1.5, 1))
	K.add(_cyl(0.25, 0.25, 0.01, 16), water, fp + Vector3(0, 0.55, 0))
	K.add(_cyl(0.1, 0.08, 0.16, 10), W[0], fp + Vector3(0.35, 0.08, 0.25))
	_rod(K, iron, fp + Vector3(0.27, 0.16, 0.25), fp + Vector3(0.35, 0.26, 0.25), 0.005, 3)
	_rod(K, iron, fp + Vector3(0.43, 0.16, 0.25), fp + Vector3(0.35, 0.26, 0.25), 0.005, 3)
	# Kohlenkörbe
	for k in 2:
		var c := Vector3(-0.95 + k * 0.45, 0, -0.55)
		K.add(_cyl(0.2, 0.15, 0.35, 14), wick, c + Vector3(0, 0.175, 0))
		K.add(_tor(0.18, 0.21, 16), K.mat(Color(0.45, 0.33, 0.18), 0.9), c + Vector3(0, 0.35, 0), Vector3.ZERO, Vector3(1, 1.5, 1))
		if k == 0:
			for i in 9:
				K.add(_box(0.09, 0.05, 0.06), coal[i % 2], c + Vector3(rng.randf_range(-0.12, 0.12), 0.36 + rng.randf() * 0.05, rng.randf_range(-0.12, 0.12)), Vector3(rng.randf(), rng.randf() * 3, 0))

# =====================================================================
# Gruppe 7: Rohstoffbetriebe – Hackklotz, Sägebock, Pflanzgarten, Netzgestell, Garbenhocke, Kartentisch
# =====================================================================

# Hackklotz: dicker Stammabschnitt mit eingeschlagener Axt, gespaltene Scheite, Spaltkeil, Späne
static func _hackklotz(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var bark := K.mat(Color(0.33, 0.24, 0.16), 0.95)
	var cut := K.mat(Color(0.8, 0.64, 0.42), 0.8)
	var ring := K.mat(Color(0.65, 0.48, 0.3), 0.8)
	var iron := K.mat(Color(0.5, 0.51, 0.53), 0.35, 0.5)
	K.add(_cyl(0.3, 0.33, 0.5, 16), bark, Vector3(0, 0.25, 0))
	K.add(_cyl(0.29, 0.29, 0.01, 16), cut, Vector3(0, 0.505, 0))
	for r in [0.08, 0.16, 0.23]:
		K.add(_tor(r, r + 0.008, 16), ring, Vector3(0, 0.51, 0), Vector3.ZERO, Vector3(1, 0.2, 1))
	if not _w:   # Axt im Klotz
		K.add(_box(0.03, 0.12, 0.16), iron, Vector3(0.05, 0.56, 0.0), Vector3(0, 0, 0.2))
		_rod(K, W[1], Vector3(0.05, 0.6, 0.0), Vector3(0.55, 0.85, 0.0), 0.022, 8)
	for i in 6:   # Scheite
		var a := rng.randf() * TAU
		var p := Vector3(cos(a) * rng.randf_range(0.45, 0.8), 0.06, sin(a) * rng.randf_range(0.45, 0.8))
		K.add(_prism(0.14, 0.12, 0.38), cut if i % 2 else bark, p, Vector3(PI / 2, rng.randf() * TAU, 0))
	K.add(_box(0.05, 0.03, 0.18), iron, Vector3(-0.2, 0.52, 0.12), Vector3(0, 0.5, 0))   # Keil
	for i in 14:
		K.add(_box(0.05, 0.005, 0.03), cut, Vector3(rng.randf_range(-0.6, 0.6), 0.005, rng.randf_range(-0.6, 0.6)), Vector3(0, rng.randf() * 3, 0))

# Sägebock: X-Bock mit aufgelegtem Stamm, Bügelsäge im Schnitt, abgesägte Rollen, Sägemehl
static func _saegebock(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var bark := K.mat(Color(0.33, 0.24, 0.16), 0.95)
	var cut := K.mat(Color(0.8, 0.64, 0.42), 0.8)
	var iron := K.mat(Color(0.5, 0.51, 0.53), 0.35, 0.5)
	var dust := K.mat(Color(0.66, 0.54, 0.36), 1.0)
	for x in [-0.4, 0.4]:
		for s in [-1, 1]:
			_rod(K, W[0], Vector3(x, 0, s * 0.3), Vector3(x, 0.8, -s * 0.12), 0.035, 6)
	_rod(K, W[1], Vector3(-0.45, 0.35, 0), Vector3(0.45, 0.35, 0), 0.025, 6)
	K.add(_cyl(0.15, 0.15, 1.4, 14), bark, Vector3(0.1, 0.82, 0), Vector3(0, 0, PI / 2))
	for s in [-1, 1]:
		K.add(_cyl(0.145, 0.145, 0.01, 14), cut, Vector3(0.1 + s * 0.705, 0.82, 0), Vector3(0, 0, PI / 2))
	if not _w:   # Bügelsäge im Schnitt
		var c := Vector3(0.62, 0.9, 0)
		K.add(_box(0.6, 0.03, 0.003), iron, c)
		_rod(K, W[2], c + Vector3(-0.3, 0, 0), c + Vector3(-0.3, 0.32, 0), 0.015, 5)
		_rod(K, W[2], c + Vector3(0.3, 0, 0), c + Vector3(0.3, 0.32, 0), 0.015, 5)
		_rod(K, W[1], c + Vector3(-0.3, 0.32, 0), c + Vector3(0.3, 0.32, 0), 0.02, 6)
	for i in 3:   # abgesägte Rollen
		K.add(_cyl(0.15, 0.15, 0.3, 14), bark, Vector3(1.0 + i * 0.05, 0.15 + (0.3 if i == 2 else 0.0), -0.2 + (i % 2) * 0.32))
	K.add(_cyl(0.3, 0.35, 0.02, 14), dust, Vector3(0.62, 0.01, 0))

# Pflanzgarten: eingefasstes Beet mit Reihen von Setzlingen (verschiedene Größen), Gießkanne, Spaten, Weidenzaun
static func _pflanzgarten(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var soil := K.mat(Color(0.3, 0.21, 0.14), 1.0)
	var needle := [K.mat(Color(0.16, 0.36, 0.2), 0.9), K.mat(Color(0.2, 0.42, 0.22), 0.9)]
	var leaf := K.mat(Color(0.35, 0.55, 0.22), 0.9)
	var iron := K.mat(Color(0.45, 0.46, 0.48), 0.35, 0.5)
	var zinc := K.mat(Color(0.55, 0.58, 0.6), 0.3, 0.6)
	K.add(_box(1.6, 0.12, 1.0), soil, Vector3(0, 0.06, 0))
	for s in [-1, 1]:
		K.add(_box(1.64, 0.16, 0.04), W[0], Vector3(0, 0.08, s * 0.52))
		K.add(_box(0.04, 0.16, 1.04), W[0], Vector3(s * 0.82, 0.08, 0))
	for row in 4:
		for i in 6:
			var p := Vector3(-0.62 + i * 0.25, 0.12, -0.36 + row * 0.24)
			var h := 0.08 + row * 0.06 + rng.randf() * 0.03
			if row % 2 == 0:   # Nadelbaum-Setzlinge
				K.add(_cyl(0.0, h * 0.45, h, 8), needle[i % 2], p + Vector3(0, h * 0.5 + 0.02, 0))
			else:   # Laubbaum-Setzlinge
				_rod(K, W[2], p, p + Vector3(0, h, 0), 0.006, 4)
				K.add(_sph(h * 0.35, 7), leaf, p + Vector3(0, h, 0))
	# Gießkanne
	var g := Vector3(1.05, 0, 0.35)
	K.add(_cyl(0.1, 0.11, 0.24, 12), zinc, g + Vector3(0, 0.12, 0))
	_rod(K, zinc, g + Vector3(0.08, 0.06, 0), g + Vector3(0.26, 0.26, 0), 0.015, 6)
	K.add(_cyl(0.035, 0.015, 0.04, 8), zinc, g + Vector3(0.27, 0.27, 0), Vector3(0, 0, -0.8))
	K.add(_tor(0.07, 0.09, 10), zinc, g + Vector3(-0.02, 0.26, 0), Vector3(PI / 2, 0, 0))
	# Spaten im Boden
	K.add(_box(0.16, 0.22, 0.02), iron, Vector3(1.05, 0.1, -0.3))
	_rod(K, W[1], Vector3(1.05, 0.2, -0.3), Vector3(1.05, 0.95, -0.3), 0.018, 6)
	K.add(_box(0.12, 0.03, 0.03), W[1], Vector3(1.05, 0.95, -0.3))
	# Weidenzaun hinten
	for i in 7:
		_rod(K, W[1], Vector3(-0.8 + i * 0.27, 0, -0.62), Vector3(-0.8 + i * 0.27, 0.45, -0.62), 0.015, 5)
	for y in [0.15, 0.25, 0.35]:
		_rod(K, K.mat(Color(0.5, 0.4, 0.24), 0.9), Vector3(-0.8, y, -0.62), Vector3(0.82, y, -0.62), 0.012, 5)

# Netzgestell: zwei Pfosten mit Querstange, aufgehängtes Fischernetz mit Korkschwimmern, Fischkorb, Reuse, Ruder
static func _netzgestell(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var net := K.mat(Color(0.55, 0.5, 0.4), 0.9)
	var cork := K.mat(Color(0.75, 0.55, 0.3), 0.9)
	var wick := K.mat(Color(0.58, 0.44, 0.25), 0.9)
	var fish := K.mat(Color(0.6, 0.66, 0.7), 0.4, 0.3)
	for x in [-0.8, 0.8]:
		_rod(K, W[0], Vector3(x, 0, 0), Vector3(x, 1.5, 0), 0.04, 6)
	_rod(K, W[1], Vector3(-0.9, 1.45, 0), Vector3(0.9, 1.45, 0), 0.03, 6)
	# Netz: Maschen aus dünnen Stäben, unten durchhängend
	for i in 13:
		var x := -0.72 + i * 0.12
		var sag := 0.08 * sin(PI * float(i) / 12.0)
		_rod(K, net, Vector3(x, 1.44, 0.01), Vector3(x + 0.02, 0.45 - sag, 0.03), 0.004, 3)
	for j in 8:
		var y := 1.35 - j * 0.12
		_rod(K, net, Vector3(-0.72, y, 0.015), Vector3(0.72, y - 0.03 * float(j) / 7.0, 0.02), 0.004, 3)
	for i in 6:
		K.add(_cyl(0.025, 0.025, 0.05, 8), cork, Vector3(-0.6 + i * 0.24, 1.42, 0.03), Vector3(0, 0, PI / 2))
	# Fischkorb mit Fischen
	var c := Vector3(-0.3, 0, 0.55)
	K.add(_cyl(0.22, 0.17, 0.3, 14), wick, c + Vector3(0, 0.15, 0))
	for i in 5:
		K.add(_sph(0.04, 7), fish, c + Vector3(rng.randf_range(-0.12, 0.12), 0.31, rng.randf_range(-0.1, 0.1)), Vector3(0, rng.randf() * 3, 0), Vector3(3.0, 0.8, 1.0))
	# Reuse (liegend)
	var rp := Vector3(0.55, 0.18, 0.55)
	for i in 4:
		K.add(_tor(0.17 - i * 0.03, 0.18 - i * 0.03, 12), wick, rp + Vector3(-0.2 + i * 0.15, 0, 0), Vector3(0, 0, PI / 2))
	for i in 6:
		var a := i * TAU / 6.0
		_rod(K, wick, rp + Vector3(-0.22, sin(a) * 0.17, cos(a) * 0.17), rp + Vector3(0.28, sin(a) * 0.08, cos(a) * 0.08), 0.006, 3)
	# Ruder angelehnt
	_rod(K, W[2], Vector3(1.0, 0, 0.2), Vector3(0.88, 1.5, 0.05), 0.022, 6)
	K.add(_box(0.16, 0.45, 0.02), W[2], Vector3(0.99, 0.25, 0.19), Vector3(0, 0, 0.08))

# Garbenhocke: zu einer Hocke zusammengestellte Getreidegarben, Sense angelehnt, Dreschflegel, Kornsack
static func _garbenhocke(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var straw := [K.mat(Color(0.74, 0.58, 0.27), 0.9), K.mat(Color(0.66, 0.51, 0.23), 0.9)]
	var ear := K.mat(Color(0.72, 0.56, 0.24), 0.9)
	var band := K.mat(Color(0.6, 0.48, 0.22), 0.9)
	var iron := K.mat(Color(0.5, 0.51, 0.53), 0.35, 0.5)
	var sack := K.mat(Color(0.58, 0.5, 0.38), 0.95)
	for i in 6:   # Garben im Kreis, oben zusammengelehnt
		var a := i * TAU / 6.0
		var b := Vector3(cos(a) * 0.32, 0, sin(a) * 0.32)
		var t := Vector3(cos(a) * 0.08, 1.0, sin(a) * 0.08)
		_rod(K, straw[i % 2], b, t, 0.14, 10, 0.09)
		_rod(K, band, b.lerp(t, 0.42), b.lerp(t, 0.48), 0.13, 10, 0.125)
		for j in 4:
			K.add(_sph(0.035, 6), ear, t + Vector3(rng.randf_range(-0.07, 0.07), rng.randf_range(-0.02, 0.06), rng.randf_range(-0.07, 0.07)), Vector3.ZERO, Vector3(0.7, 1.6, 0.7))
	K.add(_cyl(0.02, 0.22, 0.3, 10), straw[0], Vector3(0, 1.08, 0))   # Hut-Garbe obenauf
	# Sense angelehnt
	var sb := Vector3(0.75, 0, -0.2)
	_rod(K, W[1], sb, sb + Vector3(-0.15, 1.6, 0.1), 0.02, 6)
	_rod(K, W[2], sb + Vector3(-0.08, 0.85, 0.05), sb + Vector3(0.08, 0.88, 0.15), 0.015, 5)
	K.add(_box(0.6, 0.02, 0.06), iron, sb + Vector3(-0.42, 1.58, 0.1), Vector3(0, 0.3, 0.15))
	# Dreschflegel liegend
	_rod(K, W[1], Vector3(-0.9, 0.03, 0.4), Vector3(-0.2, 0.03, 0.65), 0.02, 6)
	_rod(K, W[0], Vector3(-0.15, 0.04, 0.67), Vector3(0.25, 0.04, 0.5), 0.03, 6)
	K.add(_tor(0.015, 0.025, 6), band, Vector3(-0.18, 0.04, 0.66), Vector3(PI / 2, 0, 0))
	# Kornsack
	K.add(_sph(0.2, 10), sack, Vector3(-0.7, 0.2, -0.35), Vector3.ZERO, Vector3(1, 1.3, 0.9))
	K.add(_cyl(0.06, 0.1, 0.1, 8), sack, Vector3(-0.7, 0.48, -0.35))
	K.add(_tor(0.05, 0.065, 8), band, Vector3(-0.7, 0.45, -0.35))

# Kartentisch des Rutengängers: Tisch mit Landkarte, Kompass, Bündel Fähnchen, Wünschelrute, Laterne
static func _kartentisch(K: Goods3D.Kit, rng: RandomNumberGenerator) -> void:
	var W := _woods(K)
	var paper := K.mat(Color(0.9, 0.84, 0.66), 0.9)
	var ink := K.mat(Color(0.35, 0.25, 0.18), 0.9)
	var red := K.mat(Color(0.8, 0.15, 0.12), 0.8)
	var brass := K.mat(Color(0.75, 0.6, 0.3), 0.4, 0.6)
	var hazel := K.mat(Color(0.5, 0.36, 0.2), 0.8)
	K.add(_box(1.0, 0.05, 0.65), W[0], Vector3(0, 0.76, 0))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_rod(K, W[1], Vector3(sx * 0.44, 0, sz * 0.27), Vector3(sx * 0.44, 0.74, sz * 0.27), 0.03, 6)
	K.add(_box(0.6, 0.005, 0.45), paper, Vector3(-0.05, 0.79, 0), Vector3(0, 0.08, 0))
	for i in 5:   # eingezeichnete Wege/Flüsse
		K.add(_box(rng.randf_range(0.15, 0.4), 0.006, 0.008), ink, Vector3(rng.randf_range(-0.25, 0.15), 0.794, rng.randf_range(-0.17, 0.17)), Vector3(0, rng.randf() * PI, 0))
	for i in 3:   # Fundmarken
		K.add(_cyl(0.015, 0.015, 0.006, 8), red, Vector3(rng.randf_range(-0.25, 0.15), 0.796, rng.randf_range(-0.15, 0.15)))
	K.add(_cyl(0.045, 0.045, 0.02, 14), brass, Vector3(0.32, 0.8, 0.18))   # Kompass
	# Fähnchen-Bündel in einem Eimer
	var e := Vector3(0.75, 0, 0.25)
	K.add(_cyl(0.1, 0.08, 0.22, 10), W[2], e + Vector3(0, 0.11, 0))
	for i in 6:
		var a := i * TAU / 6.0
		var top := e + Vector3(cos(a) * 0.05, 0.75 + rng.randf() * 0.1, sin(a) * 0.05)
		_rod(K, W[1], e + Vector3(cos(a) * 0.03, 0.1, sin(a) * 0.03), top, 0.008, 4)
		K.add(_box(0.12, 0.08, 0.004), red, top + Vector3(0.06, -0.05, 0), Vector3(0, a, 0))
	# Wünschelrute (Y-Gabel) auf dem Tisch
	var w0 := Vector3(-0.3, 0.8, -0.22)
	_rod(K, hazel, w0, w0 + Vector3(-0.15, 0, -0.05), 0.012, 5)
	_rod(K, hazel, w0, w0 + Vector3(0.28, 0.0, 0.08), 0.01, 5)
	_rod(K, hazel, w0, w0 + Vector3(0.26, 0.0, -0.1), 0.01, 5)
	# Laterne
	var l := Vector3(0.38, 0.79, -0.18)
	K.add(_box(0.1, 0.16, 0.1), K.mat(Color(1, 0.8, 0.4), 0.3, 0.0, 0.6), l + Vector3(0, 0.09, 0))
	K.add(_cyl(0.0, 0.08, 0.06, 4), K.mat(Color(0.2, 0.2, 0.22), 0.5, 0.4), l + Vector3(0, 0.2, 0), Vector3(0, PI / 4, 0))
