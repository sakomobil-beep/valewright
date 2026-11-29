class_name Tools3D
# Detailgetreue Arbeitsgeräte der Betriebe (Bauplan-Liste, Zentrale „📐 Baupläne“).
# Wie Goods3D: viele kleine Teile → je Material eine Fläche in EINEM Mesh. Maße in Metern (Weltgröße, Siedler ≈ 1,7 m).
# Gruppe 1: Schmiede-Satz – Esse mit Blasebalg, Amboss, Löschtrog, Schleifstein, Werkzeugwand, Rennofen, Schmelztiegel, Prägestock.

static var _cache: Dictionary = {}
const KINDS := ["esse", "amboss", "loeschtrog", "schleifstein", "werkzeugwand", "rennofen", "schmelztiegel", "tiegelofen", "praegestock"]

static func has(k: String) -> bool:
	return k in KINDS

static func mesh(k: String) -> ArrayMesh:
	if _cache.has(k):
		return _cache[k]
	if not has(k):
		return null
	var K := Goods3D.Kit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k)
	Callable(Tools3D, "_" + k).call(K, rng)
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
