extends RefCounted
# Modo Horda (horda.js): mapa abierto con río, puentes, montañas y ruinas; veinte oleadas y cuatro jefes
const Efectos = preload("res://scripts/efectos.gd")
const T = 3.0
const N := 20
const JEFES := {5: "sepulturero", 10: "novia", 15: "arbol", 20: "rey"}
const NOMBRES := ["Llanura de las Ánimas en Pena", "Vega del Río de Sangre", "Campo de los Mil Cirios Apagados", "Valle de la Guardia Muerta", "Páramo de los Ahorcados", "Llano de las Fosas Abiertas", "Ribera de los Ahogados", "Tierra que Grita"]

var j
var h = null        # {w, s, t, left, sp, boss}
var almas := []
var volar := false
var botin_jefe := false
var fin := 0.0

func _init(juego):
	j = juego

static func planta_de(w: int) -> int:
	return mini(12, 1 + (w - 1) / 2)

func empezar(oleada := 1):
	h = {"w": oleada, "s": 0, "t": 14.0, "left": 0, "sp": 0.0, "boss": false, "lag": 0.0, "q": 0.0}
	limpiar()

func limpiar():
	for a in almas:
		if is_instance_valid(a.m):
			a.m.queue_free()
	almas.clear()
	volar = false
	botin_jefe = false
	fin = 0.0

