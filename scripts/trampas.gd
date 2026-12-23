extends Node3D
# Trampas (trampas.js): losa de dardos, péndulo, fuego, guillotina. Lava y gas (peligros.js)
const Efectos = preload("res://scripts/efectos.gd")
const Geo = preload("res://scripts/geo.gd")
const T = 3.0
const IRON = 0x4a4d52
var j
var lista := []
var lava := []
var respiraderos := []
var espera_enemigos := 0.0
var espera_pinchos := 0.0
var cd_jugador := 0.0
var lava_t := 0.0
var lava_e := 0.0
var gas_k := 0.0
var gas_sala := -1
var niebla_d := 0.0
var niebla_c := Color.BLACK
var mat_lava: ShaderMaterial

func _init(juego):
	j = juego

func _caja(tam: Vector3, pos: Vector3, c: Color, padre: Node3D = null) -> MeshInstance3D:
	var bm = BoxMesh.new()
	bm.size = tam
	var mi = MeshInstance3D.new()
	mi.mesh = bm
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	mi.material_override = m
	mi.position = pos
	(padre if padre else self).add_child(mi)
	return mi

func _malla(g, pos: Vector3) -> MeshInstance3D:
	var mi = MeshInstance3D.new()
	mi.mesh = g.malla()
	mi.material_override = Nivel.material("grunge")
	mi.position = pos
	add_child(mi)
	return mi

func _brasa(pos: Vector3):
	var q = SphereMesh.new()
	q.radius = 0.035
	q.height = 0.07
	var mi = MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = Efectos.mat(Color("ff3010"))
	mi.position = pos
	add_child(mi)

