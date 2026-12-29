extends RefCounted
# IA de enemigos y jefes (game.js ai(), ia.js, caos.js, fases.js)
const AGR_CD := 0.34     # descanso entre ataques (menos = atacan más seguido)
const AGR_SP := 1.32     # velocidad al perseguir
const AGR_ATA := 8       # cuántos te atacan a la vez
const JEFE_CD := 0.8
const JEFE_SP := 1.1
const HEAL_T := 1.1
const HEAL_R := 11.0
const CAOS_MAX := 8.0
const CAOS_RITMO := 7.0

var j
var slot_t := 0.0
var caos := 8.0
var nav := {}
var pvel := Vector2.ZERO
var pant := Vector2.ZERO
var datos := {}      # id -> estado propio de la IA

func _init(juego):
	j = juego

var obj := {}   # a quién persigue el enemigo que se está moviendo (en grupo puede ser un compañero)
var P: Dictionary:
	get: return j.P if obj.is_empty() else obj
var F:
	get: return j.F

func limpiar():
	nav.clear()
	datos.clear()

func d_(e) -> Dictionary:
	if not datos.has(e.id):
		datos[e.id] = {"sd": 1.0 if e.id % 2 else -1.0, "vx": 0.0, "vz": 0.0, "slot": null, "fase": 1, "pat": 0}
	return datos[e.id]

func estado(e, s: int):
	j._estado(e, s)

func invisible() -> bool:
	return P.down or P.sombra > 0

func _mio() -> bool:
	return obj.is_empty() or obj.yo

func _herir(d: float, e):
	if _mio():
		j._herir(d, e)

# el jugador visible más cercano
func _elegir(e):
	obj = {}
	if j.coop.jugadores() < 2:
		return
	var mejor := INF
	for o in j.coop.objetivos():
		var d := Vector2(o.x - e.x, o.z - e.z).length() + (1000.0 if o.down or o.sombra > 0 else 0.0) + (0.0 if j._sala_de(o.x, o.z) == e.room else 100.0)
		if d < mejor:
			mejor = d
			obj = o

# ---------- antes de mover a nadie: velocidad del jugador y huecos alrededor
func preparar(dt: float):
	obj = {}
	caos = minf(CAOS_MAX, caos + dt * CAOS_RITMO)
	var p = Vector2(P.x, P.z)
	if dt > 0:
		var v = (p - pant) / dt
		pvel = pvel.lerp(v if v.length() < 22 else Vector2.ZERO, 0.2)
		pant = p
	slot_t -= dt
	if slot_t > 0:
		return
	slot_t = 0.3
	var grupos := {}   # posición del objetivo -> sus enemigos
	for e in j.enemigos.values():
		var D_ = d_(e)
		D_.slot = null
		if not (e.T.ai in ["melee", "slam"]) or e.T.has("boss") or e.st == j.SPAWN:
			continue
		_elegir(e)
		var d = Vector2(P.x - e.x, P.z - e.z).length() + (0.0 if j._sala_de(P.x, P.z) == e.room else 50.0)
		if d <= 40:
			var clave := Vector2(P.x, P.z)
			if not grupos.has(clave):
				grupos[clave] = {"obj": obj, "l": []}
			grupos[clave].l.append([e, d])
	var maxA = AGR_ATA + (1 if j.dif >= 3 else 0)
	for g in grupos.values():
		obj = g.obj
		var L: Array = g.l
		L.sort_custom(func(a, b): return a[1] < b[1])
		_colocar(L.slice(0, maxA), 0)
		_colocar(L.slice(maxA, maxA + 6), 1)
		_colocar(L.slice(maxA + 6), 2)
	obj = {}

func _colocar(arr: Array, anillo: int):
	var n = arr.size()
	if n == 0:
		return
	var lista := []
	for q in arr:
		lista.append([atan2(q[0].x - P.x, q[0].z - P.z), q[0]])
	lista.sort_custom(func(a, b): return a[0] < b[0])
	var paso = TAU / n
	var s := 0.0
	var c := 0.0
	for i in n:
		s += sin(lista[i][0] - i * paso)
		c += cos(lista[i][0] - i * paso)
	var base = atan2(s, c)
	for i in n:
		d_(lista[i][1]).slot = {"a": base + i * paso, "on": anillo == 0, "anillo": anillo}

# ---------- ver y rodear
func ve(a, bx: float, bz: float, w: float, aire: bool) -> bool:
	var dx = bx - a.x
	var dz = bz - a.z
	var d = Vector2(dx, dz).length()
	var n = int(ceil(d / 0.7))
	var px = -dz / maxf(d, 0.001) * w
	var pz = dx / maxf(d, 0.001) * w
	for i in range(1, n):
		var x = a.x + dx * i / n
		var z = a.z + dz * i / n
		if j._sala_de(x + px, z + pz) != a.room or j._sala_de(x - px, z - pz) != a.room:
			return false
		if not aire and (F.pit_at(x + px, z + pz) or F.pit_at(x - px, z - pz)):
			return false
	return true

