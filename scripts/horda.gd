extends RefCounted
# Modo Horda (horda.js): mapa abierto con río, puentes, montañas y ruinas; veinte oleadas y cuatro jefes
const Efectos = preload("res://scripts/efectos.gd")
const Aldea = preload("res://scripts/aldea.gd")
const Vida = preload("res://scripts/vida.gd")
const Roca = preload("res://scripts/roca.gd")
const Nivel = preload("res://scripts/nivel.gd")
const Clima = preload("res://scripts/clima.gd")
const Vegetacion = preload("res://scripts/vegetacion.gd")
const T = 3.0
const N := 20
const JEFES := {5: "sepulturero", 10: "novia", 15: "arbol", 20: "rey"}
const NOMBRES := ["Llanura de las Ánimas en Pena", "Vega del Río de Sangre", "Campo de los Mil Cirios Apagados", "Valle de la Guardia Muerta", "Páramo de los Ahorcados", "Llano de las Fosas Abiertas", "Ribera de los Ahogados", "Tierra que Grita"]

var j
var h = null        # {w, s, t, left, sp, boss}
const VENDEDORES := {"Blacksmith": "herrero", "Inn": "posadera", "House_2": "buhonero"}
const RADIO_ALDEA := 20.0   # de la plaza a cada casa: mucho sitio para moverse
var _pisadas := {}  # por dónde pasan los caminos (no crece nada encima)
var almas := []
var volar := false
var botin_jefe := false
var fin := 0.0

func _init(juego):
	j = juego

static func planta_de(w: int) -> int:
	return mini(12, 1 + (w - 1) / 2)

