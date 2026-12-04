extends Node3D
class_name IntroVale
# 3D-Intro „Das Tal erwacht“ (Entwurf 04.12.2026) – läuft nach dem Odenforge-Amboss:
# Morgennebel über einem Odenwälder Tal, die Sonne geht hinter den Hügeln auf. Die Kamera gleitet den Fluss
# entlang auf ein kleines Fachwerkdorf zu. Dann werden die Buchstaben V-A-L-E-W-R-I-G-H-T wie Balken aus
# dem Boden aufgerichtet (Holz, Staubwolke), färben sich golden, die Kamera steigt auf und zeigt das ganze Tal.
# Alles hängt nur an der Zeit t → set_time(t) zeigt jeden Moment exakt (auch für Vorschaubilder).

const LENGTH := 7.0
const RAISE := 2.7          # erster Buchstabe wird aufgerichtet
const RAISE_STEP := 0.16    # Abstand zwischen den Buchstaben
var cam: Camera3D
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var letters: Array = []
var letter_mats: Array = []
var dust: Array = []
var _fired: Array = []
var sub: Label3D
var t := 0.0
var noise := FastNoiseLite.new()

const WORD := "VALEWRIGHT"
const LETTER_Z := 4.0       # Buchstaben stehen quer im Tal vor dem Dorf

func _mat(c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func river_x(z: float) -> float:
	return sin(z * 0.09) * 3.5 + 6.0

func height(x: float, z: float) -> float:
	var valley := absf(x) / 14.0
	var h := pow(valley, 1.7) * 6.0                    # Talhänge
	h += noise.get_noise_2d(x * 1.5, z * 1.5) * 1.2 * clampf(valley, 0.25, 1.0)
	var dr := absf(x - river_x(z))
	if dr < 3.0:
		h = lerpf(-0.6, h, smoothstep(0.8, 3.0, dr))    # Flussbett
	# ebener Platz für den Schriftzug
	var fz := maxf(LETTER_Z - 1.0 - z, z - LETTER_Z - 16.0)
	if fz < 3.0 and absf(x) < 13.0:
		h = lerpf(0.25, h, maxf(smoothstep(0.0, 3.0, fz), smoothstep(10.0, 13.0, absf(x))))
	return h

func _ready() -> void:
	noise.seed = 7
	noise.frequency = 0.035
	noise.fractal_octaves = 4

	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.25, 0.38, 0.62)
	sky_mat.sky_horizon_color = Color(0.95, 0.68, 0.45)
	sky_mat.ground_horizon_color = Color(0.55, 0.45, 0.38)
	sky_mat.ground_bottom_color = Color(0.2, 0.18, 0.15)
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.08
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.85
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.3
	env.fog_enabled = true
	env.fog_light_color = Color(0.92, 0.78, 0.62)
	env.fog_density = 0.008
	env.fog_sun_scatter = 0.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.72, 0.45)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)

	cam = Camera3D.new()
	cam.fov = 52.0
	cam.far = 260.0
	add_child(cam)

	_build_ground()
	_build_water()
	_build_trees()
	_build_village()
	_build_letters()
	sub = Label3D.new()
	sub.text = tr("INTRO_SUBTITLE")
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Times New Roman", "Liberation Serif", "DejaVu Serif", "serif"])
	font.font_weight = 700
	sub.font = font
	sub.font_size = 64
	sub.pixel_size = 0.011
	sub.modulate = Color(1.0, 0.93, 0.78, 0.0)
	sub.outline_size = 14
	sub.outline_modulate = Color(0.15, 0.08, 0.03, 0.0)
	sub.shaded = false
	sub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sub.position = Vector3(0, 0.45, LETTER_Z + 1.8)
	add_child(sub)
	set_time(0.0)

