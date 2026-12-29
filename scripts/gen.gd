class_name Gen
extends RefCounted
# Port de genFloor() (gen.js). El orden de las llamadas al azar es el mismo que en el original.
const T = 3.0
const PITCH = 12
const DIRS = [[1, 0], [-1, 0], [0, 1], [0, -1]]
const DIAG = [[-1, -1], [1, -1], [1, 1], [-1, 1]]

# colinas del modo Horda: la lógica sigue siendo plana («altura sobre el suelo») y solo
# cambia dónde se dibuja cada cosa y por dónde vuelan los disparos
static var colinas := []
# cauce de la lava (modo Horda): celdas hundidas, solo afecta a lo que se ve
static var hundido := {}
static var hundido_w := 0
const HONDO := 0.55

static func alto(x: float, z: float) -> float:
	var h := 0.0
	for c in colinas:
		var d := Vector2(x - c.x, z - c.z).length()
		if d < c.rb:
			var t := clampf((c.rb - d) / (c.rb - c.rt), 0.0, 1.0)
			h = maxf(h, c.h * t * t * (3.0 - 2.0 * t))
	return h - _hondo(x, z) if not hundido.is_empty() else h

# cuánto baja el suelo en ese punto: rampa corta desde la orilla hasta el fondo
static func _hondo(x: float, z: float) -> float:
	var i := floori(x / T)
	var k := floori(z / T)
	if not hundido.has(Vector2i(i, k)):
		return 0.0
	var fx := x - i * T
	var fz := z - k * T
	var d := 0.5
	if not hundido.has(Vector2i(i - 1, k)):
		d = minf(d, fx)
	if not hundido.has(Vector2i(i + 1, k)):
		d = minf(d, T - fx)
	if not hundido.has(Vector2i(i, k - 1)):
		d = minf(d, fz)
	if not hundido.has(Vector2i(i, k + 1)):
		d = minf(d, T - fz)
	return HONDO * clampf(d / 0.5, 0.0, 1.0)

static func sube(p: Vector3) -> Vector3:
	return Vector3(p.x, p.y + alto(p.x, p.z), p.z)

var W := 0
var H := 0
var grid := PackedInt32Array()
var hgt := PackedFloat32Array()
var rooms := []
var doors := []
var corr := []
var props := []
var torches := []
var traps := []
var pits := {}
var lava := {}     # casillas de lava (modo Horda): se pisan, pero queman
var start := {}
var exit := 0
var biome := 0
var out := false
var mut = null
var nombre := ""

func at(i: int, j: int) -> int:
	return -1 if i < 0 or j < 0 or i >= W or j >= H else grid[j * W + i]

func cell_at(x: float, z: float) -> int:
	return at(int(floor(x / T)), int(floor(z / T)))

func pit_at(x: float, z: float) -> bool:
	return pits.has(int(floor(z / T)) * W + int(floor(x / T)))

func lava_at(x: float, z: float) -> bool:
	return lava.has(int(floor(z / T)) * W + int(floor(x / T)))

static func biome_of(f: int) -> int:
	if f <= 9:
		return int(D.J.BSEQ[f - 1])
	return (f * 5 + int(f / 4.0)) % D.BIOMES.size()

static func generar(seed_: int, f: int) -> Gen:
	colinas = []
	hundido = {}
	var g = Gen.new()
	g._gen(seed_, f)
	return g

