class_name SmallTower
# Kleiner Wachturm (Kingman, 03.12.): ersetzt die Wachstube. Holzturm auf Steinfüßen mit Kreuzstreben,
# Leiter, Plattform mit Brüstung (dort stehen die Wachen und halten Ausschau), kleines Spitzdach und Fahne.
# Werte wie die Wachstube: 2 Soldaten, Gebiet Radius 30. Niedriger als der große Wachturm.
# "Fahne" muss direktes Kind sein (military.gd färbt sie in der Besitzerfarbe).

const IN := 1.6                    # innerer Maßstab (wie die alte Wachstube)
const PLAT_Y := 1.16               # Oberkante Plattform (innen)
const LEG := 0.42                  # halbe Breite zwischen den Eckpfosten
const STONE := Color(0.55, 0.53, 0.5)
const STONE2 := Color(0.46, 0.44, 0.42)
const DARKWOOD := Color(0.32, 0.21, 0.13)
const WOOD := Color(0.5, 0.35, 0.2)
const PLANK := Color(0.6, 0.44, 0.27)
const ROOF := Color(0.8, 0.32, 0.17)
const IRON := Color(0.35, 0.36, 0.38)

# Plattform-Plätze (Höhe und Stellen im Gebäude-Maßstab, vor SCALE) – als feste Zahlen in military.gd PLAT["wachstube"]
static func plat() -> Array:
	return [(PLAT_Y + 0.02) * IN, [[-0.2 * IN, 0.12 * IN], [0.2 * IN, -0.12 * IN]]]