# ---------- Gelände: Tal mit Wiesen, Hängen und Flussbett (Vertexfarben) ----------
func _build_ground() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 130
	var x0 := -60.0
	var z0 := -95.0
	var sx := 120.0 / n
	var sz := 185.0 / n
	var grass := Color(0.36, 0.55, 0.22)
	var grass2 := Color(0.5, 0.6, 0.27)
	var forest := Color(0.2, 0.32, 0.14)
	var mud := Color(0.42, 0.35, 0.24)
	for iz in n:
		for ix in n:
			var quad := [Vector2(ix, iz), Vector2(ix + 1, iz), Vector2(ix + 1, iz + 1), Vector2(ix, iz), Vector2(ix + 1, iz + 1), Vector2(ix, iz + 1)]
			for q in quad:
				var x: float = x0 + q.x * sx
				var z: float = z0 + q.y * sz
				var h := height(x, z)
				var c := grass.lerp(grass2, clampf(noise.get_noise_2d(x * 3.0 + 50.0, z * 3.0) * 1.5 + 0.5, 0.0, 1.0))
				c = c.lerp(forest, smoothstep(3.5, 9.0, absf(x)))
				if absf(x - river_x(z)) < 2.2:
					c = mud
				st.set_color(c)
				st.add_vertex(Vector3(x, h, z))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := _mat(Color.WHITE, 0.95)
	m.vertex_color_use_as_albedo = true
	mi.material_override = m
	add_child(mi)

func _build_water() -> void:
	var w := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 190)
	w.mesh = pm
	var m := _mat(Color(0.32, 0.5, 0.62), 0.08, 0.3)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = 0.85
	w.material_override = m
	w.position = Vector3(0, -0.25, -2)
	add_child(w)