func _gen(seed_: int, f: int):
	biome = biome_of(f)
	var BM = D.BIOMES[biome]
	out = BM.has("out")
	var R = Azar.new(Azar.hash2(seed_, f))
	var boss = f % 3 == 0
	var n = 7 + mini(4, f / 3)
	rooms = [{"id": 0, "mx": 0, "my": 0, "links": []}]
	var used = {Vector2i(0, 0): 0}
	var guard = 0
	while rooms.size() < n and guard < 4000:
		guard += 1
		var base = rooms[-1] if R.f() < 0.62 else R.pick(rooms)
		if base.links.size() >= (3 if base.id != 0 else 2):
			continue
		var d = R.pick(DIRS)
		var p = Vector2i(base.mx + d[0], base.my + d[1])
		if used.has(p):
			continue
		var nr = {"id": rooms.size(), "mx": p.x, "my": p.y, "links": [base.id]}
		base.links.append(nr.id)
		used[p] = nr.id
		rooms.append(nr)
	rooms[0].dist = 0
	var q = [0]
	while not q.is_empty():
		var a = rooms[q.pop_front()]
		for b in a.links:
			if not rooms[b].has("dist"):
				rooms[b].dist = a.dist + 1
				q.append(b)
	var ex = rooms[0]
	for r in rooms:
		if r.dist > ex.dist:
			ex = r
	var st_r = null
	if ex.links.size() == 1 and ex.id > 1:
		var pr = rooms[ex.links[0]]
		var fr = []
		for d in [[signi(ex.mx - pr.mx), signi(ex.my - pr.my)]] + DIRS:
			var p = Vector2i(ex.mx + d[0], ex.my + d[1])
			if not used.has(p):
				fr.append(p)
		if not fr.is_empty():
			var nr = {"id": rooms.size(), "mx": fr[0].x, "my": fr[0].y, "links": [ex.id], "dist": ex.dist + 1}
			ex.links.append(nr.id)
			used[fr[0]] = nr.id
			rooms.append(nr)
			st_r = ex
			ex = nr
	for r in rooms:
		r.kind = "combat"
	rooms[0].kind = "altar"
	ex.kind = "boss" if boss else "exit"
	exit = ex.id
	if st_r != null:
		st_r.kind = "estatua"
	var leaves = rooms.filter(func(r): return r.links.size() == 1 and r.kind == "combat")
	if not leaves.is_empty():
		leaves[0].kind = "chest"
	var cand = rooms.filter(func(r): return r.kind == "combat" and r.dist > 1)
	if f >= 2 and not cand.is_empty():
		R.pick(cand).kind = "elite"
	var RS = Azar.new(Azar.hash2(seed_ ^ 0x51097, f * 7 + 3))
	var sc = rooms.filter(func(r): return r.kind == "combat")
	if sc.size() > 2 and (RS.f() < 0.66 or f == 2):
		var solas = sc.filter(func(r): return r.links.size() == 1)
		var lista = solas if (not solas.is_empty() and RS.f() < 0.6) else sc
		RS.pick(lista).kind = "shop"
	var RV = Azar.new(Azar.hash2(seed_ ^ 0x77b31, f * 13 + 7))
	for r in rooms:
		if r.kind == "shop":
			r.vend = 1 if RV.f() < 0.5 else 0
	var RE = Azar.new(Azar.hash2(seed_ ^ 0x3e7a1, f * 11 + 5))
	var ec = rooms.filter(func(r): return r.kind == "combat")
	if f >= 2 and ec.size() > 2 and RE.f() < 0.55:
		var er = RE.pick(ec)
		er.kind = "evento"
		er.ev = RE.i(0, 2)
	var mnx = 999
	var mny = 999
	var mxx = -999
	var mxy = -999
	for r in rooms:
		mnx = mini(mnx, r.mx)
		mny = mini(mny, r.my)
		mxx = maxi(mxx, r.mx)
		mxy = maxi(mxy, r.my)
	W = (mxx - mnx) * PITCH + 13
	H = (mxy - mny) * PITCH + 13
	grid.resize(W * H)
	grid.fill(-1)
	hgt.resize(W * H)
	for r in rooms:
		_sala(R, r, mnx, mny, BM)
	_pasillos()
	for r in rooms:
		_contenido(R, r, f, BM)
	_trampas(seed_, f, BM)
	for c in corr:
		var cc = c.cells[c.cells.size() >> 1]
		var s = 1 if R.f() < 0.5 else -1
		var dx = 0 if c.dx != 0 else s
		var dy = s if c.dx != 0 else 0
		torches.append({"x": (cc[0] + 0.5) * T + dx * (T / 2 - 0.28), "y": 2.1, "z": (cc[1] + 0.5) * T + dy * (T / 2 - 0.28), "dx": dx, "dy": dy, "room": -1})
	var s0 = rooms[0]
	var l = rooms[s0.links[0]]
	var sx = signi(s0.mx - l.mx)
	var sz = signi(s0.my - l.my)
	start = {"x": s0.x + sx * 4.6, "z": s0.z + sz * 4.6, "yaw": atan2(sx, sz)}
	nombre = R.pick(D.J.FN1[biome]) + " " + R.pick(D.J.FN2)
	if f >= 4 and not (boss and f <= 9):
		mut = R.pick(D.J.MUTS)
	_peligros(seed_, f, BM)