func empezar(oleada := 1):
	h = {"w": oleada, "s": 0, "t": 14.0, "left": 0, "sp": 0.0, "boss": false, "lag": 0.0, "q": 0.0,
		"c": 0, "ct": randf_range(25.0, 50.0), "dur": 1.0, "cd": 0.0,
		"lad": 0.0, "plad": randf_range(20.0, 45.0)}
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
	Gen.colinas = []
	Gen.hundido = {}
	const W := 42
	const H := 42
	const CEN := W / 2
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
	var mid = W * (R.r(0.19, 0.22) if R.f() < 0.5 else R.r(0.78, 0.81))
	var ph = R.f() * 6
	var fr = R.r(0.1, 0.15)
	var amp = R.r(1.2, 2.2)
	var rv = func(b): return mid + sin(b * fr + ph) * amp + sin(b * 0.05 + ph * 2)
	var celda = func(a: int, b: int) -> Vector2i: return Vector2i(a, b) if vert else Vector2i(b, a)
	var dentro = func(c: Vector2i) -> bool: return c.x >= 0 and c.y >= 0 and c.x < W and c.y < H
	for b in W:
		var lo = int(floor(minf(rv.call(b), rv.call(b - 1))))   # estrecha: se salta
		var hi = int(floor(maxf(rv.call(b), rv.call(b - 1))))
		for a in range(lo, hi + 1):
			var c: Vector2i = celda.call(a, b)
			if dentro.call(c):
				if g.grid[c.y * W + c.x] == 0:
					g.lava[c.y * W + c.x] = true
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
			g.lava.erase(c.y * W + c.x)
			celdas.append(c)
		puentes.append({"cells": celdas, "dx": 1 if vert else 0, "dy": 0 if vert else 1})
	var centro := Vector2(CEN, CEN)
	var aldea := Vector2(CEN + 0.5, CEN + 0.5)   # en el centro, con el altar en medio de la plaza
	var montes := []
	var t := 0
	while t < 400 and montes.size() < 3:
		t += 1
		var rad = R.r(2.3, 3.8)
		var p = Vector2(R.r(6, W - 7), R.r(6, H - 7))
		if p.distance_to(centro) < rad + 6 or p.distance_to(aldea) < rad + 10 or montes.any(func(m): return m.p.distance_to(p) < m.r + rad + 4):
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
	while t < 500 and ruinas.size() < 3:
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
		if not libre or m.distance_to(centro) < 7 or m.distance_to(aldea) < 11 or ruinas.any(func(q): return absf(q.x0 + q.w / 2.0 - m.x) < (q.w + w) / 2.0 + 4 and absf(q.y0 + q.h / 2.0 - m.y) < (q.h + hh) / 2.0 + 4):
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
	var si := CEN
	var sj := CEN
	var hallado = false
	for d in 20:
		for y in range(CEN - d, CEN + 1 + d):
			for x in range(CEN - d, CEN + 1 + d):
				if hallado:
					continue
				var ok = true
				for b in range(-2, 3):
					for a in range(-2, 3):
						if g.at(x + a, y + b) != 0 or g.lava.has((y + b) * W + x + a):
							ok = false
				if ok:
					si = x
					sj = y
					hallado = true
	for k in g.lava:    # la lava se puede pisar (quemándose) y saltar
		g.grid[k] = 0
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
			g.lava.erase(k)
	var r = {"id": 0, "kind": "horda", "shape": "horda", "x0": 0, "y0": 0, "x1": W - 1, "y1": H - 1, "x": (si + 0.5) * T, "z": (sj + 0.5) * T, "h": 9.0, "cols": [], "spikes": [], "traps": [], "lava": [], "gas": 0, "links": []}
	r.cols.append({"x": r.x, "z": r.z, "r": 1.6, "t": "altar"})
	# la aldea: casas alrededor de una plaza con hoguera
	var plaza := aldea * T
	var casas := []
	var cosas := []
	var puestos := []
	if aldea.x > 0:
		var orden := ["Inn", "House_1", "Blacksmith", "House_2", "Bell_Tower", "House_1", "Mill", "Stable"]
		var giro0: float = R.f() * TAU
		for n in orden.size():
			var a: float = giro0 + n * TAU / orden.size()
			var p := plaza + Vector2(sin(a), cos(a)) * RADIO_ALDEA
			if g.cell_at(p.x, p.y) != 0:
				continue
			var mira: float = atan2(plaza.x - p.x, plaza.y - p.y) + Aldea.GIRO.get(orden[n], 0.0)
			casas.append({"m": orden[n], "x": p.x, "z": p.y, "a": mira})
			if VENDEDORES.has(orden[n]):
				var hacia: Vector2 = (plaza - p).normalized()
				var q: Vector2 = p + hacia * (Aldea.radio(orden[n]) + 1.0)
				puestos.append({"q": VENDEDORES[orden[n]], "x": q.x, "z": q.y, "a": atan2(hacia.x, hacia.y)})
				r.cols.append({"x": q.x, "z": q.y, "r": 0.6, "t": "puesto", "q": VENDEDORES[orden[n]]})
				# su puesto de mercado, al lado
				var junto: Vector2 = q + Vector2(-hacia.y, hacia.x) * 2.6
				if g.cell_at(junto.x, junto.y) == 0:
					cosas.append({"m": "MarketStand_1" if n % 2 else "MarketStand_2", "x": junto.x, "z": junto.y, "a": atan2(hacia.x, hacia.y)})
					r.cols.append({"x": junto.x, "z": junto.y, "r": 1.3, "t": "casa"})
			r.cols.append({"x": p.x, "z": p.y, "r": Aldea.radio(orden[n]), "t": "casa"})
		var fuego_ := plaza + Vector2(11.0, -3.0)
		cosas.append({"m": "Bonfire_Lit", "x": fuego_.x, "z": fuego_.y, "a": 0.0})
		r.cols.append({"x": fuego_.x, "z": fuego_.y, "r": 1.0, "t": "casa"})
		var pozo_ := plaza + Vector2(-12.0, -5.0)
		cosas.append({"m": "Well", "x": pozo_.x, "z": pozo_.y, "a": 0.0})
		r.cols.append({"x": pozo_.x, "z": pozo_.y, "r": 0.9, "t": "casa"})
		# el resto, fuera del corro de casas: la plaza queda despejada
		var sueltas := [["MarketStand_1", 1.8], ["MarketStand_2", 1.5], ["Cart", 1.6], ["Barrel", 0.5], ["Barrel", 0.5], ["Crate", 0.5], ["Crate", 0.5], ["Hay", 0.4], ["Hay", 0.4], ["Bench_1", 1.0], ["Cauldron", 0.8], ["Bags", 0.6]]
		for n in sueltas.size():
			var a: float = giro0 + (n % 8 + 0.5) * TAU / 8.0 + (n / 8) * 0.14
			var p := plaza + Vector2(sin(a), cos(a)) * (RADIO_ALDEA + 2.0 + (n % 3))
			if g.cell_at(p.x, p.y) != 0:
				continue
			cosas.append({"m": sueltas[n][0], "x": p.x, "z": p.y, "a": a + PI})
			r.cols.append({"x": p.x, "z": p.y, "r": sueltas[n][1], "t": "casa"})
	# colinas a las que se puede subir
	var inicio := Vector2((si + 0.5) * T, (sj + 0.5) * T)
	var RH = Azar.new(Azar.hash2(seed_ ^ 0x51ab, 313))
	var colinas := []
	for intento_ in 1500:
		if colinas.size() >= 4:
			break
		var rb: float = RH.r(8.0, 14.0)
		var p := Vector2(RH.r(4.0, W - 5.0) * T, RH.r(4.0, H - 5.0) * T)
		if p.distance_to(inicio) < rb + 5 or (aldea.x > 0 and p.distance_to(plaza) < rb + 25):
			continue
		if colinas.any(func(c): return Vector2(c.x, c.z).distance_to(p) < c.rb + rb * 0.7):
			continue
		var limpia := true
		for y in range(int((p.y - rb) / T), int((p.y + rb) / T) + 1):
			for x in range(int((p.x - rb) / T), int((p.x + rb) / T) + 1):
				if Vector2((x + 0.5) * T, (y + 0.5) * T).distance_to(p) < rb and (g.at(x, y) != 0 or g.lava.has(y * W + x) or puente.has(y * W + x)):
					limpia = false
		if limpia:
			colinas.append({"x": p.x, "z": p.y, "rt": rb * 0.3, "rb": rb, "h": rb * RH.r(0.19, 0.25)})
	Gen.colinas = colinas
	var ocupado := func(x: float, z: float) -> bool:
		return (aldea.x > 0 and Vector2(x, z).distance_to(plaza) < RADIO_ALDEA + 8.0) or colinas.any(func(c): return Vector2(c.x - x, c.z - z).length() < c.rb + 1.0)
	var B = D.BIOMES[g.biome]
	t = 0
	while t < 900 and r.cols.size() < 55:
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
		if ocupado.call(x, z):
			continue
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
	while intento < 900 and traps.size() < 18:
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
		if g.at(i, y) != 0 or ocupado.call(x, z) or puente.has(y * W + i) or cerca or Vector2(i - si, y - sj).length() <= 6 or r.cols.any(func(c): return Vector2(c.x - x, c.z - z).length() < c.r + 1.6) or traps.any(func(q): return Vector2(q.x - x, q.z - z).length() < 7):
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
	g.start = {"x": (si + 0.5) * T, "z": (sj + 0.5) * T + 7.5, "yaw": 0.0}
	var hondo := {}
	for k in rio:
		if not puente.has(k):
			hondo[Vector2i(k % W, k / W)] = true
	Gen.hundido = hondo
	g.set_meta("rio", rio)
	g.set_meta("ruina", ruina)
	g.set_meta("puentes", puentes)
	var arboles := []
	var RA = Azar.new(Azar.hash2(seed_ ^ 0x7ee, 911))
	for intento_ in 2500:
		if arboles.size() >= 60:
			break
		var x: float = RA.r(3.0, W - 4.0) * T
		var z: float = RA.r(3.0, H - 4.0) * T
		var p := Vector2(x, z)
		if g.cell_at(x, z) != 0 or p.distance_to(inicio) < 8.0 or (aldea.x > 0 and p.distance_to(plaza) < RADIO_ALDEA + 8.0):
			continue
		if [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)].any(func(d): return g.lava_at(x + d.x * 2.0, z + d.y * 2.0) or puente.has(int((z + d.y * 3.0) / T) * W + int((x + d.x * 3.0) / T))):
			continue
		if r.cols.any(func(c): return Vector2(c.x, c.z).distance_to(p) < c.r + 2.4):
			continue
		var tipo: int = 3 if rio.has(int(z / T) * W + int(x / T)) else [0, 0, 0, 1, 1, 1, 2, 2, 3][int(RA.f() * 9)]
		arboles.append({"x": x, "z": z, "tipo": tipo, "s": RA.r(0.85, 1.5), "a": RA.f() * TAU})
		r.cols.append({"x": x, "z": z, "r": 0.45, "t": "casa"})
	g.set_meta("arboles", arboles)
	g.set_meta("montes", montes)
	g.set_meta("plaza", plaza if aldea.x > 0 else null)
	g.set_meta("casas", casas)
	g.set_meta("puestos", puestos)
	g.set_meta("cosas", cosas)
	g.set_meta("puente", puente)
	return g