func camino(e, tx: float, tz: float) -> Vector2:
	var T := 3.0
	var ti = int(floor(tx / T))
	var tj = int(floor(tz / T))
	var clave = "%d:%d:%d" % [e.room, ti, tj]
	var M = nav.get(clave)
	if M == null:
		if nav.size() > 60:
			nav.clear()
		M = {Vector2i(ti, tj): 0}
		var cola := [Vector2i(ti, tj)]
		var k := 0
		while k < cola.size():
			var c: Vector2i = cola[k]
			k += 1
			for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = c + v
				var x = (q.x + 0.5) * T
				var z = (q.y + 0.5) * T
				if not M.has(q) and F.cell_at(x, z) == e.room and not F.pit_at(x, z):
					M[q] = M[c] + 1
					cola.append(q)
		nav[clave] = M
	var aqui := Vector2i(int(floor(e.x / T)), int(floor(e.z / T)))
	var mejor := Vector2(tx, tz)
	var bd: int = M.get(aqui, 99)
	for a in range(-1, 2):
		for b in range(-1, 2):
			var q := aqui + Vector2i(a, b)
			if not M.has(q) or M[q] >= bd or (a != 0 and b != 0 and (not M.has(aqui + Vector2i(a, 0)) or not M.has(aqui + Vector2i(0, b)))):
				continue
			bd = M[q]
			mejor = Vector2((q.x + 0.5) * T, (q.y + 0.5) * T)
	return mejor

# ---------- ataques en área anunciados
func area(x: float, z: float, r: float, espera: float, dmg: float):
	var id = j._sala_de(x, z)
	if caos < 1 or id < 0:
		return false
	caos -= 1
	j._zona(x, z, r, espera, dmg, null)
	return true

func al_cambiar(e, s: int):
	var t = e.T
	if t.has("boss"):
		if s in [j.CAST, j.SUM, j.RAIN, j.SPAWN]:
			Snd.sfx("roar")
		return
	var el: bool = e.elite > 0
	var dm: float = j._dano_enemigo(e)
	var fx = sin(e.yaw)
	var fz = cos(e.yaw)
	if s == j.WIND:
		if t.ai == "melee" and randf() < (0.5 if el else 0.32):
			if randf() < 0.5:
				area(P.x + randf_range(-0.6, 0.6), P.z + randf_range(-0.6, 0.6), 1.7, t.wind + 0.15, dm * 0.7)
			else:
				for a in [-0.65, 0.0, 0.65]:
					var dx = fx * cos(a) + fz * sin(a)
					var dz = -fx * sin(a) + fz * cos(a)
					area(e.x + dx * 2.3, e.z + dz * 2.3, 1.2, t.wind + 0.08, dm * 0.6)
		elif t.ai == "slam":
			var o = t.off * e.sc / t.get("sc", 1.0)
			for k in range(1, 5 if el else 4):
				area(e.x + fx * (o + 2.1 * k), e.z + fz * (o + 2.1 * k), 1.5, t.wind + 0.2 * k, dm * 0.6)
		elif t.ai == "pounce":
			var q = t.lsp * t.lt
			for k in 4:
				var a = k / 4.0 * TAU + 0.4
				area(e.x + fx * q + sin(a) * 2.6, e.z + fz * q + cos(a) * 2.6, 1.3, t.wind + t.lt + 0.35, dm * 0.5)
		elif t.ai == "bomb":
			for k in 4:
				var a = k / 4.0 * TAU + randf()
				area(e.x + sin(a) * 2.8, e.z + cos(a) * 2.8, 1.4, t.wind + 0.5 + k * 0.15, dm * 0.45)
		elif t.ai in ["ranged", "support"] and randf() < (0.55 if el else 0.35):
			var d = t.wind + 0.75
			if area(P.x, P.z, 1.5, d, dm * 0.8):
				d_(e).lluvia = true
			area(P.x + pvel.x * d * 0.6, P.z + pvel.y * d * 0.6, 1.5, d + 0.15, dm * 0.8)
			for k in (3 if el else 2):
				area(P.x + randf_range(-2.8, 2.8), P.z + randf_range(-2.8, 2.8), 1.3, d + randf_range(0.1, 0.5), dm * 0.7)
	elif s == j.RUSH and t.ai == "leap" and randf() < (0.7 if el else 0.4):
		var q = t.lsp * t.lt
		area(e.x + fx * q, e.z + fz * q, 1.5, t.lt + 0.15, dm * 0.6)

