class_name Figure
# Detailgetreue Siedler-Figur (Stil A „Mittelalter-Bauer“).
# Baut aus dem alten Berufsmodell (w_*.glb) einen neuen Körper mit gleichem Skelett:
# worker / Node3 (Oberkörper) / Node (Kopf) / arm_l / arm_r (+ Werkzeug) / leg_l / leg_r.
# Farben, Haare, Hüte, Bärte, Schürzen und Werkzeuge werden aus dem alten Modell übernommen.

const HIP := 0.42
const SH_Y := 0.86
const TW := 0.17
const HEAD_R := 0.13

static func _col(mi: MeshInstance3D, fallback: Color) -> Color:
	if mi == null:
		return fallback
	var mat: Material = mi.material_override
	if mat == null and mi.mesh and mi.mesh.get_surface_count() > 0:
		mat = mi.mesh.surface_get_material(0)
	if mat == null:
		mat = mi.get_active_material(0)
	return mat.albedo_color if mat is BaseMaterial3D else fallback

static func _mat(c: Color, rough := 0.85) -> StandardMaterial3D:
	var s := StandardMaterial3D.new()
	s.albedo_color = c
	s.roughness = rough
	return s

static func _part(p: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = mat
	mi.rotation_degrees = rot
	mi.scale = sc
	p.add_child(mi)
	return mi

static func _cap(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new(); c.radius = r; c.height = maxf(h, r * 2.0); c.radial_segments = 12; c.rings = 4; return c
static func _cyl(t: float, b: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = t; c.bottom_radius = b; c.height = h; c.radial_segments = 14; c.rings = 1; return c
static func _sph(r: float) -> SphereMesh:
	var s := SphereMesh.new(); s.radius = r; s.height = r * 2.0; s.radial_segments = 14; s.rings = 8; return s
static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new(); b.size = Vector3(x, y, z); return b

static func _node(p: Node3D, n: String, pos: Vector3) -> Node3D:
	var x := Node3D.new(); x.name = n; x.position = pos; p.add_child(x); return x

static func _meshes(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is MeshInstance3D:
			out.append(c)
	return out

const SHIRTS := [Color("7a5a3a"), Color("8a3b2e"), Color("3e5a7a"), Color("4f6b3a"), Color("a08a5a"), Color("6a4a6a"), Color("b0a48a"), Color("5a6e6e")]
const PANTS := [Color("5b4632"), Color("3f3a33"), Color("4a5260"), Color("6b5a3e"), Color("3a4a3a")]
const HAIR := [Color("3a2818"), Color("6b4423"), Color("a8763e"), Color("2a2420"), Color("8a8580"), Color("b5562a")]

static func dress(root: Node3D, look := -1) -> void:
	var old: Node3D = root.find_child("worker", true, false)
	if old == null or old.has_meta("figur"):
		return
	for c in root.find_children("*", "", true, false):
		c.owner = null   # Teile werden umgehängt – Besitzer der Szene lösen, sonst Warnungen
	# Oberkörper = der Knoten, an dem die Arme hängen (beim Träger heißt er anders als sonst)
	var o_arm: Node3D = old.find_child("arm_r", true, false)
	var o_up: Node3D = o_arm.get_parent() if o_arm else null
	var o_head: Node3D = o_up.get_node_or_null("Node") if o_up else null
	var o_leg: Node3D = old.get_node_or_null("leg_l")
	if o_up == null or o_head == null or o_leg == null:
		return
	var up_m := _meshes(o_up)
	var head_m := _meshes(o_head)
	var leg_m := _meshes(o_leg)
	var arm_m := _meshes(o_arm) if o_arm else []
	var shirt := _col(up_m[0] if up_m.size() > 0 else null, Color("7a5a3a"))
	var skin := Color("e0b08c")
	var skin_mi: MeshInstance3D = null
	for mi in head_m:   # größte runde Form am Kopf = Gesicht
		if mi.position.length() < 0.02 and (skin_mi == null or mi.mesh.get_aabb().size.x > skin_mi.mesh.get_aabb().size.x):
			skin_mi = mi
	skin = _col(skin_mi, skin)
	var pants := _col(leg_m[0] if leg_m.size() > 0 else null, Color("5b4632"))
	var boots := _col(leg_m[1] if leg_m.size() > 1 else null, Color("3b2716"))
	var sleeve := _col(arm_m[0] if arm_m.size() > 0 else null, shirt)
	var fore := _col(arm_m[1] if arm_m.size() > 1 else null, sleeve)
	var rng := RandomNumberGenerator.new()
	if look >= 0:   # jeder Siedler sieht etwas anders aus: Hemd-, Hosenfarbe, Bart
		rng.seed = look
		var sc: Color = SHIRTS[rng.randi() % SHIRTS.size()]
		shirt = shirt.lerp(sc, 0.55)
		sleeve = sleeve.lerp(sc, 0.55)
		fore = fore.lerp(sc, 0.4)
		pants = pants.lerp(PANTS[rng.randi() % PANTS.size()], 0.45)

	var w := Node3D.new()
	w.name = "worker"
	w.set_meta("figur", true)
	w.scale = old.scale
	root.add_child(w)
	var SK := _mat(skin, 0.6)
	var SH := _mat(shirt)
	var SL := _mat(sleeve)
	var FO := _mat(fore)
	var PA := _mat(pants)
	var BE := _mat(Color("5a3a1e"))
	var up := _node(w, "Node3", Vector3.ZERO)
	var tl := SH_Y - HIP + 0.08
	_part(up, _cyl(TW * 0.92, TW * 1.12, tl), Vector3(0, HIP + tl / 2 - 0.04, 0), SH)
	_part(up, _cyl(TW * 1.16, TW * 1.2, 0.12), Vector3(0, HIP - 0.02, 0), SH)
	_part(up, _cyl(TW * 1.02, TW * 1.02, 0.04), Vector3(0, HIP + 0.1, 0), BE)
	_part(up, _box(0.05, 0.045, 0.02), Vector3(0, HIP + 0.1, TW * 1.02), _mat(Color("c9a64a"), 0.4))
	_part(up, _cyl(0.06, 0.09, 0.05), Vector3(0, SH_Y + 0.02, 0), SH)
	_part(up, _cyl(0.04, 0.045, 0.06), Vector3(0, SH_Y + 0.05, 0), SK)
	# Zubehör am Oberkörper (Schürzen, Taschen, Gurte) aus dem alten Modell übernehmen
	for i in up_m.size():
		if i >= 3:
			up_m[i].reparent(up, false)
	# weitere Ausrüstung am Rücken (z. B. Kiepe des Trägers) mitnehmen
	for ch in o_up.get_children():
		if ch is Node3D and not ch is MeshInstance3D and not ch.name in ["Node", "arm_l", "arm_r"]:
			ch.name = "Ruecken_" + ch.name
			ch.reparent(up, false)
	# Kopf: der alte Kopf mit Gesicht, Haaren, Hut und Bart wird übernommen
	o_head.reparent(up, false)
	o_head.position = Vector3(0, SH_Y + 0.08 + HEAD_R, 0)
	if look >= 0 and rng.randf() < 0.4:   # Vollbart oder Schnauzer
		var hm := _mat(HAIR[rng.randi() % HAIR.size()])
		if rng.randf() < 0.6:
			_part(o_head, _sph(HEAD_R * 0.62), Vector3(0, -HEAD_R * 0.55, HEAD_R * 0.5), hm, Vector3.ZERO, Vector3(1.1, 0.8, 0.7))
		else:
			_part(o_head, _sph(HEAD_R * 0.3), Vector3(0, -HEAD_R * 0.18, HEAD_R * 0.92), hm, Vector3.ZERO, Vector3(1.8, 0.45, 0.6))
	# Arme: Schultergelenk, Oberarm (Ärmel), Unterarm, Ärmelbund, Hand mit Daumen
	var al := (SH_Y - HIP) * 0.95
	for side in [-1, 1]:
		var a := _node(up, "arm_l" if side < 0 else "arm_r", Vector3(side * (TW + 0.04), SH_Y - 0.03, 0))
		_part(a, _sph(0.055), Vector3.ZERO, SL)
		_part(a, _cap(0.048, al * 0.55), Vector3(0, -al * 0.25, 0), SL)
		_part(a, _cap(0.038, al * 0.5), Vector3(0, -al * 0.68, 0), FO)
		_part(a, _sph(0.042), Vector3(0, -al - 0.01, 0.005), SK, Vector3.ZERO, Vector3(0.85, 1.15, 0.7))
		_part(a, _sph(0.016), Vector3(-side * 0.025, -al + 0.01, 0.03), SK)
		var oa: Node3D = o_up.get_node_or_null("arm_l" if side < 0 else "arm_r")
		if oa:
			for ch in oa.get_children():
				if ch is Node3D and not ch is MeshInstance3D:   # Werkzeug in die Hand
					ch.reparent(a, false)
					ch.position = Vector3(0, -al, 0)
	# Beine: Hüftgelenk, Hose, Kniewickel, Unterschenkel, Stiefel mit Spitze
	for side in [-1, 1]:
		var l := _node(w, "leg_l" if side < 0 else "leg_r", Vector3(side * TW * 0.5, HIP - 0.04, 0))
		var ll := HIP - 0.04
		_part(l, _cap(0.06, ll * 0.62), Vector3(0, -ll * 0.28, 0), PA)
		# Kniegelenk: Unterschenkel und Stiefel hängen daran (zum Sitzen beugen)
		var kn := _node(l, "knee", Vector3(0, -ll * 0.5, 0))
		_part(kn, _cap(0.05, ll * 0.55), Vector3(0, -ll * 0.18, 0), _mat(pants.darkened(0.15)))
		_part(kn, _cyl(0.054, 0.054, 0.05), Vector3(0, -ll * 0.05, 0), _mat(Color("c8b89a")))
		_part(kn, _cap(0.055, 0.17), Vector3(0, -ll * 0.5 + 0.04, 0.03), _mat(boots), Vector3(90, 0, 0))
	old.get_parent().remove_child(old)
	old.free()
	w.name = "worker"
	bake(root)

# ---------- Teile je Gelenk verschmelzen (FPS, Kingman 04.12.) ----------
# Eine Figur hat ~40 Einzelteile, jedes ein eigener Zeichenaufruf (+ Schatten). Bewegt werden nur die Gelenke
# (Oberkörper, Kopf, Arme, Beine, Knie) – die Teile darauf sitzen fest. Je Gelenk werden die festen Teile zu einem
# Stück verschmolzen (Farbe in die Eckpunkte, ein gemeinsames Material). Die Einzelteile bleiben unsichtbar erhalten;
# Werkzeuge, Lasten, Rangabzeichen usw. sind eigene Knoten und bleiben einzeln. unbake() stellt alles wieder her.
const MERGED := "_verschmolzen"
static var _bmats := {}

static func bake(root: Node3D) -> void:
	var w: Node3D = root.find_child("worker", true, false)
	if w == null:
		return
	unbake(root)
	var groups: Array = [w]
	for g in w.find_children("*", "Node3D", true, false):
		if not g is MeshInstance3D and g.visible:
			groups.append(g)
	for g in groups:
		var parts: Array = []
		for c in g.get_children():
			if c is MeshInstance3D and _bakeable(c):
				parts.append(c)
		if parts.size() < 2:
			continue
		var by := {}
		for mi in parts:
			var m: StandardMaterial3D = mi.get_active_material(0) if mi.get_active_material(0) is StandardMaterial3D else null
			var key := "%.2f|%.2f|%d" % [m.roughness if m else 0.85, m.metallic if m else 0.0, m.cull_mode if m else 0]
			if not by.has(key):
				by[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
			var gr: Dictionary = by[key]
			var xf: Transform3D = mi.transform
			var nb: Basis = xf.basis.inverse().transposed()
			var flip: bool = xf.basis.determinant() < 0.0
			var col: Color = m.albedo_color if m else Color.WHITE
			for si in mi.mesh.get_surface_count():
				var a: Array = mi.mesh.surface_get_arrays(si)
				var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var ns = a[Mesh.ARRAY_NORMAL]
				var idx = a[Mesh.ARRAY_INDEX]
				var base: int = gr.v.size()
				for k in vs.size():
					gr.v.append(xf * vs[k])
					gr.n.append((nb * ns[k]).normalized() if ns != null and ns.size() == vs.size() else Vector3.UP)
					gr.c.append(col)
				var cnt: int = idx.size() if idx != null and idx.size() > 0 else vs.size()
				for k in range(0, cnt, 3):
					var i0: int = idx[k] if idx != null and idx.size() > 0 else k
					var i1: int = idx[k + 1] if idx != null and idx.size() > 0 else k + 1
					var i2: int = idx[k + 2] if idx != null and idx.size() > 0 else k + 2
					if flip:
						gr.i.append_array([base + i0, base + i2, base + i1])
					else:
						gr.i.append_array([base + i0, base + i1, base + i2])
		var am := ArrayMesh.new()
		for key in by:
			var gr: Dictionary = by[key]
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = gr.v
			arr[Mesh.ARRAY_NORMAL] = gr.n
			arr[Mesh.ARRAY_COLOR] = gr.c
			arr[Mesh.ARRAY_INDEX] = gr.i
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			am.surface_set_material(am.get_surface_count() - 1, _bmat(key))
		var out := MeshInstance3D.new()
		out.name = MERGED
		out.mesh = am
		g.add_child(out)
		for mi in parts:
			mi.visible = false
			mi.set_meta("verschmolzen", true)

static func unbake(root: Node3D) -> void:
	for m in root.find_children(MERGED, "MeshInstance3D", true, false):
		m.get_parent().remove_child(m)
		m.free()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("verschmolzen"):
			mi.visible = true
			mi.remove_meta("verschmolzen")

static func _bakeable(mi: MeshInstance3D) -> bool:
	if mi.mesh == null or not mi.visible or mi.get_script() != null or mi.transparency > 0.0 or mi.material_overlay != null:
		return false
	if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_blend_shape_count() > 0:
		return false
	for i in mi.mesh.get_surface_count():
		if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			return false
		var m = mi.get_active_material(i)
		if m != null and not (m is StandardMaterial3D):
			return false
		if m is StandardMaterial3D and (m.albedo_texture != null or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.emission_enabled or m.vertex_color_use_as_albedo or m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED):
			return false
	if mi.mesh.get_surface_count() > 1:
		var m0 = mi.get_active_material(0)
		for i in range(1, mi.mesh.get_surface_count()):
			if mi.get_active_material(i) != m0:
				return false   # mehrere Farben in einem Teil – einzeln lassen
	return true

static func _bmat(key: String) -> StandardMaterial3D:
	if _bmats.has(key):
		return _bmats[key]
	var p := key.split("|")
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = float(p[0])
	m.metallic = float(p[1])
	m.cull_mode = int(p[2])
	_bmats[key] = m
	return m

# Imker: heller Schutzanzug mit Handschuhen und Stiefeln, Hut mit breiter Krempe und Schleier
static func beekeeper(root: Node3D, head: Node3D) -> void:
	if root == null or root.has_meta("imker"):
		return
	root.set_meta("imker", true)
	unbake(root)   # Einzelteile zurück, damit der Anzug alle Teile umfärben kann – am Ende wieder verschmelzen
	var suit := _mat(Color(0.93, 0.9, 0.82), 0.95)
	var boot := _mat(Color(0.85, 0.82, 0.74), 0.9)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if head and head.is_ancestor_of(mi):
			continue
		var y: float = (mi.global_transform.origin - root.global_transform.origin).y / maxf(0.001, root.scale.y)
		mi.material_override = boot if y < 0.12 else suit
	if head == null:
		return
	var bx := AABB()
	var first := true
	var inv := head.global_transform.affine_inverse()
	for mi in head.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = inv * mi.global_transform * mi.get_aabb()
		bx = a if first else bx.merge(a)
		first = false
		if mi.name.to_lower().contains("hut") or mi.name.to_lower().contains("hat"):
			mi.visible = false
	var c := bx.get_center() if not first else Vector3(0, HEAD_R, 0)
	var top := (bx.end.y if not first else HEAD_R * 2.0)
	var hat := Node3D.new()
	hat.name = "Imkerhut"
	head.add_child(hat)
	var straw := _mat(Color(0.9, 0.84, 0.62), 0.9)
	_part(hat, _cyl(HEAD_R * 2.0, HEAD_R * 2.0, 0.02), Vector3(c.x, top - 0.03, c.z), straw)          # Krempe
	_part(hat, _cyl(HEAD_R * 0.95, HEAD_R * 1.1, 0.1), Vector3(c.x, top + 0.02, c.z), straw)         # Kopf
	var veil := StandardMaterial3D.new()
	veil.albedo_color = Color(0.95, 0.95, 0.95, 0.35)
	veil.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	veil.cull_mode = BaseMaterial3D.CULL_DISABLED
	var vm := _cyl(HEAD_R * 1.9, HEAD_R * 1.25, (top - 0.04) - (bx.position.y - 0.05))
	vm.cap_top = false
	vm.cap_bottom = false
	_part(hat, vm, Vector3(c.x, ((top - 0.04) + (bx.position.y - 0.05)) * 0.5, c.z), veil)         # Schleier
	bake(root)
