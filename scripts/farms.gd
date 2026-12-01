class_name Farms
# Tierzucht als kleine Bauernhöfe: jeder Betrieb sieht anders aus.
#  Schweinezucht: niedriger Steinkoben mit Ziegeldach + kleines Fachwerkhaus
#  Kuhstall:      große rote Holzscheune mit Mansarddach, Heuboden-Luke, weiße Kanten
#  Schäferei:     Bruchsteinhütte mit Strohdach + Schäferkarren auf Rädern
# Dazu detaillierte Tiere mit Gelenken (Beine, Kopf, Schwanz) für Laufen, Grasen, Schwanzwedeln.
# Materialien sitzen am Mesh (nicht material_override), damit die Baustelle sie von unten aufbauen kann.

const TYPES := ["schweinezucht", "kuhstall", "schaefer"]
const PEN_R := 4.2   # größere Gatter passend zu den größeren Ställen
const HOF := 1.6   # Stallgebäude größer als die Tiere (Redesign 26.11.)
const PEN_BACK := 1.25 * 1.5 * HOF + PEN_R * 0.72   # Abstand Hausmitte → Gattermitte (Welt-Meter, hinter dem Stall)

# Gatter als Teil der Bauvorschau (im Modell-Raum, Modell ist 1,5-fach skaliert)
static func pen_preview(t: String) -> Node3D:
	var g := pen(t, PEN_R)
	g.name = "GatterVorschau"
	g.scale = Vector3.ONE / 1.5
	g.position = Vector3(0, 0, -PEN_BACK / 1.5)
	g.rotation.y = -PI / 2
	return g

# Weltpunkte, die das Gatter belegt (für die Bauplatz-Prüfung)
static func pen_points(pos: Vector3, rot_y: float) -> Array:
	var back := Vector3(0, 0, -PEN_BACK).rotated(Vector3.UP, rot_y)
	var c := pos + back
	var out: Array = [c]
	for dx in [-1.0, 1.0]:
		for dz in [-1.0, 1.0]:
			out.append(c + Vector3(dx * PEN_R * 0.72, 0, dz * PEN_R).rotated(Vector3.UP, rot_y))
	return out

static func _m(c: Color, r := 0.85) -> StandardMaterial3D:
	var s := StandardMaterial3D.new()
	s.albedo_color = c
	s.roughness = r
	return s

static func _p(par: Node3D, mesh: PrimitiveMesh, pos: Vector3, mat: Material, rot := Vector3.ZERO, sc := Vector3.ONE) -> MeshInstance3D:
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	mi.scale = sc
	par.add_child(mi)
	return mi