static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "KleinerWachturm"
	var r := Node3D.new()
	r.name = "Bau"
	r.scale = Vector3.ONE * IN
	root.add_child(r)
	var M := Sawmill.mat
	# gestampfter Platz
	Sawmill.cyl(r, 0.78, 0.8, 0.03, Vector3(0, 0.015, 0), M.call(Color(0.5, 0.42, 0.32)), Vector3.ZERO, 16)
	# Steinfüße unter den Eckpfosten
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			Sawmill.box(r, Vector3(0.2, 0.14, 0.2), Vector3(sx * LEG, 0.07, sz * LEG), M.call(STONE if sx == sz else STONE2))
	# Eckpfosten (bis übers Dach hinaus als Dachstützen)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			Sawmill.box(r, Vector3(0.09, PLAT_Y + 0.86, 0.09), Vector3(sx * LEG, 0.14 + (PLAT_Y + 0.86) * 0.5, sz * LEG), M.call(DARKWOOD))
	# Kreuzstreben an drei Seiten (vorn ist die Leiter)
	var span := LEG * 2.0
	var hgt := PLAT_Y - 0.3
	var ang := atan2(hgt, span)
	var diag := sqrt(span * span + hgt * hgt)
	for side in ["l", "r", "b"]:
		for d in [-1, 1]:
			var pos: Vector3
			var rot: Vector3
			if side == "b":
				pos = Vector3(0, 0.2 + hgt * 0.5, -LEG - 0.01)
				rot = Vector3(0, 0, ang * d)
				Sawmill.box(r, Vector3(diag, 0.05, 0.04), pos, M.call(WOOD), rot)
			else:
				var sx := -1.0 if side == "l" else 1.0
				pos = Vector3(sx * (LEG + 0.01), 0.2 + hgt * 0.5, 0)
				rot = Vector3(ang * d, 0, 0)
				Sawmill.box(r, Vector3(0.04, 0.05, diag), pos, M.call(WOOD), rot)
	# Querriegel unten
	for z in [-LEG, LEG]:
		Sawmill.box(r, Vector3(span, 0.05, 0.05), Vector3(0, 0.32, z), M.call(WOOD))
	for x in [-LEG, LEG]:
		Sawmill.box(r, Vector3(0.05, 0.05, span), Vector3(x, 0.32, 0), M.call(WOOD))
	# Plattform aus Planken, etwas überstehend
	Sawmill.box(r, Vector3(1.08, 0.06, 1.08), Vector3(0, PLAT_Y - 0.06, 0), M.call(DARKWOOD))   # Tragbalken
	for i in 6:
		Sawmill.box(r, Vector3(0.17, 0.035, 1.12), Vector3(-0.47 + i * 0.188, PLAT_Y - 0.015, 0), M.call(PLANK.darkened(0.05 * (i % 3))))
	# Brüstung: Pfosten + zwei Handläufe, vorn offen über der Leiter
	var e := 0.54
	for p in [Vector3(-e, 0, -e), Vector3(e, 0, -e), Vector3(-e, 0, e), Vector3(e, 0, e), Vector3(0, 0, -e), Vector3(-e, 0, 0), Vector3(e, 0, 0)]:
		Sawmill.box(r, Vector3(0.04, 0.3, 0.04), p + Vector3(0, PLAT_Y + 0.15, 0), M.call(WOOD))
	for y in [0.14, 0.28]:
		Sawmill.box(r, Vector3(e * 2, 0.035, 0.035), Vector3(0, PLAT_Y + y, -e), M.call(WOOD))
		for sx in [-1, 1]:
			Sawmill.box(r, Vector3(0.035, 0.035, e * 2), Vector3(sx * e, PLAT_Y + y, 0), M.call(WOOD))
		for sx in [-1, 1]:
			Sawmill.box(r, Vector3(0.3, 0.035, 0.035), Vector3(sx * (e - 0.15), PLAT_Y + y, e), M.call(WOOD))
	# Leiter vorn: ein Stück, unten auf dem Boden, oben an der Plattformkante angelehnt (Kingman, 03.12.: sah schief aus)
	var top_z := 0.57                    # Plattformkante vorn
	var foot_z := top_z + 0.2            # Fuß steht etwas vor dem Turm
	var lean := atan2(foot_z - top_z, PLAT_Y)
	var lad_len := sqrt(PLAT_Y * PLAT_Y + (foot_z - top_z) * (foot_z - top_z)) + 0.16   # Holme stehen oben als Griffe über
	var lad := Sawmill.node(r, "Leiter", Vector3(0, 0, foot_z), Vector3(-lean, 0, 0))
	for sx in [-0.13, 0.13]:
		Sawmill.box(lad, Vector3(0.035, lad_len, 0.035), Vector3(sx, lad_len * 0.5, 0), M.call(WOOD))
	for i in 7:
		Sawmill.box(lad, Vector3(0.26, 0.025, 0.03), Vector3(0, 0.14 + i * 0.16, 0), M.call(WOOD))
	var lz := foot_z
	# Spitzdach auf den Eckpfosten
	var ry := PLAT_Y + 1.0   # hoch genug, dass die Wachen aufrecht darunter stehen
	Sawmill.box(r, Vector3(span + 0.12, 0.05, span + 0.12), Vector3(0, ry - 0.02, 0), M.call(DARKWOOD))
	Sawmill.cyl(r, 0.0, 0.68, 0.48, Vector3(0, ry + 0.24, 0), M.call(ROOF), Vector3.ZERO, 4).rotation.y = PI / 4
	# Fahnenmast + Fahne (Name "Fahne", eigenes Material für die Besitzerfarbe)
	Sawmill.cyl(r, 0.016, 0.02, 0.5, Vector3(0, ry + 0.7, 0), M.call(DARKWOOD), Vector3.ZERO, 6)
	var fl := MeshInstance3D.new()
	var fm := BoxMesh.new(); fm.size = Vector3(0.34, 0.2, 0.015)
	fl.mesh = fm
	var fmat := StandardMaterial3D.new(); fmat.albedo_color = Color(0.2, 0.35, 0.8)
	fl.material_override = fmat
	fl.name = "Fahne"
	fl.position = Vector3(0.18, ry + 0.84, 0) * IN
	fl.scale = Vector3.ONE * IN
	root.add_child(fl)
	# Horn an der Brüstung, Schild am Pfosten, Speer an der Leiter, Fass unten
	Sawmill.cyl(r, 0.012, 0.04, 0.16, Vector3(e + 0.03, PLAT_Y + 0.25, 0.2), M.call(Color(0.85, 0.78, 0.6)), Vector3(0, 0, PI / 2.4), 8)
	var sh := Sawmill.cyl(r, 0.13, 0.13, 0.025, Vector3(-LEG - 0.06, 0.62, 0.0), M.call(Color(0.55, 0.36, 0.2)), Vector3(0, 0, PI / 2), 12)
	Sawmill.cyl(sh, 0.04, 0.04, 0.04, Vector3(0, 0.02, 0), M.call(IRON, 0.4, 0.7), Vector3.ZERO, 8)
	var sp := Sawmill.cyl(r, 0.01, 0.01, 0.95, Vector3(-LEG - 0.07, 0.48, 0.24), M.call(WOOD), Vector3(0, 0, -0.1), 5)   # Speer seitlich beim Schild, nicht neben der Leiter
	Sawmill.cyl(sp, 0.0, 0.025, 0.08, Vector3(0, 0.51, 0), M.call(IRON, 0.4, 0.7), Vector3.ZERO, 5)
	Sawmill.cyl(r, 0.11, 0.1, 0.26, Vector3(0.62, 0.13, -0.3), M.call(WOOD), Vector3.ZERO, 10)
	return root