# ---------- fases de jefe
func _fase(e):
	if not e.T.has("boss") or e.hp <= 0:
		return
	var D_ = d_(e)
	var f = e.hp / e.vida
	var quiere = 3 if f < 0.34 else (2 if f < 0.67 else 1)
	if quiere <= D_.fase:
		return
	D_.fase = quiere
	D_.inv = 1.6
	D_.spT = 2.6
	e.kx = 0
	e.kz = 0
	estado(e, j.SUM)
	var col = Color("ff8a2a") if quiere == 2 else Color("ff2a4a")
	Snd.sfx("roar")
	j.sacudida = maxf(j.sacudida, 0.85)
	j.efectos.anillo(e.x, e.z, 10, col, 0.6)
	j.efectos.chispas(Vector3(e.x, 1.6, e.z), 34, col, 6.0, 0.2, 1.0, 9.0)
	j.msg("%s: %s" % [e.T.n, "segunda fase, se enfurece" if quiere == 2 else "última fase, ya no se contiene"])
	if _mio() and Vector2(P.x - e.x, P.z - e.z).length() < 7 and not P.down:
		var a = atan2(P.x - e.x, P.z - e.z)
		P.vx += sin(a) * 13
		P.vz += cos(a) * 13

func invulnerable(e) -> bool:
	return datos.has(e.id) and datos[e.id].get("inv", 0.0) > 0

func _orbes(e, n: int, desfase: float, vel: float, alto: float, dmg: float):
	for i in n:
		var a = desfase + i * TAU / n
		j._proyectil("foe", Vector3(e.x + sin(a) * 1.3, alto, e.z + cos(a) * 1.3), Vector3(sin(a), 0, cos(a)) * vel, dmg, {"de": e, "k": "orbe", "color": Color("ff2248")})

func _especial_jefe(e, dt: float):
	var D_ = d_(e)
	if D_.get("inv", 0.0) > 0:
		D_.inv -= dt
	if D_.fase < 2 or D_.get("inv", 0.0) > 0:
		return
	D_.spT = D_.get("spT", 4.0) - dt
	if D_.spT > 0:
		return
	var f3: bool = D_.fase >= 3
	D_.spT = 5.2 if f3 else 7.5
	D_.spK = D_.get("spK", 0) + 1
	if f3 and D_.spK % 2 == 0:
		# onda de choque: se esquiva saltando
		Snd.sfx("boom")
		j.efectos.anillo(e.x, e.z, 17, Color("ff3a2a"), 1.9)
		j.ondas.append({"x": e.x, "z": e.z, "r": 0.0, "max": 17.0, "v": 9.0, "dmg": j._dano_enemigo(e) * 0.55, "dado": false, "de": e})
		if j.coop.red.anfitrion:
			j.coop.red.emitir("on", [e.x, e.z, 17.0, 9.0, j._dano_enemigo(e) * 0.55])
		return
	_orbes(e, 16 if f3 else 11, randf() * TAU, 8.5, 1.25, j._dano_enemigo(e) * 0.4)

func _parpadeo(e):
	j.efectos.chispas(Vector3(e.x, 1.2, e.z), 16, Color("9ffff0"), 2.0, 0.2, 0.6)
	for i in 12:
		var a = randf() * TAU
		var q = randf_range(3.5, 6.5)
		var x = P.x + cos(a) * q
		var z = P.z + sin(a) * q
		if j._sala_de(x, z) == e.room and not F.pit_at(x, z) and j._sala_de(x + 1, z + 1) == e.room and j._sala_de(x - 1, z - 1) == e.room:
			e.x = x
			e.z = z
			break
	j.efectos.chispas(Vector3(e.x, 1.2, e.z), 16, Color("9ffff0"), 2.0, 0.2, 0.6)

func _en_sala(sala: int) -> int:
	return j.enemigos.values().filter(func(o): return o.room == sala).size()

func _invocar(e, tipo: int, n: int, cerca: bool):
	for i in n:
		var x: float
		var z: float
		if cerca:
			var a = e.yaw + (1.0 if i else -1.0)
			x = e.x + sin(a) * 1.6
			z = e.z + cos(a) * 1.6
		if not cerca or not j._dentro(x, z, e.room, 0.5):
			var p = j._lugar(F.rooms[e.room])
			x = p.x
			z = p.y
		j._crear(tipo, x, z, 0, e.room)

func _tipo(clave: String) -> int:
	for i in D.ET.size():
		if D.ET[i].k == clave:
			return i
	return 0

# ---------- la Plañidera
func _heridos(e) -> Array:
	return j.enemigos.values().filter(func(o): return o != e and o.room == e.room and o.st != j.SPAWN and o.T.ai != "heal" and o.hp / o.vida < 0.9 and Vector2(o.x - e.x, o.z - e.z).length() < HEAL_R)

