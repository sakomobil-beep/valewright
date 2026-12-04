extends Node3D
class_name Intro3D
# 3D-Intro „Hammerschlag am Amboss“ (Entwurf 04.12.2026):
# Schmiede vor einer Odenwälder Fachwerkwand im Feuerschein. Der Hammer schlägt dreimal auf das
# glühende Eisen, Funken stieben, bei jedem Schlag glühen drei goldene Buchstaben von ODENFORGE auf.
# Danach fährt die Kamera zurück, ein goldener Ring schließt sich, darunter „GAMES AUS DEM ODENWALD“.
# Alles hängt nur an der Zeit t → set_time(t) zeigt jeden Moment exakt (auch für Vorschaubilder).

const LENGTH := 7.2
const STRIKES := [1.25, 2.25, 3.25]
var cam: Camera3D
var hammer: Node3D
var glow: OmniLight3D
var fill: OmniLight3D
var iron: MeshInstance3D
var iron_mat: StandardMaterial3D
var letters: Array = []
var ring: MeshInstance3D
var sub: Label3D
var banner: Node3D
var sparks: Array = []
var _fired := [false, false, false]
var t := 0.0

func _mat(c: Color, rough := 0.8, metal := 0.0, emit := Color(0, 0, 0, 0), e := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if e > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = e
	return m

func _box(p: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	p.add_child(mi)
	return mi

func _beam(p: Node3D, a: Vector2, b: Vector2, z: float, w: float, m: Material) -> void:
	var d := b - a
	_box(p, Vector3(d.length() + w, w, 0.14), Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, z), m, Vector3(0, 0, d.angle()))

func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.035, 0.022, 0.015)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.22, 0.14)
	env.ambient_light_energy = 0.35
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.15
	env.glow_hdr_threshold = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.05, 0.03)
	env.fog_density = 0.035
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	cam = Camera3D.new()
	cam.fov = 40.0
	add_child(cam)

	var wood := _mat(Color(0.27, 0.15, 0.08), 0.85)
	var plaster := _mat(Color(0.55, 0.47, 0.36), 0.95)
	var iron_dark := _mat(Color(0.16, 0.16, 0.18), 0.45, 0.7)
	var gold := _mat(Color(0.95, 0.72, 0.3), 0.3, 1.0, Color(1.0, 0.65, 0.2), 0.35)

	# Fachwerkwand wie im Logo: Giebelhaus mit Andreaskreuzen
	var wall := Node3D.new()
	wall.position = Vector3(0, 0, -1.6)
	add_child(wall)
	_box(wall, Vector3(3.4, 2.6, 0.1), Vector3(0, 1.3, -0.06), plaster)
	var gable := MeshInstance3D.new()   # Giebeldreieck
	var pm := PrismMesh.new()
	pm.size = Vector3(3.4, 1.4, 0.1)
	gable.mesh = pm
	gable.material_override = plaster
	gable.position = Vector3(0, 3.3, -0.06)
	wall.add_child(gable)
	var w := 0.16
	for x in [-1.62, 0.0, 1.62]:
		_beam(wall, Vector2(x, 0.0), Vector2(x, 2.6), 0.02, w, wood)
	for y in [0.05, 1.2, 2.6]:
		_beam(wall, Vector2(-1.7, y), Vector2(1.7, y), 0.02, w, wood)
	_beam(wall, Vector2(-1.62, 1.2), Vector2(0.0, 2.6), 0.03, w * 0.8, wood)
	_beam(wall, Vector2(1.62, 1.2), Vector2(0.0, 2.6), 0.03, w * 0.8, wood)
	_beam(wall, Vector2(-1.62, 0.05), Vector2(0.0, 1.2), 0.03, w * 0.8, wood)
	_beam(wall, Vector2(1.62, 0.05), Vector2(0.0, 1.2), 0.03, w * 0.8, wood)
	_beam(wall, Vector2(-1.9, 2.45), Vector2(0.0, 4.05), 0.04, w * 1.1, wood)
	_beam(wall, Vector2(1.9, 2.45), Vector2(0.0, 4.05), 0.04, w * 1.1, wood)
	_beam(wall, Vector2(-0.9, 3.25), Vector2(0.9, 3.25), 0.03, w * 0.8, wood)
	# Esse-Öffnung mit Glut in der Wand (wie im Logo)
	_box(wall, Vector3(0.9, 0.8, 0.12), Vector3(0.0, 0.45, 0.0), _mat(Color(1.0, 0.45, 0.1), 0.9, 0.0, Color(1.0, 0.42, 0.08), 3.0))

	# Boden
	_box(self, Vector3(14, 0.1, 10), Vector3(0, -0.05, 0), _mat(Color(0.12, 0.08, 0.05), 1.0))

	# Amboss
	var an := Node3D.new()
	add_child(an)
	_box(an, Vector3(0.75, 0.22, 0.55), Vector3(0, 0.11, 0), iron_dark)
	_box(an, Vector3(0.38, 0.38, 0.3), Vector3(0, 0.41, 0), iron_dark)
	_box(an, Vector3(1.05, 0.2, 0.38), Vector3(0.05, 0.7, 0), iron_dark)
	var horn := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0
	cm.bottom_radius = 0.13
	cm.height = 0.55
	horn.mesh = cm
	horn.material_override = iron_dark
	horn.rotation = Vector3(0, 0, PI * 0.5)
	horn.position = Vector3(-0.72, 0.72, 0)
	an.add_child(horn)
	# glühendes Eisen auf dem Amboss
	iron_mat = _mat(Color(1.0, 0.5, 0.15), 0.6, 0.0, Color(1.0, 0.45, 0.1), 4.0)
	iron = _box(an, Vector3(0.55, 0.05, 0.08), Vector3(0.12, 0.825, 0), iron_mat)

	# Hammer – dreht um einen Punkt am Stielende (Hand des unsichtbaren Schmieds)
	hammer = Node3D.new()
	hammer.position = Vector3(1.35, 1.05, 0.05)
	add_child(hammer)
	var handle := MeshInstance3D.new()
	var hc := CylinderMesh.new()
	hc.top_radius = 0.025
	hc.bottom_radius = 0.03
	hc.height = 1.0
	handle.mesh = hc
	handle.material_override = _mat(Color(0.45, 0.28, 0.13), 0.8)
	handle.rotation = Vector3(0, 0, PI * 0.5)
	handle.position = Vector3(-0.5, 0, 0)
	hammer.add_child(handle)
	_box(hammer, Vector3(0.18, 0.3, 0.18), Vector3(-1.02, 0.0, 0), _mat(Color(0.3, 0.3, 0.33), 0.35, 0.85))

	# Licht: Glut der Esse + warmes Füllicht
	glow = OmniLight3D.new()
	glow.light_color = Color(1.0, 0.55, 0.2)
	glow.omni_range = 6.0
	glow.light_energy = 1.1
	glow.shadow_enabled = true
	glow.position = Vector3(0.3, 1.3, 0.4)
	add_child(glow)
	fill = OmniLight3D.new()
	fill.light_color = Color(1.0, 0.75, 0.45)
	fill.omni_range = 9.0
	fill.light_energy = 0.6
	fill.position = Vector3(1.5, 2.8, 3.0)
	add_child(fill)

	# Funken: je Schlag ein Schwall
	for i in 3:
		var p := CPUParticles3D.new()
		p.one_shot = true
		p.emitting = false
		p.amount = 70
		p.lifetime = 1.4
		p.explosiveness = 0.95
		p.direction = Vector3(0, 1, 0)
		p.spread = 70.0
		p.initial_velocity_min = 1.5
		p.initial_velocity_max = 4.2
		p.gravity = Vector3(0, -6.0, 0)
		var sm := SphereMesh.new()
		sm.radius = 0.012
		sm.height = 0.024
		var spm := StandardMaterial3D.new()
		spm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		spm.vertex_color_use_as_albedo = true
		spm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		spm.albedo_color = Color(2.5, 1.8, 0.9)
		sm.material = spm
		p.mesh = sm
		var g := Gradient.new()
		g.set_color(0, Color(1, 0.9, 0.5, 1))
		g.set_color(1, Color(1, 0.3, 0.05, 0))
		p.color_ramp = g
		p.position = Vector3(0.12, 0.86, 0)
		add_child(p)
		sparks.append(p)

	# Goldene Buchstaben, 3 je Schlag
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Times New Roman", "Liberation Serif", "DejaVu Serif", "serif"])
	font.font_weight = 700
	var word := "ODENFORGE"
	for i in word.length():
		var l := Label3D.new()
		l.text = word[i]
		l.font = font
		l.font_size = 160
		l.pixel_size = 0.0032
		l.outline_size = 18
		l.outline_modulate = Color(0.28, 0.15, 0.05)
		l.modulate = Color(1.0, 0.8, 0.38)
		l.shaded = false
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		l.position = Vector3((i - 4) * 0.44, 2.15, 0.7)
		l.scale = Vector3.ZERO
		add_child(l)
		letters.append(l)

	# Goldener Ring um alles (wie das Logo)
	ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 2.05
	tm.outer_radius = 2.2
	tm.rings = 96
	ring.mesh = tm
	ring.material_override = gold
	ring.rotation = Vector3(PI * 0.5, 0, 0)
	ring.position = Vector3(0, 2.15, -1.0)
	ring.scale = Vector3.ZERO
	add_child(ring)

	banner = Node3D.new()
	banner.position = Vector3(0, 1.98, 0.62)
	add_child(banner)
	_box(banner, Vector3(4.3, 0.78, 0.04), Vector3.ZERO, _mat(Color(0.22, 0.12, 0.06), 0.8))
	for yy in [0.41, -0.41]:
		_box(banner, Vector3(4.4, 0.05, 0.05), Vector3(0, yy, 0.01), gold)
	banner.scale = Vector3(0, 1, 1)
	sub = Label3D.new()
	sub.text = tr("INTRO_STUDIO")
	sub.font = font
	sub.font_size = 64
	sub.pixel_size = 0.0032
	sub.modulate = Color(0.9, 0.72, 0.4, 0.0)
	sub.outline_modulate = Color(0, 0, 0, 0)
	sub.shaded = false
	sub.position = Vector3(0, 1.72, 0.72)
	add_child(sub)
	set_time(0.0)

