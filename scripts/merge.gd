class_name Merge
extends Node
# Gebäude zusammenfassen (Kingman, 03.12.): Ein fertiges Gebäude besteht aus 100–350 Einzelteilen, jedes wurde
# einzeln gezeichnet (+ einmal für den Schatten) → bei ~20 Gebäuden über 16.000 Zeichenaufrufe je Bild.
# Hier werden alle festen Teile eines fertigen Gebäudes zu wenigen Stücken verschmolzen (eins je Materialart).
#
# Sicher, weil nichts geraten wird:
#  1. Beobachten: nach dem Bau OBS Sekunden zuschauen – was sich bewegt, ein-/ausgeblendet oder umgefärbt wird, bleibt einzeln.
#     Werkstatt-Teile, die das Spiel ansteuert (Werkzeuge, Stapel, Eimer …), bleiben ohnehin einzeln.
#  2. Verschmelzen: die festen Teile werden unsichtbar geschaltet (Ebene 0, bleiben aber da – Gras, Abholplatz usw.
#     lesen weiter ihre Maße), ein MultiMesh mit den verschmolzenen Flächen kommt dazu (zählt nicht als MeshInstance3D).
#  3. Wachen: reihum wird jedes Gebäude geprüft; bewegt sich doch ein verschmolzenes Teil, wird sofort zurückgeschaltet,
#     das Teil gilt künftig als beweglich und das Gebäude wird ohne es neu verschmolzen.
# Kleinkram (unter SMALL m) wirft dabei keinen Schatten mehr – sieht man nicht, spart aber viel.

const OBS := 6.0          # Sekunden Beobachtung vor dem Verschmelzen
const SMALL := 0.3        # Teile kleiner als das (größte Kante, in m) werfen keinen Schatten
const MAX_TRIES := 5      # so oft darf ein Gebäude neu verschmolzen werden, danach bleibt es einzeln
const SNAP := 4096.0      # Raster für Eckpunkte (≈ 0,25 mm)
const INFLATE := 0.003    # Aufblähen je Teil (0,3 %)
const KEEP_NAMES := ["Welle", "Seil", "Eimer", "Stapel", "Fahne", "Futter", "LagerVoll", "Werkstatt_dyn"]

var economy
var extra_roots: Array = []   # Gebäude außerhalb der Wirtschaftsliste (Haupthaus)
var _st := {}                 # Knoten-ID → Zustand
var _rr := 0                  # Reihum-Zeiger
var _scan_t := 0.0
static var _mats := {}
var enabled := true
var small_lim := SMALL   # für Tests änderbar

func _process(dt: float) -> void:
	if economy == null:
		return
	_scan_t -= dt
	if _scan_t <= 0.0:
		_scan_t = 1.0
		_scan()
	# Beobachtung abschließen
	for id in _st.keys():
		var s: Dictionary = _st[id]
		if not is_instance_valid(s.root):
			_st.erase(id)
			continue
		if s.state == "obs":
			s.t -= dt
			if s.t <= 0.0:
				_finish_obs(s)
	# reihum ein verschmolzenes Gebäude prüfen
	var ids: Array = _st.keys()
	if ids.is_empty():
		return
	_rr = (_rr + 1) % ids.size()
	var s2: Dictionary = _st[ids[_rr]]
	if s2.state == "baked":
		var ch := _changed(s2)
		if not ch.is_empty():
			_unbake(s2)
			for n in ch:
				s2.dyn[n.get_instance_id()] = true
			s2.tries += 1
			if s2.tries > MAX_TRIES:
				s2.state = "off"
			else:
				_start_obs(s2)

func _scan() -> void:
	var roots: Array = []
	for b in economy.buildings:
		var n = b.get("node")
		if n == null or not is_instance_valid(n) or not n.is_inside_tree():
			continue
		var id: int = n.get_instance_id()
		if b.get("removed", false) or float(b.get("build", 1.0)) < 1.0:
			if _st.has(id):
				_unbake(_st[id])
				_st.erase(id)
			continue
		roots.append([n, b])
	for r in extra_roots:
		if is_instance_valid(r) and r.is_inside_tree():
			roots.append([r, {}])
	if not enabled:
		for id in _st.keys():
			_unbake(_st[id])
		_st.clear()
		return
	for e in roots:
		var id: int = e[0].get_instance_id()
		if not _st.has(id):
			var s := {"root": e[0], "b": e[1], "state": "obs", "t": OBS, "dyn": {}, "tries": 0, "mmi": null, "hid": [], "track": {}}
			_st[id] = s
			_start_obs(s)