# ---------- mapa
func generar(seed_: int) -> Gen:
	var R = Azar.new(Azar.hash2(seed_ ^ 0x6a09e, 77))
	const W := 52
	const H := 52
	var g = Gen.new()
	g.W = W
	g.H = H
	g.biome = [3, 4, 5][seed_ % 3]
	g.out = true
	g.nombre = NOMBRES[seed_ % NOMBRES.size()]
	g.grid.resize(W * H)
	g.grid.fill(0)
	g.hgt.resize(W * H)
	g.hgt.fill(9)
	var rio := {}
	var ruina := {}
	var puente := {}
	var n1 = R.f() * 9
	var n2 = R.f() * 9
	for y in H:
		for x in W:
			var e = mini(mini(x, y), mini(W - 1 - x, H - 1 - y)) + sin(x * 0.31 + n1) * 1.3 + cos(y * 0.27 + n2) * 1.3
			if e < 3.4:
				g.grid[y * W + x] = -1
	var vert = R.f() < 0.5
	var mid = 52.0 * (R.r(0.27, 0.36) if R.f() < 0.5 else R.r(0.64, 0.73))
	var ph = R.f() * 6
	var fr = R.r(0.1, 0.15)
	var amp = R.r(2.5, 4.5)
	var rv = func(b): return mid + sin(b * fr + ph) * amp + sin(b * 0.05 + ph * 2) * 2
	var celda = func(a: int, b: int) -> Vector2i: return Vector2i(a, b) if vert else Vector2i(b, a)
	var dentro = func(c: Vector2i) -> bool: return c.x >= 0 and c.y >= 0 and c.x < W and c.y < H
	for b in W:
		var lo = int(floor(minf(rv.call(b), rv.call(b - 1)) - 1))
		var hi = int(floor(maxf(rv.call(b), rv.call(b - 1))))
		for a in range(lo, hi + 1):
			var c: Vector2i = celda.call(a, b)
			if dentro.call(c):
				g.grid[c.y * W + c.x] = -1
				rio[c.y * W + c.x] = true
	var puentes := []
	for q in [0.24, 0.5, 0.76]:
		var b = roundi(W * q + R.r(-3, 3))
		var cs := []
		for a in W:
			var c: Vector2i = celda.call(a, b)
			if rio.has(c.y * W + c.x):
				cs.append(a)
		if cs.is_empty():
			continue
		var a0: int = cs.min()
		var a1: int = cs.max()
		var malo = false
		for a in [a0 - 1, a1 + 1, a0 - 2, a1 + 2]:
			var c: Vector2i = celda.call(a, b)
			if g.at(c.x, c.y) == -1:
				malo = true
		if malo:
			continue
		var celdas := []
		for a in range(a0, a1 + 1):
			var c: Vector2i = celda.call(a, b)
			g.grid[c.y * W + c.x] = 0
			puente[c.y * W + c.x] = true
			celdas.append(c)
		puentes.append({"cells": celdas, "dx": 1 if vert else 0, "dy": 0 if vert else 1})
	var montes := []
	var centro := Vector2(26, 26)
	var t := 0
	while t < 400 and montes.size() < 4:
		t += 1
		var rad = R.r(2.3, 3.8)
		var p = Vector2(R.r(6, W - 7), R.r(6, H - 7))
		if p.distance_to(centro) < rad + 6 or montes.any(func(m): return m.p.distance_to(p) < m.r + rad + 4):
			continue
		var lejos = true
		for k in rio:
			if absf(k % W - roundi(p.x)) < rad + 3 and absf(k / W - roundi(p.y)) < rad + 3:
				lejos = false
				break
		if not lejos:
			continue
		var s = R.f() * 9
		montes.append({"p": p, "r": rad})
		for y in range(int(floor(p.y - rad - 2)), int(p.y + rad + 2) + 1):
			for x in range(int(floor(p.x - rad - 2)), int(p.x + rad + 2) + 1):
				var rr = rad * (1 + 0.22 * sin(atan2(y - p.y, x - p.x) * 3 + s))
				if Vector2(x + 0.5, y + 0.5).distance_to(p) < rr and x >= 0 and y >= 0 and x < W and y < H and not rio.has(y * W + x) and not puente.has(y * W + x):
					g.grid[y * W + x] = -1
	var ruinas := []
	t = 0
	while t < 500 and ruinas.size() < 5:
		t += 1
		var w = R.i(4, 6)
		var hh = R.i(4, 6)
		var x0 = R.i(4, W - w - 5)
		var y0 = R.i(4, H - hh - 5)
		var libre = true
		for y in range(y0 - 2, y0 + hh + 2):
			for x in range(x0 - 2, x0 + w + 2):
				if g.at(x, y) != 0 or rio.has(y * W + x) or puente.has(y * W + x):
					libre = false
		var m = Vector2(x0 + w / 2.0, y0 + hh / 2.0)
		if not libre or m.distance_to(centro) < 7 or ruinas.any(func(q): return absf(q.x0 + q.w / 2.0 - m.x) < (q.w + w) / 2.0 + 4 and absf(q.y0 + q.h / 2.0 - m.y) < (q.h + hh) / 2.0 + 4):
			continue
		var borde := []
		for y in range(y0, y0 + hh):
			for x in range(x0, x0 + w):
				if x == x0 or y == y0 or x == x0 + w - 1 or y == y0 + hh - 1:
					borde.append(Vector2i(x, y))
		var esquina = func(c): return (c.x == x0 or c.x == x0 + w - 1) and (c.y == y0 or c.y == y0 + hh - 1)
		for c in borde:
			if esquina.call(c) or R.f() > 0.3:
				g.grid[c.y * W + c.x] = -1
				ruina[c.y * W + c.x] = true
		var lados = borde.filter(func(c): return not esquina.call(c))
		for n in 2:
			var c = lados.pop_at(R.i(0, lados.size() - 1))
			g.grid[c.y * W + c.x] = 0
			ruina.erase(c.y * W + c.x)
		ruinas.append({"x0": x0, "y0": y0, "w": w, "h": hh})
	var si := 26
	var sj := 26
	var hallado = false
	for d in 20:
		for y in range(26 - d, 27 + d):
			for x in range(26 - d, 27 + d):
				if hallado:
					continue
				var ok = true
				for b in range(-2, 3):
					for a in range(-2, 3):
						if g.at(x + a, y + b) != 0:
							ok = false
				if ok:
					si = x
					sj = y
					hallado = true
	var alcanzar = func() -> Dictionary:
		var s := {sj * W + si: true}
		var q := [Vector2i(si, sj)]
		while not q.is_empty():
			var c: Vector2i = q.pop_back()
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var v: Vector2i = c + d
				var k = v.y * W + v.x
				if g.at(v.x, v.y) == 0 and not s.has(k) and not g.pits.has(k):
					s[k] = true
					q.append(v)
		return s
	var s0: Dictionary = alcanzar.call()
	for k in W * H:
		if g.grid[k] == 0 and not s0.has(k):
			g.grid[k] = -1
	var r = {"id": 0, "kind": "horda", "shape": "horda", "x0": 0, "y0": 0, "x1": W - 1, "y1": H - 1, "x": (si + 0.5) * T, "z": (sj + 0.5) * T, "h": 9.0, "cols": [], "spikes": [], "traps": [], "lava": [], "gas": 0, "links": []}
	r.cols.append({"x": r.x, "z": r.z, "r": 1.6, "t": "altar"})
	var B = D.BIOMES[g.biome]
	t = 0
	while t < 900 and r.cols.size() < 60:
		t += 1
		var i = R.i(1, W - 2)
		var k = R.i(1, H - 2)
		var cerca_rio = false
		for b in range(-1, 2):
			for a in range(-1, 2):
				if rio.has((k + b) * W + i + a):
					cerca_rio = true
		if g.at(i, k) != 0 or puente.has(k * W + i) or cerca_rio or Vector2(i - si, k - sj).length() < 4:
			continue
		var q = R.pick(B.furn) if R.f() < 0.85 else null
		var rad: float = q[1] if q != null else 1.0
		var x = (i + R.r(0.3, 0.7)) * T
		var z = (k + R.r(0.3, 0.7)) * T
		if [Vector2(rad, rad), Vector2(-rad, rad), Vector2(rad, -rad), Vector2(-rad, -rad)].any(func(v): return g.cell_at(x + v.x, z + v.y) != 0):
			continue
		if r.cols.any(func(c): return Vector2(c.x - x, c.z - z).length() < c.r + rad + 2.2):
			continue
		if q != null:
			r.cols.append({"x": x, "z": z, "r": rad, "t": "mx", "m": q[0], "a": R.f() * TAU})
		else:
			r.cols.append({"x": x, "z": z, "r": 1.0, "t": R.pick(["statue", "bones", "stakes"]), "a": R.i(0, 3) * PI / 2})
	for b in puentes:
		for e in [b.cells[0], b.cells[-1]]:
			var s = -1 if e == b.cells[0] else 1
			for o in [-1, 1]:
				g.torches.append({"x": (e.x + 0.5 + b.dx * s * 0.62 + b.dy * o * 0.42) * T, "y": 2.2, "z": (e.y + 0.5 + b.dy * s * 0.62 + b.dx * o * 0.42) * T, "dx": 0, "dy": 0, "room": 0})
	# trampas por el campo
	var RT = Azar.new(Azar.hash2(seed_ ^ 0x2b9d1, 991))
	var tipos = ["foso", "foso", "losa", "losa", "losa", "pendulo", "fuego", "fuego"]
	var traps := []
	var intento := 0
	while intento < 900 and traps.size() < 30:
		intento += 1
		var k = RT.pick(tipos)
		var i = RT.i(2, W - 3)
		var y = RT.i(2, H - 3)
		var x = (i + 0.5) * T
		var z = (y + 0.5) * T
		var cerca = false
		for b in range(-1, 2):
			for a in range(-1, 2):
				if rio.has((y + b) * W + i + a):
					cerca = true
		if g.at(i, y) != 0 or puente.has(y * W + i) or cerca or Vector2(i - si, y - sj).length() <= 6 or r.cols.any(func(c): return Vector2(c.x - x, c.z - z).length() < c.r + 1.6) or traps.any(func(q): return Vector2(q.x - x, q.z - z).length() < 7):
			continue
		if k == "foso":
			if Gen.DIRS.any(func(d): return g.at(i + d[0], y + d[1]) != 0):
				continue
			g.pits[y * W + i] = true
			var libres := 0
			for q in W * H:
				if g.grid[q] == 0 and not g.pits.has(q):
					libres += 1
			if alcanzar.call().size() != libres:
				g.pits.erase(y * W + i)
				continue
			traps.append({"k": k, "x": x, "z": z, "i": i, "j": y})
		elif k == "losa":
			var lados := []
			for d in Gen.DIRS:
				var q := 1
				while g.at(i + d[0] * q, y + d[1] * q) == 0 and q < 9:
					q += 1
				if q >= 2 and q < 9 and g.at(i + d[0] * q, y + d[1] * q) == -1 and not rio.has((y + d[1] * q) * W + i + d[0] * q):
					lados.append([d[0], d[1], q])
			if lados.is_empty():
				continue
			var l = RT.pick(lados)
			traps.append({"k": k, "x": x, "z": z, "a": l[0], "b": l[1], "d": l[2] * T - T / 2 - 0.1, "cd": 0.0})
		elif k == "pendulo":
			var hz_ = RT.f() < 0.5
			if [-1, 1].any(func(s): return g.at(i + (s if hz_ else 0), y + (0 if hz_ else s)) != 0):
				continue
			traps.append({"k": k, "x": x, "z": z, "h": hz_, "ph": RT.r(0, 6), "v": RT.r(1.5, 2.1), "top": 4.6})
		else:
			traps.append({"k": k, "x": x, "z": z, "ph": RT.r(0, 5)})
	for b in puentes:
		if b.cells.size() >= 2 and RT.f() < 0.75:
			var c = b.cells[b.cells.size() >> 1]
			traps.append({"k": "guillotina", "x": (c.x + 0.5) * T, "z": (c.y + 0.5) * T, "dx": b.dx, "dy": b.dy, "ph": RT.r(0, 4)})
	for n in traps.size():
		traps[n].n = n
		traps[n].room = 0
		r.traps.append(traps[n])
	g.rooms = [r]
	g.traps = traps
	g.doors = []
	g.corr = []
	g.props = []
	g.start = {"x": (si + 0.5) * T, "z": (sj + 0.5) * T + 4.6, "yaw": 0.0}
	g.set_meta("rio", rio)
	g.set_meta("ruina", ruina)
	g.set_meta("puentes", puentes)
	g.set_meta("montes", montes)
	return g

