class_name Goods3D
# Detailgetreue Warenmodelle (ersetzen nach und nach die groben Modelle aus der Browser-Version).
# Jede Ware wird aus vielen kleinen Teilen gebaut und zu EINEM Mesh zusammengefügt (je Material eine Fläche),
# danach auf Größe und Lage des alten Modells gebracht – Tragen, Stapel und Abholplatz passen weiter.
# Genutzt von Items3D.mesh() (Tragen, Stapel, Umschlagplatz) und tools/render_goods.gd (Symbole in den Menüs).

static var _cache: Dictionary = {}
const KINDS := ["stamm", "bretter", "stein", "getreide", "mehl", "wasser", "brot", "fisch", "schwein", "hopfen", "wolle", "eisenbarren", "schinken", "flachs", "trauben", "muenzen", "schmuck", "bier", "honig", "lehm", "raeucherfisch", "milch", "kaese", "kuchen", "wein", "ziegel", "stoff", "kleidung", "eisenerz", "kohle", "golderz", "sehne", "schwert", "schild", "bogen", "pfeile", "karren", "kampfstock", "werkzeug"]

static func has(k: String) -> bool:
	return k in KINDS

# ---------- Baukasten ----------
class Kit:
	var tools: Dictionary = {}   # Material-Schlüssel → [SurfaceTool, Material]
	func mat(c: Color, rough := 0.85, metal := 0.0, emit := 0.0) -> String:
		var key := "%s|%.2f|%.2f|%.2f" % [c.to_html(), rough, metal, emit]
		if not tools.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var m := StandardMaterial3D.new()
			m.albedo_color = c
			m.roughness = rough
			m.metallic = metal
			if emit > 0.0:   # glühende Teile (Glut, Kohle, glühendes Eisen)
				m.emission_enabled = true
				m.emission = c
				m.emission_energy_multiplier = emit
			tools[key] = [st, m]
		return key
	func add(mesh: PrimitiveMesh, mk: String, pos: Vector3, rot := Vector3.ZERO, sc := Vector3.ONE) -> void:
		var t := Transform3D(Basis.from_euler(rot).scaled(sc), pos)
		tools[mk][0].append_from(mesh, 0, t)
	func commit() -> ArrayMesh:
		var am := ArrayMesh.new()
		for k in tools:
			var st: SurfaceTool = tools[k][0]
			var n0 := am.get_surface_count()
			st.commit(am)
			if am.get_surface_count() > n0:   # Material ohne Teile (z. B. Holzfäller-Werkzeug ohne Metall) erzeugt keine Fläche
				am.surface_set_material(am.get_surface_count() - 1, tools[k][1])
		return am

static func box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new(); b.size = Vector3(x, y, z); return b
static func cyl(t: float, b: float, h: float, seg := 14) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = t; c.bottom_radius = b; c.height = h; c.radial_segments = seg; c.rings = 1; return c
static func sph(r: float, seg := 14) -> SphereMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2.0; s.radial_segments = seg; s.rings = seg / 2; return s
static func cap(r: float, h: float, seg := 12) -> CapsuleMesh:
	var c := CapsuleMesh.new(); c.radius = r; c.height = maxf(h, r * 2.0); c.radial_segments = seg; c.rings = 4; return c
static func tor(ri: float, ro: float, seg := 18) -> TorusMesh:
	var t := TorusMesh.new(); t.inner_radius = ri; t.outer_radius = ro; t.rings = seg; t.ring_segments = 6; return t
static func prism(x: float, y: float, z: float) -> PrismMesh:
	var p := PrismMesh.new(); p.size = Vector3(x, y, z); return p

static func mesh(k: String, ref: AABB = AABB()) -> ArrayMesh:
	if _cache.has(k):
		return _cache[k]
	if not has(k):
		return null
	var K := Kit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(k)
	Callable(Goods3D, "_" + k).call(K, rng)
	var am := K.commit()
	if ref.size != Vector3.ZERO:
		am = _fit(am, ref)
	_cache[k] = am
	return am

# auf Größe und Mitte des alten Modells bringen (größte Kante gleich lang)
static func _fit(am: ArrayMesh, ref: AABB) -> ArrayMesh:
	var a := am.get_aabb()
	var s := maxf(ref.size.x, maxf(ref.size.y, ref.size.z)) / maxf(0.0001, maxf(a.size.x, maxf(a.size.y, a.size.z)))
	var t := Transform3D(Basis().scaled(Vector3.ONE * s), ref.get_center() - a.get_center() * s)
	var out := ArrayMesh.new()
	for i in am.get_surface_count():
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append_from(am, i, t)
		st.commit(out)
		out.surface_set_material(i, am.surface_get_material(i))
	return out

# =====================================================================
# Baumstamm: Rinde mit Furchen, helle Schnittflächen mit Jahresringen, Aststummel
static func _stamm(K: Kit, rng: RandomNumberGenerator) -> void:
	var bark := K.mat(Color(0.36, 0.25, 0.16), 0.95)
	var bark2 := K.mat(Color(0.27, 0.19, 0.12), 0.95)
	var wood := K.mat(Color(0.86, 0.7, 0.47), 0.8)
	var ring := K.mat(Color(0.7, 0.52, 0.32), 0.8)
	K.add(cyl(0.13, 0.145, 1.0, 16), bark, Vector3.ZERO, Vector3(0, 0, PI / 2))
	for i in 10:   # Rindenfurchen
		var a := i * TAU / 10.0 + rng.randf_range(-0.1, 0.1)
		K.add(box(rng.randf_range(0.5, 0.9), 0.02, 0.025), bark2, Vector3(rng.randf_range(-0.1, 0.1), sin(a) * 0.138, cos(a) * 0.138), Vector3(a, 0, 0))
	for sx in [-1, 1]:
		var r: float = 0.13 if sx < 0 else 0.145
		K.add(cyl(r - 0.012, r - 0.012, 0.012, 16), wood, Vector3(sx * 0.502, 0, 0), Vector3(0, 0, PI / 2))
		for j in 3:
			K.add(tor(0.025 + j * 0.035, 0.03 + j * 0.035, 16), ring, Vector3(sx * 0.509, 0, 0), Vector3(0, 0, PI / 2), Vector3(1, 0.15, 1))
	K.add(cyl(0.03, 0.045, 0.12, 8), bark, Vector3(0.18, 0.16, 0.02), Vector3(0, 0, -0.4))   # Aststummel
	K.add(cyl(0.028, 0.028, 0.008, 8), wood, Vector3(0.205, 0.215, 0.02), Vector3(0, 0, -0.4))
	K.add(sph(0.035, 8), bark2, Vector3(-0.25, 0.12, -0.07), Vector3.ZERO, Vector3(1, 0.5, 1))   # Knoten

# Bretter: drei gesägte Bretter übereinander, jedes etwas anders getönt, mit Maserung und Sägekanten
static func _bretter(K: Kit, rng: RandomNumberGenerator) -> void:
	var cols := [Color(0.74, 0.53, 0.3), Color(0.66, 0.46, 0.26), Color(0.78, 0.57, 0.33)]
	var grain := K.mat(Color(0.5, 0.33, 0.17), 0.85)
	var endc := K.mat(Color(0.72, 0.52, 0.3), 0.85)
	for i in 3:
		var y := i * 0.05
		var off := Vector3(rng.randf_range(-0.04, 0.04), y, rng.randf_range(-0.012, 0.012))
		var rot := Vector3(0, rng.randf_range(-0.03, 0.03), 0)
		K.add(box(1.04, 0.045, 0.19), K.mat(cols[i], 0.85), off, rot)
		for g in 4:   # Maserung oben
			K.add(box(rng.randf_range(0.35, 0.8), 0.003, 0.006), grain, off + Vector3(rng.randf_range(-0.2, 0.2), 0.024, -0.07 + g * 0.045), rot)
		K.add(sph(0.012, 6), grain, off + Vector3(rng.randf_range(-0.3, 0.3), 0.024, rng.randf_range(-0.05, 0.05)), Vector3.ZERO, Vector3(1.6, 0.2, 1))   # Ast
		for sx in [-1, 1]:
			K.add(box(0.004, 0.044, 0.188), endc, off + Vector3(sx * 0.521, 0, 0), rot)

# Steine: drei behauene Sandstein-Quader mit abgesetzten Kanten und Meißelspuren
static func _stein(K: Kit, rng: RandomNumberGenerator) -> void:
	var cols := [Color(0.56, 0.5, 0.44), Color(0.5, 0.46, 0.41), Color(0.6, 0.53, 0.45)]
	var edge := K.mat(Color(0.42, 0.38, 0.34), 0.95)
	var mark := K.mat(Color(0.33, 0.3, 0.27), 0.95)
	var blocks := [[Vector3(-0.12, 0.0, 0.0), Vector3(0.26, 0.15, 0.2)], [Vector3(0.13, 0.0, 0.03), Vector3(0.24, 0.15, 0.2)], [Vector3(0.0, 0.155, -0.01), Vector3(0.27, 0.15, 0.2)]]
	for i in 3:
		var p: Vector3 = blocks[i][0]
		var s: Vector3 = blocks[i][1]
		var rot := Vector3(0, rng.randf_range(-0.12, 0.12), 0)
		K.add(box(s.x - 0.02, s.y - 0.02, s.z - 0.02), K.mat(cols[i], 0.95), p, rot)
		K.add(box(s.x, s.y - 0.035, s.z - 0.035), edge, p, rot)   # Fase rundum
		K.add(box(s.x - 0.035, s.y, s.z - 0.035), edge, p, rot)
		K.add(box(s.x - 0.035, s.y - 0.035, s.z), edge, p, rot)
		for j in 4:
			K.add(box(0.004, s.y * 0.5, 0.003), mark, p + Vector3(-s.x * 0.3 + j * s.x * 0.18, 0, s.z * 0.5), rot + Vector3(0, 0, 0.3))

# Getreide: Garbe aus vielen Halmen mit Ähren und Grannen, Strohband in der Mitte, unten aufgefächert
static func _getreide(K: Kit, rng: RandomNumberGenerator) -> void:
	var straw := K.mat(Color(0.86, 0.72, 0.38), 0.9)
	var straw2 := K.mat(Color(0.76, 0.62, 0.3), 0.9)
	var ear := K.mat(Color(0.9, 0.7, 0.3), 0.8)
	var ear2 := K.mat(Color(0.8, 0.6, 0.24), 0.8)
	var band := K.mat(Color(0.55, 0.4, 0.2), 0.9)
	for i in 40:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var d := Vector3(cos(a) * r, 0, sin(a) * r)
		# Halm von unten (leicht gespreizt) über das Band (eng) nach oben (Ähren fächern auf)
		var bot := d * 0.07 + Vector3(0, -0.33, 0)
		var mid := d * 0.035 + Vector3(0, 0.0, 0)
		var top := d * 0.12 + Vector3(0, 0.27 + rng.randf_range(-0.02, 0.03), 0)
		var m := straw if i % 3 else straw2
		for seg in [[bot, mid], [mid, top]]:
			var v: Vector3 = seg[1] - seg[0]
			var rot := Vector3(atan2(v.z, v.y), 0, -atan2(v.x, v.y))
			K.add(cyl(0.005, 0.006, v.length(), 5), m, (seg[0] + seg[1]) * 0.5, rot)
		var tv := (top - mid).normalized()
		var er := Vector3(atan2(tv.z, tv.y), 0, -atan2(tv.x, tv.y))
		K.add(cap(0.016, 0.1, 6), ear if i % 2 else ear2, top + tv * 0.05, er)
		K.add(cyl(0.0012, 0.002, 0.09, 3), straw, top + tv * 0.13, er)   # Grannen
	K.add(tor(0.035, 0.055, 16), band, Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(1, 0.8, 1))
	K.add(tor(0.033, 0.052, 16), band, Vector3(0, -0.03, 0), Vector3(0.15, 0, 0.1), Vector3(1, 0.7, 1))