func _curar(e, dt: float):
	var L = _heridos(e)
	var tx: float = P.x if L.is_empty() else L[0].x
	var tz: float = P.z if L.is_empty() else L[0].z
	e.yaw += clampf(j._dif_ang(atan2(tx - e.x, tz - e.z), e.yaw), -4 * dt, 4 * dt)
	if randf() < dt * 30:
		j.efectos.chispas(Vector3(e.x, 0.4, e.z), 2, Color("6dff8a"), 2.0, 0.14, 0.7, -2.0)
	if e.st_t < HEAL_T:
		return
	var k = 1.4 if e.elite > 0 else 1.0
	for o in L:
		o.hp = minf(o.vida, o.hp + o.vida * (0.06 if o.T.has("boss") else 0.35) * k)
		j.efectos.rayo(Vector3(e.x, e.m.alto * e.sc * 0.8, e.z), Vector3(o.x, o.m.alto * o.sc * 0.6, o.z), Color("6dff8a"), 0.45)
	e.hp = minf(e.vida, e.hp + e.vida * 0.25 * k)
	j.efectos.anillo(e.x, e.z, HEAL_R * 0.8, Color("58ff88"), 0.4)
	Snd.sfx("heal")
	estado(e, j.REC)

func _mover_plañidera(e, dt: float, d: float, k: float):
	var t = e.T
	var D_ = d_(e)
	var en_sala: bool = j._sala_de(P.x, P.z) == e.room
	D_.hc = D_.get("hc", 1.5) - dt
	if D_.hc <= 0 and (not _heridos(e).is_empty() or e.hp / e.vida < 0.6):
		D_.hc = 5.5
		estado(e, j.CAST)
		return
	if e.cd <= 0 and en_sala and d < t.rng and ve(e, P.x, P.z, 0.3, true):
		e.yaw = atan2(P.x - e.x, P.z - e.z)
		estado(e, j.WIND)
		return
	var centro := Vector2.ZERO
	var n := 0
	for o in j.enemigos.values():
		if o != e and o.room == e.room and o.T.ai != "heal":
			centro += Vector2(o.x, o.z)
			n += 1
	var yo := Vector2(e.x, e.z)
	var el := Vector2(P.x, P.z)
	var huir := (yo - el).normalized()
	var meta: Vector2
	if n:
		var u := centro / n - el
		meta = el + u.normalized() * maxf(7, u.length() + 3.5)
	else:
		D_.sdT = D_.get("sdT", 0.0) - dt
		if D_.sdT <= 0:
			D_.sdT = 1.5 + randf() * 1.5
			if randf() < 0.5:
				D_.sd *= -1
		meta = el + huir * 8 + huir.orthogonal() * D_.sd * 3
	if d < 5.5:
		meta = yo + huir * 4
	if j._sala_de(meta.x, meta.y) != e.room:
		meta = camino(e, P.x, P.z)
	var m := meta - yo
	m = Vector2.ZERO if m.length() < 0.6 else m.normalized() * minf(1, m.length() / 1.5)
	m += _separar(e, 1.1, 1.0)
	_avanzar(e, D_, m, t.sp * k, dt, 7.0)
	e.yaw += clampf(j._dif_ang(atan2(P.x - e.x, P.z - e.z), e.yaw), -6 * dt, 6 * dt)

func _separar(e, margen: float, fuerza: float) -> Vector2:
	var m := Vector2.ZERO
	for o in j.enemigos.values():
		if o != e and o.room == e.room:
			var v := Vector2(e.x - o.x, e.z - o.z)
			var q := v.length()
			var lim: float = (e.r() + o.r()) * margen
			if q < lim and q > 0.01:
				m += v / q * ((lim - q) / lim * fuerza if fuerza > 1 else 1.0)
	return m

func _avanzar(e, D_: Dictionary, m: Vector2, spd: float, dt: float, inercia: float):
	var l := m.length()
	var v := spd * minf(1, l) / l if l > 0.05 else 0.0
	var a := 1 - exp(-dt * inercia)
	D_.vx += (m.x * v - D_.vx) * a
	D_.vz += (m.y * v - D_.vz) * a
	if absf(D_.vx) + absf(D_.vz) > 0.04:
		var antes := Vector2(e.x, e.z)
		j.mover(e, D_.vx * dt, D_.vz * dt, e.T.r * 0.85, e.room, false)
		if Vector2(e.x, e.z).distance_to(antes) < Vector2(D_.vx, D_.vz).length() * dt * 0.5:
			D_.vx *= 0.6
			D_.vz *= 0.6
			if randf() < dt * 2:
				D_.sd *= -1

# ---------- paso de cada enemigo
func paso(e, dt: float):
	_elegir(e)
	_paso(e, dt)
	obj = {}