# ---------- Beobachten ----------
func _start_obs(s: Dictionary) -> void:
	s.state = "obs"
	s.t = OBS
	s.track = _snapshot(s, _candidates(s))

func _finish_obs(s: Dictionary) -> void:
	var ch := _changed(s)
	for n in ch:
		s.dyn[n.get_instance_id()] = true
	var c := _candidates(s)
	if c.size() < 4:
		s.state = "off"
		return
	_bake(s, c)
	s.track = _snapshot(s, c)
	s.state = "baked"

# feste Teile, die verschmolzen werden dürfen
func _candidates(s: Dictionary) -> Array:
	var root: Node3D = s.root
	var keep: Array = _keep_nodes(s)
	var out: Array = []
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if not _mergeable(mi, root):
			continue
		var skip := false
		var p = mi
		while p != null and p != root:
			if s.dyn.has(p.get_instance_id()) or p in keep or String(p.name) in KEEP_NAMES or (p != mi and p.get_script() != null):
				skip = true
				break
			p = p.get_parent()
		if not skip:
			out.append(mi)
	return out

func _mergeable(mi: MeshInstance3D, root: Node3D) -> bool:
	if mi.mesh == null or mi.get_script() != null or mi.top_level or not mi.visible:
		return false
	if mi.transparency > 0.0 or mi.material_overlay != null or mi.visibility_range_end > 0.0:
		return false
	if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or mi.skin != null or mi.layers == 0:
		return false
	if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_blend_shape_count() > 0:
		return false
	for i in mi.mesh.get_surface_count():
		if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
			return false
		if _kind(mi.get_active_material(i)) == "":
			return false
	# unsichtbar geschaltete Eltern → nicht anfassen
	var p = mi.get_parent()
	while p != null and p != root:
		if p is Node3D and (not p.visible or p.top_level):
			return false
		p = p.get_parent()
	return true

# Knoten, die das Spiel ansteuert (Werkstatt-Teile in P, Verweise im Gebäude-Eintrag) – samt allem darunter
func _keep_nodes(s: Dictionary) -> Array:
	var out: Array = []
	var b: Dictionary = s.b
	if b.has("ws") and b.ws is Dictionary and b.ws.has("P"):
		_collect(b.ws.P, out, 0, s.root, b.ws.get("root"))
	for k in b:
		if k in ["node", "ws"] or String(k).begins_with("site"):
			continue   # Baustellen-Listen verweisen auf alle Teile (nur für den Bau)
		_collect(b[k], out, 0, s.root, null)
	return out

func _collect(v, out: Array, depth: int, root: Node, skip) -> void:
	if depth > 3:
		return
	if typeof(v) == TYPE_OBJECT:
		if not is_instance_valid(v) or not (v is Node):
			return
		if v != root and v != skip and root.is_ancestor_of(v):
			out.append(v)
	elif v is Dictionary:
		for k in v:
			if String(k) == "root":
				continue
			_collect(v[k], out, depth + 1, root, skip)
	elif v is Array:
		for x in v:
			_collect(x, out, depth + 1, root, skip)

# Zustand aller Teile und ihrer Eltern bis zum Gebäude merken
func _snapshot(s: Dictionary, cand: Array) -> Dictionary:
	var tr := {}
	var root: Node3D = s.root
	for mi in cand:
		var p = mi
		while p != null and p != root:
			var id: int = p.get_instance_id()
			if tr.has(id):
				break
			if p is Node3D:
				var e := [p, p.transform, p.visible]
				if p is MeshInstance3D:
					e.append_array([p.mesh, p.material_override, p.material_overlay, p.transparency, p.get_surface_override_material(0) if p.mesh and p.mesh.get_surface_count() > 0 else null])
				tr[id] = e
			p = p.get_parent()
	return tr

# Teile, die sich seit dem Merken verändert haben (oder verschwunden sind)
func _changed(s: Dictionary) -> Array:
	var out: Array = []
	for id in s.track:
		var e: Array = s.track[id]
		var n = e[0]
		if not is_instance_valid(n) or not n.is_inside_tree():
			out.append(s.root)   # Teil verschwunden → alles neu
			return out
		if not n.transform.is_equal_approx(e[1]) or n.visible != e[2]:
			out.append(n)
			continue
		if e.size() > 3:
			var mi: MeshInstance3D = n
			var so = mi.get_surface_override_material(0) if mi.mesh and mi.mesh.get_surface_count() > 0 else null
			if mi.mesh != e[3] or mi.material_override != e[4] or mi.material_overlay != e[5] or mi.transparency != e[6] or so != e[7]:
				out.append(n)
	return out