func construir(F):
	for h in get_children():
		h.queue_free()
	lista.clear()
	lava.clear()
	respiraderos.clear()
	gas_k = 0.0
	gas_sala = -1
	var we = j.get_node_or_null("Entorno")
	if we:
		niebla_d = we.environment.fog_density
		niebla_c = we.environment.fog_light_color
	var fijo = Geo.new()   # todo lo que no se mueve, en una sola malla
	var S1 = 0x6b665c
	var S2 = 0x45413a
	for t in F.traps:
		var o = {"t": t, "n": null, "shots": 0, "st": 0.0, "next": 0.0, "press": -9.0, "on": false, "ln": 0.0, "fv": 0, "ch": 0.0, "w": Vector2.ZERO, "dir": Vector2.ZERO, "L": 0.0}
		match t.k:
			"losa":
				var g = Geo.new()
				g.mx("x_losa")
				o.n = _malla(g, Vector3(t.x, -0.01, t.z))
				o.n.scale.y = 0.2
				# boca de piedra que escupe los dardos
				var wx: float = t.x + t.a * t.d
				var wz: float = t.z + t.b * t.d
				fijo.mx("p_losa", wx, 1.0, wz, atan2(t.b, -t.a), 0.28, null, 0, PI / 2)
				fijo.mx("calavera", wx - t.a * 0.1, 0.82, wz - t.b * 0.1, atan2(-t.a, -t.b), 1.05)
				if F.out:
					fijo.box(0.3, 1.2, 0.3, S1, wx + t.a * 0.12, 0.5, wz + t.b * 0.12, 0, atan2(-t.a, -t.b), 0)
				for lado in [-1, 1]:
					_brasa(Vector3(wx - t.a * 0.36 - t.b * lado * 0.14, 1.2, wz - t.b * 0.36 + t.a * lado * 0.14))
			"pendulo":
				o.ln = t.top - 0.55
				var LN: float = o.ln
				var g = Geo.new()
				var e := 1.75
				g.mx("w_hachon", 0, -LN + 0.95 * e, 0, 0, e, null, PI)
				var y: float = -LN + 1.5 * e
				while y < -0.05:   # eslabones
					g.tor(0.06, 0.018, TAU, IRON, 0, y, 0, 0, PI / 2 if roundi(y * 6) % 2 else 0.0, 0)
					y += 0.17
				g.cyl(0.07, 0.07, 0.5, 8, IRON, 0, 0, 0, PI / 2)
				o.n = _malla(g, Vector3(t.x, t.top, t.z))
				o.n.rotation.y = 0.0 if t.h else PI / 2
				var ax := 0.0 if t.h else 1.0
				var az := 1.0 if t.h else 0.0
				if F.out:
					for q in [-1, 1]:
						fijo.cyl(0.09, 0.13, t.top + 0.3, 7, 0x3a2616, t.x + ax * q * 1.35, t.top / 2, t.z + az * q * 1.35, 0, 0, 0, 1, 1, 1, 0.03)
						for w in [-1, 1]:
							fijo.cyl(0.05, 0.06, 1.7, 5, 0x33210f, t.x + ax * q * 1.35 + az * w * 0.5, 0.7, t.z + az * q * 1.35 + ax * w * 0.5, -ax * w * 0.62, 0, az * w * 0.62)
					fijo.box(0.2 if t.h else 3.1, 0.2, 3.1 if t.h else 0.2, 0x3a2616, t.x, t.top + 0.12, t.z)
				else:
					fijo.mx("p_columna", t.x + (0.0 if t.h else 0.455), t.top + 0.12, t.z - (0.455 if t.h else 0.0), PI / 2 if t.h else 0.0, 0.65, null, 0, PI / 2)
				fijo.box(3.4 if t.h else 0.12, 0.012, 0.12 if t.h else 3.4, 0x2a0606, t.x, 0.012, t.z)
			"fuego":
				# como en el original: del suelo, del techo o de una pared
				var ci = int(floor(t.x / T))
				var cj = int(floor(t.z / T))
				var hc: float = F.hgt[cj * F.W + ci]
				var sorteo: float = Azar.new(Azar.hash2(ci * 31 + 7, cj * 17 + j.planta)).f()
				if not F.out and hc > 2.4 and sorteo < 0.34:
					o.fv = 1
					o.ch = hc
				elif sorteo < 0.72:
					var mejor := 99.0
					var dm := Vector2.ZERO
					for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
						var q := 1.0
						while q <= 6.0:
							if F.cell_at(t.x + d[0] * q, t.z + d[1] * q) == -1:
								if q < mejor:
									mejor = q
									dm = Vector2(d[0], d[1])
								break
							q += 0.5
					if mejor < 99.0 and mejor >= 1.5:
						o.fv = 2
						o.w = Vector2(t.x, t.z) + dm * (mejor - 0.12)
						o.dir = -dm
						o.L = mejor + 2.6
				if o.fv == 0:
					fijo.mx("x_rejilla", t.x, -0.1, t.z, 0, 0.78)
				elif o.fv == 1:
					fijo.mx("p_rejilla", t.x, o.ch - 0.02, t.z, 0, 0.2, null, 0, PI)
					fijo.cyl(1.55, 1.55, 0.012, 16, 0x0e0505, t.x, 0.006, t.z)
				else:
					var w: Vector2 = o.w
					var dr: Vector2 = o.dir
					var mx: Vector2 = w + dr * o.L / 2
					fijo.mx("p_rejilla", w.x, 1.05, w.y, atan2(dr.y, -dr.x), 0.16, null, 0, PI / 2)
					fijo.box(o.L if dr.x != 0 else 0.9, 0.012, 0.9 if dr.x != 0 else o.L, 0x0e0505, mx.x, 0.006, mx.y)
			"guillotina":
				var ry := PI / 2 if t.dx else 0.0
				for q in [-1, 1]:
					var X: float = t.x + (0.0 if t.dx else q * 1.18)
					var Z: float = t.z + (q * 1.18 if t.dx else 0.0)
					fijo.box(0.2, 3.5, 0.2, 0x4a2c16, X, 1.75, Z, 0, 0, 0, 1, 1, 1, 0.03)
					for y in [0.3, 1.7, 2.9]:
						fijo.box(0.24, 0.09, 0.24, 0x5c626c, X, y, Z)
					fijo.box(0.36, 0.22, 0.36, S2, X, 0.08, Z, 0, 0, 0, 1, 1, 1, 0.04)
				# del marco solo se usa el travesaño: por debajo se pasa andando
				var g = Geo.new()
				g.mx("x_marco")
				var limpio = Geo.new()
				for n in range(0, g.p.size() - 2, 3):
					var z: float = (g.p[n].z + g.p[n + 1].z + g.p[n + 2].z) / 3.0
					var y: float = (g.p[n].y + g.p[n + 1].y + g.p[n + 2].y) / 3.0
					if absf(z) <= 0.42 and y >= 3.3:
						for i in 3:
							limpio.p.append(g.p[n + i])
							limpio.u.append(g.u[n + i])
							limpio.c.append(g.c[n + i])
				if not limpio.vacia():
					var f = _malla(limpio, Vector3(t.x, 0, t.z))
					f.rotation.y = ry
					f.scale = Vector3(2.35, 0.95, 1)
				var hoja = Geo.new()
				hoja.mx("x_hoja", 0, 0, 0, 0, 1, 0xb4c0cc)
				o.n = _malla(hoja, Vector3(t.x, 2.6, t.z))
				o.n.rotation.y = ry
				o.n.scale = Vector3(2.55, 1.7, 3)
				fijo.box(0.16 if t.dx else 2.4, 0.012, 2.4 if t.dx else 0.16, 0x2a0606, t.x, 0.012, t.z)
		lista.append(o)
	for r in F.rooms:
		# borde de roca alrededor de la lava y respiraderos del gas
		for o in r.get("lava", []):
			var R = Azar.new(int(o.x * 13 + o.z * 7))
			var per: float = (o.w + o.d) * 2
			var n := int(per / 0.55)
			for i in n:
				var q: float = per * i / n
				var x: float = o.x - o.w / 2
				var z: float = o.z - o.d / 2
				if q < o.w:
					x += q
				elif q < o.w + o.d:
					x += o.w
					z += q - o.w
				elif q < o.w * 2 + o.d:
					x += o.w - (q - o.w - o.d)
					z += o.d
				else:
					z += o.d - (q - o.w * 2 - o.d)
				fijo.sph(R.r(0.16, 0.3), S1 if i % 2 else S2, x, 0.02, z, 0, R.f() * 6, 0, 1.0, 0.55, 1.0, 0.12)
		if r.get("gas", 0) > 0:
			var R = Azar.new(int(r.id) * 97 + j.planta)
			for i in 4:
				var x: float = R.r(r.x0 + 0.3, r.x1 + 0.7) * T
				var z: float = R.r(r.y0 + 0.3, r.y1 + 0.7) * T
				if F.cell_at(x, z) != r.id or F.pit_at(x, z):
					continue
				fijo.mx("x_rejilla", x, -0.1, z, R.f() * 6, 0.34, 0x8aa060)
				respiraderos.append(Vector3(x, 0.15, z))
	if not fijo.vacia():
		_malla(fijo, Vector3.ZERO)
	if mat_lava == null:
		var sh = Shader.new()
		sh.code = "shader_type spatial;\nrender_mode unshaded;\nuniform vec2 sz;\nvoid fragment(){vec2 p=UV*sz*1.4;float n=sin(p.x*2.1+TIME*.8)*sin(p.y*1.7-TIME*.6)+.5*sin((p.x+p.y)*1.3+TIME*1.1)+.3*sin(p.x*4.3-p.y*3.1+TIME*1.7);ALBEDO=mix(vec3(.25,.02,0.),vec3(1.,.55,.08),smoothstep(-.6,1.2,n));}"
		mat_lava = ShaderMaterial.new()
		mat_lava.shader = sh
	for r in F.rooms:
		for o in r.get("lava", []):
			_caja(Vector3(o.w + 0.5, 0.02, o.d + 0.5), Vector3(o.x, 0.012, o.z), Color("120604"))
			var q = QuadMesh.new()
			q.size = Vector2(o.w, o.d)
			q.orientation = PlaneMesh.FACE_Y
			var mi = MeshInstance3D.new()
			mi.mesh = q
			var m = mat_lava.duplicate()
			m.set_shader_parameter("sz", Vector2(o.w, o.d))
			mi.material_override = m
			mi.position = Vector3(o.x, 0.04, o.z)
			add_child(mi)
			lava.append(o)