# decorado propio de la Horda: agua, puentes, ruinas, montañas y bosque del borde
func decorar(nivel: Node3D, F: Gen):
	var W = F.W
	var B = D.BIOMES[F.biome]
	var rio: Dictionary = F.get_meta("rio")
	var ruina: Dictionary = F.get_meta("ruina")
	var agua = Efectos.mat(Color(0.06, 0.19, 0.17), 0.75)
	var piedra = Efectos.mat(Color8(int(B.stone[0]), int(B.stone[1]), int(B.stone[2])), 1.0)
	var madera = Efectos.mat(Color("5a3a20"), 1.0)
	var caja = func(tam: Vector3, pos: Vector3, mat: Material):
		var m = BoxMesh.new()
		m.size = tam
		var mi = MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.position = pos
		nivel.add_child(mi)
	var cono = func(rad: float, alto: float, pos: Vector3, mat: Material):
		var m = CylinderMesh.new()
		m.top_radius = 0.0
		m.bottom_radius = rad
		m.height = alto
		m.radial_segments = 7
		var mi = MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = mat
		mi.position = pos
		nivel.add_child(mi)
	for k in rio:
		if F.grid[k] < 0:
			caja.call(Vector3(T, 0.05, T), Vector3((k % W + 0.5) * T, -0.42, (k / W + 0.5) * T), agua)
	for b in F.get_meta("puentes"):
		for c in b.cells:
			var centro = Vector3((c.x + 0.5) * T, 0, (c.y + 0.5) * T)
			for o in [-1.2, 1.2]:
				caja.call(Vector3(T if b.dx else 0.12, 0.12, 0.12 if b.dx else T), centro + Vector3(b.dy * o, 1.0, b.dx * o), madera)
				caja.call(Vector3(0.14, 1.1, 0.14), centro + Vector3(b.dy * o, 0.5, b.dx * o), madera)
	for k in ruina:
		var alto = 1.3 + float(Azar.hash2(k, 7) % 250) / 100.0
		caja.call(Vector3(T * 0.96, alto, T * 0.96), Vector3((k % W + 0.5) * T, alto / 2, (k / W + 0.5) * T), piedra)
	for m in F.get_meta("montes"):
		cono.call(m.r * T * 1.05, m.r * T * 1.55, Vector3(m.p.x * T, m.r * T * 0.7, m.p.y * T), piedra)
	var copa = Efectos.mat(Color(0.05, 0.09, 0.05), 1.0)
	for y in F.H:
		for x in W:
			var k = y * W + x
			if F.grid[k] >= 0 or rio.has(k) or ruina.has(k):
				continue
			if Gen.DIRS.any(func(d): return F.at(x + d[0], y + d[1]) == 0):
				var alto = 4.0 + float(Azar.hash2(x, y) % 300) / 100.0
				cono.call(1.7, alto, Vector3((x + 0.5) * T, alto / 2, (y + 0.5) * T), copa)