func _sala(R: Azar, r: Dictionary, mnx: int, mny: int, BM: Dictionary):
	r.ci = (r.mx - mnx) * PITCH + 6
	r.cj = (r.my - mny) * PITCH + 6
	var big = r.kind == "boss"
	var fix = r.kind in ["altar", "shop", "evento", "estatua"]
	var sh: String
	if big:
		sh = R.pick(["corte", "octogono", "redonda"])
	elif fix:
		sh = R.pick(["recta", "corte"])
	else:
		sh = R.pick(D.J.SHAPES)
	# el original evalúa todas las entradas del objeto: hay que consumir el azar en ese orden
	var m = {}
	m.recta = [R.i(2, 4), R.i(2, 5), R.i(2, 4), R.i(2, 5)]
	m.corte = [R.i(3, 4), R.i(3, 5), R.i(3, 4), R.i(3, 5)]
	m.nave = [4, 5, 1, 1] if R.f() < 0.5 else [1, 1, 4, 5]
	m.salon = [4, 5, 2, 2] if R.f() < 0.5 else [2, 2, 4, 5]
	m.celda = [1, 2, 2, 1]
	m.octogono = [4, 4, 4, 4]
	m.redonda = [4, 4, 4, 4]
	m.rombo = [4, 4, 4, 4]
	m.cruz = [R.i(3, 4), R.i(3, 5), R.i(3, 4), R.i(3, 5)]
	m.ele = [4, 5, 4, 5]
	m.te = [4, 5, 4, 5]
	m.ese = [4, 5, 4, 5]
	m.pilares = [4, 4, 4, 4]
	m.claustro = [4, 4, 4, 4]
	var a = m[sh][0]
	var b = m[sh][1]
	var c = m[sh][2]
	var d = m[sh][3]
	if fix:
		a = 3 if r.kind == "altar" and sh == "corte" else 2
		b = a
		c = a
		d = a
	if big:
		a = 4
		b = 4
		c = 4
		d = 4
	if r.kind == "chest":   # cámara del cofre: siempre la misma, pequeña y cuadrada
		sh = "recta"
		a = 1
		b = 1
		c = 1
		d = 1
	if r.kind in ["exit", "elite"]:
		a = maxi(2, a)
		b = maxi(2, b)
		c = maxi(2, c)
		d = maxi(2, d)
	r.shape = sh
	r.x0 = r.ci - a
	r.x1 = r.ci + b
	r.y0 = r.cj - c
	r.y1 = r.cj + d
	if big:
		r.h = 10.0
	elif fix:
		r.h = 7.5
	else:
		r.h = R.pick([4.6, 5.5] if a + b + c + d < 8 else [5.5, 6.5, 7.5, 9.0])
	if BM.has("kit"):
		r.h = 9.0 if big else 6.0
	if r.kind == "chest":
		r.h = 5.5
	r.x = (r.ci + 0.5) * T
	r.z = (r.cj + 0.5) * T
	var q1 = 1 if R.f() < 0.5 else -1
	var q2 = 1 if R.f() < 0.5 else -1
	var W1 = R.i(1, 2)
	var tr = R.f() < 0.5
	for j in range(r.y0, r.y1 + 1):
		for i in range(r.x0, r.x1 + 1):
			var x = i - r.ci
			var y = j - r.cj
			var X = absi(x)
			var Y = absi(y)
			var core = X <= 1 and Y <= 1
			var ok = true
			match sh:
				"corte": ok = not ((i == r.x0 or i == r.x1) and (j == r.y0 or j == r.y1))
				"octogono": ok = X + Y <= 6
				"redonda": ok = X * X + Y * Y <= 18.5
				"rombo": ok = X + Y <= 5
				"cruz": ok = X <= 1 or Y <= W1
				"ele": ok = not (x * q1 > 1 and y * q2 > 1)
				"te": ok = not (y * q1 > 1 and X > 1) if tr else not (x * q1 > 1 and Y > 1)
				"ese": ok = not (x * q1 > 1 and y * q2 > 1) and not (x * q1 < -1 and y * q2 < -1)
				"pilares": ok = not ((X == 2 or (X == 3 and tr)) and Y == 2)
				"claustro": ok = not (X >= 2 and X <= 3 and Y >= 2 and Y <= 3)
			if not ok and not core and x != 0 and y != 0:
				continue
			grid[j * W + i] = r.id
			hgt[j * W + i] = r.h
	r.doors = []
	r.cols = []
	r.bones = R.f() < 0.08