# Mehlsack: Leinensack mit Falten, oben zugebunden (Kordel), weißer Mehlstaub am Hals
static func _mehl(K: Kit, rng: RandomNumberGenerator) -> void:
	var cloth := K.mat(Color(0.8, 0.71, 0.54), 0.98)
	var fold := K.mat(Color(0.68, 0.6, 0.44), 0.98)
	var cord := K.mat(Color(0.45, 0.32, 0.18), 0.9)
	var flour := K.mat(Color(0.97, 0.96, 0.93), 1.0)
	var stamp := K.mat(Color(0.42, 0.26, 0.16), 0.95)
	# gefüllter Jutesack: unten breit und rund, oben zusammengerafft
	K.add(cyl(0.17, 0.2, 0.34, 18), cloth, Vector3(0, -0.08, 0), Vector3.ZERO, Vector3(1, 1, 0.8))
	K.add(sph(0.2, 18), cloth, Vector3(0, -0.24, 0), Vector3.ZERO, Vector3(1, 0.35, 0.8))
	K.add(sph(0.17, 16), cloth, Vector3(0, 0.09, 0), Vector3.ZERO, Vector3(1, 0.55, 0.8))
	K.add(cyl(0.045, 0.09, 0.1, 12), cloth, Vector3(0, 0.19, 0))
	K.add(cyl(0.07, 0.04, 0.08, 12), cloth, Vector3(0, 0.27, 0))   # gerüschter Zipfel
	K.add(tor(0.04, 0.056, 14), cord, Vector3(0, 0.225, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
	K.add(cyl(0.006, 0.006, 0.12, 4), cord, Vector3(0.06, 0.17, 0.03), Vector3(0, 0, 0.6))
	for i in 7:   # senkrechte Falten
		var a := i * TAU / 7.0 + rng.randf_range(-0.2, 0.2)
		K.add(box(0.014, rng.randf_range(0.14, 0.24), 0.014), fold, Vector3(sin(a) * 0.185, -0.05 + rng.randf_range(-0.05, 0.05), cos(a) * 0.148), Vector3(0, a, rng.randf_range(-0.15, 0.15)))
	K.add(sph(0.06, 10), flour, Vector3(0.02, 0.2, 0.02), Vector3.ZERO, Vector3(1.4, 0.3, 1.2))
	for i in 6:
		K.add(sph(0.018, 6), flour, Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-0.1, 0.12), 0.15), Vector3.ZERO, Vector3(1.4, 1.0, 0.25))
	K.add(box(0.13, 0.09, 0.004), stamp, Vector3(0, -0.06, 0.162))   # Mühlenzeichen
	K.add(box(0.09, 0.012, 0.004), cloth, Vector3(0, -0.06, 0.165))

# Wassereimer: Holzdauben, zwei Eisenreifen, Bügel mit Griff, Wasser mit Glanz
static func _wasser(K: Kit, rng: RandomNumberGenerator) -> void:
	var cols := [Color(0.6, 0.42, 0.24), Color(0.55, 0.38, 0.21), Color(0.64, 0.45, 0.26)]
	var iron := K.mat(Color(0.3, 0.3, 0.32), 0.45, 0.7)
	var water := K.mat(Color(0.3, 0.55, 0.78), 0.1)
	var inner := K.mat(Color(0.42, 0.28, 0.15), 0.9)
	for i in 14:   # Dauben
		var a := i * TAU / 14.0
		K.add(box(0.07, 0.38, 0.018), K.mat(cols[i % 3], 0.9), Vector3(sin(a) * 0.145, 0, cos(a) * 0.145), Vector3(-0.08, a, 0))
	K.add(cyl(0.13, 0.13, 0.02, 16), inner, Vector3(0, -0.18, 0))
	K.add(cyl(0.15, 0.15, 0.01, 18), water, Vector3(0, 0.15, 0))
	K.add(sph(0.03, 8), K.mat(Color(0.8, 0.9, 1.0), 0.05), Vector3(0.05, 0.156, -0.04), Vector3.ZERO, Vector3(1.6, 0.05, 0.8))   # Glanz
	for y in [-0.11, 0.12]:
		var r: float = 0.152 + y * 0.09
		K.add(tor(r - 0.006, r + 0.008, 22), iron, Vector3(0, y, 0), Vector3.ZERO, Vector3(1, 1.6, 1))
	K.add(tor(0.16, 0.172, 22), iron, Vector3(0, 0.2, 0), Vector3(PI / 2, 0, 0), Vector3(1, 1, 1.2))   # Bügel
	K.add(cyl(0.022, 0.022, 0.1, 8), K.mat(Color(0.5, 0.35, 0.2), 0.9), Vector3(0, 0.37, 0), Vector3(0, 0, PI / 2))   # Holzgriff

# Brot: runder Laib (Bauernbrot) mit dunkler Kruste, hellen Einschnitten und Mehlstaub
static func _brot(K: Kit, rng: RandomNumberGenerator) -> void:
	var crust := K.mat(Color(0.52, 0.3, 0.13), 0.75)
	var crust2 := K.mat(Color(0.4, 0.22, 0.09), 0.75)
	var cut := K.mat(Color(0.9, 0.72, 0.45), 0.8)
	var flour := K.mat(Color(0.95, 0.92, 0.85), 1.0)
	K.add(sph(0.26, 22), crust, Vector3(0, 0, 0), Vector3.ZERO, Vector3(1.15, 0.45, 0.85))
	K.add(cyl(0.255, 0.24, 0.05, 22), crust2, Vector3(0, -0.07, 0), Vector3.ZERO, Vector3(1.05, 1, 0.95))   # Boden
	for i in 3:   # Einschnitte
		K.add(cap(0.022, 0.3, 6), cut, Vector3(-0.11 + i * 0.11, 0.105 - absf(i - 1) * 0.012, 0), Vector3(PI / 2, 0, 0.5), Vector3(1, 1, 0.6))
	for i in 22:
		K.add(sph(0.012, 5), flour, Vector3(rng.randf_range(-0.2, 0.2), 0.105, rng.randf_range(-0.13, 0.13)), Vector3.ZERO, Vector3(1.5, 0.15, 1.2))

# Fisch: Forelle mit spitzem Kopf, Kiemendeckel, Auge, Rücken- und Schwanzflosse, Punkten und hellem Bauch
static func _fisch(K: Kit, rng: RandomNumberGenerator) -> void:
	var back := K.mat(Color(0.36, 0.42, 0.36), 0.35, 0.2)
	var side := K.mat(Color(0.7, 0.72, 0.66), 0.3, 0.3)
	var belly := K.mat(Color(0.93, 0.9, 0.84), 0.35)
	var pink := K.mat(Color(0.85, 0.5, 0.5), 0.4)
	var fin := K.mat(Color(0.48, 0.48, 0.4), 0.6)
	var dot := K.mat(Color(0.15, 0.15, 0.13), 0.5)
	K.add(sph(0.1, 18), side, Vector3(0, 0, 0), Vector3.ZERO, Vector3(2.7, 1.0, 0.5))
	K.add(sph(0.095, 16), back, Vector3(0, 0.035, 0), Vector3.ZERO, Vector3(2.55, 0.7, 0.45))
	K.add(sph(0.09, 16), belly, Vector3(0.02, -0.035, 0), Vector3.ZERO, Vector3(2.4, 0.6, 0.44))
	K.add(box(0.36, 0.022, 0.03), pink, Vector3(0.0, -0.005, 0), Vector3.ZERO, Vector3(1, 1, 1.6))   # rosa Seitenband
	K.add(sph(0.07, 14), side, Vector3(0.24, -0.005, 0), Vector3.ZERO, Vector3(1.2, 0.95, 0.62))   # Kopf
	K.add(tor(0.05, 0.058, 14), fin, Vector3(0.2, -0.005, 0), Vector3(0, 0, PI / 2), Vector3(1, 1.4, 0.95))   # Kiemendeckel
	for sz in [-1, 1]:
		K.add(sph(0.016, 8), K.mat(Color(0.9, 0.85, 0.5), 0.2), Vector3(0.28, 0.018, sz * 0.04))
		K.add(sph(0.009, 6), dot, Vector3(0.287, 0.018, sz * 0.046))
		K.add(prism(0.07, 0.05, 0.006), fin, Vector3(0.12, -0.06, sz * 0.03), Vector3(0, 0, -2.4))   # Brustflosse
	K.add(cyl(0.022, 0.04, 0.09, 10), side, Vector3(-0.29, 0, 0), Vector3(0, 0, PI / 2), Vector3(1, 1, 0.55))   # Schwanzstiel
	K.add(prism(0.13, 0.1, 0.012), fin, Vector3(-0.37, 0, 0), Vector3(0, 0, PI / 2))   # Schwanzflosse
	K.add(prism(0.1, 0.055, 0.008), fin, Vector3(0.02, 0.1, 0), Vector3(0, 0, 0.15))   # Rückenflosse
	K.add(prism(0.05, 0.03, 0.006), fin, Vector3(-0.17, 0.075, 0))   # Fettflosse
	K.add(prism(0.06, 0.035, 0.006), fin, Vector3(-0.15, -0.085, 0), Vector3(0, 0, PI))   # Afterflosse
	K.add(cyl(0.03, 0.03, 0.003, 10), K.mat(Color(0.12, 0.1, 0.1), 0.6), Vector3(0.335, -0.02, 0), Vector3(0, 0, PI / 2), Vector3(1, 1, 0.5))   # Maul
	for i in 16:   # Punkte
		var x := rng.randf_range(-0.22, 0.22)
		K.add(sph(0.007, 5), dot, Vector3(x, rng.randf_range(0.0, 0.07), (1 if i % 2 else -1) * 0.046 * sqrt(maxf(0.0, 1.0 - pow(x / 0.28, 2)))))