# ---------- oleadas
func _sitio(lo: float, hi: float):
	var F = j.F
	for t in 40:
		var a = randf() * TAU
		var d = randf_range(lo, hi)
		var x = j.P.x + sin(a) * d
		var z = j.P.z + cos(a) * d
		if [Vector2.ZERO, Vector2(0.9, 0.9), Vector2(-0.9, 0.9), Vector2(0.9, -0.9), Vector2(-0.9, -0.9)].any(func(v): return F.cell_at(x + v.x, z + v.y) != 0 or F.pit_at(x + v.x, z + v.y)):
			continue
		if F.rooms[0].cols.any(func(c): return Vector2(c.x - x, c.z - z).length() < c.r + 1):
			continue
		return Vector2(x, z)
	return null

func _sacar(tipo: int, elite: int) -> bool:
	var jefe: bool = D.ET[tipo].has("boss")
	var s = _sitio(16 if jefe else 15, 22 if jefe else 26)
	if s == null:
		return false
	var e = j._crear(tipo, s.x, s.y, elite, 0)
	e.yaw = atan2(j.P.x - s.x, j.P.z - s.y)
	return true

func _oleada():
	j.planta = planta_de(h.w)
	j._medir_escala()
	h.s = 1
	h.boss = JEFES.has(h.w)
	h.left = roundi((6 + h.w * 3.3) * j.escala.cantidad * D.DIFS[j.dif].b * (0.3 if h.boss else 1.0))
	h.sp = 1.0
	if h.boss:
		_sacar(j.ia._tipo(JEFES[h.w]), 0)
		j.msg("%s: %s" % ["Oleada final" if h.w >= N else "Oleada %d" % h.w, D.ET[j.ia._tipo(JEFES[h.w])].n])
		Snd.sfx("roar")
	else:
		j.msg("Oleada %d" % h.w)
		Snd.sfx("gate")