func _puerta(r: Dictionary, i: int, j: int, dx: int, dy: int, to: int):
	var d = {"room": r.id, "x": (i + 0.5) * T - dx * T / 2, "z": (j + 0.5) * T - dy * T / 2, "dx": dx, "dy": dy, "to": to}
	doors.append(d)
	r.doors.append(d)

func _pasillos():
	for a in rooms:
		for bi in a.links:
			if bi <= a.id:
				continue
			var b = rooms[bi]
			var dx = signi(b.mx - a.mx)
			var dy = signi(b.my - a.my)
			var i = a.ci
			var j = a.cj
			while at(i, j) == a.id:
				i += dx
				j += dy
			_puerta(a, i, j, dx, dy, b.id)
			var cells = []
			while at(i, j) != b.id:
				grid[j * W + i] = 1000 + corr.size()
				hgt[j * W + i] = 3.6
				cells.append([i, j])
				i += dx
				j += dy
			_puerta(b, i - dx, j - dy, -dx, -dy, a.id)
			corr.append({"cells": cells, "dx": dx, "dy": dy, "a": a.id, "b": b.id})

func _libre(r: Dictionary, x: float, z: float, rad: float) -> bool:
	if not (absf(x - r.x) > 1.9 + rad * 0.3 and absf(z - r.z) > 1.9 + rad * 0.3):
		return false
	for c in r.cols:
		if Vector2(c.x - x, c.z - z).length() < c.r + rad + 1.1:
			return false
	return true