func _paso(e, dt: float):
	var t = e.T
	var D_ = d_(e)
	var jefe: bool = t.has("boss")
	if F.pit_at(e.x, e.z) and e.st != j.SPAWN and absf(e.kx) + absf(e.kz) < 5 and not t.has("ether") and t.ai != "pounce" and not jefe:
		j._matar(e)
		return
	e.st_t += dt
	e.slow = maxf(0, e.slow - dt)
	if e.burn > 0:
		e.burn -= dt
		e.hp -= dt * (5 + e.vida * 0.025) * (0.35 if jefe else 1.0)
		if e.hp <= 0:
			j._matar(e)
			return
	if e.elite == 4 and e.hp < e.vida:
		e.hp = minf(e.vida, e.hp + e.vida * 0.012 * dt)
	_fase(e)
	var furia: bool = jefe and D_.fase >= 2
	var k = (0.5 if e.slow > 0 else 1.0) * (1.35 if e.elite == 1 else 1.0) * (1.25 if F.mut != null and F.mut.id == "prisa" else 1.0) * ([1.0, 1.0, 1.1, 1.24][D_.fase] if jefe else 1.0)
	if not jefe and not t.has("huye") and e.st != j.SPAWN and not invisible():
		k *= _reflejos(e, D_)
	if absf(e.kx) + absf(e.kz) > 0.1:
		j.mover(e, e.kx * dt, e.kz * dt, t.r * 0.8, e.room, false)
		var q = exp(-dt * 7)
		e.kx *= q
		e.kz *= q
	e.cd -= dt * k
	if e.st == j.SPAWN:
		if e.st_t > (1.8 if jefe else 0.9):
			estado(e, j.MOVE)
		return
	if invisible():
		if e.st in [j.MOVE, j.STAG, j.REC]:
			if e.st != j.MOVE:
				estado(e, j.MOVE)
			e.cd = maxf(e.cd, 0.5)
			return
	if t.has("huye"):
		_huir(e, dt, k)
		return
	var dx: float = P.x - e.x
	var dz: float = P.z - e.z
	var d := maxf(0.001, Vector2(dx, dz).length())
	var quiero := atan2(dx, dz)
	if jefe:
		_especial_jefe(e, dt)
	match e.st:
		j.STAG:
			if e.st_t > 0.3:   # se rehacen antes de un golpe
				estado(e, j.MOVE)
				e.cd = maxf(e.cd, 0.3)
		j.REC:
			if e.st_t > t.rec * (0.6 if furia else 1.0):
				estado(e, j.MOVE)
				e.cd = t.cd * randf_range(0.7, 1.3) * (0.55 if furia else 1.0) * (JEFE_CD if jefe else AGR_CD)
		j.WIND:
			if e.st_t < t.wind * 0.55 and t.ai != "pounce":
				e.yaw += clampf(j._dif_ang(quiero, e.yaw), -5 * dt, 5 * dt)
			# el golpe cuerpo a cuerpo cae justo al acabar de armar el brazo
			if t.ai == "melee" and not e.done and not e.rush and e.st_t >= t.wind:
				e.done = true
				Snd.sfx("swing", d)
				if not invisible() and d < t.rng * maxf(1, e.sc) + 0.55 and P.y < 1.9 and absf(j._dif_ang(quiero, e.yaw)) < t.get("arc", 1.2):
					_herir(j._dano_enemigo(e), e)
			if t.ai == "bomb":
				if e.st_t >= t.wind + 0.06:
					j._matar(e)
			elif t.ai == "pounce" and e.st_t >= t.wind:
				estado(e, j.RUSH)
			elif (t.ai == "leap" and e.st_t >= t.wind) or (e.rush and e.st_t >= t.wind * 0.9):
				e.rush = false
				e.yaw = quiero
				estado(e, j.RUSH)
			elif e.st_t >= t.wind + 0.12:
				_resolver(e, d, quiero)
				estado(e, j.REC)
		j.RUSH:
			var antes := Vector2(e.x, e.z)
			j.mover(e, sin(e.yaw) * t.get("lsp", 11.0) * k * dt, cos(e.yaw) * t.get("lsp", 11.0) * k * dt, t.r * 0.85, e.room, false)
			var choca: bool = Vector2(e.x, e.z).distance_to(antes) < t.get("lsp", 11.0) * k * dt * 0.5
			if not e.done and t.ai != "pounce" and d < e.r() + 0.75 and P.y < 1.5:
				e.done = true
				_herir(j._dano_enemigo(e) * 0.9, e)
			if e.st_t > t.get("lt", 0.5) or (choca and e.st_t > 0.12):
				estado(e, j.WIND if furia else j.REC)
		j.CAST:
			if t.ai == "heal":
				_curar(e, dt)
				return
			e.yaw += clampf(j._dif_ang(quiero, e.yaw), -3 * dt, 3 * dt)
			var fase := int(floor(e.st_t / (0.38 if furia else 0.5)))
			if fase > 0 and fase != D_.get("vol", 0):
				D_.vol = fase
				_orbes(e, (16 if furia else 12) + (4 if t.k == "novia" else 0), fase * 0.17, 8.0, 1.25, j._dano_enemigo(e) * 0.6)
			if e.st_t > 1.9:
				D_.vol = 0
				estado(e, j.REC)
		j.RAIN:
			var fase := int(floor(e.st_t / 0.55))
			if fase != D_.get("vol", -1) and fase < (5 if furia else 4):
				D_.vol = fase
				var sitios := [Vector2(P.x, P.z)]
				for i in (5 if furia else 3):
					sitios.append(j._lugar(F.rooms[e.room]))
				for s in sitios:
					j._zona(s.x, s.y, 2.3, 1.0, j._dano_enemigo(e) * 0.75, null)
			if e.st_t > 2.6:
				D_.vol = -1
				estado(e, j.REC)
		j.SUM:
			if not e.done and e.st_t > 0.9:
				e.done = true
				Snd.sfx("roar")
				var n := 2 + (1 if furia else 0)
				for i in n:
					_invocar(e, 1 if i % 2 else int(t.get("add", 0)), 1, false)
			if e.st_t > 1.4:
				estado(e, j.MOVE)
				e.cd = 1.0
		j.MOVE:
			if t.ai == "heal":
				_mover_plañidera(e, dt, d, k)
			else:
				_perseguir(e, D_, dt, d, quiero, k, furia)