func tick(dt: float):
	if h == null:
		return
	_tick_almas(dt)
	var P = j.P
	if fin > 0:
		fin -= dt
		if fin <= 0:
			j.fin_horda()
		return
	if P.down or h.s == 3:
		return
	match h.s:
		0:
			h.t -= dt
			if h.t <= 0:
				_oleada()
		1:
			var n = j.enemigos.size()
			h.sp -= dt
			var tope = mini(48, roundi(minf(30, 7 + h.w * 1.3)))
			if h.left > 0 and h.sp <= 0 and n < tope:
				h.sp = maxf(0.3, 1 - h.w * 0.035)
				var disp = range(D.ET.size()).filter(func(i): return not D.ET[i].has("boss") and D.ET[i].get("min", 1) <= j.planta)
				var baratos = disp.filter(func(i): return D.ET[i].get("cost", 1.0) <= 1.2)
				var k = 1 + randi() % 3
				while k > 0 and h.left > 0:
					k -= 1
					var q = baratos.pick_random() if randf() < 0.6 and not baratos.is_empty() else disp.pick_random()
					var el = 1 + randi() % 4 if h.w >= 3 and randf() < 0.03 + h.w * 0.006 else 0
					if _sacar(q, el):
						h.left -= 1
			# rezagados: si se quedan lejos, se acercan
			if h.left <= 0 and n > 0 and n <= 4:
				h.lag += dt
				if h.lag > 18:
					h.lag = 0.0
					for e in j.enemigos.values():
						if Vector2(e.x - P.x, e.z - P.z).length() > 26:
							var s = _sitio(12, 18)
							if s != null:
								e.x = s.x
								e.z = s.y
			else:
				h.lag = 0.0
			if h.left <= 0 and n == 0:
				h.q += dt
				if h.q > 1.2:
					h.q = 0.0
					h.s = 2
					h.t = 3.4
					_superada()
			else:
				h.q = 0.0
		2:
			h.t -= dt
			if h.t <= 0:
				if h.w >= N:
					h.s = 3
					fin = 3.5
					j.meta.dar("horda")
				else:
					h.w += 1
					h.s = 0
					h.t = 16.0
					j.meta.guardar()
	if h.s != 1 and not volar and j.modo == "play" and P.lvQ <= 0 and botin_jefe:
		botin_jefe = false
		j.botin.carta_arma(j.botin.tirar_arma(true), "Del jefe de la horda. ")