# Schwein: Hausschwein mit rundem Körper, Speckfalten, Rüssel mit Nasenlöchern, Schlappohren, Ringelschwanz, Klauen
static func _schwein(K: Kit, rng: RandomNumberGenerator) -> void:
	var pink := K.mat(Color(0.94, 0.68, 0.64), 0.7)
	var pink2 := K.mat(Color(0.86, 0.58, 0.55), 0.7)
	var dark := K.mat(Color(0.35, 0.18, 0.17), 0.6)
	var hoof := K.mat(Color(0.32, 0.24, 0.2), 0.6)
	var eye := K.mat(Color(0.08, 0.06, 0.05), 0.3)
	K.add(cap(0.2, 0.7, 16), pink, Vector3(0, 0.0, 0), Vector3(0, 0, PI / 2), Vector3(1, 1, 0.95))   # Rumpf
	K.add(sph(0.2, 16), pink, Vector3(-0.2, 0.02, 0), Vector3.ZERO, Vector3(1.0, 1.05, 1.0))   # Schinkenpartie
	K.add(sph(0.16, 14), pink, Vector3(0.33, 0.04, 0), Vector3.ZERO, Vector3(1.0, 0.95, 0.95))   # Kopf
	K.add(cyl(0.065, 0.08, 0.1, 14), pink2, Vector3(0.46, 0.0, 0), Vector3(0, 0, PI / 2))   # Rüssel
	K.add(cyl(0.066, 0.066, 0.008, 14), K.mat(Color(0.95, 0.6, 0.6), 0.6), Vector3(0.512, 0.0, 0), Vector3(0, 0, PI / 2))
	for sz in [-1, 1]:
		K.add(sph(0.012, 6), dark, Vector3(0.517, 0.0, sz * 0.022), Vector3.ZERO, Vector3(0.4, 1.2, 0.8))   # Nasenloch
		K.add(sph(0.016, 8), eye, Vector3(0.43, 0.09, sz * 0.085))
		K.add(prism(0.12, 0.13, 0.02), pink2, Vector3(0.33, 0.17, sz * 0.09), Vector3(sz * 0.5, 0, -1.2))   # Schlappohr
		for sx in [-1, 1]:
			var lx := 0.2 if sx > 0 else -0.2
			K.add(cyl(0.045, 0.04, 0.16, 10), pink, Vector3(lx, -0.2, sz * 0.1))
			K.add(cyl(0.04, 0.042, 0.04, 8), hoof, Vector3(lx, -0.29, sz * 0.1))
	for i in 3:   # Speckfalten am Hals
		K.add(tor(0.15, 0.165, 18), pink2, Vector3(0.2 + i * 0.03, 0.02, 0), Vector3(0, 0, PI / 2), Vector3(1, 0.4, 1))
	for i in 7:   # Ringelschwanz
		var a := i * 0.9
		K.add(sph(0.016, 6), pink2, Vector3(-0.44 - i * 0.01, 0.08 + sin(a) * 0.035, cos(a) * 0.035))

# Hopfen: geflochtener Korb voller getrockneter Hopfendolden (zapfenförmig aus Deckblättern), daneben eine Dolde mit Blatt
static func _cone(K: Kit, mats: Array, p: Vector3, rot: Vector3, sc: float) -> void:
	var b := Basis.from_euler(rot)
	for k in 5:
		var y := -k * 0.022 * sc
		var r := (0.03 - k * 0.0045) * sc
		for j in 5:
			var a := j * TAU / 5.0 + k * 0.7
			var lp := Vector3(cos(a) * r * 0.5, y, sin(a) * r * 0.5)
			K.add(sph(r, 6), mats[(j + k) % mats.size()], p + b * lp, rot + Vector3(0.5, -a, 0), Vector3(1.0, 0.8, 0.5))
	K.add(cyl(0.002 * sc, 0.003 * sc, 0.03 * sc, 4), mats[0], p + b * Vector3(0, 0.02 * sc, 0), rot)

static func _hopfen(K: Kit, rng: RandomNumberGenerator) -> void:
	var cone := [K.mat(Color(0.66, 0.76, 0.38), 0.8), K.mat(Color(0.74, 0.8, 0.44), 0.8), K.mat(Color(0.58, 0.68, 0.32), 0.8)]
	var wick := K.mat(Color(0.62, 0.46, 0.26), 0.9)
	var wick2 := K.mat(Color(0.52, 0.37, 0.2), 0.9)
	K.add(cyl(0.2, 0.15, 0.03, 18), wick2, Vector3(0, -0.12, 0))   # Boden
	for i in 16:   # Staken
		var a := i * TAU / 16.0
		K.add(cyl(0.008, 0.008, 0.22, 4), wick2, Vector3(cos(a) * 0.175, -0.02, sin(a) * 0.175), Vector3(sin(a) * 0.22, 0, -cos(a) * 0.22))
	for j in 6:   # Flechtringe
		var r := 0.152 + j * 0.01
		K.add(tor(r, r + 0.018, 24), wick if j % 2 else wick2, Vector3(0, -0.1 + j * 0.037, 0), Vector3.ZERO, Vector3(1, 1.4, 1))
	K.add(tor(0.2, 0.225, 24), wick, Vector3(0, 0.1, 0))   # Rand
	K.add(sph(0.19, 14), cone[2], Vector3(0, 0.08, 0), Vector3.ZERO, Vector3(1, 0.35, 1))
	for i in 16:   # Dolden obenauf
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.15
		_cone(K, cone, Vector3(cos(a) * r, 0.14 + (0.15 - r) * 0.35, sin(a) * r), Vector3(rng.randf_range(-1.2, 1.2), rng.randf() * TAU, rng.randf_range(-1.2, 1.2)), 1.3)

# Wolle: frisch geschorenes Vlies – weich gerollt aus vielen flauschigen Locken, cremeweiß mit hellen und dunkleren Spitzen
static func _wolle(K: Kit, rng: RandomNumberGenerator) -> void:
	var ws := [K.mat(Color(0.96, 0.94, 0.88), 1.0), K.mat(Color(0.92, 0.89, 0.8), 1.0), K.mat(Color(0.98, 0.97, 0.93), 1.0), K.mat(Color(0.86, 0.82, 0.72), 1.0)]
	K.add(sph(0.16, 14), ws[1], Vector3.ZERO, Vector3.ZERO, Vector3(1.15, 0.9, 1.0))
	for i in 70:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.7, 1), rng.randf_range(-1, 1)).normalized()
		var p := d * Vector3(0.18, 0.14, 0.16) * rng.randf_range(0.85, 1.05)
		K.add(sph(rng.randf_range(0.035, 0.06), 8), ws[i % 4], p, Vector3(rng.randf(), rng.randf(), rng.randf()), Vector3(1, rng.randf_range(0.7, 1.0), 1))
		if i % 3 == 0:   # Locke: kleine gekringelte Spitze
			K.add(tor(0.008, 0.02, 8), ws[(i + 1) % 4], p * 1.12, Vector3(rng.randf() * TAU, 0, rng.randf() * TAU))

# Eisenbarren: drei gegossene Barren (unten breiter, oben schmaler), dunkles Schmiedeeisen mit Gussnarben und leichtem Rost
static func _eisenbarren(K: Kit, rng: RandomNumberGenerator) -> void:
	var iron := K.mat(Color(0.46, 0.47, 0.5), 0.5, 0.3)
	var iron2 := K.mat(Color(0.38, 0.39, 0.42), 0.6, 0.3)
	var rust := K.mat(Color(0.45, 0.25, 0.14), 0.9, 0.2)
	var spots := [[Vector3(0, 0, -0.065), 0.0], [Vector3(0, 0, 0.065), 0.0], [Vector3(0, 0.075, 0), PI / 2]]
	for i in 3:
		var p: Vector3 = spots[i][0]
		var ry: float = spots[i][1]
		var b := Basis.from_euler(Vector3(0, ry, 0))
		# Barren: vierkantiger Kegelstumpf (unten breit, oben schmal), lang gezogen – klassische Gussform
		var m: String = iron if i != 1 else iron2
		var sc := Transform3D(b.scaled(Vector3(3.3, 1, 1.0)), p) * Transform3D(Basis.from_euler(Vector3(0, PI / 4, 0)), Vector3.ZERO)
		K.tools[m][0].append_from(cyl(0.042, 0.058, 0.07, 4), 0, sc)
		K.add(box(0.12, 0.004, 0.02), iron2, p + b * Vector3(0, 0.036, 0))   # Gießnarbe oben
		for k in 3:
			K.add(sph(0.012, 6), rust, p + b * Vector3(rng.randf_range(-0.15, 0.15), rng.randf_range(-0.02, 0.025), rng.randf_range(-0.05, 0.05)), Vector3.ZERO, Vector3(1.5, 0.3, 1.2))

# Schinken: geräucherte Schweinekeule – birnenförmig, dunkle Räucherschwarte, Anschnitt mit rosa Fleisch und weißem Fettrand,
# Knochenende oben, Aufhängeschnur
static func _schinken(K: Kit, rng: RandomNumberGenerator) -> void:
	var rind := K.mat(Color(0.55, 0.25, 0.14), 0.55)
	var rind2 := K.mat(Color(0.42, 0.18, 0.1), 0.6)
	var meat := K.mat(Color(0.86, 0.42, 0.42), 0.7)
	var fat := K.mat(Color(0.97, 0.92, 0.85), 0.7)
	var bone := K.mat(Color(0.93, 0.9, 0.82), 0.6)
	var cord := K.mat(Color(0.82, 0.78, 0.68), 0.9)
	K.add(sph(0.15, 18), rind, Vector3(0, -0.12, 0), Vector3.ZERO, Vector3(1.05, 1.15, 0.85))   # dicke Keule
	K.add(sph(0.12, 16), rind, Vector3(0, 0.02, -0.01), Vector3.ZERO, Vector3(0.95, 1.1, 0.8))
	K.add(cyl(0.05, 0.1, 0.12, 14), rind2, Vector3(0, 0.15, 0), Vector3.ZERO, Vector3(1, 1, 0.85))   # Hachse
	K.add(cyl(0.022, 0.028, 0.06, 8), bone, Vector3(0, 0.23, 0))   # Knochen
	K.add(sph(0.03, 8), bone, Vector3(0, 0.265, 0), Vector3.ZERO, Vector3(1.3, 0.7, 1.0))
	# Anschnitt vorn: Fettrand, Fleisch, Marmorierung
	K.add(cyl(0.115, 0.115, 0.02, 18), fat, Vector3(0, -0.1, 0.105), Vector3(PI / 2, 0, 0), Vector3(1, 1, 1.2))
	K.add(cyl(0.095, 0.095, 0.022, 18), meat, Vector3(0, -0.1, 0.108), Vector3(PI / 2, 0, 0), Vector3(1, 1, 1.2))
	for i in 5:
		K.add(sph(0.012, 6), fat, Vector3(rng.randf_range(-0.06, 0.06), -0.1 + rng.randf_range(-0.07, 0.07), 0.12), Vector3.ZERO, Vector3(1.6, 0.6, 0.2))
	K.add(sph(0.016, 6), bone, Vector3(0.01, -0.09, 0.12), Vector3.ZERO, Vector3(1, 1, 0.3))   # Knochen im Anschnitt
	for i in 6:   # Räuchermaserung
		K.add(sph(0.03, 6), rind2, Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.2, 0.1), -0.1), Vector3.ZERO, Vector3(1.3, 1.0, 0.3))
	K.add(tor(0.028, 0.036, 12), cord, Vector3(0, 0.205, 0), Vector3.ZERO, Vector3(1, 0.5, 1))
	K.add(tor(0.03, 0.036, 12), cord, Vector3(0, 0.28, 0), Vector3(PI / 2, 0, 0), Vector3(1, 1.3, 1))   # Aufhängeschlaufe