func _dano(k: float) -> float:
	return k * j._dm_mul(j._amenaza())

func _enemigos_en(x: float, z: float, r: float, dmg: float, kx := 0.0, kz := 0.0):
	if espera_enemigos > 0:
		return
	for e in j.enemigos.values():
		if e.st != j.SPAWN and not e.T.has("boss") and Vector2(e.x - x, e.z - z).length() < r + e.T.r * 0.6:
			j._golpe_directo(e, dmg, kx, kz)

func _a_mi(dmg: float, desde := {}):
	if cd_jugador > 0:
		return
	cd_jugador = 0.75
	j._herir(dmg, null, true)

func _guillotina(t) -> float:
	var c = fmod(j.tiempo * 1.25 + t.ph, 3.9)
	if c < 2.1:
		return 0.0
	if c < 2.4:
		return -0.02 * sin(c * 90)
	if c < 2.52:
		return (c - 2.4) / 0.12
	if c < 3.1:
		return 1.0
	return 1 - (c - 3.1) / 0.8

func tick(dt: float):
	var P = j.P
	var fx = j.efectos
	var golpear_ahora = espera_enemigos - dt <= 0
	espera_enemigos = 0.0 if golpear_ahora else espera_enemigos - dt
	cd_jugador = maxf(0, cd_jugador - dt)
	for o in lista:
		var t = o.t
		var d = Vector2(t.x - P.x, t.z - P.z).length()
		if d > 34:
			continue
		match t.k:
			"losa":
				var pisada = d < 0.85 and P.y < 0.12 and P.y > -0.2 and not P.down
				o.n.position.y = lerpf(o.n.position.y, -0.1 if pisada or j.tiempo - o.press < 0.8 else -0.01, 1 - exp(-dt * 18))
				var dispara = pisada
				if not dispara and golpear_ahora:
					dispara = j.enemigos.values().any(func(e): return e.st != j.SPAWN and Vector2(e.x - t.x, e.z - t.z).length() < 0.7)
				if dispara and j.tiempo >= o.next:
					o.next = j.tiempo + 2.8
					o.press = j.tiempo
					o.shots = 10
					o.st = 0.22
					Snd.sfx("clic", d)
					Snd.get_tree().create_timer(0.06).timeout.connect(Snd.sfx.bind("piedra", d + 3))
				if o.shots > 0:
					o.st -= dt
					if o.st <= 0:
						o.st = 0.085
						o.shots -= 1
						var s = randf_range(-0.65, 0.65)
						var pos = Vector3(t.x + t.a * (t.d - 0.5) - t.b * s, 1.02 + randf_range(-0.17, 0.17), t.z + t.b * (t.d - 0.5) + t.a * s)
						j._proyectil("foe", pos, Vector3(-t.a * 26, 0, -t.b * 26), _dano(9), {"trampa": true, "k": "dardo", "pr": 0.16, "life": 1.4, "color": Color("ff9a50")})
			"pendulo":
				var w = j.tiempo * t.v * 1.25 + t.ph
				var a = sin(w) * 1.02
				var s = sin(a) * o.ln
				var y = t.top - cos(a) * o.ln
				var x = t.x + (s if t.h else 0.0)
				var z = t.z - (0.0 if t.h else s)
				var v = cos(w) * t.v
				if t.h:
					o.n.rotation.z = a
				else:
					o.n.rotation.x = a
				if Vector2(x - P.x, z - P.z).length() < 0.95 and y < P.y + 1.75 and y + 0.6 > P.y:
					_a_mi(_dano(21))
				if golpear_ahora:
					_enemigos_en(x, z, 1.0, _dano(20), signf(v) * 12 if t.h else 0.0, 0.0 if t.h else -signf(v) * 12)
			"fuego":
				var c = fmod(j.tiempo + t.ph, 4.2)
				if c < 0.7:
					if randf() < dt * 30:
						fx.chispas(Vector3(t.x + randf_range(-0.65, 0.65), 0.1, t.z + randf_range(-0.65, 0.65)), 1, Color("ff6a20"), 1.4, 0.09, 0.5, -2.0)
				elif c < 2.75:
					if not o.on:
						o.on = true
						Snd.sfx("fire", d)
					_llamarada(o, t, dt, golpear_ahora, d)
				else:
					o.on = false
			"guillotina":
				var k = _guillotina(t)
				var f = clampf(k, 0, 1)
				o.n.position.y = lerpf(2.35, 0.02, f * f) + minf(k, 0)
				var c = fmod(j.tiempo * 1.25 + t.ph, 3.9)
				if c > 2.4 and c < 2.62:
					if not o.on:
						o.on = true
						Snd.sfx("sierra", d)
						Snd.get_tree().create_timer(0.11).timeout.connect(Snd.sfx.bind("hierro", d))
						if d < 8:
							j.sacudida = maxf(j.sacudida, 0.25)
					var al = P.x - t.x if t.dx else P.z - t.z
					var sd = P.z - t.z if t.dx else P.x - t.x
					if absf(al) < 0.62 and absf(sd) < 1.5 and P.y < 2:
						_a_mi(_dano(30))
				else:
					o.on = false
	if golpear_ahora:
		for id in j.activas:
			for q in j.F.rooms[id].spikes:
				var t = fmod(j.tiempo + q.ph, 4.0)
				if t > 0.71 and t < 1.82:
					_enemigos_en(q.x, q.z, 1.1, _dano(9))
		espera_enemigos = 0.3
	_tick_lava(dt)
	_tick_gas(dt)