# ---------- Verschmelzen ----------
# Materialart: "S|…" = einfaches Material (Farbe wandert in die Eckpunkte, alle teilen ein Material),
# "M|id" = besonderes Material (bleibt, nur gleiche Materialien werden zusammengelegt), "" = nicht verschmelzbar
func _kind(m) -> String:
	if m == null:
		return "S|0.90|0.00|0|0|0"
	if not (m is StandardMaterial3D or m is ORMMaterial3D):
		return ""
	var bm: BaseMaterial3D = m
	if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or bm.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
		return ""
	if bm.no_depth_test or bm.grow or bm.use_point_size or bm.uv1_triplanar or bm.uv2_triplanar or bm.heightmap_enabled:
		return ""
	if bm.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL:
		return ""
	var simple: bool = m is StandardMaterial3D and bm.albedo_texture == null and not bm.normal_enabled and not bm.emission_enabled \
		and not bm.rim_enabled and not bm.clearcoat_enabled and not bm.anisotropy_enabled and not bm.ao_enabled \
		and not bm.subsurf_scatter_enabled and not bm.backlight_enabled and not bm.refraction_enabled and not bm.detail_enabled \
		and bm.roughness_texture == null and bm.metallic_texture == null and bm.uv1_scale == Vector3.ONE and bm.uv1_offset == Vector3.ZERO
	if simple:
		return "S|%.2f|%.2f|%d|%d|%d" % [bm.roughness, bm.metallic, bm.cull_mode, bm.diffuse_mode, bm.specular_mode]
	if bm.normal_enabled:
		return ""   # Tangenten wären nötig – lieber einzeln lassen
	return "M|%d" % m.get_instance_id()