# Rundholz/Stange von a nach b
static func _rod(par: Node3D, a: Vector3, b: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var d := b - a
	var mi := _p(par, _cyl(r, r, d.length(), 8), (a + b) * 0.5, mat)
	var y := d.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(x, y, x.cross(y))
	return mi

static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new(); b.size = Vector3(x, y, z); return b
static func _cyl(t: float, b: float, h: float, seg := 12) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = t; c.bottom_radius = b; c.height = h; c.radial_segments = seg; c.rings = 1; return c
static func _sph(r: float, seg := 12) -> SphereMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2.0; s.radial_segments = seg; s.rings = seg / 2; return s
static func _cap(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new(); c.radius = r; c.height = maxf(h, r * 2.0); c.radial_segments = 12; c.rings = 4; return c
static func _prism(w: float, h: float, d: float) -> PrismMesh:
	var p := PrismMesh.new(); p.size = Vector3(w, h, d); return p

static func build(t: String) -> Node3D:
	var root := Node3D.new()
	var n := Node3D.new()
	n.name = "Hof"
	n.scale = Vector3.ONE * HOF
	root.add_child(n)
	match t:
		"schweinezucht": _pigsty(n)
		"kuhstall": _barn(n)
		"schaefer": _shepherd(n)
	return root

# Satteldach aus zwei Platten
static func _roof(n: Node3D, w: float, d: float, y: float, pitch: float, mat: Material, cz := 0.0, cx := 0.0) -> void:
	var half := d * 0.5 / cos(pitch)
	for s in [-1.0, 1.0]:
		_p(n, _box(w, 0.1, half + 0.12), Vector3(cx, y + sin(pitch) * half * 0.5, cz + s * cos(pitch) * half * 0.5), mat, Vector3(s * pitch, 0, 0))

# ---------- Schweinezucht ----------
static func _pigsty(n: Node3D) -> void:
	var stone := _m(Color(0.6, 0.57, 0.52), 0.95)
	var stone2 := _m(Color(0.52, 0.49, 0.45), 0.95)
	var tile := _m(Color(0.66, 0.3, 0.2))
	var plaster := _m(Color(0.93, 0.88, 0.76))
	var beam := _m(Color(0.36, 0.23, 0.13))
	var wood := _m(Color(0.5, 0.35, 0.2))
	# kleines Fachwerkhaus links
	_p(n, _box(1.4, 1.3, 1.3), Vector3(-0.85, 0.65, -0.25), plaster)
	for x in [-1.53, -0.85, -0.17]:
		_p(n, _box(0.08, 1.3, 0.04), Vector3(x, 0.65, 0.41), beam)
	_p(n, _box(1.4, 0.08, 0.04), Vector3(-0.85, 0.7, 0.42), beam)
	_p(n, _box(0.08, 0.95, 0.04), Vector3(-0.5, 0.75, 0.43), beam, Vector3(0, 0, 0.6))
	_p(n, _box(0.4, 0.7, 0.05), Vector3(-1.15, 0.35, 0.43), _m(Color(0.42, 0.27, 0.15)))
	_p(n, _box(0.3, 0.28, 0.05), Vector3(-0.55, 0.95, 0.43), _m(Color(0.32, 0.5, 0.66), 0.2))
	_roof(n, 1.6, 1.3, 1.3, 0.75, tile, -0.25, -0.85)
	_p(n, _prism(1.3, 0.62, 1.38), Vector3(-0.85, 1.61, -0.25), plaster, Vector3(0, PI / 2, 0))
	_p(n, _box(0.22, 0.6, 0.22), Vector3(-0.45, 2.0, -0.5), stone2)
	# niedriger Steinkoben rechts mit drei Bucht-Öffnungen
	_p(n, _box(1.6, 0.8, 1.4), Vector3(0.75, 0.4, -0.2), stone)
	for i in 6:
		_p(n, _box(0.32, 0.12, 0.02), Vector3(0.1 + (i % 3) * 0.55 + (0.12 if i >= 3 else 0.0), 0.2 + (i / 3) * 0.3, 0.51), stone2)
	for i in 3:
		_p(n, _box(0.34, 0.45, 0.04), Vector3(0.25 + i * 0.5, 0.25, 0.52), _m(Color(0.16, 0.12, 0.1)))
		_p(n, _box(0.4, 0.06, 0.06), Vector3(0.25 + i * 0.5, 0.5, 0.53), wood)
	_fw(n, Vector3(1.6, 0.5, 1.4), Vector3(0.75, 1.05, -0.2), plaster, beam)   # Fachwerk-Obergeschoss
	_roof(n, 1.8, 1.4, 1.3, 0.55, tile, -0.2, 0.75)
	_p(n, _prism(1.4, 0.4, 1.62), Vector3(0.75, 1.52, -0.2), plaster, Vector3(0, PI / 2, 0))
	_p(n, _box(0.5, 0.45, 0.05), Vector3(0.75, 0.23, -0.92), _m(Color(0.14, 0.1, 0.08)))   # Durchgang zum Gatter
	# Futtertrog und Eimer vor dem Koben
	_p(n, _box(0.9, 0.2, 0.28), Vector3(0.75, 0.1, 0.85), wood)
	_p(n, _box(0.82, 0.04, 0.2), Vector3(0.75, 0.19, 0.85), _m(Color(0.62, 0.5, 0.3)))
	_p(n, _cyl(0.12, 0.1, 0.22), Vector3(-0.2, 0.11, 0.85), _m(Color(0.45, 0.45, 0.47), 0.5))
	# Mistgabel an der Wand
	_p(n, _box(0.03, 0.9, 0.03), Vector3(-1.62, 0.5, 0.2), wood, Vector3(0, 0, 0.15))
	_pig_extras(n, wood, tile)

# Fachwerkwand: verputzter Kasten mit Ständern, Riegeln und Streben auf allen vier Seiten
static func _fw(n: Node3D, size: Vector3, c: Vector3, plaster: Material, beam: Material, door_back := false) -> void:
	_p(n, _box(size.x, size.y, size.z), c, plaster)
	var t := 0.07
	for face in 4:
		var along := size.x if face < 2 else size.z
		var off := (size.z if face < 2 else size.x) * 0.5 + 0.015
		var sgn := 1.0 if face % 2 == 0 else -1.0
		var cnt := maxi(2, int(along / 0.55))
		for i in cnt + 1:
			var u := -along * 0.5 + along * i / cnt
			var pos := Vector3(u, 0, off * sgn) if face < 2 else Vector3(off * sgn, 0, u)
			_p(n, _box(t if face < 2 else t, size.y, t), c + pos, beam)
		for hy in [-0.5, 0.0, 0.5]:
			var pos := Vector3(0, hy * size.y * 0.98, off * sgn) if face < 2 else Vector3(off * sgn, hy * size.y * 0.98, 0)
			_p(n, _box(along if face < 2 else t, t, t if face < 2 else along), c + pos, beam)
		# Streben in den Eckfeldern
		for e in [-1.0, 1.0]:
			var u: float = e * (along * 0.5 - along / cnt * 0.5)
			var pos := Vector3(u, -size.y * 0.25, off * sgn) if face < 2 else Vector3(off * sgn, -size.y * 0.25, u)
			var bl := sqrt(pow(along / cnt, 2) + pow(size.y * 0.5, 2))
			var ang: float = atan2(along / cnt, size.y * 0.5) * e
			if face < 2:
				_p(n, _box(t, bl, t), c + pos, beam, Vector3(0, 0, ang))
			else:
				_p(n, _box(t, bl, t), c + pos, beam, Vector3(ang, 0, 0))

# ---------- Kuhstall: großer Fachwerkstall, rote Balken, steiles dunkles Dach, Heuboden ----------
static func _barn(n: Node3D) -> void:
	var plaster := _m(Color(0.95, 0.92, 0.84))
	var beam := _m(Color(0.55, 0.2, 0.13))
	var roof := _m(Color(0.3, 0.28, 0.27), 0.8)
	var stone := _m(Color(0.55, 0.53, 0.5), 0.95)
	var white := _m(Color(0.95, 0.94, 0.9))
	_p(n, _box(2.9, 0.25, 2.1), Vector3(0, 0.12, -0.15), stone)
	_fw(n, Vector3(2.8, 1.35, 2.0), Vector3(0, 0.92, -0.15), plaster, beam)
	_roof(n, 3.1, 2.1, 1.6, 0.72, roof, -0.15)
	for z in [0.85, -1.15]:
		_p(n, _prism(2.1, 0.95, 0.05), Vector3(0, 2.07, z), plaster, Vector3(0, 0, 0))
		_p(n, _box(0.07, 0.9, 0.06), Vector3(0, 2.05, z + signf(z) * 0.01), beam)
		_p(n, _box(1.9, 0.07, 0.06), Vector3(0, 1.62, z + signf(z) * 0.01), beam)
	# großes Tor vorn
	_p(n, _box(1.0, 1.1, 0.05), Vector3(0, 0.8, 0.89), _m(Color(0.42, 0.26, 0.14)))
	for sgn in [-1.0, 1.0]:
		_p(n, _box(0.07, 1.45, 0.06), Vector3(sgn * 0.25, 0.8, 0.92), white, Vector3(0, 0, sgn * 0.72))
	# Stalltür hinten zum Gatter
	_p(n, _box(0.75, 0.9, 0.05), Vector3(0, 0.7, -1.19), _m(Color(0.14, 0.1, 0.08)))
	# Heuboden-Luke
	_p(n, _box(0.5, 0.42, 0.05), Vector3(0, 1.95, 0.84), beam)
	_p(n, _box(0.4, 0.34, 0.06), Vector3(0, 1.95, 0.85), _m(Color(0.85, 0.72, 0.36), 1.0))
	_p(n, _box(0.06, 0.06, 0.5), Vector3(0, 2.25, 1.05), _m(Color(0.4, 0.28, 0.16)))
	for i in 2:
		_p(n, _cyl(0.1, 0.12, 0.32), Vector3(-1.05 + i * 0.25, 0.16, 1.1), _m(Color(0.75, 0.76, 0.78), 0.35))
		_p(n, _cyl(0.06, 0.08, 0.06), Vector3(-1.05 + i * 0.25, 0.35, 1.1), _m(Color(0.75, 0.76, 0.78), 0.35))
	_p(n, _cyl(0.3, 0.3, 0.5), Vector3(1.05, 0.3, 1.15), _m(Color(0.85, 0.72, 0.38), 1.0), Vector3(0, 0, PI / 2))
	_barn_extras(n, beam, roof, white)

# ---------- Schäferei: kleines Fachwerkhaus, schwarze Balken, dickes Strohdach, Schäferkarren ----------
static func _shepherd(n: Node3D) -> void:
	var plaster := _m(Color(0.93, 0.89, 0.78))
	var beam := _m(Color(0.16, 0.13, 0.11))
	var stone := _m(Color(0.58, 0.55, 0.5), 0.95)
	var thatch := _m(Color(0.78, 0.65, 0.38), 1.0)
	var wood := _m(Color(0.45, 0.31, 0.18))
	var green := _m(Color(0.27, 0.4, 0.28))
	_p(n, _box(1.7, 0.22, 1.5), Vector3(-0.6, 0.11, -0.2), stone)
	_fw(n, Vector3(1.6, 1.0, 1.4), Vector3(-0.6, 0.71, -0.2), plaster, beam)
	_p(n, _box(0.42, 0.7, 0.05), Vector3(-0.35, 0.57, 0.52), green)
	_p(n, _box(0.3, 0.26, 0.05), Vector3(-1.0, 0.85, 0.52), _m(Color(0.3, 0.45, 0.58), 0.2))
	_p(n, _box(0.36, 0.05, 0.08), Vector3(-1.0, 0.7, 0.55), wood)
	_p(n, _box(0.36, 0.12, 0.1), Vector3(-1.0, 0.68, 0.6), _m(Color(0.75, 0.25, 0.3)))   # Blumenkasten
	_p(n, _box(0.4, 0.65, 0.05), Vector3(-0.6, 0.55, -0.92), _m(Color(0.14, 0.1, 0.08)))   # Tür zum Gatter
	for sgn in [-1.0, 1.0]:
		_p(n, _box(1.95, 0.24, 1.05), Vector3(-0.6, 1.52, -0.2 + sgn * 0.42), thatch, Vector3(sgn * 0.78, 0, 0))
	_p(n, _cyl(0.1, 0.1, 1.9), Vector3(-0.6, 1.9, -0.2), thatch, Vector3(0, 0, PI / 2))
	_p(n, _prism(1.4, 0.65, 1.62), Vector3(-0.6, 1.52, -0.2), plaster, Vector3(0, PI / 2, 0))
	_p(n, _box(0.22, 0.6, 0.22), Vector3(-1.2, 2.0, -0.45), stone)
	var cart := Node3D.new()
	cart.position = Vector3(1.0, 0, 0.0)
	cart.rotation.y = -0.25
	n.add_child(cart)
	_p(cart, _box(0.75, 0.6, 1.3), Vector3(0, 0.75, 0), _m(Color(0.25, 0.42, 0.33)))
	_p(cart, _cyl(0.4, 0.4, 1.4, 16), Vector3(0, 1.05, 0), _m(Color(0.4, 0.4, 0.42), 0.6), Vector3(PI / 2, 0, 0), Vector3(1, 1, 0.55))
	_p(cart, _box(0.25, 0.4, 0.04), Vector3(0, 0.75, 0.66), wood)
	for x in [-0.42, 0.42]:
		for z in [-0.42, 0.42]:
			_p(cart, _cyl(0.22, 0.22, 0.05, 14), Vector3(x, 0.22, z), wood, Vector3(0, 0, PI / 2))
			_p(cart, _cyl(0.05, 0.05, 0.07), Vector3(x, 0.22, z), _m(Color(0.25, 0.25, 0.27), 0.5), Vector3(0, 0, PI / 2))
	_p(cart, _box(0.05, 0.05, 0.6), Vector3(0, 0.4, 0.95), wood, Vector3(0.3, 0, 0))
	_p(n, _box(0.7, 0.08, 0.3), Vector3(-0.5, 0.35, 0.95), wood)
	for x in [-0.75, -0.25]:
		_p(n, _box(0.06, 0.33, 0.06), Vector3(x, 0.17, 0.95), wood)
	for i in 2:
		_p(n, _sph(0.2), Vector3(0.2 + i * 0.35, 0.2, 0.95), _m(Color(0.93, 0.9, 0.8), 1.0), Vector3.ZERO, Vector3(1, 1.15, 1))
	_shep_extras(n, wood, stone, thatch)

# ---------- Einzigartige Details je Hof ----------
# Kuhstall: offenes Tor mit Blick auf Boxen und Heu, Heuaufzug mit Seilrolle, Dachgauben, Wetterhahn, Heuballen-Stapel
static func _barn_extras(n: Node3D, beam: Material, roof: Material, white: Material) -> void:
	var hay := _m(Color(0.86, 0.73, 0.38), 1.0)
	var dark := _m(Color(0.1, 0.08, 0.06))
	var door := _m(Color(0.42, 0.26, 0.14))
	var iron := _m(Color(0.25, 0.25, 0.27), 0.5)
	# Tor steht offen: dunkler Innenraum, zwei aufgeschwenkte Flügel, Boxenwände und Heu drinnen
	_p(n, _box(1.0, 1.1, 0.06), Vector3(0, 0.8, 0.9), dark)
	for sgn in [-1.0, 1.0]:
		_p(n, _box(0.5, 1.1, 0.05), Vector3(sgn * 0.72, 0.8, 1.12), door, Vector3(0, sgn * 1.1, 0))
		_p(n, _box(0.05, 0.75, 0.04), Vector3(sgn * 0.72, 0.8, 1.15), white, Vector3(0, sgn * 1.1, sgn * 0.6))
	for x in [-0.3, 0.3]:
		_p(n, _box(0.05, 0.55, 0.6), Vector3(x, 0.55, 0.55), beam)
	_p(n, _box(0.5, 0.2, 0.3), Vector3(0, 0.35, 0.5), hay)
	# Heuaufzug: Balken mit Rolle, Seil, hängender Heuballen
	_p(n, _cyl(0.07, 0.07, 0.05), Vector3(0, 2.25, 1.28), iron, Vector3(PI / 2, 0, 0))
	_p(n, _box(0.015, 0.75, 0.015), Vector3(0.06, 1.85, 1.28), _m(Color(0.7, 0.62, 0.45)))
	_p(n, _box(0.32, 0.22, 0.24), Vector3(0.06, 1.38, 1.28), hay)
	# Dachgauben links und rechts
	for x in [-0.9, 0.9]:
		_p(n, _box(0.42, 0.36, 0.5), Vector3(x, 2.0, 0.45), _m(Color(0.95, 0.92, 0.84)))
		_p(n, _box(0.26, 0.2, 0.03), Vector3(x, 2.0, 0.71), _m(Color(0.3, 0.45, 0.58), 0.2))
		_roof(n, 0.5, 0.5, 2.18, 0.6, roof, 0.45, x)
	# Wetterhahn auf dem First
	_p(n, _box(0.03, 0.45, 0.03), Vector3(1.2, 2.75, -0.15), iron)
	_p(n, _box(0.2, 0.14, 0.03), Vector3(1.2, 3.0, -0.15), iron)
	_p(n, _box(0.07, 0.1, 0.03), Vector3(1.28, 3.1, -0.15), _m(Color(0.75, 0.2, 0.15)))
	# Heuballen-Stapel und Heugabel an der Seite
	for i in 5:
		_p(n, _box(0.5, 0.3, 0.35), Vector3(1.75, 0.15 + (i / 3) * 0.3, -0.7 + (i % 3) * 0.38), hay)
	_p(n, _box(0.03, 1.0, 0.03), Vector3(1.55, 0.5, 0.45), door, Vector3(0, 0, -0.25))
	# Futterkrippe an der Wand
	_p(n, _box(0.9, 0.22, 0.3), Vector3(-1.75, 0.25, 0.0), door, Vector3(0, PI / 2, 0))
	_p(n, _box(0.8, 0.06, 0.24), Vector3(-1.75, 0.35, 0.0), hay, Vector3(0, PI / 2, 0))

# Schweinezucht: Misthaufen mit Gabel, Schubkarre, Futterfässer, Klöntür mit Vordach
static func _pig_extras(n: Node3D, wood: Material, tile: Material) -> void:
	var muck := _m(Color(0.33, 0.24, 0.14), 1.0)
	var straw := _m(Color(0.8, 0.68, 0.38), 1.0)
	var iron := _m(Color(0.3, 0.3, 0.32), 0.5)
	# Misthaufen mit Stroh und Gabel
	_p(n, _sph(0.45, 10), Vector3(2.1, 0.0, -0.6), muck, Vector3.ZERO, Vector3(1.2, 0.6, 1.0))
	for i in 4:
		_p(n, _box(0.25, 0.03, 0.05), Vector3(1.9 + i * 0.12, 0.22, -0.65 + (i % 2) * 0.2), straw, Vector3(0, i * 0.8, 0.2))
	_p(n, _box(0.03, 1.0, 0.03), Vector3(2.2, 0.55, -0.5), wood, Vector3(0.35, 0, 0.1))
	# Schubkarre: Holzmulde mit ausgestellten Brettwänden und Eisenkanten, Speichenrad mit Eisenreifen,
	# zwei lange Holme mit Griffen, Stützbeine hinten, Ladung Mist
	var wb := Node3D.new(); wb.position = Vector3(1.9, 0, 0.6); wb.rotation.y = -0.6; n.add_child(wb)
	var plank := _m(Color(0.5, 0.34, 0.2), 0.9)
	var dark := _m(Color(0.36, 0.25, 0.15), 0.9)
	for sx in [-1.0, 1.0]:   # Holme vom Rad bis zu den Griffen, hinten etwas weiter auseinander
		var ra := Vector3(sx * 0.11, 0.15, 0.4)
		var rb := Vector3(sx * 0.17, 0.44, -0.62)
		_rod(wb, ra, rb, 0.022, dark)
		_rod(wb, rb, rb + (rb - ra).normalized() * 0.1, 0.026, plank)   # Griff
		_rod(wb, Vector3(sx * 0.15, 0.36, -0.36), Vector3(sx * 0.16, 0.0, -0.4), 0.02, dark)   # Stützbein
		_p(wb, _box(0.04, 0.025, 0.05), Vector3(sx * 0.16, 0.012, -0.4), iron)   # Fußblech
	_rod(wb, Vector3(-0.16, 0.36, -0.36), Vector3(0.16, 0.36, -0.36), 0.015, dark)   # Querstrebe
	# Mulde
	_p(wb, _box(0.3, 0.03, 0.44), Vector3(0, 0.33, -0.02), plank)   # Boden
	for sx in [-1.0, 1.0]:
		_p(wb, _box(0.03, 0.19, 0.5), Vector3(sx * 0.19, 0.43, -0.02), plank, Vector3(0, 0, -sx * 0.32))   # Seitenwand, ausgestellt
		_p(wb, _box(0.035, 0.03, 0.52), Vector3(sx * 0.225, 0.525, -0.02), iron, Vector3(0, 0, -sx * 0.32))   # Eisenkante
	_p(wb, _box(0.4, 0.19, 0.03), Vector3(0, 0.43, -0.26), plank, Vector3(0.18, 0, 0))   # Rückwand
	_p(wb, _box(0.38, 0.2, 0.03), Vector3(0, 0.42, 0.25), plank, Vector3(-0.42, 0, 0))   # Vorderwand, leicht schräg
	_p(wb, _box(0.4, 0.025, 0.03), Vector3(0, 0.515, 0.295), iron)   # Eisenkante vorn
	var dung := _m(Color(0.2, 0.14, 0.09), 1.0)
	for mp in [Vector3(-0.06, 0.44, -0.08), Vector3(0.07, 0.43, 0.02), Vector3(-0.02, 0.45, 0.1), Vector3(0.05, 0.44, -0.14)]:   # Mist in Klumpen
		_p(wb, _sph(0.09, 8), mp, dung, Vector3.ZERO, Vector3(1.2, 0.55, 1.1))
	for i in 6:   # Strohhalme im Mist
		_p(wb, _box(0.12, 0.012, 0.012), Vector3(-0.1 + (i % 3) * 0.09, 0.48, -0.12 + (i / 3) * 0.16), straw, Vector3(0, i * 1.3, 0.15))
	# Speichenrad mit Eisenreifen
	var wh := Node3D.new(); wh.position = Vector3(0, 0.15, 0.42); wb.add_child(wh)
	var tire := TorusMesh.new(); tire.inner_radius = 0.12; tire.outer_radius = 0.15; tire.rings = 20; tire.ring_segments = 6
	_p(wh, tire, Vector3.ZERO, iron, Vector3(0, 0, PI / 2))
	var felloe := TorusMesh.new(); felloe.inner_radius = 0.1; felloe.outer_radius = 0.125; felloe.rings = 20; felloe.ring_segments = 6
	_p(wh, felloe, Vector3.ZERO, plank, Vector3(0, 0, PI / 2), Vector3(1.0, 1.25, 1.0))
	for k in 6:   # Speichen
		_p(wh, _box(0.02, 0.22, 0.025), Vector3.ZERO, plank, Vector3(k * PI / 6.0, 0, 0))
	_p(wh, _cyl(0.035, 0.035, 0.08, 10), Vector3.ZERO, dark, Vector3(0, 0, PI / 2))   # Nabe
	_p(wh, _cyl(0.012, 0.012, 0.25, 6), Vector3.ZERO, iron, Vector3(0, 0, PI / 2))   # Achse (bis in die Holme)
	# Futterfässer
	for i in 2:
		_p(n, _cyl(0.17, 0.2, 0.45), Vector3(-1.9, 0.23, 0.6 - i * 0.42), wood)
		_p(n, _cyl(0.205, 0.205, 0.03), Vector3(-1.9, 0.3, 0.6 - i * 0.42), iron)
	# Klöntür (geteilte Tür, obere Hälfte offen) mit kleinem Vordach am Wohnteil
	_p(n, _box(0.42, 0.35, 0.06), Vector3(-1.15, 0.18, 0.46), _m(Color(0.32, 0.45, 0.3)))
	_p(n, _box(0.42, 0.35, 0.06), Vector3(-1.15, 0.53, 0.46), _m(Color(0.08, 0.06, 0.05)))
	_p(n, _box(0.7, 0.05, 0.35), Vector3(-1.15, 0.92, 0.6), tile, Vector3(0.3, 0, 0))

# Schäferei: liegender Schäferhund, Wollsäcke, Schäferstab, Heuraufe, Schurbank, Glocke an der Tür
static func _shep_extras(n: Node3D, wood: Material, stone: Material, thatch: Material) -> void:
	var wool := _m(Color(0.95, 0.93, 0.86), 1.0)
	var jute := _m(Color(0.68, 0.57, 0.4), 1.0)
	var dogb := _m(Color(0.16, 0.13, 0.11))
	var dogw := _m(Color(0.92, 0.9, 0.85))
	var brass := _m(Color(0.8, 0.62, 0.25), 0.35)
	# Schäferhund liegt vor der Tür (schwarz-weiß)
	var d := Node3D.new(); d.position = Vector3(0.15, 0, 0.75); d.rotation.y = 0.9; n.add_child(d)
	_p(d, _cap(0.1, 0.42), Vector3(0, 0.1, 0), dogb, Vector3(PI / 2, 0, 0))
	_p(d, _sph(0.08), Vector3(0, 0.1, 0.12), dogw, Vector3.ZERO, Vector3(1, 0.9, 1.3))
	_p(d, _sph(0.085), Vector3(0, 0.16, 0.25), dogb)
	_p(d, _cap(0.04, 0.12), Vector3(0, 0.12, 0.34), dogw, Vector3(PI / 2, 0, 0))
	for sx in [-1, 1]:
		_p(d, _box(0.04, 0.07, 0.03), Vector3(sx * 0.05, 0.25, 0.23), dogb, Vector3(0, 0, sx * 0.3))
		_p(d, _cap(0.025, 0.18), Vector3(sx * 0.05, 0.03, 0.22), dogw, Vector3(PI / 2, 0, 0))
	_p(d, _cap(0.025, 0.25), Vector3(0.05, 0.06, -0.28), dogb, Vector3(PI / 2, 0.5, 0))
	# Wollsäcke gestapelt
	for i in 3:
		_p(n, _cap(0.17, 0.5), Vector3(-1.75, 0.18 + (i / 2) * 0.3, 0.35 - (i % 2) * 0.38 - (i / 2) * 0.19), jute, Vector3(0, 0, PI / 2))
	_p(n, _sph(0.12, 8), Vector3(-1.75, 0.62, 0.15), wool)
	# Schäferstab an der Wand
	_p(n, _box(0.03, 1.3, 0.03), Vector3(0.22, 0.65, 0.55), wood, Vector3(0, 0, -0.15))
	var hk := TorusMesh.new(); hk.inner_radius = 0.06; hk.outer_radius = 0.085
	_p(n, hk, Vector3(0.32, 1.32, 0.55), wood, Vector3(PI / 2, 0, 0))
	# Heuraufe (V-Gestell) an der Seite
	for x in [-0.4, 0.4]:
		_p(n, _box(0.05, 0.7, 0.05), Vector3(-0.6 + x, 0.35, -1.25), wood)
	for i in 5:
		_p(n, _box(0.03, 0.5, 0.03), Vector3(-0.95 + i * 0.17, 0.5, -1.25), wood, Vector3(0.4, 0, 0))
	_p(n, _box(0.75, 0.25, 0.2), Vector3(-0.6, 0.72, -1.18), thatch)
	# Schurbank mit Schere
	_p(n, _box(0.8, 0.07, 0.35), Vector3(1.0, 0.42, 1.05), wood)
	for x in [-0.32, 0.32]:
		_p(n, _box(0.06, 0.4, 0.3), Vector3(1.0 + x, 0.2, 1.05), wood)
	_p(n, _box(0.2, 0.02, 0.04), Vector3(1.1, 0.47, 1.05), _m(Color(0.7, 0.7, 0.72), 0.3), Vector3(0, 0.4, 0))
	_p(n, _sph(0.1, 8), Vector3(0.8, 0.52, 1.05), wool, Vector3.ZERO, Vector3(1.4, 0.7, 1.1))
	# Glocke neben der Tür
	_p(n, _box(0.2, 0.03, 0.03), Vector3(-0.08, 1.05, 0.56), wood)
	_p(n, _cyl(0.03, 0.07, 0.1), Vector3(0.0, 0.96, 0.58), brass)
	# Brunnentrog aus Stein
	_p(n, _box(0.8, 0.3, 0.35), Vector3(-1.7, 0.15, -0.6), stone)
	_p(n, _box(0.7, 0.03, 0.25), Vector3(-1.7, 0.29, -0.6), _m(Color(0.35, 0.52, 0.65), 0.15))

# ---------- Tiere ----------
# Gelenke: Node "beine" (4 Hüftpunkte), "kopf", "schwanz"
static func animal(kind: String) -> Node3D:
	var a := Node3D.new()
	var body := Node3D.new()
	body.name = "koerper"
	a.add_child(body)
	match kind:
		"schweinezucht": _pig(a, body)
		"kuhstall": _cow(a, body)
		"schaefer": _sheep(a, body)
	return a

static func _leg(a: Node3D, pos: Vector3, len: float, r: float, mat: Material, hoof: Material) -> Node3D:
	var j := Node3D.new()
	j.position = pos
	a.get_node("koerper").add_child(j)
	_p(j, _cyl(r, r * 0.85, len), Vector3(0, -len * 0.5, 0), mat)
	_p(j, _cyl(r * 0.9, r, 0.05), Vector3(0, -len + 0.02, 0), hoof)
	var legs: Array = a.get_meta("beine", [])
	legs.append(j)
	a.set_meta("beine", legs)
	return j

static func _pig(a: Node3D, b: Node3D) -> void:
	var pink := _m(Color(0.93, 0.66, 0.64), 0.7)
	var dk := _m(Color(0.8, 0.52, 0.5))
	var hoof := _m(Color(0.42, 0.3, 0.27))
	_p(b, _cap(0.21, 0.72), Vector3(0, 0.37, 0), pink, Vector3(PI / 2, 0, 0))
	var h := Node3D.new(); h.name = "kopf"; h.position = Vector3(0, 0.42, 0.3); b.add_child(h)
	_p(h, _sph(0.16), Vector3(0, 0, 0.06), pink)
	_p(h, _cyl(0.07, 0.075, 0.1), Vector3(0, -0.03, 0.22), dk, Vector3(PI / 2, 0, 0))
	for sx in [-1, 1]:
		_p(h, _sph(0.012), Vector3(sx * 0.025, -0.03, 0.275), _m(Color(0.35, 0.18, 0.17)))
		_p(h, _sph(0.017), Vector3(sx * 0.065, 0.05, 0.18), _m(Color(0.1, 0.08, 0.06), 0.3))
		_p(h, _box(0.09, 0.02, 0.11), Vector3(sx * 0.1, 0.13, 0.04), pink, Vector3(0.7, 0, sx * 0.5))
	a.set_meta("kopf", h)
	for sx in [-1, 1]:
		for zz in [-0.2, 0.2]:
			_leg(a, Vector3(sx * 0.11, 0.22, zz), 0.2, 0.045, pink, hoof)
	var tl := Node3D.new(); tl.position = Vector3(0, 0.45, -0.37); b.add_child(tl)
	var t := TorusMesh.new(); t.inner_radius = 0.022; t.outer_radius = 0.042
	_p(tl, t, Vector3(0, 0, -0.03), pink, Vector3(0, PI / 2, 0))
	a.set_meta("schwanz", tl)

static func _cow(a: Node3D, b: Node3D) -> void:
	var wh := _m(Color(0.95, 0.93, 0.88))
	var bk := _m(Color(0.17, 0.14, 0.12))
	var pk := _m(Color(0.9, 0.66, 0.62), 0.6)
	var horn := _m(Color(0.9, 0.85, 0.72), 0.4)
	_p(b, _cap(0.27, 1.05), Vector3(0, 0.78, 0), wh, Vector3(PI / 2, 0, 0), Vector3(0.95, 1.0, 1.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = randi()
	for i in 5:   # Flecken: jede Kuh anders
		var ang := rng.randf_range(-1.2, 1.2) + (PI if i % 2 == 0 else 0.0)
		var z := rng.randf_range(-0.35, 0.35)
		_p(b, _sph(rng.randf_range(0.1, 0.17)), Vector3(sin(ang) * 0.24, 0.78 + cos(ang) * 0.24, z), bk, Vector3.ZERO, Vector3(1, 1, 1.3) * Vector3(0.9 if absf(sin(ang)) > 0.5 else 1.0, 0.55, 1.0))
	var h := Node3D.new(); h.name = "kopf"; h.position = Vector3(0, 0.95, 0.55); b.add_child(h)
	_p(h, _cap(0.13, 0.42), Vector3(0, -0.06, 0.14), wh, Vector3(1.15, 0, 0))
	_p(h, _sph(0.12), Vector3(0, -0.15, 0.3), pk, Vector3.ZERO, Vector3(1.05, 0.8, 0.85))
	_p(h, _sph(0.1), Vector3(0, 0.06, 0.05), bk, Vector3.ZERO, Vector3(1.2, 0.5, 1.1))
	for sx in [-1, 1]:
		_p(h, _sph(0.022), Vector3(sx * 0.1, 0.02, 0.18), _m(Color(0.06, 0.05, 0.05), 0.3))
		_p(h, _box(0.13, 0.04, 0.07), Vector3(sx * 0.17, 0.02, 0.06), wh, Vector3(0, 0, sx * 0.35))
		_p(h, _cyl(0.008, 0.022, 0.13), Vector3(sx * 0.09, 0.12, 0.04), horn, Vector3(0, 0, -sx * 0.7))
		_p(h, _sph(0.012), Vector3(sx * 0.035, -0.17, 0.4), _m(Color(0.4, 0.22, 0.2)))
	a.set_meta("kopf", h)
	for sx in [-1, 1]:
		for zz in [-0.36, 0.36]:
			_leg(a, Vector3(sx * 0.15, 0.58, zz), 0.56, 0.055, wh, bk)
	_p(b, _sph(0.1), Vector3(0, 0.53, -0.22), pk, Vector3.ZERO, Vector3(1, 0.7, 1.1))
	for i in 4:
		_p(b, _cyl(0.012, 0.015, 0.06), Vector3((i % 2 - 0.5) * 0.07, 0.46, -0.22 + (i / 2 - 0.5) * 0.07), pk)
	var tl := Node3D.new(); tl.position = Vector3(0, 0.95, -0.55); b.add_child(tl)
	_p(tl, _cyl(0.012, 0.016, 0.55), Vector3(0, -0.27, -0.02), wh)
	_p(tl, _sph(0.045), Vector3(0, -0.55, -0.02), bk, Vector3.ZERO, Vector3(1, 1.6, 1))
	a.set_meta("schwanz", tl)

static func _sheep(a: Node3D, b: Node3D) -> void:
	var wo := _m(Color(0.95, 0.93, 0.86), 1.0)
	var fc := _m(Color(0.2, 0.17, 0.15))
	var rng := RandomNumberGenerator.new()
	rng.seed = randi()
	var skin := _m(Color(0.86, 0.8, 0.72), 0.9)
	_p(b, _cap(0.12, 0.5), Vector3(0, 0.55, 0), skin, Vector3(PI / 2, 0, 0))   # geschorener Körper
	var wool := Node3D.new()   # Vlies: wächst nach, wird beim Scheren klein
	wool.name = "wolle"
	wool.position = Vector3(0, 0.55, 0)
	b.add_child(wool)
	for i in 16:
		var ang := rng.randf() * TAU
		_p(wool, _sph(rng.randf_range(0.12, 0.16), 8), Vector3(cos(ang) * 0.12, sin(ang) * 0.08 + 0.01, rng.randf_range(-0.27, 0.27)), wo)
	a.set_meta("wolle", wool)
	var h := Node3D.new(); h.name = "kopf"; h.position = Vector3(0, 0.6, 0.32); b.add_child(h)
	_p(h, _cap(0.075, 0.26), Vector3(0, -0.04, 0.07), fc, Vector3(1.2, 0, 0))
	_p(h, _sph(0.1, 8), Vector3(0, 0.06, -0.02), wo)
	for sx in [-1, 1]:
		_p(h, _box(0.11, 0.03, 0.05), Vector3(sx * 0.1, 0.0, 0.02), fc, Vector3(0, 0, sx * 0.4))
		_p(h, _sph(0.016), Vector3(sx * 0.05, 0.0, 0.12), _m(Color(0.85, 0.75, 0.4), 0.3))
	a.set_meta("kopf", h)
	for sx in [-1, 1]:
		for zz in [-0.17, 0.17]:
			_leg(a, Vector3(sx * 0.09, 0.36, zz), 0.36, 0.028, fc, fc)
	var tl := Node3D.new(); tl.position = Vector3(0, 0.55, -0.32); b.add_child(tl)
	_p(tl, _sph(0.06, 8), Vector3(0, -0.04, -0.02), wo)
	a.set_meta("schwanz", tl)

# Laufen: Beine im Kreuzgang, Körper wippt; Stehen: grasen (Kopf runter), Schwanz wedelt
static func animate(a: Node3D, moving: bool, t: float, dt: float, graze: bool) -> void:
	var legs: Array = a.get_meta("beine", [])
	var k := minf(1.0, dt * 8.0)
	for i in legs.size():
		var j: Node3D = legs[i]
		var ph := 0.0 if (i == 0 or i == 3) else PI
		var target := sin(t * 9.0 + ph) * 0.45 if moving else 0.0
		j.rotation.x = lerpf(j.rotation.x, target, k)
	var b: Node3D = a.get_node("koerper")
	b.position.y = absf(sin(t * 9.0)) * 0.025 if moving else lerpf(b.position.y, 0.0, k)
	var h: Node3D = a.get_meta("kopf")
	if h:
		var hx := 0.55 if (graze and not moving) else (sin(t * 9.0) * 0.06 if moving else sin(t * 0.7) * 0.08)
		if graze and not moving:
			hx += sin(t * 3.0) * 0.06   # kauen
		h.rotation.x = lerpf(h.rotation.x, hx, minf(1.0, dt * 3.0))
		h.rotation.y = lerpf(h.rotation.y, 0.0 if moving else sin(t * 0.4) * 0.3, minf(1.0, dt * 2.0))
	var tl: Node3D = a.get_meta("schwanz")
	if tl:
		tl.rotation.z = sin(t * (6.0 if moving else 2.5)) * 0.35
		tl.rotation.x = 0.2

# ---------- Gatter je Betrieb ----------
# Schweine: Bretterzaun und Matschboden mit Suhle; Kühe: weißer Lattenzaun, Weide, Tränke, Heu;
# Schafe: geflochtener Weidenzaun (Flechtzaun), Unterstand
static func pen(t: String, r: float) -> Node3D:
	var g := Node3D.new()
	var post_m: Material
	var rail_m: Material
	match t:
		"schweinezucht":
			post_m = _m(Color(0.38, 0.27, 0.16)); rail_m = _m(Color(0.5, 0.36, 0.22))
			_p(g, _box(r * 1.44, 0.05, r * 2.0), Vector3(0, 0.03, 0), _m(Color(0.5, 0.38, 0.25), 1.0))
			_p(g, _cyl(r * 0.35, r * 0.4, 0.03, 16), Vector3(r * 0.3, 0.05, -r * 0.25), _m(Color(0.36, 0.26, 0.16), 0.25), Vector3.ZERO, Vector3(1.3, 1, 1))
			# Matsch: dunkle, nasse Suhlen, Pfützen, Hufabdrücke und etwas Stroh
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			var mud := _m(Color(0.3, 0.21, 0.13), 0.35)
			var mud2 := _m(Color(0.4, 0.29, 0.18), 0.9)
			var puddle := _m(Color(0.32, 0.27, 0.2), 0.08)
			var straw := _m(Color(0.82, 0.7, 0.4), 1.0)
			for k in 14:
				_p(g, _sph(rng.randf_range(0.25, 0.55), 10), Vector3(rng.randf_range(-r * 0.6, r * 0.6), 0.03, rng.randf_range(-r * 0.85, r * 0.85)), mud if k % 2 else mud2, Vector3(0, rng.randf() * 3.0, 0), Vector3(1.4, 0.06, 1.0))
			for k in 3:
				_p(g, _sph(rng.randf_range(0.3, 0.45), 12), Vector3(rng.randf_range(-r * 0.5, r * 0.4), 0.06, rng.randf_range(-r * 0.7, r * 0.7)), puddle, Vector3.ZERO, Vector3(1.5, 0.02, 1.0))
			for k in 26:
				_p(g, _sph(0.035, 5), Vector3(rng.randf_range(-r * 0.65, r * 0.65), 0.075, rng.randf_range(-r * 0.9, r * 0.9)), mud, Vector3.ZERO, Vector3(1.0, 0.25, 1.3))   # Abdrücke
			for k in 18:
				_p(g, _box(0.18, 0.012, 0.012), Vector3(rng.randf_range(-r * 0.6, -r * 0.2), 0.07, rng.randf_range(-r * 0.9, -r * 0.4)), straw, Vector3(0, rng.randf() * PI, 0))
		"kuhstall":
			post_m = _m(Color(0.92, 0.9, 0.85)); rail_m = post_m
			_p(g, _box(r * 1.44, 0.03, r * 2.0), Vector3(0, 0.015, 0), _m(Color(0.47, 0.62, 0.28), 1.0))
			_p(g, _box(1.0, 0.28, 0.4), Vector3(-r * 0.55, 0.14, r * 0.3), _m(Color(0.45, 0.31, 0.18)))
			_p(g, _box(0.92, 0.04, 0.32), Vector3(-r * 0.55, 0.27, r * 0.3), _m(Color(0.3, 0.5, 0.65), 0.1))
			_p(g, _cyl(0.32, 0.32, 0.55), Vector3(r * 0.5, 0.32, -r * 0.45), _m(Color(0.85, 0.72, 0.38), 1.0), Vector3(0, 0, PI / 2))
		_:
			post_m = _m(Color(0.42, 0.3, 0.18)); rail_m = _m(Color(0.55, 0.42, 0.26), 1.0)
			_p(g, _box(r * 1.44, 0.03, r * 2.0), Vector3(0, 0.015, 0), _m(Color(0.55, 0.66, 0.32), 1.0))
			# offener Unterstand
			for x in [-0.5, 0.5]:
				for z in [-0.35, 0.35]:
					_p(g, _box(0.07, 0.8, 0.07), Vector3(-r * 0.45 + x, 0.4, -r * 0.4 + z), post_m)
			_p(g, _box(1.3, 0.08, 1.0), Vector3(-r * 0.45, 0.85, -r * 0.4), _m(Color(0.78, 0.65, 0.38), 1.0), Vector3(0.2, 0, 0))
	# rechteckiges Gatter: Vorderseite (+x, zum Hof) mit Tor in der Mitte
	var hw := r * 1.0     # halbe Breite (entlang z)
	var hd := r * 0.72    # halbe Tiefe (entlang x)
	var corners := [Vector3(hd, 0, -hw), Vector3(hd, 0, hw), Vector3(-hd, 0, hw), Vector3(-hd, 0, -hw)]
	var ph := 0.75 if t == "kuhstall" else (0.6 if t == "schweinezucht" else 0.55)
	for side in 4:
		var c0: Vector3 = corners[side]
		var c1: Vector3 = corners[(side + 1) % 4]
		var segs := maxi(2, int(c0.distance_to(c1) / 1.15))
		for k in segs:
			var p0 := c0.lerp(c1, float(k) / segs)
			var p1 := c0.lerp(c1, float(k + 1) / segs)
			_p(g, _box(0.11, ph + 0.12, 0.11), p0 + Vector3(0, (ph + 0.12) * 0.5, 0), post_m)
			if side == 0 and (k == segs / 2 or k == segs / 2 - 1) and segs >= 4:
				continue   # Durchgang zur Stalltür
			if side == 1 and k == segs / 2:
				continue   # Tor an der Seite
			var mid := (p0 + p1) * 0.5
			var len := p0.distance_to(p1)
			var yaw := atan2(p1.x - p0.x, p1.z - p0.z)
			match t:
				"schweinezucht":
					for h in [0.15, 0.32, 0.49]:
						_p(g, _box(0.04, 0.14, len), mid + Vector3(0, h, 0), rail_m, Vector3(0, yaw, 0))
				"kuhstall":
					for h in [0.35, 0.65]:
						_p(g, _box(0.05, 0.07, len + 0.05), mid + Vector3(0, h, 0), rail_m, Vector3(0, yaw, 0))
				_:
					for h in 4:
						_p(g, _box(0.05, 0.1, len), mid + Vector3(0, 0.1 + h * 0.12, 0), rail_m, Vector3(0.0, yaw, (0.08 if h % 2 == 0 else -0.08)))
	# offenes Tor: ein Flügel steht angelehnt nach außen
	var gseg := maxi(2, int(corners[1].distance_to(corners[2]) / 1.15))
	var gp: Vector3 = corners[1].lerp(corners[2], float(gseg / 2) / gseg)
	var gate_n := Node3D.new()
	gate_n.position = gp
	gate_n.rotation.y = -PI / 2 + 0.9
	g.add_child(gate_n)
	for h in [0.2, 0.42, 0.62]:
		_p(gate_n, _box(0.04, 0.07, 1.05), Vector3(0.0, h, 0.52), rail_m)
	_p(gate_n, _box(0.04, 0.07, 1.2), Vector3(0.0, 0.41, 0.52), rail_m, Vector3(0.45, 0, 0))
	return g

# Mitte der Toröffnung im Gatter (Modell-Raum des Gatters, Seite +z) – dort gehen die Arbeiter hinein und hinaus
static func gate_local(r: float) -> Vector3:
	var hw := r * 1.0
	var hd := r * 0.72
	var c1 := Vector3(hd, 0, hw)
	var c2 := Vector3(-hd, 0, hw)
	var gseg := maxi(2, int(c1.distance_to(c2) / 1.15))
	return c1.lerp(c2, (float(gseg / 2) + 0.5) / gseg)

# Futtertrog am Gatter: Holztrog mit Füllung (Getreide/Heu), die beim Füttern steigt und beim Fressen sinkt
static func trough(t: String) -> Node3D:
	var g := Node3D.new()
	var wood := _m(Color(0.45, 0.31, 0.18))
	var wood2 := _m(Color(0.36, 0.24, 0.14))
	_p(g, _box(1.1, 0.05, 0.4), Vector3(0, 0.1, 0), wood2)
	for sz in [-1, 1]:
		_p(g, _box(1.1, 0.24, 0.05), Vector3(0, 0.22, sz * 0.18), wood, Vector3(sz * 0.12, 0, 0))
	for sx in [-1, 1]:
		_p(g, _box(0.05, 0.26, 0.42), Vector3(sx * 0.55, 0.22, 0), wood)
		_p(g, _box(0.07, 0.16, 0.5), Vector3(sx * 0.42, 0.06, 0), wood2)   # Füße
	var feed := Node3D.new()
	feed.name = "Futter"
	g.add_child(feed)
	var col := Color(0.85, 0.72, 0.38) if t != "schweinezucht" else Color(0.72, 0.6, 0.35)
	_p(feed, _box(1.0, 0.16, 0.3), Vector3(0, 0.2, 0), _m(col, 1.0))
	for k in 8:
		_p(feed, _sph(0.06, 6), Vector3(-0.42 + k * 0.12, 0.28, (k % 2) * 0.06 - 0.03), _m(col.darkened(0.1), 1.0), Vector3.ZERO, Vector3(1.3, 0.5, 1))
	if t in ["kuhstall", "schaefer"]:   # Tränke (Holzzuber mit Wasser) neben dem Futtertrog
		_p(g, _cyl(0.26, 0.23, 0.3, 14), Vector3(-0.95, 0.15, 0.15), wood)
		for y in [0.06, 0.24]:
			_p(g, _cyl(0.27 - y * 0.08, 0.27 - y * 0.08, 0.03, 14), Vector3(-0.95, y, 0.15), _m(Color(0.3, 0.3, 0.32), 0.5))
		_p(g, _cyl(0.23, 0.23, 0.01, 14), Vector3(-0.95, 0.28, 0.15), _m(Color(0.3, 0.52, 0.72), 0.1))
	if t == "kuhstall":   # Melkschemel und Eimer neben dem Trog
		_p(g, _cyl(0.14, 0.14, 0.04, 10), Vector3(0.9, 0.3, 0.5), wood)
		for k in 3:
			var a := k * TAU / 3.0
			_p(g, _cyl(0.018, 0.018, 0.3, 5), Vector3(0.9 + cos(a) * 0.08, 0.14, 0.5 + sin(a) * 0.08), wood2)
	return g