func _llamarada(o, t, dt: float, golpear: bool, d: float):
	var P = j.P
	var p = j.efectos.p
	var n := int(dt * 60 * 4 + randf())   # mismo caudal a cualquier velocidad de fotogramas
	if o.fv == 2:
		for k in n * 2:
			var v := randf_range(8, 12)
			var q := randf_range(-0.95, 0.95)
			p.fx("flame_02", o.w.x + o.dir.x * 0.35, 1.05 + randf_range(-0.15, 0.15), o.w.y + o.dir.y * 0.35,
				{"vx": o.dir.x * v - o.dir.y * q, "vy": randf_range(-0.3, 0.8), "vz": o.dir.y * v + o.dir.x * q, "s": 0.35, "s1": 0.85, "life": o.L / v * 1.1, "c": 0xff5a18 if k % 3 else 0xffc050})
		var ax: float = P.x - o.w.x
		var az: float = P.z - o.w.y
		var al: float = ax * o.dir.x + az * o.dir.y
		if al > 0 and al < o.L and absf(ax * o.dir.y - az * o.dir.x) < 1.1 and P.y < 2.4 and P.y > -0.5:
			_a_mi(_dano(13))
		if golpear:
			var s := 0.8
			while s < o.L:
				_enemigos_en(o.w.x + o.dir.x * s, o.w.y + o.dir.y * s, 1.05, _dano(9))
				s += 1.2
		return
	var techo: bool = o.fv == 1
	for k in n * 2:
		var v := randf_range(6, 9) if techo else randf_range(4.2, 6.8)
		p.fx("flame_02", t.x + randf_range(-0.8, 0.8), o.ch - 0.25 if techo else 0.15, t.z + randf_range(-0.8, 0.8),
			{"vx": randf_range(-0.45, 0.45), "vy": -v if techo else v, "vz": randf_range(-0.45, 0.45), "g": 0.0 if techo else 9.0, "s": 0.4, "s1": 0.9,
			"life": (o.ch - 0.1) / v if techo else 0.6, "c": 0xff5a18 if k % 3 else 0xffc050})
	if d < (1.75 if techo else 1.85) and P.y < (o.ch if techo else 2.4) and P.y > -0.5:
		_a_mi(_dano(13))
	if golpear:
		_enemigos_en(t.x, t.z, 1.7 if techo else 1.8, _dano(9))