func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

func set_time(nt: float) -> void:
	t = nt
	# Hammer: ausholen, schnell schlagen, kurz liegen bleiben
	var ang := -0.15
	for s in STRIKES:
		var d: float = t - s
		if d > -0.7 and d < 0.0:
			ang = lerpf(-0.15, -1.25, _ease((d + 0.7) / 0.55)) if d < -0.15 else lerpf(-1.25, 0.0, _ease((d + 0.15) / 0.15))
		elif d >= 0.0 and d < 0.3:
			ang = lerpf(0.0, -0.15, _ease(d / 0.3))
	if t > STRIKES[2] + 0.3:
		ang = lerpf(-0.15, -0.6, _ease((t - STRIKES[2] - 0.3) / 0.8))
	hammer.rotation = Vector3(0, 0, ang)
	# Schläge: Funken, Lichtblitz, Buchstaben
	var flash := 0.0
	for i in 3:
		var d: float = t - STRIKES[i]
		if d >= 0.0 and not _fired[i]:
			_fired[i] = true
			sparks[i].restart()
			sparks[i].emitting = true
		if d >= 0.0 and d < 0.5:
			flash = maxf(flash, 1.0 - d / 0.5)
		for k in 3:
			var l: Label3D = letters[i * 3 + k]
			var ld: float = d - k * 0.06
			var s := 0.0
			if ld > 0.0:
				s = 1.0 + 0.35 * sin(clampf(ld / 0.35, 0.0, 1.0) * PI) if ld < 0.35 else 1.0
			l.scale = Vector3.ONE * s
			l.modulate = Color(1.0, 0.8, 0.38).lerp(Color(1.0, 0.95, 0.75), clampf(1.0 - ld / 0.6, 0.0, 1.0) if ld > 0.0 else 0.0)
	var flick := 0.15 * sin(t * 13.0) + 0.1 * sin(t * 7.3)
	glow.light_energy = 1.1 + flick * 0.5 + flash * 2.2
	iron_mat.emission_energy_multiplier = 3.0 + flash * 6.0 - clampf((t - 3.6) / 3.0, 0.0, 1.0) * 1.5
	# Ring und Untertitel
	var rr := _ease((t - 3.9) / 1.0)
	ring.scale = Vector3.ONE * rr
	ring.rotation.z = (1.0 - rr) * 1.5
	banner.scale = Vector3(_ease((t - 3.7) / 0.7), 1, 1)
	sub.modulate.a = _ease((t - 4.6) / 0.9)
	# Kamera: nah am Amboss → zurück auf das ganze Wappen
	var k := _ease((t - 3.5) / 2.4)
	var p0 := Vector3(0.35, 1.45, 5.0) + Vector3(-0.3 * _ease(t / 3.5), 0.1 * _ease(t / 3.5), -0.5 * _ease(t / 3.5))
	var p1 := Vector3(0.0, 2.1, 7.6)
	cam.position = p0.lerp(p1, k)
	cam.look_at(Vector3(0.0, 1.45, 0.0).lerp(Vector3(0.0, 1.95, 0.0), k), Vector3.UP)
	if t < 0.6:
		cam.position += Vector3(0, 0, 0.4 * (1.0 - _ease(t / 0.6)))

func _process(dt: float) -> void:
	set_time(t + dt)