func _contenido(R: Azar, r: Dictionary, f: int, BM: Dictionary):
	var fijo = r.kind in ["altar", "chest", "shop", "evento", "estatua"]
	if r.kind == "boss":
		for s in DIAG:
			r.cols.append({"x": r.x + s[0] * 7.5, "z": r.z + s[1] * 7.5, "r": 0.8, "t": "col", "h": r.h})
	elif not fijo and R.f() < (0.75 if r.shape in ["recta", "corte", "salon"] else 0.3):
		for s in DIAG:
			var x = r.x + s[0] * 4.5
			var z = r.z + s[1] * 4.5
			var dentro = true
			for o in [[1, 1], [-1, 1], [1, -1], [-1, -1]]:
				if cell_at(x + o[0], z + o[1]) != r.id:
					dentro = false
			if dentro:
				r.cols.append({"x": x, "z": z, "r": 0.65, "t": "col", "h": r.h})
	if r.kind == "altar":
		r.cols.append({"x": r.x, "z": r.z, "r": 1.6, "t": "altar"})
	if r.kind == "shop":
		_tienda(r)
	if r.kind == "evento":
		var d = r.doors[0]
		r.cols.append({"x": r.x, "z": r.z, "r": 1.3, "t": "evento", "ev": r.ev, "a": atan2(d.dx, d.dy)})
	if r.kind == "chest":
		r.cols.append({"x": r.x, "z": r.z, "r": 1.5, "t": "chest"})
	if r.kind in ["elite", "exit", "boss"]:   # altar donde aparece el cofre al limpiar
		var s := _sitio_premio(r)
		r.cols.append({"x": s.x, "z": s.y, "r": 1.3, "t": "premio"})
	var k = 0
	if not (r.kind in ["boss", "chest", "shop", "evento", "estatua"]):
		k = R.i(4, 7) if out else R.i(2, 4)
	for t in k * 6:
		if r.cols.filter(func(c): return c.t != "col" and c.t != "premio").size() >= k + 1:
			break
		var x = R.r(r.x0 * T + 1.7, (r.x1 + 1) * T - 1.7)
		var z = R.r(r.y0 * T + 1.7, (r.y1 + 1) * T - 1.7)
		var own = R.f() < (0.85 if out else 0.6)
		var qf = R.pick(BM.furn) if own else null
		var rad: float = qf[1] if qf != null else 1.0
		if rad > 0.75 and r.shape in ["claustro", "nave", "celda", "pilares"]:
			continue
		var dentro = true
		for o in [[0, 0], [rad, rad], [-rad, rad], [rad, -rad], [-rad, -rad]]:
			if cell_at(x + o[0], z + o[1]) != r.id:
				dentro = false
				break
		if not dentro or not _libre(r, x, z, rad) or absf(x - r.x) < 1.5 + rad or absf(z - r.z) < 1.5 + rad:
			continue
		var o: Dictionary
		if qf != null:
			o = {"x": x, "z": z, "r": rad, "t": "mx", "m": qf[0], "a": R.f() * TAU}
		else:
			var tipo = R.pick(["statue", "bones", "stakes"] if out else ["sarc", "statue", "bones", "bones", "stakes"])
			o = {"x": x, "z": z, "r": 1.0, "t": tipo, "a": R.i(0, 3) * PI / 2}
		var hh = D.J.LOWH.get(qf[0] if qf != null else o.t, 0)
		if hh:
			o.h = hh
		r.cols.append(o)
	for j in range(r.y0, r.y1 + 1):
		for i in range(r.x0, r.x1 + 1):
			if at(i, j) != r.id:
				continue
			for d in DIRS:
				var dx = d[0]
				var dy = d[1]
				if at(i + dx, j + dy) != -1:
					continue
				var along = j - r.cj if dx != 0 else i - r.ci
				if absi(along) == 2 or absi(along) == 4 or (r.kind == "chest" and absi(along) == 1):
					torches.append({"x": (i + 0.5) * T + dx * (T / 2 - 0.28), "y": 3.1 if r.kind == "boss" else 2.5, "z": (j + 0.5) * T + dy * (T / 2 - 0.28), "dx": dx, "dy": dy, "room": r.id})
				elif not out and along != 0 and R.f() < 0.3:
					var tipo = "banner" if R.f() < 0.5 else "cage"
					props.append({"t": tipo, "x": (i + 0.5) * T + dx * (T / 2 - 0.08), "z": (j + 0.5) * T + dy * (T / 2 - 0.08), "dx": dx, "dy": dy, "h": r.h})
	r.spikes = []
	if f > 1 and r.kind in ["combat", "elite"] and R.f() < 0.5:
		for t in 3:
			var i = R.i(r.x0, r.x1)
			var j = R.i(r.y0, r.y1)
			if at(i, j) != r.id:
				continue
			var x = (i + 0.5) * T
			var z = (j + 0.5) * T
			if r.cols.any(func(c): return Vector2(c.x - x, c.z - z).length() < c.r + 1.6):
				continue
			r.spikes.append({"x": x, "z": z, "ph": R.r(0, 4)})

# en un lado sin puerta, para no estorbar la entrada ni tapar el pozo del centro
func _sitio_premio(r: Dictionary) -> Vector2:
	var lejos := 3.3 if r.kind == "elite" else 5.4
	for d in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
		if not r.doors.any(func(p): return p.dx == d[0] and p.dy == d[1]):
			return Vector2(r.x + d[0] * lejos, r.z + d[1] * lejos)
	return Vector2(r.x + lejos, r.z)