func en_lava(x: float, z: float, m := 0.0):
	for o in lava:
		if absf(x - o.x) < o.w / 2 - m and absf(z - o.z) < o.d / 2 - m:
			return o
	return null

func _tick_lava(dt: float):
	var P = j.P
	for q in lava:
		if Vector2(P.x - q.x, P.z - q.z).length() < 22 and randf() < dt * 3 * q.w:
			j.efectos.chispas(Vector3(q.x + randf_range(-0.5, 0.5) * q.w, 0.1, q.z + randf_range(-0.5, 0.5) * q.d), 1, Color("ff5a10"), 2.0, 0.07, 1.2, -1.0)
	var o = en_lava(P.x, P.z, 0.15) if not P.down and P.y <= 0.06 else null
	if o != null:
		var v = Vector2(P.x - o.x, P.z - o.z).normalized()
		j.mover(P, v.x * dt * 4, v.y * dt * 4, 0.4, -1, true)
		lava_t -= dt
		if lava_t <= 0:
			lava_t = 0.5
			j._herir(_dano(11), null, true)
			Snd.sfx("fire")
	else:
		lava_t = 0.0
	lava_e -= dt
	if lava_e <= 0:
		lava_e = 0.5
		for e in j.enemigos.values():
			if e.st != j.SPAWN and not e.T.has("boss") and en_lava(e.x, e.z) != null:
				j._golpe_directo(e, _dano(8), 0, 0)