func _perseguir(e, D_: Dictionary, dt: float, d: float, quiero: float, k: float, furia: bool):
	var t = e.T
	var jefe: bool = t.has("boss")
	var sd: float = D_.sd
	var dx: float = (P.x - e.x) / d
	var dz: float = (P.z - e.z) / d
	var escala := maxf(1, e.sc / t.get("sc", 1.0))
	# si no avanzan (esquina, mueble), dan un rodeo lateral
	if t.sp:
		if not D_.has("ut") or d < t.rng + 0.8:
			D_.ut = 0.0
			D_.ux = e.x
			D_.uz = e.z
		D_.ut += dt
		if D_.ut > 0.6:
			if Vector2(e.x - D_.ux, e.z - D_.uz).length() < t.sp * 0.12:
				D_.nud = 0.5
				D_.sd *= -1
			D_.ut = 0.0
			D_.ux = e.x
			D_.uz = e.z
		if D_.get("nud", 0.0) > 0:
			D_.nud -= dt
			D_.vx = 0.0
			D_.vz = 0.0
			j.mover(e, (-dz * sd - dx * 0.3) * t.sp * k * dt, (dx * sd - dz * 0.3) * t.sp * k * dt, t.r * 0.85, e.room, false)
			return
	var en_sala: bool = j._sala_de(P.x, P.z) == e.room
	var spd: float = t.sp * k * (1 + minf(0.35, j.planta * 0.015)) * (JEFE_SP if jefe else AGR_SP)
	var aire: bool = t.ai in ["ranged", "support", "pounce"]
	var meta := Vector2(P.x, P.z)
	var sl = D_.slot
	if t.ai in ["leap", "pounce"] or t.sp >= 4.5:
		meta += pvel * clampf(d / (maxf(t.sp, 0.1) * 1.5), 0, 0.65)
	if sl != null and en_sala:
		var rg: float = t.rng * escala
		D_.wt = D_.get("wt", 0.0) + dt
		var R: float = maxf(0.7, rg * 0.7) if sl.on else rg + 2.3 + sl.anillo * 1.2
		var vaiven: float = 0.0 if sl.on else sin(D_.wt * 0.9 + e.id) * 0.8
		meta = Vector2(P.x + sin(sl.a + vaiven / R) * R, P.z + cos(sl.a + vaiven / R) * R)
		if not sl.on and d > rg + 0.9:
			e.cd = maxf(e.cd, 0.3)
		if j._sala_de(meta.x, meta.y) != e.room:
			meta = Vector2(P.x, P.z)
	var giro := 3.5 if jefe else 7.0
	e.yaw += clampf(j._dif_ang(quiero, e.yaw), -giro * dt, giro * dt)
	var el := maxf(0.001, meta.distance_to(Vector2(e.x, e.z)))
	var m := (meta - Vector2(e.x, e.z)) / el
	if t.ai in ["ranged", "support"]:
		m = Vector2(dx, dz)
		D_.sdT = D_.get("sdT", 0.0) - dt
		if D_.sdT <= 0:
			D_.sdT = 1.4 + randf() * 1.8
			if randf() < 0.55:
				D_.sd *= -1
		var q := -1.0 if d < 6.5 else (1.0 if d > 11 else 0.0)
		m = Vector2(m.x * q - m.y * D_.sd * 0.6, m.y * q + m.x * D_.sd * 0.6)
	elif ((t.ai == "leap" and d < 4) or (t.ai == "pounce" and d < 5) or (t.has("stealth") and d < 6)) and e.cd > 0:
		m = Vector2(-dz * sd - dx * 0.2, dx * sd - dz * 0.2)
	elif sl != null and en_sala:
		m *= clampf(el / 1.1, 0, 1)
		if sl.on and d < t.rng * escala * 0.75:
			if el < 0.9:
				m = Vector2.ZERO
			else:
				m *= 0.7
				if el > 1.6:
					e.cd = maxf(e.cd, 0.15)
	elif d < t.rng * escala * 0.75:
		m = Vector2.ZERO
	# con una pared o un foso por medio, siguen el camino de casillas
	if not t.has("ether") and t.sp and el > 1 and not ve(e, meta.x, meta.y, t.r * 0.85 + 0.12, aire):
		var destino := meta if j._sala_de(meta.x, meta.y) == e.room else Vector2(P.x, P.z)
		var w := camino(e, destino.x, destino.y)
		m = (w - Vector2(e.x, e.z)).normalized()
		if not en_sala or not ve(e, P.x, P.z, t.r * 0.85 + 0.12, aire):
			e.cd = maxf(e.cd, 0.2)
	m += _separar(e, 1.05, 1.6)
	for c in F.rooms[e.room].cols:
		var v := Vector2(c.x - e.x, c.z - e.z)
		var q := v.length()
		if q < c.r + t.r + 0.8 and q > 0.01 and v.dot(m) > 0:
			var lado := v.orthogonal() / q
			var s := signf(lado.dot(m))
			m += lado * (s if s != 0 else D_.sd) * 1.2
	_avanzar(e, D_, m, spd, dt, 5.0 if jefe else 8.0)
	if e.cd > 0 or not en_sala or invisible():
		return
	if not jefe and _ataque_especial(e, D_, d, quiero):
		return
	if jefe:
		if d < t.rng + 0.6 and randf() < 0.62:
			estado(e, j.WIND)
			return
		var pat: Array = t.pat
		var s: int = int(pat[D_.pat % pat.size()])
		D_.pat += 1
		if s == j.SUM and _en_sala(e.room) > 3:
			s = j.CAST
		if t.has("blink") and randf() < 0.5:
			_parpadeo(e)
		e.yaw = quiero
		if s == j.RUSH:
			e.rush = true
			estado(e, j.WIND)
		else:
			estado(e, s)
	elif d < t.rng * maxf(1, e.sc) + 0.2:
		if not (t.ai in ["melee", "slam"]) or absf(j._dif_ang(quiero, e.yaw)) < 0.6:
			estado(e, j.WIND)
	elif t.has("charge") and d > 4 and d < 10 and randf() < dt * 1.2:
		e.rush = true
		e.yaw = quiero
		estado(e, j.WIND)