# decorado propio de la Horda: lava, puentes, ruinas, montañas, colinas, bosque del borde y aldea
const LAVA := """shader_type spatial;
render_mode unshaded,cull_disabled;
varying vec3 w;
float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1.,0.)),f.x),mix(h(i+vec2(0.,1.)),h(i+vec2(1.,1.)),f.x),f.y);}
float olas(vec2 p){return sin(p.x*1.6+TIME*1.1)*sin(p.y*1.3-TIME*.8);}
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;VERTEX.y+=olas(w.xz)*.05;}
void fragment(){
	vec2 p=w.xz*.55;
	vec2 q=p+vec2(n(p+TIME*.11),n(p+7.-TIME*.09))*1.6;
	float c=n(q*1.3+vec2(TIME*.05,0.));
	float grieta=1.-smoothstep(0.,.13,abs(c-.5));
	float hondo=n(q*.6-TIME*.07);
	vec3 col=mix(vec3(.11,.012,.0),vec3(.85,.14,.005),smoothstep(.35,.75,hondo));
	col=mix(col,vec3(.05,.014,.008),smoothstep(.55,.75,n(q*2.2+3.))*.85);
	col+=vec3(2.6,.95,.08)*grieta*(.7+.3*sin(TIME*2.+c*20.));
	ALBEDO=col;
}"""
# pared del cauce: roca negra arriba y resplandor junto a la lava
const PARED := """shader_type spatial;
render_mode unshaded,cull_disabled;
varying vec3 w;
float h(vec2 p){return fract(sin(dot(p,vec2(41.3,289.1)))*24634.6);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1.,0.)),f.x),mix(h(i+vec2(0.,1.)),h(i+vec2(1.,1.)),f.x),f.y);}
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	float a=clamp(-w.y/.75,0.,1.);
	float g=n(vec2((w.x+w.z)*2.3,w.y*7.));
	vec3 roca=vec3(.028,.016,.012)*(.5+g);
	ALBEDO=roca+vec3(1.5,.32,.01)*pow(a,3.)*(.6+.6*g)+vec3(.09,.035,.015)*(1.-smoothstep(0.,.08,a));
}"""