# Flachs: getrocknete, goldbraune Flachsstängel als Bündel (Riste), zweimal gebunden, oben die runden braunen Samenkapseln
static func _flachs(K: Kit, rng: RandomNumberGenerator) -> void:
	var st := [K.mat(Color(0.8, 0.68, 0.42), 0.9), K.mat(Color(0.72, 0.58, 0.34), 0.9), K.mat(Color(0.86, 0.75, 0.5), 0.9)]
	var capm := [K.mat(Color(0.62, 0.48, 0.28), 0.8), K.mat(Color(0.5, 0.38, 0.22), 0.8)]
	var band := K.mat(Color(0.5, 0.38, 0.2), 0.9)
	for i in 46:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.05
		var bx := cos(a) * r
		var bz := sin(a) * r
		var h := rng.randf_range(0.6, 0.72)
		var lean := Vector3(-bz * 0.8, 0, bx * 0.8)
		K.add(cyl(0.004, 0.005, h, 4), st[i % 3], Vector3(bx, -0.02, bz), lean)
		var top := Vector3(bx * 1.6, h * 0.5 - 0.02, bz * 1.6)
		for c in 2 + i % 2:   # Kapseln an kurzen Stielen
			var ca := rng.randf() * TAU
			var cp := top + Vector3(cos(ca) * 0.02, rng.randf_range(-0.02, 0.03), sin(ca) * 0.02)
			K.add(cyl(0.0015, 0.0015, 0.03, 3), st[1], cp - Vector3(0, 0.015, 0), Vector3(cos(ca) * 0.5, 0, sin(ca) * 0.5))
			K.add(sph(0.011, 6), capm[c % 2], cp, Vector3.ZERO, Vector3(1, 0.9, 1))
	for y in [-0.12, 0.1]:
		K.add(tor(0.045, 0.06, 16), band, Vector3(0, y, 0), Vector3.ZERO, Vector3(1, 0.6, 1))

# Trauben: geflochtener Weidenkorb (geschlossener Boden, Henkel) gefüllt mit blauen Trauben samt Weinlaub
static func _trauben(K: Kit, rng: RandomNumberGenerator) -> void:
	var wick := K.mat(Color(0.66, 0.5, 0.3), 0.9)
	var wick2 := K.mat(Color(0.55, 0.4, 0.23), 0.9)
	var grape := [K.mat(Color(0.25, 0.2, 0.42), 0.35), K.mat(Color(0.3, 0.24, 0.48), 0.35), K.mat(Color(0.2, 0.16, 0.34), 0.35)]
	var leaf := K.mat(Color(0.32, 0.52, 0.2), 0.7)
	var stem := K.mat(Color(0.4, 0.3, 0.18), 0.8)
	K.add(cyl(0.16, 0.13, 0.035, 18), wick2, Vector3(0, -0.11, 0))   # fester Boden
	K.add(cyl(0.15, 0.125, 0.2, 18), wick2, Vector3(0, -0.02, 0))   # Innenwand (kein Loch)
	for i in 18:
		var a := i * TAU / 18.0
		K.add(cyl(0.008, 0.008, 0.22, 4), wick, Vector3(cos(a) * 0.15, -0.01, sin(a) * 0.15), Vector3(sin(a) * 0.12, 0, -cos(a) * 0.12))
	for j in 6:
		var r := 0.13 + j * 0.006
		K.add(tor(r, r + 0.02, 24), wick if j % 2 else wick2, Vector3(0, -0.1 + j * 0.035, 0), Vector3.ZERO, Vector3(1, 1.4, 1))
	K.add(tor(0.16, 0.185, 24), wick, Vector3(0, 0.1, 0))
	K.add(tor(0.15, 0.17, 24), wick2, Vector3(0, 0.1, 0), Vector3(PI / 2, 0, 0), Vector3(1, 1, 1))   # Henkel
	for c in 5:   # Trauben obenauf
		var a := c * TAU / 5.0 + 0.3
		var base := Vector3(cos(a) * 0.08, 0.12, sin(a) * 0.08)
		K.add(cyl(0.004, 0.004, 0.04, 4), stem, base + Vector3(0, 0.03, 0))
		for row in 4:
			var w := 4 - row
			for j in w:
				var ga := j * TAU / w + row * 0.5
				K.add(sph(0.022, 7), grape[(j + row + c) % 3], base + Vector3(cos(ga) * 0.018 * w, -row * 0.025 + 0.01, sin(ga) * 0.018 * w))
	for l in 3:
		var a := l * 2.1
		K.add(sph(0.06, 8), leaf, Vector3(cos(a) * 0.13, 0.13, sin(a) * 0.13), Vector3(0.3, a, 0.2), Vector3(1, 0.15, 0.8))

# Münze: eine einzelne Goldmünze, flach liegend, mit Randstab, Krone als Prägung und Perlkreis
static func _muenzen(K: Kit, rng: RandomNumberGenerator) -> void:
	var gold := K.mat(Color(0.98, 0.78, 0.28), 0.35, 0.25)
	var gold2 := K.mat(Color(0.82, 0.6, 0.16), 0.4, 0.25)
	K.add(cyl(0.2, 0.2, 0.035, 32), gold2, Vector3.ZERO)
	K.add(cyl(0.185, 0.185, 0.04, 32), gold, Vector3.ZERO)
	K.add(tor(0.175, 0.2, 32), gold2, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1, 0.4, 1))   # Randstab
	for i in 28:   # Perlkreis
		var a := i * TAU / 28.0
		K.add(sph(0.006, 5), gold2, Vector3(cos(a) * 0.155, 0.021, sin(a) * 0.155))
	# Krone als Prägung
	K.add(box(0.16, 0.012, 0.04), gold2, Vector3(0, 0.024, 0.04))
	for i in 3:
		K.add(prism(0.05, 0.012, 0.06), gold2, Vector3(-0.055 + i * 0.055, 0.024, -0.01), Vector3(PI / 2, 0, 0))
		K.add(sph(0.01, 6), gold2, Vector3(-0.055 + i * 0.055, 0.028, -0.045))

# Goldring: schlichter, glänzender Goldring
static func _schmuck(K: Kit, rng: RandomNumberGenerator) -> void:
	var gold := K.mat(Color(0.98, 0.78, 0.28), 0.3, 0.3)
	K.add(tor(0.13, 0.18, 40), gold, Vector3.ZERO, Vector3(PI / 2 - 0.5, 0.3, 0), Vector3(1, 1.6, 1))

# ===================== Gruppe 3: Lebensmittel und Handwerk =====================
# Bier: Holzfass mit Dauben, zwei Eisenreifen, Zapfhahn und Spund, daneben ein schäumender Holzkrug
static func _bier(K: Kit, rng: RandomNumberGenerator) -> void:
	var cols := [Color(0.58, 0.38, 0.2), Color(0.5, 0.32, 0.17), Color(0.63, 0.42, 0.23)]
	var iron := K.mat(Color(0.3, 0.3, 0.32), 0.5, 0.3)
	var top := K.mat(Color(0.48, 0.31, 0.16), 0.9)
	var brass := K.mat(Color(0.78, 0.6, 0.3), 0.4, 0.3)
	var foam := K.mat(Color(0.98, 0.96, 0.9), 1.0)
	for i in 16:   # bauchige Dauben
		var a := i * TAU / 16.0
		for s in [-1, 0, 1]:
			var r: float = 0.17 if s == 0 else 0.155
			K.add(box(0.068, 0.13, 0.02), K.mat(cols[i % 3], 0.9), Vector3(sin(a) * r - 0.06, s * 0.12, cos(a) * r), Vector3(-s * 0.12, a, 0))
	for y in [-0.2, 0.2]:
		K.add(cyl(0.145, 0.145, 0.015, 18), top, Vector3(-0.06, y * 0.95, 0))
	for y in [-0.15, -0.06, 0.06, 0.15]:
		var r: float = 0.172 - absf(y) * 0.12
		K.add(tor(r - 0.004, r + 0.008, 24), iron, Vector3(-0.06, y, 0), Vector3.ZERO, Vector3(1, 1.5, 1))
	K.add(cyl(0.012, 0.012, 0.07, 8), brass, Vector3(-0.06, -0.05, 0.2), Vector3(PI / 2, 0, 0))   # Zapfhahn
	K.add(box(0.02, 0.04, 0.012), brass, Vector3(-0.06, -0.03, 0.235))
	K.add(cyl(0.02, 0.02, 0.012, 8), top, Vector3(-0.06, 0.196, 0.06))   # Spund
	# Bierkrug daneben
	var mug := K.mat(Color(0.66, 0.46, 0.26), 0.85)
	K.add(cyl(0.065, 0.07, 0.16, 14), mug, Vector3(0.2, -0.13, 0.05))
	for y in [-0.18, -0.08]:
		K.add(tor(0.066, 0.076, 16), iron, Vector3(0.2, y, 0.05), Vector3.ZERO, Vector3(1, 1.2, 1))
	K.add(tor(0.035, 0.05, 12), mug, Vector3(0.28, -0.13, 0.05), Vector3(PI / 2, 0, 0), Vector3(1, 1, 1.3))
	K.add(cyl(0.062, 0.062, 0.01, 14), K.mat(Color(0.82, 0.55, 0.15), 0.3), Vector3(0.2, -0.05, 0.05))
	for i in 7:
		var a := i * TAU / 7.0
		K.add(sph(0.028, 7), foam, Vector3(0.2 + cos(a) * 0.04, -0.04 + rng.randf_range(0, 0.015), 0.05 + sin(a) * 0.04))
	K.add(sph(0.035, 7), foam, Vector3(0.2, -0.025, 0.05))