func _shared_mat(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var p := key.split("|")
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = float(p[1])
	m.metallic = float(p[2])
	m.cull_mode = int(p[3])
	m.diffuse_mode = int(p[4])
	m.specular_mode = int(p[5])
	_mats[key] = m
	return m

func _bake(s: Dictionary, cand: Array) -> void:
	var root: Node3D = s.root
	var groups := {}   # Schlüssel → {mat, v, n, c, uv, i, shadow}
	for mi in cand:
		var xf: Transform3D = _rel(mi, root)
		# jedes Teil minimal um seine eigene Mitte aufblähen (INFLATE): bündig gebaute Flächen verschiedener Teile
		# (Wandkrone + Balken auf gleicher Höhe) liegen sonst exakt aufeinander und flimmern im gemeinsamen Stück.
		# Hohe Teile wachsen dabei weiter als flache → die Wand bleibt vorn wie vorher (Kingman, 03.12.)
		var la: AABB = mi.get_aabb()
		var lc: Vector3 = la.get_center()
		xf = xf * Transform3D(Basis().scaled(Vector3.ONE * (1.0 + INFLATE)), lc - lc * (1.0 + INFLATE))
		var wa: AABB = mi.global_transform * mi.get_aabb()
		var small: bool = maxf(wa.size.x, maxf(wa.size.y, wa.size.z)) < small_lim
		var shadow: bool = mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and not small
		var nb: Basis = xf.basis.inverse().transposed()
		var flip: bool = xf.basis.determinant() < 0.0
		for si in mi.mesh.get_surface_count():
			var mat = mi.get_active_material(si)
			var kd := _kind(mat)
			var key := kd + ("|sh" if shadow else "|ns")
			if not groups.has(key):
				groups[key] = {"mat": _shared_mat(kd) if kd.begins_with("S") else mat, "v": PackedVector3Array(), "n": PackedVector3Array(),
					"c": PackedColorArray(), "uv": PackedVector2Array(), "i": PackedInt32Array(), "shadow": shadow, "simple": kd.begins_with("S")}
			var g: Dictionary = groups[key]
			var a: Array = mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ns = a[Mesh.ARRAY_NORMAL]
			var cs = a[Mesh.ARRAY_COLOR]
			var uvs = a[Mesh.ARRAY_TEX_UV]
			var idx = a[Mesh.ARRAY_INDEX]
			var base: int = g.v.size()
			var col := Color.WHITE
			var use_vc := false
			var vc_srgb := false
			if g.simple and mat != null:
				col = (mat as BaseMaterial3D).albedo_color
				use_vc = (mat as BaseMaterial3D).vertex_color_use_as_albedo and cs != null and cs.size() == vs.size()
				vc_srgb = (mat as BaseMaterial3D).vertex_color_is_srgb
			var col_lin := col.srgb_to_linear()
			for k in vs.size():
				# auf 1/4096 m ausrichten: gleich hoch gebaute Flächen verschiedener Teile (Wandkrone + Balken) sind dann
				# exakt gleich hoch → immer dasselbe Teil vorn, kein Flimmern beim Kameraschwenk (Kingman, 03.12.)
				g.v.append(((xf * vs[k]) * SNAP).round() / SNAP)
				if ns != null and ns.size() == vs.size():
					g.n.append((nb * ns[k]).normalized())
				else:
					g.n.append(Vector3.UP)
				if g.simple:
					if use_vc:
						var vc: Color = cs[k] if vc_srgb else cs[k].linear_to_srgb()
						var lin: Color = col_lin * vc.srgb_to_linear()
						g.c.append(lin.linear_to_srgb())
					else:
						g.c.append(col)
				else:
					g.c.append(cs[k] if cs != null and cs.size() == vs.size() else Color.WHITE)
				g.uv.append(uvs[k] if uvs != null and uvs.size() == vs.size() else Vector2.ZERO)
			if idx != null and idx.size() > 0:
				for k in range(0, idx.size(), 3):
					if flip:
						g.i.append_array([base + idx[k], base + idx[k + 2], base + idx[k + 1]])
					else:
						g.i.append_array([base + idx[k], base + idx[k + 1], base + idx[k + 2]])
			else:
				for k in range(0, vs.size(), 3):
					if flip:
						g.i.append_array([base + k, base + k + 2, base + k + 1])
					else:
						g.i.append_array([base + k, base + k + 1, base + k + 2])
	var mesh_sh := ArrayMesh.new()
	var mesh_ns := ArrayMesh.new()
	for key in groups:
		var g: Dictionary = groups[key]
		if g.i.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g.v
		arr[Mesh.ARRAY_NORMAL] = g.n
		arr[Mesh.ARRAY_COLOR] = g.c
		arr[Mesh.ARRAY_TEX_UV] = g.uv
		arr[Mesh.ARRAY_INDEX] = g.i
		var tgt: ArrayMesh = mesh_sh if g.shadow else mesh_ns
		tgt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		tgt.surface_set_material(tgt.get_surface_count() - 1, g.mat)
	var holders: Array = []
	for pair in [[mesh_sh, true], [mesh_ns, false]]:
		var am: ArrayMesh = pair[0]
		if am.get_surface_count() == 0:
			continue
		# MultiMesh mit einer Kopie: zählt nicht als MeshInstance3D – Gras, Abholplatz und Co. lesen weiter die Einzelteile
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = am
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Verschmolzen"
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if pair[1] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
		holders.append(mmi)
	s.mmi = holders
	s.hid = []
	for mi in cand:
		s.hid.append([mi, mi.layers, mi.cast_shadow])
		mi.layers = 0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Lage relativ zum Gebäude: Schritt für Schritt aus den lokalen Lagen (wie die Engine) statt über eine Umkehrmatrix –
# sonst entstehen Rundungsfehler, und aufeinanderliegende Flächen (Dach auf Mauerkrone) flimmern
func _rel(n: Node3D, root: Node3D) -> Transform3D:
	var chain: Array = []
	var p: Node = n
	while p != null and p != root:
		if p is Node3D:
			chain.push_front(p.transform)
		p = p.get_parent()
	var x := Transform3D.IDENTITY
	for t in chain:
		x = x * t
	return x

func _unbake(s: Dictionary) -> void:
	for e in s.get("hid", []):
		if is_instance_valid(e[0]):
			e[0].layers = e[1]
			e[0].cast_shadow = e[2]
	s.hid = []
	var h = s.get("mmi")
	if h is Array:
		for m in h:
			if is_instance_valid(m):
				m.queue_free()
	s.mmi = null
	if s.state == "baked":
		s.state = "obs"

# für Tests: wie viele Gebäude sind verschmolzen
func stats() -> Dictionary:
	var r := {"obs": 0, "baked": 0, "off": 0}
	for id in _st:
		r[_st[id].state] = int(r.get(_st[id].state, 0)) + 1
	return r