# ---------- Wald an den Hängen (Tannen als Kegel, ein MultiMesh) ----------
func _build_trees() -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.75
	cone.height = 2.6
	cone.radial_segments = 7
	cone.material = _mat(Color(0.16, 0.3, 0.14), 0.9)
	var pts: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 4200:
		var x := rng.randf_range(-58.0, 58.0)
		var z := rng.randf_range(-92.0, 85.0)
		if absf(x) < 4.5 + noise.get_noise_2d(z, 3.0) * 3.0:
			continue
		if absf(x - river_x(z)) < 3.5:
			continue
		if Vector2(x, z - 2.0).length() < 9.0:   # Dorfplatz frei
			continue
		if z > LETTER_Z - 2.0 and z < LETTER_Z + 19.0 and absf(x) < 13.0:   # Platz für den Schriftzug
			continue
		var dens := smoothstep(4.0, 10.0, absf(x)) * 0.85 + 0.12
		if rng.randf() > dens:
			continue
		pts.append(Vector3(x, height(x, z), z))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cone
	mm.instance_count = pts.size()
	for i in pts.size():
		var s := rng.randf_range(0.75, 1.45)
		var b := Basis().scaled(Vector3(s, s * rng.randf_range(0.9, 1.25), s))
		mm.set_instance_transform(i, Transform3D(b, pts[i] + Vector3(0, 1.2 * s, 0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)

# ---------- kleines Fachwerkdorf ----------
func _house(pos: Vector3, rot: float, w: float, d: float, hh: float) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = rot
	add_child(root)
	var plaster := _mat(Color(0.9, 0.85, 0.74), 0.95)
	var wood := _mat(Color(0.3, 0.17, 0.09), 0.85)
	var roof := _mat(Color(0.62, 0.24, 0.14), 0.8)
	var b := BoxMesh.new()
	b.size = Vector3(w, hh, d)
	var walls := MeshInstance3D.new()
	walls.mesh = b
	walls.material_override = plaster
	walls.position.y = hh * 0.5
	root.add_child(walls)
	for bx in [-w * 0.5, 0.0, w * 0.5]:   # Fachwerkbalken auf der Front
		var bm := BoxMesh.new()
		bm.size = Vector3(0.12, hh, 0.04)
		var bi := MeshInstance3D.new()
		bi.mesh = bm
		bi.material_override = wood
		bi.position = Vector3(bx, hh * 0.5, d * 0.5 + 0.02)
		root.add_child(bi)
	var hb := BoxMesh.new()
	hb.size = Vector3(w, 0.12, 0.04)
	var hbi := MeshInstance3D.new()
	hbi.mesh = hb
	hbi.material_override = wood
	hbi.position = Vector3(0, hh * 0.55, d * 0.5 + 0.02)
	root.add_child(hbi)
	var pm := PrismMesh.new()
	pm.size = Vector3(w + 0.4, hh * 0.85, d + 0.4)
	var r := MeshInstance3D.new()
	r.mesh = pm
	r.material_override = roof
	r.position.y = hh + hh * 0.42
	root.add_child(r)

func _build_village() -> void:
	var spots := [
		[Vector3(-3.5, 0, -1.0), 0.2, 2.2, 1.8, 1.6], [Vector3(2.0, 0, -3.5), -0.3, 2.6, 2.0, 1.8],
		[Vector3(-1.0, 0, -7.5), 0.05, 3.0, 2.2, 2.0], [Vector3(4.5, 0, -9.0), -0.6, 2.0, 1.7, 1.5],
		[Vector3(-5.5, 0, -6.0), 0.5, 2.0, 1.6, 1.4], [Vector3(0.5, 0, -13.0), 0.0, 2.4, 2.0, 2.4],
	]
	for s in spots:
		var p: Vector3 = s[0]
		p.y = height(p.x, p.z) - 0.05
		_house(p, s[1], s[2], s[3], s[4])
	# Kirchturm in der Mitte des Dorfs
	var tw := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(1.2, 4.0, 1.2)
	tw.mesh = tb
	tw.material_override = _mat(Color(0.86, 0.82, 0.72), 0.95)
	tw.position = Vector3(-2.2, height(-2.2, -11.0) + 2.0, -11.0)
	add_child(tw)
	var sp := MeshInstance3D.new()
	var sc := CylinderMesh.new()
	sc.top_radius = 0.0
	sc.bottom_radius = 0.95
	sc.height = 2.2
	sc.radial_segments = 4
	sp.mesh = sc
	sp.material_override = _mat(Color(0.25, 0.32, 0.36), 0.6, 0.4)
	sp.position = tw.position + Vector3(0, 3.1, 0)
	sp.rotation.y = PI * 0.25
	add_child(sp)

# ---------- Schriftzug: zehn Buchstaben aus Holz, die golden werden ----------
func _build_letters() -> void:
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Times New Roman", "Liberation Serif", "DejaVu Serif", "serif"])
	font.font_weight = 700
	var adv: Array = []
	var total := 0.0
	for i in WORD.length():   # Buchstabenbreiten aus der Schrift → gleichmäßige Abstände
		var w := font.get_string_size(WORD[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x * 0.04 + 0.12
		adv.append(w)
		total += w
	var cx := -total * 0.5
	for i in WORD.length():
		var tm := TextMesh.new()
		tm.text = WORD[i]
		tm.font = font
		tm.font_size = 64
		tm.pixel_size = 0.04
		tm.depth = 0.35
		tm.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		var m := _mat(Color(0.42, 0.25, 0.12), 0.75)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.7, 0.25)
		m.emission_energy_multiplier = 0.0
		tm.material = m
		var piv := Node3D.new()   # Drehpunkt an der Unterkante: der Buchstabe wird wie ein Balken aufgerichtet
		var x: float = cx + adv[i] * 0.5
		cx += adv[i]
		piv.position = Vector3(x, 0.22, LETTER_Z)
		add_child(piv)
		var mi := MeshInstance3D.new()
		mi.mesh = tm
		piv.add_child(mi)
		letters.append(piv)
		letter_mats.append(m)
		_fired.append(false)
		var p := CPUParticles3D.new()   # Staubwolke beim Aufrichten
		p.one_shot = true
		p.emitting = false
		p.amount = 26
		p.lifetime = 1.3
		p.explosiveness = 0.9
		p.direction = Vector3(0, 0.4, 0)
		p.spread = 90.0
		p.initial_velocity_min = 0.6
		p.initial_velocity_max = 1.6
		p.gravity = Vector3(0, -0.3, 0)
		p.damping_min = 1.0
		p.damping_max = 2.0
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.4
		var sm := SphereMesh.new()
		sm.radius = 0.22
		sm.height = 0.44
		var dm := StandardMaterial3D.new()
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.vertex_color_use_as_albedo = true
		dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.material = dm
		p.mesh = sm
		var g := Gradient.new()
		g.set_color(0, Color(0.75, 0.65, 0.5, 0.55))
		g.set_color(1, Color(0.75, 0.65, 0.5, 0.0))
		p.color_ramp = g
		p.position = piv.position + Vector3(0, 0.15, 0.3)
		add_child(p)
		dust.append(p)

func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

func _back(x: float) -> float:   # leicht überschwingend (Balken kommt hoch und federt nach)
	x = clampf(x, 0.0, 1.0)
	var c := 1.9
	return 1.0 + (c + 1.0) * pow(x - 1.0, 3) + c * pow(x - 1.0, 2)

func set_time(nt: float) -> void:
	t = nt
	# Sonnenaufgang: Licht wird höher, wärmer → heller
	var sk := _ease(t / LENGTH)
	sun.rotation = Vector3(deg_to_rad(-4.0 - 30.0 * sk), deg_to_rad(150.0), 0)
	sun.light_energy = lerpf(0.35, 1.25, sk)
	sun.light_color = Color(1.0, 0.6, 0.35).lerp(Color(1.0, 0.9, 0.75), sk)
	sky_mat.sky_horizon_color = Color(0.98, 0.62, 0.4).lerp(Color(0.85, 0.82, 0.75), sk)
	sky_mat.sky_top_color = Color(0.2, 0.28, 0.5).lerp(Color(0.35, 0.55, 0.85), sk)
	env.fog_density = lerpf(0.014, 0.004, sk)
	env.ambient_light_energy = lerpf(0.35, 0.8, sk)
	# Buchstaben: nacheinander aus dem Liegen aufrichten, dann golden
	for i in letters.size():
		var d: float = t - (RAISE + i * RAISE_STEP)
		var piv: Node3D = letters[i]
		piv.rotation.x = -PI * 0.5 * (1.0 - _back(d / 0.55))
		if d >= 0.32 and not _fired[i]:
			_fired[i] = true
			dust[i].restart()
			dust[i].emitting = true
		var gk := _ease((t - (RAISE + 2.1) - i * 0.06) / 0.6)   # Goldwelle von links nach rechts
		var m: StandardMaterial3D = letter_mats[i]
		m.albedo_color = Color(0.42, 0.25, 0.12).lerp(Color(1.0, 0.76, 0.32), gk)
		m.metallic = gk * 0.9
		m.roughness = lerpf(0.75, 0.3, gk)
		m.emission_energy_multiplier = gk * 0.35 + (0.9 * (1.0 - absf(gk - 0.5) * 2.0) if gk > 0.0 and gk < 1.0 else 0.0)
	sub.modulate.a = _ease((t - 5.4) / 0.8)
	sub.outline_modulate.a = sub.modulate.a * 0.8
	# Kamera: tief über dem Fluss heran → hinter dem Schriftzug hoch auf das ganze Tal
	var k1 := _ease(t / 2.9)
	var p0 := Vector3(river_x(60.0) - 1.0, 2.2, 62.0)
	var p1 := Vector3(1.0, 2.2, LETTER_Z + 11.0)
	var k2 := _ease((t - 3.4) / 3.2)
	var p2 := Vector3(0.0, 4.2, LETTER_Z + 16.0)
	cam.position = p0.lerp(p1, k1).lerp(p2, k2)
	var look0 := Vector3(river_x(20.0), 1.0, 10.0)
	var look1 := Vector3(0.0, 1.6, LETTER_Z)
	var look2 := Vector3(0.0, 1.9, LETTER_Z - 4.0)
	cam.look_at(look0.lerp(look1, _ease((t - 1.2) / 1.8)).lerp(look2, k2), Vector3.UP)

func _process(dt: float) -> void:
	set_time(t + dt)