# ataques que se anuncian en el suelo (se ven venir y se esquivan); cada enemigo espera varios segundos entre uno y otro
func _ataque_especial(e, D_: Dictionary, d: float, quiero: float) -> bool:
	var t = e.T
	var ahora: float = j.tiempo
	if not D_.has("esp"):
		D_.esp = ahora + randf_range(1.5, 5.0)
	if ahora < D_.esp:
		return false
	D_.esp = ahora + randf_range(4.0, 8.0) * (0.7 if e.elite > 0 else 1.0)
	var dm: float = j._dano_enemigo(e)
	if t.ai in ["melee", "slam"] and d < 3.2:
		# pisotón: un círculo a su alrededor
		if area(e.x, e.z, 3.0 * maxf(1.0, e.sc), 0.75, dm * 0.8):
			estado(e, j.WIND)
			return true
	elif d > 4.0 and d < 11.0:
		if t.ai == "melee" and randf() < 0.6:
			# embestida
			e.rush = true
			e.yaw = quiero
			estado(e, j.WIND)
			return true
		if t.ai in ["melee", "slam"] or e.elite > 0:
			# grieta: una fila de golpes que avanza hacia ti
			var dir := Vector2(sin(quiero), cos(quiero))
			var hay := false
			for k in range(1, 6):
				var q := Vector2(e.x, e.z) + dir * (1.9 * k)
				hay = area(q.x, q.y, 1.15, 0.55 + 0.13 * k, dm * 0.65) or hay
			if hay:
				e.yaw = quiero
				estado(e, j.WIND)
			return hay
	if t.ai == "ranged" and d < 16.0:
		# andanada en cruz alrededor de donde estás
		var hay: bool = area(P.x, P.z, 1.2, 1.0, dm * 0.6)
		for a in 4:
			var q := Vector2(P.x, P.z) + Vector2.RIGHT.rotated(a * PI / 2) * 2.4
			hay = area(q.x, q.y, 1.2, 1.15, dm * 0.5) or hay
		if hay:
			estado(e, j.WIND)
		return hay
	return false

# cuando atacas de cerca a veces se apartan de lado; malheridos, algunos enloquecen
func _reflejos(e, D_: Dictionary) -> float:
	var ahora: float = j.tiempo
	_embestida(e, D_, ahora)
	if e.st == j.MOVE and P.get("atk") != null and ahora >= D_.get("esq", 0.0) and Vector2(P.x - e.x, P.z - e.z).length() < 3.6:
		D_.esq = ahora + 3.0
		if randf() < 0.35:
			e.kx += cos(e.yaw) * 10.0 * D_.sd
			e.kz -= sin(e.yaw) * 10.0 * D_.sd
	if not D_.has("loco") and e.hp < e.vida * 0.35:
		D_.loco = randf() < 0.5
		if D_.loco:
			Snd.sfx("roar", Vector2(P.x - e.x, P.z - e.z).length())
			j.efectos.anillo(e.x, e.z, 1.6, Color("ff3a20"), 0.4)
	return 1.35 if D_.get("loco", false) else 1.0