# invitado: las oleadas las lleva el anfitrión; aquí se aplican sus cambios
func sincronizar(w: Array):
	if h == null:
		return
	var antes_w: int = h.w
	var antes_s: int = h.s
	h.w = int(w[0])
	h.s = int(w[1])
	h.t = float(w[2])
	h.left = int(w[3])
	h.boss = int(w[4]) == 1
	if h.s == 1 and (antes_s != 1 or antes_w != h.w):
		j.msg("Oleada %d" % h.w)
		Snd.sfx("gate")
	elif h.s == 2 and antes_s == 1:
		_superada()
	elif h.s == 3 and antes_s != 3:
		fin = 3.5
		j.meta.dar("horda")

func tick_invitado(dt: float):
	if h == null:
		return
	_tick_almas(dt)
	if fin > 0:
		fin -= dt
		if fin <= 0:
			j.fin_horda()
		return
	if h.s != 1 and not volar and j.modo == "play" and j.P.lvQ <= 0 and botin_jefe:
		botin_jefe = false
		j.botin.carta_arma(j.botin.tirar_arma(true), "Del jefe de la horda. ")

func _superada():
	volar = true
	j.P.hp = minf(j.S.hp, j.P.hp + j.S.hp * 0.4)
	if h.boss or h.w % 3 == 0:
		j.P.flasks += 1
	if h.boss:
		botin_jefe = true
	if h.w >= 10:
		j.meta.dar("h10")
	j.msg("Oleada %d superada. Las almas vuelven a ti" % h.w)
	Snd.sfx("portal")

# ---------- almas
func alma(v: float, x: float, z: float):
	var k = 3 if v > 60 else (2 if v > 22 else (1 if v > 8 else 0))
	var m = MeshInstance3D.new()
	var s = SphereMesh.new()
	s.radius = 0.1 * [1.0, 1.25, 1.5, 1.9][k]
	s.height = s.radius * 2
	s.radial_segments = 6
	s.rings = 3
	m.mesh = s
	m.material_override = Efectos.mat([Color("4ac8ff"), Color("6aff6a"), Color("ffcc3a"), Color("ff4ad0")][k], 1.0)
	m.position = Vector3(x, 0.4, z)
	j.add_child(m)
	almas.append({"m": m, "v": v, "sp": 0.0})

func _tick_almas(dt: float):
	if almas.is_empty():
		volar = false
		return
	if not volar or j.P.down:
		return
	var meta_ := Vector3(j.P.x, j.P.y + 1.1, j.P.z)
	for i in range(almas.size() - 1, -1, -1):
		var a = almas[i]
		a.sp = minf(34, a.sp + dt * (16 + (i % 7) * 3))
		var v: Vector3 = meta_ - a.m.position
		if v.length() < 0.5 + a.sp * dt:
			j._exp(a.v)
			a.m.queue_free()
			almas.remove_at(i)
		else:
			a.m.position += v.normalized() * a.sp * dt

func linea() -> String:
	match h.s:
		0:
			return "Oleada %d · prepárate: %d s" % [h.w, ceili(h.t)]
		1:
			return "Oleada %d%s · quedan %d" % [h.w, " · jefe en el campo" if h.boss else "", h.left + j.enemigos.values().filter(func(e): return not e.T.has("boss")).size()]
		2:
			return "Recogiendo almas"
	return "Has resistido"