func _tienda(r: Dictionary):
	var d = r.doors[0]
	var a = atan2(d.dx, d.dy)
	r.face = a
	r.cols.append({"x": r.x, "z": r.z, "r": 0.95, "t": "shop", "a": a})
	var bl = func(x, z, rad):
		r.cols.append({"x": r.x + cos(a) * x + sin(a) * z, "z": r.z - sin(a) * x + cos(a) * z, "r": rad, "t": "no"})
	var bar = func(x, z, t, half, rad, n):
		for i in n:
			var k = (float(i) / (n - 1)) * 2 - 1 if n > 1 else 0.0
			bl.call(x + cos(t) * half * k, z + sin(t) * half * k, rad)
	if r.vend == 1:
		bar.call(0, 0.95, 0, 1.2, 0.5, 3)
		bar.call(0, -1.6, 0, 1.0, 0.55, 3)
		bar.call(-3.9, -1, PI / 2 + 0.5, 0.8, 0.75, 3)
		bl.call(-4.3, 1.4, 0.55)
		bl.call(4.2, 1.2, 0.55)
		bar.call(3.8, -1.2, -0.2, 0.45, 0.45, 2)
		bl.call(3, -0.3, 0.4)
		bl.call(-3.2, 0.9, 0.4)
		bl.call(4.5, -2.6, 0.7)
		bl.call(-3.4, -3.2, 0.9)
	else:
		bar.call(-1.85, 0.1, 0, 1.0, 0.7, 3)
		bar.call(1.85, 0.1, 0, 1.0, 0.7, 3)
		bar.call(-3.9, -1.3, -0.7, 0.4, 0.6, 2)
		bar.call(3.8, -1, 0.6, 0.35, 0.45, 2)
		bar.call(3.4, -2.6, 0.2, 0.45, 0.4, 2)
		bl.call(4.5, 0.4, 0.65)
		bl.call(-4.4, 1.5, 0.55)
		bl.call(4.3, -2.2, 0.45)
		bl.call(1.4, -3.2, 0.95)
	for s in [-1, 1]:
		bl.call(s * 3.3, 0.9, 0.5)

func _despejado(r: Dictionary, x: float, z: float, m: float) -> bool:
	for c in r.cols:
		if Vector2(c.x - x, c.z - z).length() < c.r + m:
			return false
	for s in r.spikes:
		if absf(s.x - x) < 2.8 and absf(s.z - z) < 2.8:
			return false
	for t in r.traps:
		if Vector2(t.x - x, t.z - z).length() < 3.2:
			return false
	return true

func _unida(r: Dictionary) -> bool:
	var seen = {Vector2i(r.ci, r.cj): true}
	var q = [Vector2i(r.ci, r.cj)]
	while not q.is_empty():
		var p: Vector2i = q.pop_back()
		for d in DIRS:
			var k = p + Vector2i(d[0], d[1])
			if at(k.x, k.y) == r.id and not pits.has(k.y * W + k.x) and not seen.has(k):
				seen[k] = true
				q.append(k)
	var n = 0
	for j in range(r.y0, r.y1 + 1):
		for i in range(r.x0, r.x1 + 1):
			if at(i, j) == r.id and not pits.has(j * W + i):
				n += 1
	return n == seen.size()