# Honig: bauchiges Glas mit goldenem Honig, Stoffdeckel mit Kordel, Holzlöffel (Honigdipper) davor
static func _honig(K: Kit, rng: RandomNumberGenerator) -> void:
	# bauchiges Honigglas mit glattem rotem Schraubdeckel und rundem Etikett mit Biene (Vorlage Kingman, 30.11.)
	var hon := K.mat(Color(0.95, 0.58, 0.1), 0.18)
	var hon_d := K.mat(Color(0.82, 0.45, 0.06), 0.2)
	var shine := K.mat(Color(1.0, 0.9, 0.62), 0.05)
	var lid := K.mat(Color(0.86, 0.24, 0.16), 0.45)
	var lid_d := K.mat(Color(0.7, 0.17, 0.12), 0.5)
	var label := K.mat(Color(0.98, 0.93, 0.84), 0.9)
	var bee := K.mat(Color(0.98, 0.78, 0.2), 0.6)
	var black := K.mat(Color(0.12, 0.08, 0.06), 0.7)
	var wing := K.mat(Color(1.0, 1.0, 1.0), 0.4)
	# bauchiger Körper, unten etwas abgeflacht, Schulter zum Hals
	K.add(sph(0.13, 22), hon, Vector3(0, -0.03, 0), Vector3.ZERO, Vector3(1.08, 0.88, 0.96))
	K.add(cyl(0.11, 0.115, 0.02, 20), hon_d, Vector3(0, -0.135, 0))   # Standfläche
	K.add(cyl(0.085, 0.12, 0.04, 20), hon, Vector3(0, 0.075, 0))       # Schulter
	K.add(cyl(0.085, 0.085, 0.03, 20), hon_d, Vector3(0, 0.105, 0))     # Hals
	# glatter Schraubdeckel mit gerundeter Kante
	K.add(cyl(0.1, 0.1, 0.045, 24), lid, Vector3(0, 0.14, 0))
	K.add(tor(0.085, 0.102, 24), lid, Vector3(0, 0.162, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
	K.add(cyl(0.088, 0.088, 0.008, 24), lid, Vector3(0, 0.166, 0))
	K.add(tor(0.098, 0.104, 24), lid_d, Vector3(0, 0.12, 0), Vector3.ZERO, Vector3(1, 0.5, 1))
	# Glanzlichter links
	K.add(sph(0.025, 8), shine, Vector3(-0.09, 0.02, 0.07), Vector3.ZERO, Vector3(0.5, 1.6, 0.3))
	K.add(sph(0.012, 6), shine, Vector3(-0.1, -0.05, 0.06), Vector3.ZERO, Vector3(0.6, 0.9, 0.3))
	# rundes Etikett vorne mit Biene
	var lp := Vector3(0.0, -0.02, 0.124)
	K.add(cyl(0.062, 0.062, 0.006, 20), label, lp, Vector3(PI / 2 - 0.12, 0, 0), Vector3(1.0, 1, 1.12))
	var bp := lp + Vector3(0.0, -0.004, 0.006)
	K.add(sph(0.026, 10), bee, bp, Vector3.ZERO, Vector3(1.3, 0.95, 0.5))
	for x in [-0.008, 0.008]:
		K.add(box(0.006, 0.048, 0.03), black, bp + Vector3(x, 0, 0.002))
	K.add(sph(0.016, 8), wing, bp + Vector3(-0.004, 0.026, 0.004), Vector3(0, 0, 0.3), Vector3(0.8, 1.2, 0.3))
	K.add(sph(0.014, 8), wing, bp + Vector3(0.012, 0.024, 0.006), Vector3(0, 0, -0.3), Vector3(0.8, 1.2, 0.3))
	K.add(sph(0.004, 5), black, bp + Vector3(-0.022, 0.005, 0.01))   # Auge
	for s in [-1, 1]:
		K.add(cyl(0.0015, 0.0015, 0.016, 4), black, bp + Vector3(-0.03, 0.02 + s * 0.003, 0.004), Vector3(0, 0, 0.6 + s * 0.3))

# Lehm: feuchter Lehmklumpen, rötlich-braun, mit Fingerdrücken und Spatenstich, auf einem Brett
static func _lehm(K: Kit, rng: RandomNumberGenerator) -> void:
	var clay := K.mat(Color(0.62, 0.36, 0.22), 0.55)
	var clay2 := K.mat(Color(0.52, 0.29, 0.17), 0.6)
	var wet := K.mat(Color(0.48, 0.26, 0.15), 0.25)
	var board := K.mat(Color(0.6, 0.44, 0.27), 0.9)
	K.add(box(0.46, 0.03, 0.34), board, Vector3(0, -0.12, 0))
	for x in [-0.15, 0.0, 0.15]:
		K.add(box(0.004, 0.031, 0.34), K.mat(Color(0.45, 0.32, 0.18), 0.9), Vector3(x + 0.07, -0.12, 0))
	K.add(sph(0.16, 16), clay, Vector3(0, -0.02, 0), Vector3.ZERO, Vector3(1.25, 0.65, 0.95))
	for i in 9:   # Brocken obenauf
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.03, 0.12)
		K.add(sph(rng.randf_range(0.04, 0.07), 9), clay if i % 2 else clay2, Vector3(cos(a) * r, 0.05 + rng.randf_range(0, 0.04), sin(a) * r * 0.8), Vector3(rng.randf(), rng.randf(), 0), Vector3(1.3, 0.7, 1))
	for i in 4:   # Fingerdrücke
		K.add(cap(0.012, 0.06, 6), wet, Vector3(-0.06 + i * 0.035, 0.085, 0.04), Vector3(PI / 2, 0, 0.2), Vector3(1, 1, 0.4))
	K.add(box(0.14, 0.09, 0.005), clay2, Vector3(0.12, 0.02, 0.0), Vector3(0, 0.4, 0.2))   # Spatenstich (glatte Fläche)
	for i in 5:
		K.add(sph(0.015, 6), wet, Vector3(rng.randf_range(-0.2, 0.2), -0.1, rng.randf_range(-0.15, 0.15)), Vector3.ZERO, Vector3(1.4, 0.3, 1.2))

# Räucherfisch: zwei goldbraun geräucherte Forellen an einer Schnur über einem Holzstab
static func _raeucherfisch(K: Kit, rng: RandomNumberGenerator) -> void:
	var skin := K.mat(Color(0.72, 0.46, 0.18), 0.45, 0.1)
	var skin2 := K.mat(Color(0.55, 0.32, 0.12), 0.5)
	var belly := K.mat(Color(0.88, 0.7, 0.4), 0.5)
	var fin := K.mat(Color(0.45, 0.28, 0.12), 0.6)
	var stick := K.mat(Color(0.5, 0.36, 0.2), 0.9)
	var cord := K.mat(Color(0.82, 0.76, 0.62), 0.9)
	K.add(cyl(0.012, 0.012, 0.42, 6), stick, Vector3(0, 0.28, 0), Vector3(0, 0, PI / 2))
	for f in 2:
		var x := -0.08 + f * 0.16
		var zz := f * 0.02
		# Fisch hängt am Schwanz, Kopf nach unten
		K.add(sph(0.08, 14), skin, Vector3(x, 0.0, zz), Vector3.ZERO, Vector3(0.5, 2.6, 0.38))
		K.add(sph(0.075, 14), skin2, Vector3(x - 0.012, 0.0, zz), Vector3.ZERO, Vector3(0.38, 2.5, 0.36))   # dunkler Rücken
		K.add(sph(0.07, 14), belly, Vector3(x + 0.015, -0.01, zz), Vector3.ZERO, Vector3(0.3, 2.2, 0.35))
		K.add(sph(0.055, 12), skin, Vector3(x, -0.2, zz), Vector3.ZERO, Vector3(0.65, 1.1, 0.48))   # Kopf
		K.add(sph(0.01, 6), K.mat(Color(0.95, 0.9, 0.7), 0.3), Vector3(x + 0.015, -0.21, zz + 0.026))
		K.add(cyl(0.012, 0.03, 0.06, 8), skin2, Vector3(x, 0.21, zz), Vector3.ZERO, Vector3(1, 1, 0.5))   # Schwanzstiel
		K.add(prism(0.09, 0.07, 0.008), fin, Vector3(x, 0.26, zz), Vector3(0, 0, PI))
		K.add(prism(0.05, 0.035, 0.006), fin, Vector3(x - 0.04, 0.03, zz), Vector3(0, 0, PI / 2))
		K.add(cyl(0.003, 0.003, 0.05, 3), cord, Vector3(x, 0.265, zz + 0.005))
		K.add(tor(0.012, 0.018, 8), cord, Vector3(x, 0.28, zz), Vector3(0, 0, PI / 2))
		for i in 6:   # Räucherfalten
			K.add(box(0.03, 0.004, 0.06), skin2, Vector3(x, -0.12 + i * 0.045, zz), Vector3(0, 0, 0.3))

# Milch: Holzeimer-Kanne aus Dauben mit Eisenreifen, randvoll mit weißer Milch und etwas Schaum, Holzschöpfer
static func _milch(K: Kit, rng: RandomNumberGenerator) -> void:
	var cols := [Color(0.72, 0.56, 0.36), Color(0.66, 0.5, 0.31), Color(0.76, 0.6, 0.4)]
	var iron := K.mat(Color(0.32, 0.32, 0.34), 0.5, 0.3)
	var milk := K.mat(Color(0.97, 0.96, 0.92), 0.4)
	var foam := K.mat(Color(1.0, 1.0, 0.98), 0.9)
	for i in 14:
		var a := i * TAU / 14.0
		K.add(box(0.07, 0.36, 0.018), K.mat(cols[i % 3], 0.9), Vector3(sin(a) * 0.14, 0, cos(a) * 0.14), Vector3(0.07, a, 0))
	K.add(cyl(0.155, 0.155, 0.012, 18), milk, Vector3(0, 0.16, 0))
	for i in 6:
		K.add(sph(0.02, 6), foam, Vector3(rng.randf_range(-0.1, 0.1), 0.165, rng.randf_range(-0.1, 0.1)), Vector3.ZERO, Vector3(1.5, 0.35, 1.3))
	for y in [-0.12, 0.1]:
		var r: float = 0.14 + y * 0.07
		K.add(tor(r - 0.004, r + 0.01, 22), iron, Vector3(0, y, 0), Vector3.ZERO, Vector3(1, 1.6, 1))
	for sz in [-1, 1]:   # Grifflaschen (zwei verlängerte Dauben mit Loch)
		K.add(box(0.07, 0.09, 0.02), K.mat(cols[0], 0.9), Vector3(0, 0.22, sz * 0.165))
		K.add(cyl(0.015, 0.015, 0.03, 8), K.mat(Color(0.25, 0.18, 0.1), 0.9), Vector3(0, 0.235, sz * 0.165), Vector3(PI / 2, 0, 0))
	# Schöpfer
	var wood := K.mat(Color(0.6, 0.44, 0.27), 0.85)
	K.add(cyl(0.01, 0.01, 0.26, 6), wood, Vector3(0.06, 0.26, 0.0), Vector3(0, 0, -0.5))
	K.add(sph(0.045, 10), wood, Vector3(-0.0, 0.15, 0.0), Vector3.ZERO, Vector3(1, 0.5, 1))

# Käse: großer Käselaib mit Wachsrinde, ein Keil herausgeschnitten (Löcher sichtbar), daneben der Keil
static func _kaese(K: Kit, rng: RandomNumberGenerator) -> void:
	var rind := K.mat(Color(0.86, 0.6, 0.18), 0.6)
	var cheese := K.mat(Color(0.98, 0.86, 0.45), 0.7)
	var hole := K.mat(Color(0.82, 0.68, 0.3), 0.8)
	var board := K.mat(Color(0.62, 0.45, 0.27), 0.9)
	K.add(cyl(0.3, 0.3, 0.03, 24), board, Vector3(0, -0.12, 0))
	K.add(cyl(0.23, 0.23, 0.16, 28), rind, Vector3(-0.04, -0.03, -0.04))
	K.add(cyl(0.232, 0.232, 0.03, 28), K.mat(Color(0.78, 0.52, 0.14), 0.6), Vector3(-0.04, 0.04, -0.04))   # Rindenkante oben
	K.add(cyl(0.21, 0.21, 0.005, 28), K.mat(Color(0.93, 0.72, 0.3), 0.6), Vector3(-0.04, 0.052, -0.04))   # Oberseite
	K.add(box(0.16, 0.15, 0.16), cheese, Vector3(0.09, -0.03, 0.09), Vector3(0, PI / 4, 0))   # Anschnitt (Kerbe)
	for i in 7:
		K.add(sph(0.016, 7), hole, Vector3(0.09 + rng.randf_range(-0.05, 0.05), rng.randf_range(-0.09, 0.03), 0.09 + rng.randf_range(-0.05, 0.05)), Vector3.ZERO, Vector3(1, 1, 1))
	# Keil davor
	K.add(prism(0.18, 0.12, 0.1), cheese, Vector3(0.22, -0.05, 0.2), Vector3(0, 0.6, 0), Vector3(1, 1, 1))
	K.add(prism(0.182, 0.122, 0.02), rind, Vector3(0.24, -0.05, 0.17), Vector3(0, 0.6, 0))
	for i in 3:
		K.add(sph(0.012, 6), hole, Vector3(0.2 + i * 0.03, -0.07 + (i % 2) * 0.03, 0.245), Vector3.ZERO, Vector3(1, 1, 0.3))

# Kuchen: runder Napfkuchen/Torte mit Sahnehaube, Kirschen obenauf, ein Stück angeschnitten, auf Holzteller
static func _kuchen(K: Kit, rng: RandomNumberGenerator) -> void:
	var dough := K.mat(Color(0.86, 0.62, 0.34), 0.8)
	var crumb := K.mat(Color(0.95, 0.82, 0.55), 0.85)
	var cream := K.mat(Color(0.99, 0.97, 0.92), 0.7)
	var cherry := K.mat(Color(0.75, 0.08, 0.1), 0.25)
	var plate := K.mat(Color(0.6, 0.43, 0.25), 0.85)
	var stem := K.mat(Color(0.35, 0.5, 0.2), 0.7)
	K.add(cyl(0.29, 0.27, 0.03, 26), plate, Vector3(0, -0.11, 0))
	K.add(cyl(0.22, 0.23, 0.14, 26), dough, Vector3(0, -0.03, 0))
	K.add(cyl(0.225, 0.225, 0.02, 26), cream, Vector3(0, -0.02, 0))   # Sahneschicht in der Mitte
	K.add(cyl(0.22, 0.22, 0.04, 26), cream, Vector3(0, 0.06, 0))
	for i in 12:   # Sahnetupfer am Rand
		var a := i * TAU / 12.0
		K.add(sph(0.03, 8), cream, Vector3(cos(a) * 0.18, 0.09, sin(a) * 0.18), Vector3.ZERO, Vector3(1, 1.1, 1))
		K.add(cyl(0.0, 0.025, 0.035, 6), cream, Vector3(cos(a) * 0.18, 0.12, sin(a) * 0.18))
		if i % 2 == 0:
			K.add(sph(0.022, 8), cherry, Vector3(cos(a) * 0.18, 0.15, sin(a) * 0.18))
			K.add(cyl(0.002, 0.002, 0.04, 3), stem, Vector3(cos(a) * 0.18, 0.18, sin(a) * 0.18), Vector3(0.3, 0, 0.2))
	for i in 20:   # Streusel
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.12
		K.add(sph(0.008, 4), dough, Vector3(cos(a) * r, 0.082, sin(a) * r))
	# angeschnittenes Stück davor
	K.add(prism(0.14, 0.2, 0.14), crumb, Vector3(0.16, -0.025, 0.24), Vector3(PI / 2, 0.4, 0), Vector3(1, 0.7, 1))
	K.add(box(0.13, 0.015, 0.012), cream, Vector3(0.16, -0.03, 0.3), Vector3(0, 0.4, 0))
	K.add(sph(0.022, 8), cherry, Vector3(0.17, 0.07, 0.25))

# Wein: Tonflasche/Glasflasche mit dunklem Rotwein, Korken mit Wachs, Etikett; davor ein gefüllter Becher
static func _wein(K: Kit, rng: RandomNumberGenerator) -> void:
	var glass := K.mat(Color(0.18, 0.28, 0.16), 0.15, 0.1)
	var glass2 := K.mat(Color(0.3, 0.42, 0.26), 0.1)
	var label := K.mat(Color(0.93, 0.88, 0.74), 0.9)
	var ink := K.mat(Color(0.5, 0.12, 0.15), 0.8)
	var wax := K.mat(Color(0.62, 0.08, 0.1), 0.5)
	var wine := K.mat(Color(0.45, 0.04, 0.1), 0.2)
	K.add(cyl(0.075, 0.08, 0.26, 18), glass, Vector3(0, -0.05, 0))
	K.add(sph(0.075, 16), glass, Vector3(0, 0.08, 0), Vector3.ZERO, Vector3(1, 0.6, 1))
	K.add(cyl(0.025, 0.032, 0.12, 12), glass, Vector3(0, 0.17, 0))
	K.add(cyl(0.03, 0.03, 0.015, 12), glass, Vector3(0, 0.225, 0))
	K.add(cyl(0.028, 0.03, 0.05, 12), wax, Vector3(0, 0.24, 0))   # Wachssiegel
	for i in 4:
		K.add(sph(0.012, 6), wax, Vector3(cos(i * 1.6) * 0.03, 0.21 - i * 0.008, sin(i * 1.6) * 0.03), Vector3.ZERO, Vector3(0.8, 1.6, 0.8))
	K.add(box(0.012, 0.15, 0.02), glass2, Vector3(0.05, -0.04, 0.06), Vector3(0, -0.8, 0))   # Glanzstreifen
	K.add(cyl(0.082, 0.082, 0.1, 18), label, Vector3(0, -0.06, 0))   # Etikett rundum
	K.add(box(0.06, 0.03, 0.004), ink, Vector3(0, -0.05, 0.083))
	for i in 3:
		K.add(sph(0.008, 5), ink, Vector3(-0.02 + i * 0.02, -0.085, 0.083), Vector3.ZERO, Vector3(1, 1, 0.3))
	# Becher mit Wein
	var cup := K.mat(Color(0.72, 0.6, 0.42), 0.6)
	K.add(cyl(0.05, 0.035, 0.08, 14), cup, Vector3(0.14, -0.14, 0.06))
	K.add(cyl(0.012, 0.012, 0.04, 8), cup, Vector3(0.14, -0.2, 0.06))
	K.add(cyl(0.04, 0.04, 0.01, 12), cup, Vector3(0.14, -0.22, 0.06))
	K.add(cyl(0.045, 0.045, 0.008, 14), wine, Vector3(0.14, -0.11, 0.06))
	# Traubenzweig
	var g := K.mat(Color(0.28, 0.2, 0.42), 0.35)
	for i in 6:
		K.add(sph(0.018, 7), g, Vector3(-0.13 + (i % 3) * 0.025, -0.2 + (i / 3) * 0.025, 0.07))

# Ziegel: Stapel gebrannter Dachziegel (Biberschwanz) und Mauerziegel, ziegelrot mit Brandflecken
static func _ziegel(K: Kit, rng: RandomNumberGenerator) -> void:
	var reds := [K.mat(Color(0.72, 0.3, 0.18), 0.9), K.mat(Color(0.64, 0.25, 0.15), 0.9), K.mat(Color(0.78, 0.36, 0.22), 0.9)]
	var burn := K.mat(Color(0.5, 0.2, 0.12), 0.95)
	var mortar := K.mat(Color(0.82, 0.76, 0.66), 0.95)
	for layer in 2:
		for i in 3:
			for j in 2:
				var p := Vector3(-0.17 + i * 0.17 + (0.04 if layer else 0.0), -0.12 + layer * 0.075, -0.06 + j * 0.12)
				var rot := Vector3(0, rng.randf_range(-0.04, 0.04), 0)
				K.add(box(0.16, 0.07, 0.11), reds[(i + j + layer) % 3], p, rot)
				if rng.randf() < 0.5:
					K.add(sph(0.025, 6), burn, p + Vector3(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.015, 0.015), 0.055), Vector3.ZERO, Vector3(1.8, 0.8, 0.05))
				K.add(box(0.12, 0.004, 0.004), mortar, p + Vector3(0, -0.02, 0.056), rot)   # Mörtelrest
	# Dachziegel obenauf (Biberschwänze: flache Platten mit runder Spitze, schuppig gestapelt)
	for i in 4:
		var p := Vector3(-0.1 + i * 0.065, 0.005 + i * 0.012, 0.0)
		var rot := Vector3(0, 0, -0.2)
		K.add(box(0.12, 0.016, 0.22), reds[i % 3], p, rot)
		K.add(cyl(0.06, 0.06, 0.016, 14), reds[i % 3], p + Vector3(0, 0, 0.11), rot)
		K.add(box(0.03, 0.02, 0.02), reds[(i + 1) % 3], p + Vector3(0, -0.012, -0.1), rot)   # Nase zum Einhängen