func _instancia(nivel: Node3D, malla: Mesh, mat: Material, pos: Vector3, giro := 0.0, escala := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malla
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = giro
	mi.scale = escala
	nivel.add_child(mi)
	return mi

func _caja(nivel: Node3D, tam: Vector3, pos: Vector3, mat: Material, giro := 0.0):
	var m := BoxMesh.new()
	m.size = tam
	_instancia(nivel, m, mat, pos, giro)

func _cono(nivel: Node3D, rad: float, alto: float, pos: Vector3, mat: Material, lados := 7):
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = rad
	m.height = alto
	m.radial_segments = lados
	_instancia(nivel, m, mat, pos)

func _mate(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m

# montaña de roca quebrada, distinta cada una
func _monte(nivel: Node3D, x: float, z: float, rad: float, alto: float, mat: Material, semilla: int):
	var az := RandomNumberGenerator.new()
	az.seed = semilla
	const L := 13
	var anillos := []
	for n in 6:
		var k: float = n / 5.0
		var fila := []
		for i in L:
			var a: float = i * TAU / L + az.randf_range(-0.12, 0.12)
			var q: float = rad * pow(1.0 - k, 0.8) * az.randf_range(0.78, 1.18) + 0.25
			fila.append(Vector3(x + sin(a) * q, alto * k * az.randf_range(0.86, 1.1), z + cos(a) * q))
		anillos.append(fila)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var cima := Vector3(x, alto * 1.06, z)
	for n in 5:
		for i in L:
			var j2 := (i + 1) % L
			for v in [anillos[n][i], anillos[n + 1][i], anillos[n][j2], anillos[n][j2], anillos[n + 1][i], anillos[n + 1][j2]]:
				st.add_vertex(v)
	for i in L:
		for v in [anillos[5][i], cima, anillos[5][(i + 1) % L]]:
			st.add_vertex(v)
	st.generate_normals()
	_instancia(nivel, st.commit(), mat, Vector3.ZERO)

func _colina(nivel: Node3D, c: Dictionary, mat: Material):
	const ANILLOS := 16
	const L := 48
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var punto := func(n: int, i: int) -> Vector3:
		var q: float = c.rb * n / float(ANILLOS)
		var a: float = i * TAU / L
		var x: float = c.x + sin(a) * q
		var z: float = c.z + cos(a) * q
		return Vector3(x, Gen.alto(x, z) + 0.012, z)
	for n in ANILLOS:
		for i in L:
			for v in [punto.call(n, i), punto.call(n + 1, i), punto.call(n, i + 1), punto.call(n, i + 1), punto.call(n + 1, i), punto.call(n + 1, i + 1)]:
				var tono: float = 0.75 + 0.25 * (v.y / c.h)
				st.set_color(Color(tono, tono, tono))
				st.set_uv(Vector2(v.x, v.z) / 6.0)
				st.add_vertex(v)
	st.generate_normals()
	st.generate_tangents()
	var m: StandardMaterial3D = mat.duplicate()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_instancia(nivel, st.commit(), m, Vector3.ZERO)

func decorar(nivel: Node3D, F: Gen):
	var W = F.W
	var B = D.BIOMES[F.biome]
	var rio: Dictionary = F.get_meta("rio")
	var ruina: Dictionary = F.get_meta("ruina")
	var puente: Dictionary = F.get_meta("puente")
	var piedra := _mate(Color8(int(B.stone[0]), int(B.stone[1]), int(B.stone[2])))
	var roca_osc := _mate(Color8(int(B.stone[0]), int(B.stone[1]), int(B.stone[2])).darkened(0.45))
	var madera := _mate(Color("5a3a20"))
	var suelo := "%d_floor" % F.biome
	if not FileAccess.file_exists("res://datos/texturas/%s.png" % suelo):
		suelo = "%d_wall" % F.biome
	var tierra: StandardMaterial3D = Nivel.material(suelo, 0.95)
	var vida: Node3D = Vida.new()
	nivel.add_child(vida)
	var az := RandomNumberGenerator.new()
	az.seed = F.W * 31 + rio.size() * 7 + ruina.size()

	# lava, con su orilla de rocas, su luz y sus brasas
	var lava := ShaderMaterial.new()
	lava.shader = Shader.new()
	lava.shader.code = LAVA
	var placa := PlaneMesh.new()
	placa.size = Vector2(T, T)
	placa.subdivide_width = 5
	placa.subdivide_depth = 5
	var pared := ShaderMaterial.new()
	pared.shader = Shader.new()
	pared.shader.code = PARED
	var muro := QuadMesh.new()
	muro.size = Vector2(T, 0.8)
	# todo el río va hundido, también bajo los puentes y donde sigue fuera del campo
	for k in rio:
		var x: float = (k % W + 0.5) * T
		var z: float = (k / W + 0.5) * T
		_instancia(nivel, placa, lava, Vector3(x, -0.62, z))
		for d in Gen.DIRS:
			var i: int = k % W + d[0]
			var y: int = k / W + d[1]
			if i >= 0 and y >= 0 and i < W and y < F.H and rio.has(y * W + i):
				continue
			_instancia(nivel, muro, pared, Vector3(x + d[0] * T * 0.5, -0.39, z + d[1] * T * 0.5), PI / 2 if d[0] != 0 else 0.0)
	var rocas: ArrayMesh = Roca.malla()
	var n_lava := 0
	for k in F.lava:
		var x: float = (k % W + 0.5) * T
		var z: float = (k / W + 0.5) * T
		for d in Gen.DIRS:
			var v: int = k + d[0] + d[1] * W
			if F.lava.has(v) or puente.has(v) or F.grid[v] != 0:
				continue
			for o in [-1.0, 0.0, 1.0]:
				var s: float = az.randf_range(0.16, 0.34)
				_instancia(nivel, rocas, roca_osc, Vector3(x + d[0] * T * 0.52 + absf(d[1]) * o, s * 0.2, z + d[1] * T * 0.52 + absf(d[0]) * o), az.randf() * TAU, Vector3(s * 1.4, s, s * 1.4))
		if n_lava % 4 == 0 and n_lava < 56:
			vida.luz(Vector3(x, 0.45, z), Color(1.0, 0.38, 0.08), 2.4, 10.0, 3.0)
			vida.particulas(Vector3(x, -0.4, z), 14, Vector3(1.6, 0.05, 1.6), Color(1.0, 0.5, 0.12), Vector3(0, 0.55, 0), 0.11, 3.0)
		n_lava += 1

	for b in F.get_meta("puentes"):
		for c in b.cells:
			var centro := Vector3((c.x + 0.5) * T, 0, (c.y + 0.5) * T)
			_caja(nivel, Vector3(T * 1.04, 0.08, T * 1.04), centro + Vector3(0, 0.03, 0), madera)
			for o in [-1.2, 1.2]:   # vigas y pilotes que bajan hasta la lava
				_caja(nivel, Vector3(T if b.dx else 0.22, 0.22, 0.22 if b.dx else T), centro + Vector3(b.dy * o, -0.1, b.dx * o), madera)
				_caja(nivel, Vector3(0.24, 0.75, 0.24), centro + Vector3(b.dy * o, -0.45, b.dx * o), madera)
			for o in [-1.35, 1.35]:
				_caja(nivel, Vector3(T if b.dx else 0.12, 0.12, 0.12 if b.dx else T), centro + Vector3(b.dy * o, 1.0, b.dx * o), madera)
				_caja(nivel, Vector3(0.14, 1.1, 0.14), centro + Vector3(b.dy * o, 0.5, b.dx * o), madera)

	# muros en ruinas: sillares con textura, desmochados y con cascotes al pie
	var sillar: StandardMaterial3D = Nivel.material("%d_wall" % F.biome, 0.95).duplicate()
	sillar.uv1_triplanar = true
	sillar.uv1_world_triplanar = true
	sillar.uv1_scale = Vector3.ONE * 0.45
	var cascote: ArrayMesh = Roca.malla()
	for k in ruina:
		var alto = 1.3 + float(Azar.hash2(k, 7) % 250) / 100.0
		var cx: float = (k % W + 0.5) * T
		var cz: float = (k / W + 0.5) * T
		var hiladas := maxi(2, roundi(alto / 0.55))
		var h: float = alto / hiladas
		for n in hiladas:
			var arriba: bool = n == hiladas - 1
			for a in 2:
				for b in 2:
					if arriba and az.randf() < 0.45:
						continue
					var tam := Vector3(T * 0.49 * az.randf_range(0.9, 1.0), h * 0.95, T * 0.49 * az.randf_range(0.9, 1.0))
					var q := Vector3(cx + (a - 0.5) * T * 0.5 + az.randf_range(-0.05, 0.05), (n + 0.5) * h, cz + (b - 0.5) * T * 0.5 + az.randf_range(-0.05, 0.05))
					_caja(nivel, tam, q, sillar, az.randf_range(-0.05, 0.05))
		for i in 3:
			var s := az.randf_range(0.14, 0.34)
			var a := az.randf() * TAU
			_instancia(nivel, cascote, roca_osc, Vector3(cx + sin(a) * T * 0.62, s * 0.3, cz + cos(a) * T * 0.62), a, Vector3(s, s, s))

	var n_monte := 0
	for m in F.get_meta("montes"):
		var cx: float = m.p.x * T
		var cz: float = m.p.y * T
		_monte(nivel, cx, cz, m.r * T * 1.02, m.r * T * 1.7, piedra, 100 + n_monte)
		_monte(nivel, cx + m.r * T * 0.5, cz - m.r * T * 0.35, m.r * T * 0.6, m.r * T * 1.05, roca_osc, 200 + n_monte)
		for i in 9:
			var a := i * TAU / 9.0 + az.randf()
			var s := az.randf_range(0.5, 1.3)
			_instancia(nivel, rocas, roca_osc, Vector3(cx + sin(a) * m.r * T, s * 0.3, cz + cos(a) * m.r * T), az.randf() * TAU, Vector3(s, s, s))
		n_monte += 1

	for c in Gen.colinas:
		_colina(nivel, c, tierra)
		for i in 5:   # peñascos a media ladera
			var a := az.randf() * TAU
			var q: float = c.rb * az.randf_range(0.35, 0.85)
			var s := az.randf_range(0.12, 0.34)
			var p := Vector3(c.x + sin(a) * q, 0, c.z + cos(a) * q)
			_instancia(nivel, rocas, roca_osc, Gen.sube(p + Vector3(0, s * 0.2, 0)), az.randf() * TAU, Vector3(s, s, s))

	_aldea(nivel, F, vida, tierra, madera)
	_caminos(nivel, F, vida, madera, roca_osc)
	_vegetacion(nivel, F, vida, az)
	var clima: Node3D = Clima.new()
	clima.j = j
	nivel.add_child(clima)
	# luciérnagas y motas por todo el campo
	for i in 14:
		var p := Vector3(az.randf_range(5, W - 5) * T, 1.3, az.randf_range(5, F.H - 5) * T)
		vida.particulas(Gen.sube(p), 14, Vector3(5, 0.8, 5), Color(0.75, 1.0, 0.35), Vector3(0, 0.02, 0), 0.09, 5.0)

func _aldea(nivel: Node3D, F: Gen, vida: Node3D, tierra: Material, madera: Material):
	var plaza = F.get_meta("plaza")
	if plaza == null:
		return
	var centro := Vector3(plaza.x, 0, plaza.y)
	var disco := CylinderMesh.new()
	disco.top_radius = RADIO_ALDEA - 4.0
	disco.bottom_radius = RADIO_ALDEA - 4.0
	disco.height = 0.02
	disco.radial_segments = 40
	var suelo: StandardMaterial3D = tierra.duplicate()
	suelo.albedo_color = Color(1.25, 1.05, 0.82)
	suelo.uv1_scale = Vector3(12, 12, 1)
	_instancia(nivel, disco, suelo, centro + Vector3(0, 0.015, 0))
	var n := 0
	for c in F.get_meta("casas"):
		var p := Vector3(c.x, 0, c.z)
		Aldea.poner(nivel, c.m, p, c.a, Aldea.ESCALA)
		var hacia := (centro - p).normalized()
		var puerta := p + hacia * (Aldea.radio(c.m) + 0.4)
		vida.luz(puerta + Vector3(0, 2.3, 0), Color(1.0, 0.66, 0.3), 1.6, 9.0, 4.0)
		if n % 2 == 0:   # humo de las chimeneas
			vida.particulas(p + Vector3(0, 9.2, 0), 18, Vector3(0.3, 0.1, 0.3), Color(0.32, 0.3, 0.3, 0.45), Vector3(0.12, 0.45, 0.05), 1.5, 6.0, false)
		n += 1
	for c in F.get_meta("cosas"):
		Aldea.poner(nivel, c.m, Vector3(c.x, 0, c.z), c.a, Aldea.ESCALA_COSAS if c.m != "Bonfire_Lit" else 5.5)
	# quien vende, a la puerta de su casa, con su nombre encima
	for v in F.get_meta("puestos"):
		var q := Vector3(v.x, 0, v.z)
		nivel._persona("huesero" if v.q == "buhonero" else "mercader", q, v.a)
		var cartel := Label3D.new()
		cartel.text = D.t({"herrero": "Herrero", "posadera": "Posadera", "buhonero": "Buhonero"}[v.q])
		cartel.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		cartel.font_size = 64
		cartel.pixel_size = 0.006
		cartel.outline_size = 14
		cartel.no_depth_test = true      # que las casas no lo tapen
		cartel.render_priority = 6
		cartel.outline_render_priority = 5
		cartel.modulate = Color(1.0, 0.84, 0.45)
		cartel.position = q + Vector3(0, 2.9, 0)
		nivel.add_child(cartel)
		vida.luz(q + Vector3(0, 2.2, 0) + Vector3(sin(v.a), 0, cos(v.a)) * 0.9, Color(1.0, 0.7, 0.35), 1.8, 6.0, 5.0)
	# la hoguera de la plaza
	var fuego_ := centro + Vector3(11.0, 0, -3.0)
	vida.luz(fuego_ + Vector3(0, 1.8, 0), Color(1.0, 0.52, 0.18), 5.0, 20.0, 9.0)
	vida.particulas(fuego_ + Vector3(0, 0.9, 0), 40, Vector3(0.55, 0.15, 0.55), Color(1.0, 0.55, 0.12), Vector3(0, 2.2, 0), 0.6, 0.9)
	vida.particulas(fuego_ + Vector3(0, 2.2, 0), 30, Vector3(0.7, 0.3, 0.7), Color(1.0, 0.7, 0.25), Vector3(0, 1.1, 0), 0.1, 3.0)
	vida.luz(centro + Vector3(0, 3.5, 0), Color(1.0, 0.85, 0.55), 1.6, 14.0, 3.0)
	# guirnaldas de farolillos entre postes
	var luz := StandardMaterial3D.new()
	luz.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	luz.albedo_color = Color(2.8, 1.7, 0.6)
	var bola := SphereMesh.new()
	bola.radius = 0.13
	bola.height = 0.3
	var postes := []
	for i in 10:
		var a := (i + 0.5) * TAU / 10.0
		var p := centro + Vector3(sin(a), 0, cos(a)) * 17.5
		postes.append(p)
		_caja(nivel, Vector3(0.18, 3.6, 0.18), p + Vector3(0, 1.8, 0), madera)
		vida.luz(p + Vector3(0, 3.1, 0), Color(1.0, 0.72, 0.36), 0.8, 6.0, 5.0)
	for i in 10:
		if i == 4 or i == 9:   # dos entradas sin guirnalda
			continue
		for q in range(1, 10):
			var k := q / 10.0
			var p: Vector3 = postes[i].lerp(postes[(i + 1) % 10], k) + Vector3(0, 3.5 - sin(k * PI) * 0.6, 0)
			_instancia(nivel, bola, luz, p)
	vida.particulas(centro + Vector3(0, 2.0, 0), 50, Vector3(20, 1.4, 20), Color(1.0, 0.82, 0.4), Vector3(0, 0.03, 0), 0.08, 6.0)

# ---------- caminos: de la plaza a la entrada, a los puentes y a lo alto de las colinas
func _ruta(a: AStarGrid2D, W: int, desde: Vector2, hasta: Vector2) -> PackedVector2Array:
	var libre := func(p: Vector2) -> Vector2i:
		var c := Vector2i(clampi(int(p.x / T), 0, W - 1), clampi(int(p.y / T), 0, W - 1))
		for r in 8:
			for y in range(-r, r + 1):
				for x in range(-r, r + 1):
					var q := c + Vector2i(x, y)
					if a.is_in_boundsv(q) and not a.is_point_solid(q):
						return q
		return c
	var pts := PackedVector2Array()
	for c in a.get_id_path(libre.call(desde), libre.call(hasta)):
		pts.append(Vector2((c.x + 0.5) * T, (c.y + 0.5) * T))
	for pasada in 3:   # suavizado
		for i in range(1, pts.size() - 1):
			pts[i] = (pts[i - 1] + pts[i] * 2.0 + pts[i + 1]) / 4.0
	return pts

func _caminos(nivel: Node3D, F: Gen, vida: Node3D, madera: Material, piedra: Material):
	_pisadas = {}
	var plaza = F.get_meta("plaza")
	if plaza == null:
		return
	var W: int = F.W
	var puente: Dictionary = F.get_meta("puente")
	var a := AStarGrid2D.new()
	a.region = Rect2i(0, 0, W, F.H)
	a.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	a.update()
	for y in F.H:
		for x in W:
			var k: int = y * W + x
			var p := Vector2((x + 0.5) * T, (y + 0.5) * T)
			var tapado: bool = F.grid[k] != 0 or F.lava.has(k)
			if not tapado and p.distance_to(plaza) > 12.0:
				tapado = F.rooms[0].cols.any(func(c): return Vector2(c.x, c.z).distance_to(p) < c.r + 0.8)
			a.set_point_solid(Vector2i(x, y), tapado)
	var destinos := [Vector2(F.start.x, F.start.z)]
	for b in F.get_meta("puentes"):
		if not b.cells.is_empty():
			var c = b.cells[b.cells.size() / 2]
			destinos.append(Vector2((c.x + 0.5) * T, (c.y + 0.5) * T))
	for c in Gen.colinas:
		destinos.append(Vector2(c.x, c.z))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var az := RandomNumberGenerator.new()
	az.seed = W * 977 + destinos.size()
	var losa := CylinderMesh.new()
	losa.top_radius = 0.34
	losa.bottom_radius = 0.4
	losa.height = 0.06
	losa.radial_segments = 6
	var pisadas := _pisadas
	var farolas := []
	var luz := StandardMaterial3D.new()
	luz.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	luz.albedo_color = Color(2.8, 1.7, 0.6)
	var marron := Color(0.42, 0.28, 0.16)
	for meta_ in destinos:
		var pts := _ruta(a, W, plaza, meta_)
		var recorrido := 0.0
		for i in pts.size() - 1:
			var largo := pts[i].distance_to(pts[i + 1])
			var n := maxi(1, int(ceil(largo / 0.75)))
			var dir := (pts[i + 1] - pts[i]).normalized()
			var lado := dir.orthogonal()
			for s in n:
				var p0 := pts[i].lerp(pts[i + 1], s / float(n))
				var p1 := pts[i].lerp(pts[i + 1], (s + 1) / float(n))
				var casilla := Vector2i(p0 * 2.0 / T)
				if pisadas.has(casilla) or F.lava_at(p0.x, p0.y):
					continue
				var alza: float = 0.09 if puente.has(int(p0.y / T) * W + int(p0.x / T)) else 0.028
				var v := func(p: Vector2, o: float, alfa: float):
					var q: Vector2 = p + lado * o
					st.set_color(Color(marron, alfa))
					st.set_uv(q / 3.0)
					st.set_normal(Vector3.UP)
					st.add_vertex(Vector3(q.x, Gen.alto(q.x, q.y) + alza, q.y))
				for tira in [[-1.5, 0.0, -0.8, 0.95], [-0.8, 0.95, 0.8, 0.95], [0.8, 0.95, 1.5, 0.0]]:
					for q in [[p0, tira[0], tira[1]], [p1, tira[0], tira[1]], [p0, tira[2], tira[3]], [p0, tira[2], tira[3]], [p1, tira[0], tira[1]], [p1, tira[2], tira[3]]]:
						v.call(q[0], q[1], q[2])
				recorrido += largo / n
				if az.randf() < 0.55:
					var q: Vector2 = p0 + lado * az.randf_range(-0.6, 0.6)
					var sc := az.randf_range(0.6, 1.2)
					_instancia(nivel, losa, piedra, Vector3(q.x, Gen.alto(q.x, q.y) + alza, q.y), az.randf() * TAU, Vector3(sc, 1, sc * az.randf_range(0.7, 1.0)))
				if recorrido > 13.0 and farolas.size() < 16:
					recorrido = 0.0
					var q: Vector2 = p0 + lado * 1.7
					if F.cell_at(q.x, q.y) == 0 and not F.lava_at(q.x, q.y) and q.distance_to(plaza) > 22.0 and not farolas.any(func(f): return f.distance_to(q) < 9.0):
						farolas.append(q)
						var base_ := Vector3(q.x, Gen.alto(q.x, q.y), q.y)
						_caja(nivel, Vector3(0.14, 2.4, 0.14), base_ + Vector3(0, 1.2, 0), madera)
						_caja(nivel, Vector3(0.26, 0.32, 0.26), base_ + Vector3(0, 2.55, 0), luz)
						vida.luz(base_ + Vector3(0, 2.6, 0), Color(1.0, 0.68, 0.32), 1.5, 8.0, 5.0)
		for i in pts.size() - 1:   # los tramos ya trazados no se repiten
			for s in 6:
				pisadas[Vector2i(pts[i].lerp(pts[i + 1], s / 6.0) * 2.0 / T)] = true
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	var ruido := FastNoiseLite.new()
	ruido.frequency = 0.08
	var tex := NoiseTexture2D.new()
	tex.noise = ruido
	tex.seamless = true
	tex.color_ramp = Gradient.new()
	tex.color_ramp.set_color(0, Color(0.55, 0.55, 0.55))
	tex.color_ramp.set_color(1, Color(1.15, 1.1, 1.0))
	m.albedo_texture = tex
	_instancia(nivel, st.commit(), m, Vector3.ZERO)

func _vegetacion(nivel: Node3D, F: Gen, vida: Node3D, az: RandomNumberGenerator):
	var W: int = F.W
	var plaza = F.get_meta("plaza")
	var rio: Dictionary = F.get_meta("rio")
	var ruina: Dictionary = F.get_meta("ruina")
	var puente: Dictionary = F.get_meta("puente")
	var sitio := func(p: Vector3, giro: float, s: float) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, giro).scaled(Vector3.ONE * s), Gen.sube(p))
	# árboles sueltos (con choque) y el bosque cerrado del borde
	var mallas := []
	for tipo in 4:
		mallas.append([Vegetacion.arbol(tipo, 11 + tipo), Vegetacion.arbol(tipo, 57 + tipo)])
	var grupos := {}
	for a in F.get_meta("arboles"):
		var k := Vector2i(a.tipo, int(a.x * 7) % 2)
		grupos.get_or_add(k, []).append(sitio.call(Vector3(a.x, -0.05, a.z), a.a, a.s))
	for y in F.H:
		for x in W:
			var k: int = y * W + x
			if F.grid[k] >= 0 or rio.has(k) or ruina.has(k):
				continue
			if Gen.DIRS.any(func(d): return F.at(x + d[0], y + d[1]) == 0):
				for n in 2:
					var p := Vector3((x + 0.5) * T + az.randf_range(-1.1, 1.1), 0, (y + 0.5) * T + az.randf_range(-1.1, 1.1))
					var tipo := 1 if az.randf() < 0.7 else 0
					grupos.get_or_add(Vector2i(tipo, n), []).append(sitio.call(p, az.randf() * TAU, az.randf_range(1.1, 1.8)))
	for k in grupos:
		Vegetacion.sembrar(nivel, mallas[k.x][k.y], grupos[k])
	# lo bajo: hierba, arbustos, flores y setas
	var cabe := func(x: float, z: float) -> bool:
		if F.cell_at(x, z) != 0 or F.lava_at(x, z) or puente.has(int(z / T) * W + int(x / T)):
			return false
		if plaza != null and Vector2(x, z).distance_to(plaza) < RADIO_ALDEA - 4.0:
			return false
		return not _pisadas.has(Vector2i(Vector2(x, z) * 2.0 / T))
	var planta := func(n: int, s0: float, s1: float) -> Array:
		var r := []
		for i in n * 3:
			if r.size() >= n:
				break
			var x := az.randf_range(3.0, W - 3.0) * T
			var z := az.randf_range(3.0, F.H - 3.0) * T
			if cabe.call(x, z):
				r.append(sitio.call(Vector3(x, 0, z), az.randf() * TAU, az.randf_range(s0, s1)))
		return r
	var verdes := [Color(0.16, 0.3, 0.09), Color(0.24, 0.32, 0.1), Color(0.34, 0.27, 0.1)]
	for i in 3:
		Vegetacion.sembrar(nivel, Vegetacion.hierba(i + 3, verdes[i]), planta.call(1600, 0.7, 1.5), 70.0)
	for i in 2:
		Vegetacion.sembrar(nivel, Vegetacion.arbusto(i + 21), planta.call(75, 0.6, 1.5), 90.0)
	var colores := [Color(0.9, 0.85, 0.7), Color(0.75, 0.2, 0.55), Color(0.95, 0.65, 0.1)]
	for i in 3:
		Vegetacion.sembrar(nivel, Vegetacion.flores(i + 31, colores[i]), planta.call(60, 0.8, 1.3), 80.0)
	var grupo := planta.call(40, 0.8, 1.8)
	Vegetacion.sembrar(nivel, Vegetacion.setas(41), grupo, 80.0)
	for i in mini(10, grupo.size()):
		vida.luz(grupo[i].origin + Vector3(0, 0.5, 0), Color(0.2, 0.8, 0.9), 0.7, 4.0, 1.6)

