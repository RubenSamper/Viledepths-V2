extends Node3D
# Lo que da vida al campo de la Horda: luces que titilan, brasas, humo y luciérnagas.
var luces := []    # [OmniLight3D, energía, desfase, rapidez]
var t := 0.0

func _process(dt):
	t += dt
	for l in luces:
		l[0].light_energy = l[1] * (0.86 + 0.09 * sin(t * l[3] + l[2]) + 0.05 * sin(t * l[3] * 2.7 + l[2] * 3.0))

func luz(pos: Vector3, c: Color, fuerza: float, alcance: float, rapidez := 7.0):
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = fuerza
	l.omni_range = alcance
	l.position = pos
	l.distance_fade_enabled = true   # de lejos se apagan suavemente, sin saltos
	l.distance_fade_begin = 55.0
	l.distance_fade_length = 25.0
	add_child(l)
	luces.append([l, fuerza, randf() * TAU, rapidez])

func particulas(pos: Vector3, n: int, caja: Vector3, c: Color, sube: Vector3, tam: float, vida: float, aditivas := true):
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = vida
	p.preprocess = vida
	p.position = pos
	p.visibility_range_end = 95.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = caja
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = sube
	p.initial_velocity_min = 0.05
	p.initial_velocity_max = 0.35
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.3
	var q := QuadMesh.new()
	q.size = Vector2.ONE * tam
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if aditivas else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	g.gradient = Gradient.new()
	g.gradient.offsets = PackedFloat32Array([0.0, 1.0])
	g.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	m.albedo_texture = g
	q.material = m
	p.mesh = q
	var apagar := Gradient.new()
	apagar.offsets = PackedFloat32Array([0.0, 0.2, 0.7, 1.0])
	apagar.colors = PackedColorArray([Color(c, 0.0), c, c, Color(c, 0.0)])
	p.color_ramp = apagar
	add_child(p)