# Stoff: aufgerollte Leinenbahn auf einem Holzkern, der Anfang liegt ausgerollt mit Webmuster und Saum
static func _stoff(K: Kit, rng: RandomNumberGenerator) -> void:
	var lin := K.mat(Color(0.86, 0.8, 0.66), 0.98)
	var lin2 := K.mat(Color(0.76, 0.7, 0.56), 0.98)
	var stripe := K.mat(Color(0.32, 0.42, 0.62), 0.95)
	var core := K.mat(Color(0.55, 0.4, 0.24), 0.85)
	K.add(cyl(0.11, 0.11, 0.5, 22), lin, Vector3(0, 0, 0), Vector3(0, 0, PI / 2))
	for i in 5:   # Wickellagen an den Stirnseiten
		var r := 0.03 + i * 0.018
		for sx in [-1, 1]:
			K.add(tor(r, r + 0.006, 18), lin2, Vector3(sx * 0.251, 0, 0), Vector3(0, 0, PI / 2), Vector3(1, 0.3, 1))
	for sx in [-1, 1]:
		K.add(cyl(0.025, 0.025, 0.06, 10), core, Vector3(sx * 0.27, 0, 0), Vector3(0, 0, PI / 2))
	for x in [-0.2, 0.2]:   # eingewebte blaue Streifen
		K.add(cyl(0.112, 0.112, 0.025, 22), stripe, Vector3(x, 0, 0), Vector3(0, 0, PI / 2))
	# ausgerollte Bahn
	K.add(box(0.5, 0.008, 0.36), lin, Vector3(0, -0.105, 0.2), Vector3(0.05, 0, 0))
	for x in [-0.2, 0.2]:
		K.add(box(0.025, 0.009, 0.36), stripe, Vector3(x, -0.104, 0.2), Vector3(0.05, 0, 0))
	for i in 9:   # Webmuster
		K.add(box(0.5, 0.0095, 0.004), lin2, Vector3(0, -0.103, 0.05 + i * 0.035), Vector3(0.05, 0, 0))
	K.add(box(0.5, 0.012, 0.02), lin2, Vector3(0, -0.098, 0.375))   # Saum
	for i in 10:   # Fransen
		K.add(cyl(0.002, 0.002, 0.03, 3), lin2, Vector3(-0.22 + i * 0.05, -0.098, 0.395), Vector3(PI / 2, 0, 0))