# los de cuerpo a cuerpo se lanzan para cerrar distancia; el resto cambia de lado de golpe.
# Con precipicios no lo hacen, para que no se maten solos
func _embestida(e, D_: Dictionary, ahora: float):
	if e.st != j.MOVE or not F.pits.is_empty():
		return
	if not D_.has("emb"):
		D_.emb = ahora + randf_range(1.0, 3.0)
	if ahora < D_.emb:
		return
	D_.emb = ahora + randf_range(1.8, 4.0)
	var v := Vector2(P.x - e.x, P.z - e.z)
	var d := v.length()
	if d > 14 or d < 0.1:
		return
	v /= d
	if e.T.ai == "melee" and d > 3 and d < 6.5:
		e.kx += v.x * 14
		e.kz += v.y * 14
	else:
		var s := -9.0 if randf() < 0.5 else 9.0
		e.kx += -v.y * s
		e.kz += v.x * s

func _resolver(e, d: float, quiero: float):
	var t = e.T
	var D_ = d_(e)
	if t.ai == "melee":
		return
	if t.ai == "support":
		for o in j.enemigos.values():
			if o != e and o.room == e.room and not o.T.has("boss"):
				o.hp = minf(o.vida, o.hp + o.vida * 0.22)
		j.efectos.anillo(e.x, e.z, 14, Color("58ff88"), 0.5)
	if t.has("raise") and j.enemigos.size() < 14 and e.raised < 3 and randf() < 0.45:
		e.raised += 1
		_invocar(e, _tipo("esbirro"), 2, true)
		Snd.sfx("roar", d)
	elif t.ai in ["ranged", "support", "heal"] and not D_.get("lluvia", false):
		var n: int
		if t.ai == "heal":
			n = 3 if e.elite > 0 else 1
		elif t.has("multi"):
			n = 5 if e.elite > 0 else (3 if j.planta > 4 else 1)
		else:
			n = 3 if e.elite > 0 else 1
		var v: float = t.get("ps", 12.0) * (1 + minf(0.4, j.planta * 0.03))
		var desde := Vector3(e.x, 1.5, e.z)
		for i in n:
			var a := quiero + (i - (n - 1) / 2.0) * 0.2
			j._proyectil("foe", desde + Vector3(sin(a), 0, cos(a)) * 0.7, Vector3(sin(a) * v, -0.4 / maxf(d, 0.5) * v, cos(a) * v), j._dano_enemigo(e), {"de": e, "k": t.get("pk", "orbe"), "color": Color({"flecha": "8fe04a", "alma": "a050ff"}.get(t.get("pk", "orbe"), "ff2248"))})
		Snd.sfx("fire", d)
	D_.lluvia = false

# el ladrón no pelea: corre lejos del jugador más cercano, y de vez en cuando se para a resollar
func _huir(e, dt: float, k: float):
	var de := Vector2(P.x, P.z) if obj.is_empty() else Vector2(obj.x, obj.z)
	if e.st != j.MOVE and (e.st != j.STAG or e.st_t > 0.25):
		estado(e, j.MOVE)
	if e.st != j.MOVE:
		return
	if fmod(e.st_t + e.ph, 6.0) > 4.9:   # respiro: es el momento de alcanzarle
		k *= 0.3
	var aqui := Vector2(e.x, e.z)
	var lejos := (aqui - de).angle()
	var mejor := lejos
	var nota := -INF
	for o in [0.0, 0.4, -0.4, 0.8, -0.8, 1.3, -1.3, 1.9, -1.9, 2.6, -2.6]:
		var dir := Vector2.from_angle(lejos + o)
		var libre := 0.0
		for paso_ in [1.0, 2.0, 3.5, 5.0]:
			var q: Vector2 = aqui + dir * paso_
			if not j._libre(q.x, q.y, 0.45, -1, false) or F.lava_at(q.x, q.y):
				break
			libre = paso_
		var v: float = libre * 2.0 - absf(o) * 1.6 - absf(angle_difference(dir.angle(), e.get_meta("rumbo", lejos))) * 0.8
		if v > nota:
			nota = v
			mejor = lejos + o
	e.set_meta("rumbo", mejor)
	var d := Vector2.from_angle(mejor)
	var sp: float = e.T.sp * k * (0.55 if aqui.distance_to(de) > 24.0 else 1.0)
	j.mover(e, d.x * sp * dt, d.y * sp * dt, 0.4, -1, false)
	e.yaw = atan2(d.x, d.y)
