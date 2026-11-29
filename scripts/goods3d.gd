class_name Goods3D
# Detailgetreue Warenmodelle (ersetzen nach und nach die groben Modelle aus der Browser-Version).
# Jede Ware wird aus vielen kleinen Teilen gebaut und zu EINEM Mesh zusammengefügt (je Material eine Fläche),
# danach auf Größe und Lage des alten Modells gebracht – Tragen, Stapel und Abholplatz passen weiter.
# Genutzt von Items3D.mesh() (Tragen, Stapel, Umschlagplatz) und tools/render_goods.gd (Symbole in den Menüs).

static var _cache: Dictionary = {}
const KINDS := ["stamm", "bretter", "stein", "getreide", "mehl", "wasser", "brot", "fisch", "schwein", "hopfen", "wolle", "eisenbarren", "schinken", "flachs", "trauben", "muenzen", "schmuck"]

static func has(k: String) -> bool:
	return k in KINDS

# ---------- Baukasten ----------
class Kit:
	var tools: Dictionary = {}   # Material-Schlüssel → [SurfaceTool, Material]
	func mat(c: Color, rough := 0.85, metal := 0.0) -> String:
		var key := "%s|%.2f|%.2f" % [c.to_html(), rough, metal]
		if not tools.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var m := StandardMaterial3D.new()
			m.albedo_color = c
			m.roughness = rough
			m.metallic = metal
			tools[key] = [st, m]
		return key
	func add(mesh: PrimitiveMesh, mk: String, pos: Vector3, rot := Vector3.ZERO, sc := Vector3.ONE) -> void:
		var t := Transform3D(Basis.from_euler(rot).scaled(sc), pos)
		tools[mk][0].append_from(mesh, 0, t)
	func commit() -> ArrayMesh:
		var am := ArrayMesh.new()
		for k in tools:
			var st: SurfaceTool = tools[k][0]
			st.commit(am)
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