# Kleidung: zusammengelegte Leinentunika (blau gefärbt) mit Gürtel und Holzknöpfen, darauf ein Paar Lederschuhe
static func _kleidung(K: Kit, rng: RandomNumberGenerator) -> void:
	var blue := K.mat(Color(0.28, 0.4, 0.62), 0.95)
	var blue2 := K.mat(Color(0.22, 0.32, 0.52), 0.95)
	var lin := K.mat(Color(0.88, 0.82, 0.68), 0.95)
	var leather := K.mat(Color(0.45, 0.28, 0.15), 0.7)
	var leather2 := K.mat(Color(0.35, 0.21, 0.11), 0.7)
	var btn := K.mat(Color(0.62, 0.45, 0.25), 0.7)
	# zwei gefaltete Lagen: unten leinenfarbene Hose, oben blaue Tunika
	K.add(box(0.46, 0.06, 0.34), lin, Vector3(0, -0.1, 0), Vector3(0, 0.05, 0))
	K.add(box(0.462, 0.004, 0.3), K.mat(Color(0.76, 0.7, 0.56), 0.95), Vector3(0, -0.07, 0.0), Vector3(0, 0.05, 0))
	K.add(box(0.44, 0.07, 0.32), blue, Vector3(0, -0.035, 0))
	for z in [-0.1, 0.1]:   # Faltkanten
		K.add(cyl(0.035, 0.035, 0.44, 8), blue, Vector3(0, -0.035, z * 1.6), Vector3(0, 0, PI / 2), Vector3(1, 1, 1))
	K.add(prism(0.18, 0.08, 0.004), blue2, Vector3(0, 0.002, -0.08), Vector3(PI / 2, 0, 0))   # Halsausschnitt
	for i in 3:
		K.add(cyl(0.012, 0.012, 0.008, 8), btn, Vector3(0, 0.003, -0.03 + i * 0.05))
	K.add(box(0.445, 0.008, 0.035), leather2, Vector3(0, 0.0, 0.07))   # Gürtel
	K.add(box(0.03, 0.01, 0.04), K.mat(Color(0.7, 0.62, 0.4), 0.4, 0.3), Vector3(0.05, 0.004, 0.07))
	# Schuhe
	for sx in [-1, 1]:
		var p := Vector3(sx * 0.1, 0.045, -0.02)
		K.add(sph(0.06, 12), leather, p, Vector3(0, sx * 0.2, 0), Vector3(0.8, 0.6, 1.7))
		K.add(cyl(0.045, 0.05, 0.06, 12), leather, p + Vector3(0, 0.03, -0.05), Vector3(0, sx * 0.2, 0))
		K.add(box(0.1, 0.012, 0.2), leather2, p + Vector3(0, -0.03, 0), Vector3(0, sx * 0.2, 0))
		K.add(tor(0.03, 0.036, 10), leather2, p + Vector3(0, 0.06, -0.05), Vector3(0, sx * 0.2, 0), Vector3(1, 0.5, 1))

# ===================== Gruppe 4: Rohstoffe, Werkzeug und Militär =====================
# Erzhaufen-Helfer: kantige Brocken (niedrig aufgelöste Kugeln, zufällig gedreht) zu einem Haufen
static func _rocks(K: Kit, rng: RandomNumberGenerator, mats: Array, n: int, spread: float, size: float) -> void:
	for i in n:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * spread
		var y := (spread - r) * 0.55 + rng.randf_range(-0.02, 0.02)
		var s := rng.randf_range(size * 0.7, size * 1.25)
		K.add(sph(s, 5), mats[i % mats.size()], Vector3(cos(a) * r, y - 0.08, sin(a) * r), Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU), Vector3(1.0, rng.randf_range(0.6, 0.9), rng.randf_range(0.75, 1.0)))

# Eisenerz: Haufen grau-rötlicher Gesteinsbrocken mit rostbraunen Adern und metallisch glänzenden Einschlüssen
static func _eisenerz(K: Kit, rng: RandomNumberGenerator) -> void:
	var rock := [K.mat(Color(0.42, 0.36, 0.33), 0.9), K.mat(Color(0.5, 0.34, 0.26), 0.9), K.mat(Color(0.36, 0.31, 0.29), 0.9)]
	var rust := K.mat(Color(0.6, 0.3, 0.16), 0.85)
	var shine := K.mat(Color(0.62, 0.62, 0.66), 0.35, 0.3)
	_rocks(K, rng, rock, 14, 0.2, 0.075)
	for i in 10:
		var p := Vector3(rng.randf_range(-0.16, 0.16), rng.randf_range(-0.04, 0.08), rng.randf_range(-0.16, 0.16))
		K.add(sph(0.025, 4), rust if i % 2 else shine, p, Vector3(rng.randf(), rng.randf(), rng.randf()), Vector3(1.6, 0.4, 1.0))

# Kohle: Haufen tiefschwarzer, glänzender Kohlestücke in einem flachen Weidenkorb
static func _kohle(K: Kit, rng: RandomNumberGenerator) -> void:
	var coal := [K.mat(Color(0.09, 0.09, 0.1), 0.35, 0.1), K.mat(Color(0.14, 0.14, 0.15), 0.4, 0.1), K.mat(Color(0.05, 0.05, 0.06), 0.3, 0.15)]
	var wick := K.mat(Color(0.6, 0.45, 0.27), 0.9)
	var wick2 := K.mat(Color(0.5, 0.36, 0.2), 0.9)
	K.add(cyl(0.25, 0.2, 0.03, 20), wick2, Vector3(0, -0.12, 0))
	for j in 3:
		K.add(tor(0.21 + j * 0.018, 0.235 + j * 0.018, 24), wick if j % 2 else wick2, Vector3(0, -0.1 + j * 0.03, 0), Vector3.ZERO, Vector3(1, 1.3, 1))
	for i in 20:
		var a := i * TAU / 20.0
		K.add(cyl(0.006, 0.006, 0.1, 4), wick2, Vector3(cos(a) * 0.23, -0.07, sin(a) * 0.23), Vector3(sin(a) * 0.35, 0, -cos(a) * 0.35))
	_rocks(K, rng, coal, 22, 0.21, 0.06)
	for i in 6:   # Glanzpunkte
		K.add(sph(0.012, 4), K.mat(Color(0.35, 0.36, 0.4), 0.15, 0.3), Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.0, 0.1), rng.randf_range(-0.12, 0.12)), Vector3.ZERO, Vector3(1.5, 0.3, 1))

# Golderz: heller Quarz-Gesteinshaufen mit eingeschlossenen Goldadern und Nuggets
static func _golderz(K: Kit, rng: RandomNumberGenerator) -> void:
	var rock := [K.mat(Color(0.78, 0.74, 0.68), 0.8), K.mat(Color(0.62, 0.58, 0.52), 0.85), K.mat(Color(0.7, 0.66, 0.6), 0.8)]
	var gold := K.mat(Color(0.98, 0.76, 0.22), 0.3, 0.3)
	_rocks(K, rng, rock, 13, 0.2, 0.075)
	for i in 14:
		var p := Vector3(rng.randf_range(-0.16, 0.16), rng.randf_range(-0.05, 0.08), rng.randf_range(-0.16, 0.16))
		K.add(sph(rng.randf_range(0.012, 0.03), 5), gold, p, Vector3(rng.randf(), rng.randf(), rng.randf()), Vector3(1.5, 0.6, 1.0))
	for i in 3:   # Goldader
		K.add(box(0.12, 0.012, 0.014), gold, Vector3(-0.05 + i * 0.05, 0.03 + i * 0.02, 0.1 - i * 0.05), Vector3(rng.randf(), rng.randf(), rng.randf()))

# Sehne: aufgewickelte Bogensehne (gedrehte Tiersehne, hell) um ein Holzbrettchen, loses Ende mit Schlaufe
static func _sehne(K: Kit, rng: RandomNumberGenerator) -> void:
	var sinew := K.mat(Color(0.9, 0.84, 0.68), 0.6)
	var sinew2 := K.mat(Color(0.8, 0.72, 0.55), 0.6)
	var wood := K.mat(Color(0.55, 0.4, 0.24), 0.85)
	K.add(box(0.36, 0.03, 0.12), wood, Vector3.ZERO)
	for sx in [-1, 1]:
		K.add(box(0.03, 0.035, 0.18), wood, Vector3(sx * 0.18, 0, 0))
	for i in 18:   # Wicklungen
		K.add(tor(0.048, 0.056, 10), sinew if i % 2 else sinew2, Vector3(-0.14 + i * 0.0165, 0, 0), Vector3(0, 0, PI / 2), Vector3(1, 1.0, 1.4))
	# loses Ende mit Schlaufe
	K.add(cyl(0.005, 0.005, 0.2, 5), sinew, Vector3(0.1, -0.012, 0.13), Vector3(PI / 2, 0.6, 0))
	K.add(tor(0.025, 0.033, 10), sinew, Vector3(0.18, -0.015, 0.21), Vector3(0, 0, 0), Vector3(1, 0.4, 1))

# Schwert: Langschwert flach liegend – blanke Klinge mit Hohlkehle, Parierstange, lederumwickelter Griff, Knauf
static func _schwert(K: Kit, rng: RandomNumberGenerator) -> void:
	var steel := K.mat(Color(0.78, 0.8, 0.84), 0.25, 0.3)
	var steel2 := K.mat(Color(0.58, 0.6, 0.64), 0.3, 0.3)
	var brass := K.mat(Color(0.75, 0.58, 0.28), 0.4, 0.3)
	var leather := K.mat(Color(0.35, 0.2, 0.11), 0.75)
	K.add(box(0.7, 0.012, 0.06), steel, Vector3(0.12, 0, 0))   # Klinge
	K.add(prism(0.06, 0.1, 0.012), steel, Vector3(0.52, 0, 0), Vector3(PI / 2, 0, -PI / 2))   # Spitze
	K.add(box(0.55, 0.014, 0.012), steel2, Vector3(0.07, 0, 0))   # Hohlkehle
	K.add(box(0.035, 0.03, 0.22), brass, Vector3(-0.245, 0, 0))   # Parierstange
	for sz in [-1, 1]:
		K.add(sph(0.02, 8), brass, Vector3(-0.245, 0, sz * 0.115))
	K.add(cyl(0.018, 0.018, 0.16, 10), leather, Vector3(-0.34, 0, 0), Vector3(0, 0, PI / 2))   # Griff
	for i in 6:
		K.add(tor(0.016, 0.021, 10), K.mat(Color(0.28, 0.16, 0.08), 0.75), Vector3(-0.28 - i * 0.024, 0, 0), Vector3(0, 0, PI / 2), Vector3(1, 0.6, 1))
	K.add(sph(0.032, 10), brass, Vector3(-0.44, 0, 0), Vector3.ZERO, Vector3(1, 0.8, 1))   # Knauf

# Schild: runder Holzschild aus Planken, Eisenrand, bemalt (Wappen), Buckel in der Mitte, Nieten
static func _schild(K: Kit, rng: RandomNumberGenerator) -> void:
	var cols := [Color(0.62, 0.44, 0.26), Color(0.56, 0.39, 0.22), Color(0.66, 0.47, 0.28)]
	var iron := K.mat(Color(0.38, 0.38, 0.4), 0.45, 0.3)
	var red := K.mat(Color(0.65, 0.14, 0.12), 0.8)
	var yel := K.mat(Color(0.92, 0.75, 0.3), 0.8)
	K.add(cyl(0.29, 0.29, 0.032, 32), K.mat(cols[0], 0.9), Vector3.ZERO)
	K.add(cyl(0.27, 0.27, 0.034, 32), red, Vector3.ZERO)   # Bemalung
	for k in 4:   # gelbe Viertel (Wappen)
		if k % 2 == 0:
			K.add(cyl(0.0, 0.27, 0.036, 2), yel, Vector3.ZERO, Vector3(0, k * PI / 2 + PI / 4, 0), Vector3(1, 1, 1))
	K.add(box(0.54, 0.037, 0.06), yel, Vector3.ZERO)
	K.add(box(0.06, 0.037, 0.54), yel, Vector3.ZERO)
	K.add(tor(0.28, 0.31, 32), iron, Vector3(0, 0, 0), Vector3.ZERO, Vector3(1, 1.2, 1))   # Rand
	K.add(sph(0.08, 14), iron, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1, 0.55, 1))   # Buckel
	K.add(tor(0.075, 0.09, 18), iron, Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1, 0.5, 1))
	for i in 12:
		var a := i * TAU / 12.0
		K.add(sph(0.011, 6), iron, Vector3(cos(a) * 0.255, 0.02, sin(a) * 0.255))
	for i in 5:   # Plankenfugen
		K.add(box(0.004, 0.035, 2.0 * sqrt(0.27 * 0.27 - pow(-0.2 + i * 0.1, 2))), K.mat(Color(0.4, 0.1, 0.08), 0.8), Vector3(-0.2 + i * 0.1, 0.001, 0))