# ---------- oleadas
func _sitio(lo: float, hi: float):
	var F = j.F
	for t in 40:
		var a = randf() * TAU
		var d = randf_range(lo, hi)
		var x = j.P.x + sin(a) * d
		var z = j.P.z + cos(a) * d
		if [Vector2.ZERO, Vector2(0.9, 0.9), Vector2(-0.9, 0.9), Vector2(0.9, -0.9), Vector2(-0.9, -0.9)].any(func(v): return F.cell_at(x + v.x, z + v.y) != 0 or F.pit_at(x + v.x, z + v.y) or F.lava_at(x + v.x, z + v.y)):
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
	h.left = roundi((6 + h.w * 3.3) * j.escala.cantidad * D.DIFS[j.dif].b * (0.3 if h.boss else 1.0) * 2.5)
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
	_tick_clima(dt)
	_tick_ladron(dt)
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
			for e in j.enemigos.values():
				if not e.T.has("boss") and not e.T.has("ether") and not e.m.K.has("fly") and j.F.lava_at(e.x, e.z):
					e.burn = maxf(e.burn, 1.5)
			var n = j.enemigos.values().filter(func(e): return not e.T.has("huye")).size()
			h.sp -= dt
			var tope = mini(85, roundi(minf(30, 7 + h.w * 1.3) * 2.3))
			if h.left > 0 and h.sp <= 0 and n < tope:
				h.sp = maxf(0.2, 0.7 - h.w * 0.025)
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