func _trampas(seed_: int, f: int, BM: Dictionary):
	var RT = Azar.new(Azar.hash2(seed_ ^ 0x2b9d1, f * 13 + 7))
	for r in rooms:
		r.traps = []
		if not (r.kind in ["combat", "elite"]):
			continue
		var cells = []
		for j in range(r.y0, r.y1 + 1):
			for i in range(r.x0, r.x1 + 1):
				if at(i, j) == r.id and i != r.ci and j != r.cj and (absi(i - r.ci) > 1 or absi(j - r.cj) > 1):
					cells.append([i, j])
		var want = 0
		if RT.f() < (0.55 if f == 1 else 0.85):
			want = RT.i(1, mini(4, 1 + f / 2))
		var kinds = []
		for k in ["foso", "foso", "losa", "losa", "pendulo", "fuego", "fuego"]:
			if k == "foso" and biome == 1:
				continue
			if k == "pendulo" and out and RT.f() < 0.4:
				continue
			kinds.append(k)
		var n = 0
		var g = 0
		while n < want and g < 24 and not cells.is_empty():
			g += 1
			var k = RT.pick(kinds)
			var cc = RT.pick(cells)
			var i = cc[0]
			var j = cc[1]
			var x = (i + 0.5) * T
			var z = (j + 0.5) * T
			if not _despejado(r, x, z, 1.9 if k == "foso" else 1.2) or pits.has(j * W + i):
				continue
			if k == "foso":
				var l = [[i, j]]
				if RT.f() < 0.5:
					var d = RT.pick(DIRS)
					var X = i + d[0]
					var Y = j + d[1]
					if cells.any(func(c): return c[0] == X and c[1] == Y) and _despejado(r, (X + 0.5) * T, (Y + 0.5) * T, 1.9):
						l.append([X, Y])
				for c in l:
					pits[c[1] * W + c[0]] = true
				if not _unida(r):
					for c in l:
						pits.erase(c[1] * W + c[0])
					continue
				for c in l:
					r.traps.append({"k": k, "x": (c[0] + 0.5) * T, "z": (c[1] + 0.5) * T})
				n += 1
				continue
			if k == "losa":
				var s = []
				for d in DIRS:
					var qq = 1
					while at(i + d[0] * qq, j + d[1] * qq) == r.id and qq < 9:
						qq += 1
					if qq >= 2 and at(i + d[0] * qq, j + d[1] * qq) == -1:
						s.append([d[0], d[1], qq])
				if s.is_empty():
					continue
				var e = RT.pick(s)
				r.traps.append({"k": k, "x": x, "z": z, "a": e[0], "b": e[1], "d": e[2] * T - T / 2 - 0.1, "cd": 0.0})
				n += 1
				continue
			if k == "pendulo":
				var h = RT.f() < 0.5
				var ok = true
				for s in [-1, 1]:
					if at(i + (s if h else 0), j + (0 if h else s)) != r.id:
						ok = false
				if not ok:
					continue
				var ph = RT.r(0, 6)
				var v = RT.r(1.5, 2.1)
				r.traps.append({"k": k, "x": x, "z": z, "h": h, "ph": ph, "v": v, "top": 4.6 if out else minf(r.h - 0.3, 5.4)})
				n += 1
				continue
			r.traps.append({"k": k, "x": x, "z": z, "ph": RT.r(0, 5)})
			n += 1
		for t in r.traps:
			t.room = r.id
			t.n = traps.size()
			traps.append(t)
	for c in corr:
		if c.cells.size() > 2 and RT.f() < (0.16 if f == 1 else 0.34):
			var cc = c.cells[RT.i(1, c.cells.size() - 2)]
			traps.append({"k": "guillotina", "x": (cc[0] + 0.5) * T, "z": (cc[1] + 0.5) * T, "dx": c.dx, "dy": c.dy, "ph": RT.r(0, 4), "room": -1, "n": traps.size()})

# lava en la Forja y gas en la Ciénaga (peligros.js)
func _peligros(seed_: int, f: int, B: Dictionary):
	var R = Azar.new(Azar.hash2(seed_ ^ 0x1a7a5, f))
	for r in rooms:
		r.lava = []
		r.gas = 0
		if B.has("gas") and r.kind in ["combat", "elite"] and R.f() < 0.65:
			r.gas = 1
		if not B.has("lava") or not (r.kind in ["combat", "elite", "boss"]):
			continue
		var want = 4 if r.kind == "boss" else (2 if R.f() < 0.5 else 1)
		var t = 0
		while t < 40 and r.lava.size() < want:
			t += 1
			var w = 2 + R.f() * 1.8
			var d = 2 + R.f() * 1.8
			var x = r.x0 * T + 1.5 + R.f() * ((r.x1 + 1 - r.x0) * T - 3)
			var z = r.y0 * T + 1.5 + R.f() * ((r.y1 + 1 - r.y0) * T - 3)
			var x0 = x - w / 2
			var z0 = z - d / 2
			var x1 = x + w / 2
			var z1 = z + d / 2
			if cell_at(x0, z0) != r.id or cell_at(x1, z0) != r.id or cell_at(x0, z1) != r.id or cell_at(x1, z1) != r.id:
				continue
			if absf(x - r.x) < 2.6 + w / 2 and absf(z - r.z) < 2.6 + d / 2:
				continue
			var cerca = func(px, pz, m): return px > x0 - m and px < x1 + m and pz > z0 - m and pz < z1 + m
			if doors.any(func(o): return cerca.call(o.x, o.z, 3)) or r.cols.any(func(c): return cerca.call(c.x, c.z, c.r + 0.5)) or r.traps.any(func(q): return cerca.call(q.x, q.z, 1.6)) or r.spikes.any(func(q): return cerca.call(q.x, q.z, 1.6)) or r.lava.any(func(o): return cerca.call(o.x, o.z, maxf(o.w, o.d) / 2 + 1.2)):
				continue
			r.lava.append({"x": x, "z": z, "w": w, "d": d})