func _tick_gas(dt: float):
	var P = j.P
	var id = j._sala_de(P.x, P.z)
	var gas = id >= 0 and j.F.rooms[id].get("gas", 0) > 0
	gas_k = clampf(gas_k + (dt * 0.8 if gas else -dt * 1.2), 0, 1)
	var we = j.get_node_or_null("Entorno")
	if we:
		we.environment.fog_density = lerpf(niebla_d, 0.13 * 0.8, gas_k)
		we.environment.fog_light_color = niebla_c.lerp(D.col(0x2c4014), gas_k * 0.75)
	for v in respiraderos:
		if Vector2(P.x - v.x, P.z - v.z).length() < 24 and randf() < dt * 6:
			j.efectos.p.fx("smoke_04", v.x, v.y, v.z, {"vx": randf_range(-0.2, 0.2), "vy": randf_range(0.4, 0.9), "vz": randf_range(-0.2, 0.2), "s": 0.4, "s1": 1.5, "life": 2.4, "c": 0x6a8a3a, "a": 0.4, "add": false})
	if gas:
		if randf() < dt * 7:
			var a = randf() * TAU
			var q = randf_range(1.5, 6.5)
			j.efectos.p.fx("smoke_07", P.x + cos(a) * q, randf_range(0.6, 2.2), P.z + sin(a) * q, {"add": false, "c": 0x6a8a3a, "a": 0.32, "s": 2.2, "s1": 3.8, "life": 2.6, "vy": 0.15})
		if gas_sala != id:
			gas_sala = id
			j.msg("Miasma: aquí ves menos y te mueves más lento")