# Bogen: Langbogen aus Eibe (helles Splintholz innen, dunkles Kernholz außen), Griffwicklung, gespannte Sehne
static func _bogen(K: Kit, rng: RandomNumberGenerator) -> void:
	var yew := K.mat(Color(0.62, 0.36, 0.18), 0.6)
	var yew2 := K.mat(Color(0.86, 0.7, 0.45), 0.6)
	var grip := K.mat(Color(0.28, 0.16, 0.08), 0.8)
	var str := K.mat(Color(0.92, 0.88, 0.76), 0.7)
	var n := 16
	var R := 0.75
	var span := 1.0
	var pts: Array[Vector3] = []
	for i in n + 1:
		var t := -span * 0.5 + span * i / n
		pts.append(Vector3(sin(t) * R, 0, (cos(t) - cos(span * 0.5)) * R))
	for i in n:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var v := b - a
		var mid := (a + b) * 0.5
		var w := 0.016 - absf(i - n / 2.0) / n * 0.012
		K.add(cyl(w, w, v.length() * 1.05, 8), yew, mid, Vector3(0, -atan2(v.z, v.x), PI / 2))
		K.add(cyl(w * 0.8, w * 0.8, v.length() * 1.05, 8), yew2, mid + Vector3(0, 0, -0.006), Vector3(0, -atan2(v.z, v.x), PI / 2))
	K.add(cyl(0.022, 0.022, 0.1, 10), grip, pts[n / 2], Vector3(0, 0, PI / 2))   # Griff
	for e in [0, n]:
		K.add(sph(0.012, 6), K.mat(Color(0.85, 0.8, 0.68), 0.6), pts[e])   # Hornspitzen
	var ends: Vector3 = pts[n] - pts[0]
	K.add(cyl(0.003, 0.003, ends.length(), 4), str, (pts[0] + pts[n]) * 0.5, Vector3(0, 0, PI / 2))   # Sehne

# Pfeile: Bündel Pfeile im Lederköcher – Schäfte mit Federn (rot/weiß) oben, Köcher mit Riemen
static func _pfeile(K: Kit, rng: RandomNumberGenerator) -> void:
	var leather := K.mat(Color(0.5, 0.3, 0.16), 0.75)
	var leather2 := K.mat(Color(0.38, 0.22, 0.11), 0.75)
	var shaft := K.mat(Color(0.78, 0.62, 0.4), 0.8)
	var feath := [K.mat(Color(0.8, 0.2, 0.15), 0.9), K.mat(Color(0.96, 0.94, 0.9), 0.9)]
	var tip := K.mat(Color(0.5, 0.5, 0.54), 0.4, 0.3)
	K.add(cyl(0.065, 0.055, 0.42, 16), leather, Vector3(0, -0.06, 0))
	K.add(cyl(0.057, 0.057, 0.02, 16), leather2, Vector3(0, -0.28, 0))
	for y in [-0.2, 0.08]:
		K.add(tor(0.06, 0.072, 16), leather2, Vector3(0, y, 0), Vector3.ZERO, Vector3(1, 1.4, 1))
	K.add(box(0.03, 0.42, 0.008), leather2, Vector3(0, -0.06, -0.066), Vector3(0, 0, 0.1))   # Riemen
	for i in 9:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.04
		var lean := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
		var b := Basis.from_euler(lean)
		var base := Vector3(cos(a) * r, 0.05, sin(a) * r)
		K.add(cyl(0.004, 0.004, 0.32, 5), shaft, base + b * Vector3(0, 0.06, 0), lean)
		for f in 3:
			var fa := f * TAU / 3.0 + a
			K.add(box(0.002, 0.07, 0.016), feath[(f + i) % 2], base + b * Vector3(cos(fa) * 0.01, 0.17, sin(fa) * 0.01), lean + Vector3(0, -fa, 0))
		K.add(cyl(0.006, 0.006, 0.006, 5), shaft, base + b * Vector3(0, 0.22, 0), lean)   # Nocke
	# ein Pfeil liegt davor
	K.add(cyl(0.004, 0.004, 0.42, 5), shaft, Vector3(0.05, -0.27, 0.12), Vector3(0, 0.3, PI / 2))
	K.add(prism(0.025, 0.04, 0.004), tip, Vector3(0.25, -0.27, 0.06), Vector3(PI / 2, 0, -PI / 2 + 0.3))
	for f in 2:
		K.add(box(0.07, 0.002, 0.016), feath[f], Vector3(-0.13, -0.27 + f * 0.006, 0.18), Vector3(0, 0.3, 0))

# Karren: zweirädriger Handkarren aus Holz – Kasten mit Seitenbrettern, Speichenräder mit Eisenreifen, zwei Holme
static func _karren(K: Kit, rng: RandomNumberGenerator) -> void:
	var wood := K.mat(Color(0.62, 0.45, 0.27), 0.88)
	var wood2 := K.mat(Color(0.5, 0.35, 0.2), 0.88)
	var iron := K.mat(Color(0.32, 0.32, 0.34), 0.5, 0.3)
	K.add(box(0.5, 0.03, 0.36), wood, Vector3(0, 0.02, 0))   # Boden
	for sz in [-1, 1]:
		for k in 2:
			K.add(box(0.5, 0.05, 0.02), wood if k else wood2, Vector3(0, 0.07 + k * 0.055, sz * 0.18))
		K.add(box(0.02, 0.15, 0.02), wood2, Vector3(0.24, 0.09, sz * 0.18))
		K.add(box(0.02, 0.15, 0.02), wood2, Vector3(-0.24, 0.09, sz * 0.18))
	for sx in [-1, 1]:
		K.add(box(0.02, 0.1, 0.36), wood2, Vector3(sx * 0.25, 0.07, 0))
	for sz in [-1, 1]:   # Holme
		K.add(cyl(0.015, 0.015, 0.5, 8), wood2, Vector3(0.45, 0.0, sz * 0.14), Vector3(0, 0, PI / 2 + 0.12))
	K.add(cyl(0.018, 0.018, 0.48, 8), iron, Vector3(-0.05, -0.06, 0), Vector3(PI / 2, 0, 0))   # Achse
	for sz in [-1, 1]:   # Räder
		var c := Vector3(-0.05, -0.06, sz * 0.23)
		K.add(tor(0.13, 0.152, 24), wood, c, Vector3(PI / 2, 0, 0), Vector3(1, 1, 1.4))
		K.add(tor(0.15, 0.163, 24), iron, c, Vector3(PI / 2, 0, 0), Vector3(1, 1, 1.6))
		K.add(cyl(0.035, 0.035, 0.06, 10), wood2, c, Vector3(PI / 2, 0, 0))
		for i in 8:
			K.add(box(0.016, 0.13, 0.016), wood, c, Vector3(0, 0, i * TAU / 8.0))
	K.add(box(0.02, 0.12, 0.02), wood2, Vector3(0.3, -0.07, 0.0))   # Stütze

# Kampfstock: langer Kampfstab aus Eschenholz mit Eisenbeschlägen an beiden Enden und Griffwicklung in der Mitte
static func _kampfstock(K: Kit, rng: RandomNumberGenerator) -> void:
	var ash := K.mat(Color(0.74, 0.58, 0.38), 0.75)
	var ash2 := K.mat(Color(0.62, 0.47, 0.29), 0.75)
	var iron := K.mat(Color(0.36, 0.36, 0.38), 0.45, 0.3)
	var leather := K.mat(Color(0.36, 0.2, 0.1), 0.8)
	K.add(cyl(0.022, 0.022, 1.0, 10), ash, Vector3.ZERO, Vector3(0, 0, PI / 2))
	for i in 6:   # Maserung
		K.add(box(rng.randf_range(0.2, 0.4), 0.003, 0.004), ash2, Vector3(rng.randf_range(-0.3, 0.3), 0.021, rng.randf_range(-0.01, 0.01)))
	for sx in [-1, 1]:
		K.add(cyl(0.026, 0.026, 0.08, 10), iron, Vector3(sx * 0.46, 0, 0), Vector3(0, 0, PI / 2))
		K.add(sph(0.026, 10), iron, Vector3(sx * 0.5, 0, 0))
		for k in 3:
			K.add(sph(0.007, 5), iron, Vector3(sx * (0.44 + k * 0.02), 0.026, 0))
	for i in 8:
		K.add(tor(0.021, 0.027, 10), leather, Vector3(-0.08 + i * 0.022, 0, 0), Vector3(0, 0, PI / 2), Vector3(1, 0.7, 1))

# Werkzeug: Werkzeugkiste aus Holz mit Tragegriff, darin Hammer, Zange und Säge; Axt liegt quer davor
static func _werkzeug(K: Kit, rng: RandomNumberGenerator) -> void:
	var wood := K.mat(Color(0.62, 0.45, 0.27), 0.88)
	var wood2 := K.mat(Color(0.5, 0.35, 0.2), 0.88)
	var handle := K.mat(Color(0.72, 0.55, 0.34), 0.8)
	var iron := K.mat(Color(0.5, 0.5, 0.54), 0.4, 0.3)
	var iron2 := K.mat(Color(0.7, 0.72, 0.76), 0.3, 0.3)
	K.add(box(0.44, 0.02, 0.22), wood2, Vector3(0, -0.1, 0))   # Kiste
	for sz in [-1, 1]:
		K.add(box(0.44, 0.11, 0.02), wood, Vector3(0, -0.045, sz * 0.11))
	for sx in [-1, 1]:
		K.add(box(0.02, 0.13, 0.22), wood, Vector3(sx * 0.22, -0.045, 0))
		K.add(box(0.02, 0.08, 0.04), wood, Vector3(sx * 0.22, 0.14, 0))   # Griffpfosten
	K.add(cyl(0.015, 0.015, 0.44, 8), handle, Vector3(0, 0.17, 0), Vector3(0, 0, PI / 2))   # Tragegriff
	# Hammer
	K.add(cyl(0.01, 0.01, 0.22, 6), handle, Vector3(-0.08, 0.02, 0.05), Vector3(0, 0, PI / 2 - 0.25))
	K.add(box(0.03, 0.07, 0.03), iron, Vector3(-0.19, 0.05, 0.05), Vector3(0, 0, -0.25))
	# Zange
	for s in [-1, 1]:
		K.add(box(0.2, 0.012, 0.012), iron, Vector3(0.08, 0.04, -0.04 + s * 0.012), Vector3(0, s * 0.12, -0.3))
	# Säge
	K.add(box(0.26, 0.06, 0.004), iron2, Vector3(0.04, 0.01, -0.07), Vector3(0, 0, 0.2))
	K.add(box(0.06, 0.06, 0.02), handle, Vector3(-0.12, -0.02, -0.07), Vector3(0, 0, 0.2))
	# Axt quer davor
	K.add(cyl(0.012, 0.014, 0.42, 8), handle, Vector3(0.0, -0.1, 0.19), Vector3(0, 0, PI / 2))
	K.add(box(0.05, 0.02, 0.09), iron, Vector3(0.19, -0.1, 0.22))
	K.add(prism(0.05, 0.05, 0.02), iron2, Vector3(0.19, -0.1, 0.285), Vector3(PI / 2, 0, PI))