func ladron():
	for e in j.enemigos.values():
		if e.T.has("huye"):
			return e
	return null

# el ladrón de ceniza: sale de vez en cuando, huye, y si no lo matas a tiempo se esfuma
func _tick_ladron(dt: float):
	if h.s == 3 or j.P.down:
		return
	var e = ladron()
	if e != null:
		h.lad -= dt
		if h.lad <= 0:
			j.efectos.chispas(Vector3(e.x, 1.0, e.z), 45, Color("8a8a8a"), 3.0, 0.16, 1.0)
			Snd.sfx("portal")
			j.enemigos.erase(e.id)    # sin premio; a los invitados les desaparece solo
			e.m.queue_free()
			j.msg("El ladrón ha escapado con el botín")
		return
	h.plad -= dt
	if h.plad <= 0 and h.s == 1:
		var s = _sitio(9, 15)
		if s != null:
			var tipo: int = j.ia._tipo("ladron")
			j._crear(tipo, s.x, s.y, 0, 0)
			h.lad = 30.0
			h.plad = randf_range(55.0, 110.0)
			Snd.sfx("coins")
			j.msg("¡Un ladrón de ceniza! Cázalo antes de que escape")

# de vez en cuando cambia el tiempo, sin avisar
func _tick_clima(dt: float):
	h.ct -= dt
	if h.ct <= 0:
		if h.c == 0:
			h.c = 1 + randi() % 4
			h.dur = randf_range(24.0, 42.0)
			h.cd = randf() * TAU
		else:
			h.c = 0
			h.dur = randf_range(35.0, 80.0)
		h.ct = h.dur
	if h.c == Clima.VIENTO or h.c == Clima.VENTISCA:
		var v: Vector2 = Clima.empuje(h) * 0.45 * dt
		for e in j.enemigos.values():
			if not e.T.has("boss"):
				j.mover(e, v.x, v.y, 0.4, -1, false)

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
	if w.size() > 8:
		h.c = int(w[5])
		h.ct = float(w[6])
		h.dur = maxf(1.0, float(w[7]))
		h.cd = float(w[8])
	if w.size() > 9:
		h.lad = float(w[9])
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
			return "Oleada %d%s · quedan %d" % [h.w, " · jefe en el campo" if h.boss else "", h.left + j.enemigos.values().filter(func(e): return not e.T.has("boss") and not e.T.has("huye")).size()]
		2:
			return "Recogiendo almas"
	return "Has resistido"
