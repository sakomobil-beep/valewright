extends Node3D
# Schmetterlinge über den Blumeninseln (Kingman, 02.12.): ein paar bunte Falter flattern dort, wo Blumen stehen –
# immer nur in Kameranähe, damit es nichts kostet.

const COUNT := 16
var terrain
var rig
var grass
var _b: Array = []   # {node, l, r, home, ph, sp, rad}
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _mesh: ArrayMesh

func _wing_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	# ein Flügel: oben groß, unten klein (liegt in der xz-Ebene, Gelenk bei x = 0)
	for tri in [[Vector3(0, 0, -0.01), Vector3(0.11, 0, -0.09), Vector3(0.12, 0, 0.02)], [Vector3(0, 0, -0.01), Vector3(0.12, 0, 0.02), Vector3(0, 0, 0.03)],
			[Vector3(0, 0, 0.02), Vector3(0.08, 0, 0.03), Vector3(0.06, 0, 0.1)], [Vector3(0, 0, 0.02), Vector3(0.06, 0, 0.1), Vector3(0, 0, 0.06)]]:
		for v in tri:
			st.add_vertex(v)
	return st.commit()

func _make() -> Dictionary:
	var n := Node3D.new()
	var col: Color = [Color("f2c230"), Color("ffffff"), Color("e8742c"), Color("7fb2f0"), Color("d9483b")][_rng.randi() % 5]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var wings: Array = []
	for side in [1.0, -1.0]:
		var w := MeshInstance3D.new()
		w.mesh = _mesh
		w.material_override = m
		w.scale = Vector3(side, 1, 1)
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(w)
		wings.append(w)
	add_child(n)
	return {"node": n, "l": wings[0], "r": wings[1], "home": Vector3.ZERO, "ph": _rng.randf() * TAU, "sp": _rng.randf_range(0.7, 1.3), "rad": _rng.randf_range(0.8, 2.2), "ok": false}

# sucht in Kameranähe eine Stelle in einer Blumeninsel
func _find_home(c: Vector2):
	for i in 12:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(4.0, 34.0)
		var x := c.x + cos(a) * d
		var z := c.y + sin(a) * d
		if grass._fnoise.get_noise_2d(x, z) > 0.34 and terrain.grass_ok(x, z):
			return Vector3(x, terrain.mesh_height(x, z), z)
	return null

func _process(dt: float) -> void:
	if terrain == null or rig == null or grass == null or grass._meshes.is_empty():
		return
	if _mesh == null:
		_mesh = _wing_mesh()
		_rng.randomize()
		for i in COUNT:
			_b.append(_make())
	_t += dt
	var c := Vector2(rig.target.x, rig.target.z)
	for b in _b:
		if not b.ok or Vector2(b.home.x, b.home.z).distance_to(c) > 44.0:
			var h = _find_home(c)
			b.ok = h != null
			b.node.visible = b.ok
			if b.ok:
				b.home = h
			continue
		var t: float = _t * b.sp + b.ph
		# Flatterbahn: unruhige Schleifen um die Blumen, auf und ab
		var p: Vector3 = b.home + Vector3(sin(t * 0.7) * b.rad + sin(t * 2.3) * 0.3, 0.45 + sin(t * 1.9) * 0.22 + sin(t * 5.1) * 0.06, cos(t * 0.53) * b.rad + cos(t * 2.9) * 0.3)
		var dir: Vector3 = p - b.node.position
		b.node.position = p
		if dir.length() > 0.0005:
			b.node.rotation.y = atan2(dir.x, dir.z)
		var flap: float = sin(_t * 22.0 * b.sp + b.ph) * 1.0 + 0.25
		b.l.rotation.z = flap
		b.r.rotation.z = -flap
