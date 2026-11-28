class_name Guardhouse
# Wachstube als kleiner Militärposten (eigener Entwurf, aus Code gebaut):
# Bruchsteinsockel, wuchtiges Holz-Obergeschoss mit Schießscharten, Schieferdach,
# Palisade mit spitzen Pfählen, Wachturm mit Fahne, Speerständer, Schild und Fackeln.
# "Fahne" muss direktes Kind sein (military.gd färbt sie in der Besitzerfarbe).

const STONE := Color(0.55, 0.53, 0.5)
const STONE2 := Color(0.46, 0.44, 0.42)
const DARKWOOD := Color(0.32, 0.21, 0.13)
const WOOD := Color(0.5, 0.35, 0.2)
const STAKE := Color(0.55, 0.4, 0.24)
const SLATE := Color(0.27, 0.29, 0.33)
const PLASTER := Color(0.95, 0.9, 0.78)
const BEAM := Color(0.62, 0.2, 0.14)
const ROOF := Color(0.8, 0.32, 0.17)
const IRON := Color(0.35, 0.36, 0.38)

static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "Wachstube"
	var r := Node3D.new()   # innen größer, damit sie neben den anderen Gebäuden nicht mickrig wirkt
	r.name = "Bau"
	r.scale = Vector3.ONE * 1.6
	root.add_child(r)
	var M := Sawmill.mat
	# Hof aus gestampfter Erde
	Sawmill.cyl(r, 1.15, 1.18, 0.04, Vector3(0, 0.02, 0), M.call(Color(0.5, 0.42, 0.32)), Vector3.ZERO, 16)
	# Steinsockel aus versetzten Quadern
	for lay in 3:
		for i in 6:
			for side in [-1, 1]:
				var x := -0.7 + i * 0.28 + (0.14 if lay % 2 else 0.0)
				if x > 0.72: continue
				Sawmill.box(r, Vector3(0.27, 0.17, 0.12), Vector3(x, 0.09 + lay * 0.17, side * 0.56 - 0.15), M.call(STONE if (i + lay) % 3 else STONE2))
			Sawmill.box(r, Vector3(0.12, 0.17, 0.27), Vector3(-0.74 if i % 2 else 0.74, 0.09 + lay * 0.17, -0.15 - 0.45 + (i / 2) * 0.3 + (0.14 if lay % 2 else 0.0)), M.call(STONE2 if (i + lay) % 2 else STONE))
	Sawmill.box(r, Vector3(1.44, 0.5, 1.0), Vector3(0, 0.25, -0.15), M.call(STONE2))   # Kern
	# Obergeschoss im Fachwerk wie die Wohnhäuser: heller Putz, rote Balken
	Sawmill.box(r, Vector3(1.6, 0.62, 1.2), Vector3(0, 0.83, -0.15), M.call(PLASTER))
	for y in [0.53, 1.12]:
		Sawmill.box(r, Vector3(1.64, 0.06, 1.24), Vector3(0, y, -0.15), M.call(BEAM))
	for x in [-0.78, -0.26, 0.26, 0.78]:
		for z in [0.46, -0.76]:
			Sawmill.box(r, Vector3(0.06, 0.62, 0.04), Vector3(x, 0.83, z), M.call(BEAM))
	for z in [-0.6, -0.15, 0.3]:
		for sx in [-1, 1]:
			Sawmill.box(r, Vector3(0.04, 0.62, 0.06), Vector3(sx * 0.81, 0.83, z), M.call(BEAM))
	for d in [[-0.52, 1], [0.52, -1]]:   # Andreaskreuz-Streben vorn
		Sawmill.box(r, Vector3(0.05, 0.7, 0.03), Vector3(d[0], 0.83, 0.47), M.call(BEAM), Vector3(0, 0, d[1] * 0.72))
		Sawmill.box(r, Vector3(0.05, 0.7, 0.03), Vector3(d[0], 0.83, 0.47), M.call(BEAM), Vector3(0, 0, -d[1] * 0.72))
	# kleine Fenster mit Läden
	for x in [0.0]:
		Sawmill.box(r, Vector3(0.2, 0.22, 0.02), Vector3(x, 0.86, 0.475), M.call(Color(0.12, 0.16, 0.24)))
		for sx in [-1, 1]:
			Sawmill.box(r, Vector3(0.1, 0.24, 0.02), Vector3(x + sx * 0.16, 0.86, 0.48), M.call(Color(0.25, 0.4, 0.3)))
	# Tor mit Eisenbeschlägen
	Sawmill.box(r, Vector3(0.36, 0.5, 0.04), Vector3(0, 0.25, 0.49), M.call(DARKWOOD))
	for y in [0.12, 0.38]:
		Sawmill.box(r, Vector3(0.38, 0.03, 0.05), Vector3(0, y, 0.5), M.call(IRON, 0.5, 0.6))
	# rotes Ziegeldach mit Ziegelreihen
	for sz in [-1, 1]:
		var rf := Sawmill.box(r, Vector3(1.86, 0.06, 0.86), Vector3(0, 1.38, -0.15 + sz * 0.33), M.call(ROOF), Vector3(sz * deg_to_rad(42), 0, 0))
		for k in 5:
			Sawmill.box(rf, Vector3(1.86, 0.025, 0.03), Vector3(0, 0.04, -0.36 + k * 0.17), M.call(ROOF.darkened(0.18)))
	Sawmill.box(r, Vector3(1.9, 0.08, 0.09), Vector3(0, 1.66, -0.15), M.call(ROOF.darkened(0.25)))
	# Giebel in Putz (gestufte Bretter)
	for sx in [-1, 1]:
		for k in 4:
			var w := 0.95 - k * 0.26
			Sawmill.box(r, Vector3(0.03, 0.12, w), Vector3(sx * 0.79, 1.2 + k * 0.12, -0.15), M.call(PLASTER))
	# Wappenschild über dem Tor
	var sh := Sawmill.cyl(r, 0.13, 0.13, 0.03, Vector3(0, 0.66, 0.48), M.call(Color(0.62, 0.12, 0.1)), Vector3(PI / 2, 0, 0), 12)
	Sawmill.box(sh, Vector3(0.03, 0.035, 0.2), Vector3(0, 0.02, 0), M.call(Color(0.85, 0.75, 0.3), 0.4, 0.6))
	Sawmill.box(sh, Vector3(0.2, 0.035, 0.03), Vector3(0, 0.02, 0), M.call(Color(0.85, 0.75, 0.3), 0.4, 0.6))
	# niedrige Bruchsteinmauer rundum, vorn Tor mit zwei Pfosten
	var n := 26
	for i in n:
		var a := i * TAU / n
		var px := sin(a) * 1.08
		var pz := cos(a) * 1.08
		if pz > 0.62 and absf(px) < 0.42: continue
		var st := Sawmill.box(r, Vector3(0.28, 0.24 + (i % 2) * 0.04, 0.16), Vector3(px, 0.13, pz), M.call(STONE if i % 3 else STONE2))
		st.rotation.y = a
	for sx in [-0.46, 0.46]:
		Sawmill.box(r, Vector3(0.1, 0.62, 0.1), Vector3(sx, 0.31, 0.98), M.call(DARKWOOD))
	Sawmill.box(r, Vector3(1.02, 0.08, 0.1), Vector3(0, 0.62, 0.98), M.call(DARKWOOD))
	# Wachturm hinten links
	var tw := Vector3(-0.68, 0, -0.68)
	Sawmill.box(r, Vector3(0.5, 1.7, 0.5), tw + Vector3(0, 0.85, 0), M.call(STONE))        # Turmschaft aus Stein
	for k in 8:
		Sawmill.box(r, Vector3(0.52, 0.03, 0.52), tw + Vector3(0, 0.15 + k * 0.2, 0), M.call(STONE2))
	Sawmill.box(r, Vector3(0.6, 0.5, 0.6), tw + Vector3(0, 1.95, 0), M.call(PLASTER))     # Fachwerk-Wachstube oben
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		Sawmill.box(r, Vector3(0.06, 0.52, 0.06), tw + Vector3(c.x * 0.29, 1.95, c.y * 0.29), M.call(BEAM))
	for y in [1.71, 2.19]:
		Sawmill.box(r, Vector3(0.64, 0.05, 0.64), tw + Vector3(0, y, 0), M.call(BEAM))
	for sd in [Vector3(0, 1.98, 0.305), Vector3(0.305, 1.98, 0)]:   # Schießscharten
		Sawmill.box(r, Vector3(0.05 if sd.x == 0.0 else 0.02, 0.2, 0.02 if sd.x == 0.0 else 0.05), tw + sd, M.call(Color(0.06, 0.05, 0.05)))
	Sawmill.cyl(r, 0.0, 0.5, 0.5, tw + Vector3(0, 2.47, 0), M.call(ROOF), Vector3.ZERO, 4).rotation.y = PI / 4
	# Fahnenmast + Fahne (Name "Fahne", eigenes Material für die Besitzerfarbe)
	Sawmill.cyl(r, 0.018, 0.022, 0.75, tw + Vector3(0, 2.95, 0), M.call(DARKWOOD), Vector3.ZERO, 6)
	var fl := MeshInstance3D.new()
	var fm := BoxMesh.new(); fm.size = Vector3(0.42, 0.24, 0.015)
	fl.mesh = fm
	var fmat := StandardMaterial3D.new(); fmat.albedo_color = Color(0.2, 0.35, 0.8)
	fl.material_override = fmat
	fl.name = "Fahne"
	fl.position = (tw + Vector3(0.22, 3.17, 0)) * 1.6
	fl.scale = Vector3.ONE * 1.6
	root.add_child(fl)
	# Speerständer neben dem Tor
	var rk := Vector3(0.48, 0, 0.62)
	Sawmill.box(r, Vector3(0.36, 0.04, 0.05), rk + Vector3(0, 0.35, 0), M.call(DARKWOOD))
	for sx in [-0.16, 0.16]:
		Sawmill.box(r, Vector3(0.04, 0.4, 0.04), rk + Vector3(sx, 0.2, 0), M.call(DARKWOOD))
	for i in 4:
		var sp := Sawmill.cyl(r, 0.012, 0.012, 0.95, rk + Vector3(-0.12 + i * 0.08, 0.48, -0.04), M.call(WOOD), Vector3(-0.12, 0, 0), 5)
		Sawmill.cyl(sp, 0.0, 0.03, 0.09, Vector3(0, 0.52, 0), M.call(IRON, 0.4, 0.7), Vector3.ZERO, 5)
	# Rundschild an der Palisade + Fass
	var ls := Sawmill.cyl(r, 0.16, 0.16, 0.03, Vector3(-0.5, 0.38, 0.66), M.call(Color(0.55, 0.36, 0.2)), Vector3(PI / 2, 0, 0), 12)
	Sawmill.cyl(ls, 0.05, 0.05, 0.05, Vector3(0, 0.02, 0), M.call(IRON, 0.4, 0.7), Vector3.ZERO, 8)
	Sawmill.cyl(r, 0.14, 0.13, 0.32, Vector3(0.62, 0.16, -0.2), M.call(WOOD), Vector3.ZERO, 10)
	# Fackeln am Tor
	for sx in [-0.3, 0.3]:
		Sawmill.cyl(r, 0.02, 0.015, 0.3, Vector3(sx, 0.52, 0.5), M.call(DARKWOOD), Vector3.ZERO, 5)
		var fire := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 0.045; sm.height = 0.12
		fire.mesh = sm
		var em := StandardMaterial3D.new(); em.albedo_color = Color(1.0, 0.6, 0.15); em.emission_enabled = true; em.emission = Color(1.0, 0.5, 0.1); em.emission_energy_multiplier = 1.5
		fire.material_override = em
		fire.position = Vector3(sx, 0.71, 0.5)
		r.add_child(fire)
	return root
