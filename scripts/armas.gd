extends RefCounted
const Efectos = preload("res://scripts/efectos.gd")
const Modelos = preload("res://scripts/modelos.gd")
const Lanzables = preload("res://scripts/lanzables.gd")
# Las 30 armas: ataques especiales y clic derecho (clases.js, armas_nuevas.js, magia.js, ancla.js, murcielagos.js)
const ALT_CD = 3.2
const ALT_ST = 36.0
const AIM_ST = 18.0
const SPIN_T = 0.58
const LEAP_T = 0.78
const ANC_T = 1.1
const BAT_T = 12.0
const BAT_R = 10.0
var j   # juego.gd
var fx: Efectos
var luegos := []      # [momento, Callable]
var banderas := []
var discos := []
var vacios := []
var nubes := []       # murciélagos
var muros := []
var hachas := []
var ancla = null
var marca_ancla: MeshInstance3D   # aro donde caerá el ancla
var frenesi := 0.0

func _init(juego, efectos: Efectos):
	j = juego
	fx = efectos

# ---------- utilidades
var P: Dictionary:
	get: return j.P
var S: Dictionary:
	get: return j.S

func luego(t: float, fn: Callable):
	luegos.append([j.tiempo + t, fn])

func vivos() -> Array:
	return j.enemigos.values().filter(func(e): return e.st != j.SPAWN)

func alto(e) -> float:
	return e.m.alto * e.sc

func dist(e) -> float:
	return Vector2(e.x - P.x, e.z - P.z).length()

func cerca(x: float, z: float, r: float) -> Array:
	return vivos().filter(func(e): return Vector2(e.x - x, e.z - z).length() < r + e.r())

func delante() -> Vector2:
	var f = j._adelante()
	return Vector2(f.x, f.z).normalized()

func dano(W) -> float:
	return j._dano_arma(W)

func pegar(e, d: float, W, kn := 0.0, pesado := false):
	j._golpear(e, d, W, kn, pesado)

func con(W, a: String) -> Dictionary:
	var o = W.duplicate()
	o["a"] = [a]
	return o

func ojos() -> Vector3:
	return Vector3(P.x, P.y + 1.5, P.z)

func mano(lado := 0.26) -> Vector3:
	return Vector3(P.x + cos(P.yaw) * lado - sin(P.yaw) * 0.55, P.y + 1.36, P.z - sin(P.yaw) * lado - cos(P.yaw) * 0.55)

func _no(cd := 0.3):
	Snd.sfx("no")
	P.altCd = cd

func _pagar_st(c: float) -> bool:
	if P.st < j._st_coste(c):
		_no()
		return false
	P.st -= j._st_coste(c)
	P.stDelay = 0.6
	return true

func _pagar_mp(c: float) -> bool:
	if P.mp < c:
		_no()
		return false
	P.mp -= c
	return true

func _anim(dur: float, alt := 0):
	P.atk = {"t": 0.0, "dur": dur, "hd": 9.0, "done": true, "alt": alt, "fn": Callable()}

func _pago(wd, st: float) -> bool:
	if not _pagar_st(st):
		return false
	P.altCd = wd.get("altCd", 6.0) * S.get("cdr", 1.0)
	P.an += 1
	_anim(0.5)
	return true

func _embestir(t: float, inv: float, cd: float):
	var d = delante()
	P.dx = d.x
	P.dz = d.y
	P.dash = t
	P.inv = maxf(P.inv, inv)
	P.cd = cd

func _golpe_suelo(x: float, z: float, r: float, c: Color):
	fx.p.slam(x, z, r, c)
	fx.anillo(x, z, r, c)
	fx.chispas(Vector3(x, 0.15, z), 24, Color(0.54, 0.48, 0.38), 5.0, 0.12, 0.7, 9.0)

# ---------- ataques principales que no son golpe ni proyectil
func especial(W, wd, pw: float) -> bool:
	match wd.t:
		"disco":
			_disco(W, pw, 0, 0.0, false)
		"vacio":
			_vacio(W, wd, pw)
		"ray":
			_rayo(W, wd, pw)
		"aliento":
			_aliento(W, wd, pw)
		"summon":
			_invocar(W, pw)
		"tumba":
			_tumba(W, wd, pw)
		_:
			return false
	return true

func apuntar(rng: float) -> Dictionary:
	var f = j._adelante()
	var o = Gen.sube(ojos())
	var pared = rng
	var d = 0.4
	while d < rng:
		var q = o + f * d
		var c = j.F.cell_at(q.x, q.z)
		var choca = c == -1 or q.y - Gen.alto(q.x, q.z) < 0.05 or q.y > 12
		if not choca and c < 1000:
			for col in j.F.rooms[c].cols:
				if col.t == "col" and Vector2(q.x - col.x, q.z - col.z).length() < col.r:
					choca = true
		if choca:
			pared = d
			break
		d += 0.3
	var mejor = null
	var bs = 1.0
	for e in vivos():
		var p = Gen.sube(Vector3(e.x, alto(e) * 0.6, e.z))
		var v = p - o
		var l = maxf(0.001, v.length())
		var R = e.r() + 0.15
		if l - R > rng:
			continue
		var s = acos(clampf(v.dot(f) / l, -1, 1)) / (0.07 + atan(R * 1.25 / l))
		if s >= bs:
			continue
		var tapado = false
		var k = 0.5
		while k < l - R:
			var q = o + v / l * k
			if j.F.cell_at(q.x, q.z) == -1:
				tapado = true
				break
			k += 0.5
		if not tapado:
			bs = s
			mejor = e
	if mejor:
		return {"e": mejor, "p": Vector3(mejor.x, alto(mejor) * 0.6, mejor.z)}
	var fin: Vector3 = o + f * pared
	return {"e": null, "p": Vector3(fin.x, fin.y - Gen.alto(fin.x, fin.z), fin.z)}

const ROJO := Color("ff2038")

func _rayo(W, wd, pw: float):
	var cont = wd.has("cont")
	var lado = 0.26 if cont or not (P.an % 2) else -0.24
	var t = apuntar(wd.rng)
	# drenar va en el mismo rojo que el efecto de las manos
	var rojo: bool = W.b == "drenar"
	var c: Color = ROJO if rojo else D.col(wd.hand)
	var nucleo: Color = ROJO.lightened(0.2) if rojo else Color.WHITE
	var vida = wd.rate * 1.6 if cont else 0.2
	_anim(wd.rate * 1.3 if cont else minf(0.35, wd.rate * 0.8))
	fx.rayo(mano(lado), t.p, c, vida, 0.035, nucleo)
	fx.p.haz(W.b, mano(lado), t.p)
	if cont:
		fx.rayo(mano(-0.24), t.p, c, vida, 0.035, nucleo)
	if not cont or P.an % 3 == 0:
		Snd.sfx(wd.get("snd", "zap"))
	fx.chispas(t.p, 4 if cont else 14, c, 3.0, 0.07, 0.35)
	if t.e == null:
		return
	var d0 = dano(W) * pw
	var e = t.e
	pegar(e, d0, W, 0.45 if W.b == "rayo" else 1.0)
	if wd.has("drain"):
		P.hp = minf(S.hp, P.hp + d0 * S.dmg * wd.drain * S.hambre)
	if wd.has("chain"):
		var dados = {e.id: true}
		var actual = e
		var desde = t.p
		for i in int(wd.chain) + int(S.get("cadena", 0)):
			var n = null
			var bd = 6.0
			for o in vivos():
				var dd = Vector2(o.x - actual.x, o.z - actual.z).length()
				if not dados.has(o.id) and o.room == actual.room and dd < bd:
					bd = dd
					n = o
			if n == null:
				break
			dados[n.id] = true
			var q = Vector3(n.x, alto(n) * 0.6, n.z)
			fx.rayo(desde, q, c, vida if cont else 0.22)
			pegar(n, d0 * pow(0.7, i + 1), W, 1.0)
			actual = n
			desde = q

# la llamarada de escarcha: un cono delante, que las paredes cortan
func _aliento(W, wd, pw: float):
	var f = j._adelante()
	var o = ojos()
	var abre: float = 0.36 + 0.07 * S.salva
	var largo: float = wd.rng
	var d := 0.5
	while d < wd.rng:
		var q = o + f * d
		if j.F.cell_at(q.x, q.z) == -1 or q.y < 0.05:
			largo = d
			break
		d += 0.4
	_anim(wd.rate * 1.4)
	for lado in [0.26, -0.24]:
		var boca: Vector3 = mano(lado) + f * 0.25
		for i in 3:
			var dir: Vector3 = (f + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * abre * 0.55).normalized()
			var v: float = randf_range(13.0, 18.0)
			var vida: float = maxf(0.08, (largo - 0.6) / v)
			var tipo: String = ["smoke_08", "smoke_08", "star_04"][i]
			fx.p.fx(tipo, boca.x, boca.y, boca.z, {"s": 0.08 if i < 2 else 0.05, "s1": 1.5 if i < 2 else 0.3, "life": vida,
				"c": [0x58c8ff, 0xc8f4ff, 0xffffff][i], "a": 0.55 if i < 2 else 0.95, "glow": 1.4 if i < 2 else 2.6,
				"vx": dir.x * v, "vy": dir.y * v, "vz": dir.z * v, "vr": randf_range(-5.0, 5.0)})
		if randf() < 0.6:
			var dir: Vector3 = (f + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * abre).normalized()
			fx.p.fx("light_02", boca.x, boca.y, boca.z, {"s": 0.07, "s1": 0.02, "life": largo / 14.0, "c": 0xf0fcff, "glow": 3.0,
				"vx": dir.x * 14.0, "vy": dir.y * 14.0, "vz": dir.z * 14.0, "g": 2.0})
	if P.an % 4 == 0:
		Snd.sfx(wd.get("snd", "ice"))
	for e in vivos():
		var v: Vector3 = Vector3(e.x, alto(e) * 0.6, e.z) - o
		var l = maxf(0.001, v.length())
		if l - e.r() > largo:
			continue
		if acos(clampf(v.dot(f) / l, -1.0, 1.0)) > abre + atan(e.r() / l):
			continue
		pegar(e, dano(W) * pw, W, 0.0)
		if randf() < 0.3:
			fx.chispas(Vector3(e.x, alto(e) * 0.6, e.z), 4, Color("bff4ff"), 2.0, 0.08, 0.4)

func _punto_suelo(maximo: float) -> Vector2:
	var f = j._adelante()
	var y0 = P.y + 1.5
	var t = minf(y0 / -f.y if f.y < -0.02 else maximo, maximo)
	var q = Vector2(P.x + f.x * t, P.z + f.z * t)
	for k in 20:
		if j.F.cell_at(q.x, q.y) != -1:
			break
		t *= 0.9
		q = Vector2(P.x + f.x * t, P.z + f.z * t)
	return q

func _tumba(W, wd, pw: float):
	var q = _punto_suelo(wd.get("rng", 16.0))
	var R = 1.7 * S.get("radio", 1.0)
	Snd.sfx("bone")
	_anim(0.35)
	fx.p.fx("circle_03", q.x, 0.07, q.y, {"flat": true, "s": R * 2, "s1": R * 1.9, "life": 0.45, "c": 0x7dff5a})
	luego(0.45, func():
		var dados = cerca(q.x, q.y, R)
		fx.chispas(Vector3(q.x, 0.2, q.y), 30, Color("d8c0ff"), 4.0, 0.12, 0.7, 8.0)
		fx.p.fx("smoke_07", q.x, 0.6, q.y, {"s": 1.6, "s1": 3, "life": 0.6, "c": 0x5aff6a})
		Snd.sfx("dark")
		for e in dados:
			pegar(e, dano(W) * pw * (1.85 if dados.size() == 1 else 1.0), W, 3.0))

# ---------- clic derecho
func clic_derecho(W, wd):
	if P.altCd > 0 or P.spin > 0 or P.chg != null or P.swap > 0 or P.down:
		return
	var R = (wd.get("rng", 3.0) + 0.9) * S.reach
	match wd.get("alt", ""):
		"giro", "salto", "carga":
			if not _pagar_st(ALT_ST):
				return
			P.altCd = ALT_CD * S.get("cdr", 1.0)
			P.atk = null
			P.combo = 0
			P.an += 1
			if wd.alt == "giro":
				P.spin = SPIN_T
				P.cd = SPIN_T + 0.08
				P.inv = maxf(P.inv, 0.4)
				P.spinS = {"hit": {}, "yaw": P.yaw, "R": R, "k": 1.9 if wd.has("dual") else (0.95 if wd.has("heavy") else 1.35)}
				Snd.sfx("heavy")
				fx.p.spin(P.x, P.y + 1.05, P.z, R, wd.get("col", 0xbcd4ff), SPIN_T, P)
			elif wd.alt == "salto":
				P.leapT = LEAP_T
				P.cd = LEAP_T + 0.35
				P.inv = maxf(P.inv, LEAP_T + 0.1)
				P.vy = 21.0 * LEAP_T / 2.0
				P.y = 0.01
				P.leap = {"x": -sin(P.yaw), "z": -cos(P.yaw), "R": R + 0.8}
				P.spinS = {"hit": {}, "yaw": P.yaw, "R": R, "k": 0.5}
				fx.p.spin(P.x, P.y + 1.05, P.z, R * 0.85, wd.get("col", 0xb070ff), LEAP_T * 0.72, P)
				Snd.sfx("heavy")
				Snd.sfx("jump")
			else:
				_embestir(0.36, 0.42, 0.55)
				P.chg = {}
				Snd.sfx("dash")
				Snd.sfx("swing")
		"escudazo":
			if not _pago(wd, 24):
				return
			_embestir(0.38, 0.6, 0.7)
			P.mcar = {"t": 0.38, "hit": {}}
			fx.p.fx("trace_03", P.x, 1, P.z, {"s": 1.4, "s1": 2.2, "life": 0.3, "c": 0xffd070})
			P.atk = null
			Snd.sfx("dash")
			Snd.sfx("block")
		"egida":
			if not _pago(wd, 22):
				return
			Snd.sfx("throw")
			disparar(W, {"k": "egida", "dmg": dano(W) * 1.9, "sp": 34.0, "pr": 0.25, "pierce": 3, "kn": 8.0, "life": 1.2, "pesado": true})
		"cataclismo":
			if not _pago(wd, 32):
				return
			var x = P.x
			var z = P.z
			Snd.sfx("slam")
			var radios = [2.6, 4.4, 6.2]
			for i in 3:
				var r = radios[i]
				luego(i * 0.26, func():
					_golpe_suelo(x, z, r, Color("ffd860"))
					Snd.sfx("boom", 4)
					j.sacudida = maxf(j.sacudida, 0.55 + i * 0.15)
					for e in cerca(x, z, r):
						if Vector2(e.x - x, e.z - z).length() > r - 2.2:
							pegar(e, dano(W) * 0.85, W, 8, true))
		"doble":
			if not _pago(wd, 20):
				return
			_anim(0.55)
			P.atk.both = 1
			P.atk.hd = 0.22
			P.cd = 0.55
			Snd.sfx("swing")
			luego(0.2, func():
				if P.down:
					return
				var d = delante()
				var n = 0
				for e in vivos():
					var v = Vector2(e.x - P.x, e.z - P.z)
					if v.length() > 3 + e.r() or v.normalized().dot(d) < 0.35:
						continue
					pegar(e, dano(W) * 2.6, W, 13, true)
					n += 1
				Snd.sfx("heavy" if n else "swing")
				j.sacudida = maxf(j.sacudida, 0.55 if n else 0.25)
				fx.chispas(Vector3(P.x + d.x * 1.8, 0.4, P.z + d.y * 1.8), 22, Color("ffc080"), 4.5, 0.08, 0.45)
				fx.p.fx("circle_05", P.x + d.x * 1.8, 0.15, P.z + d.y * 1.8, {"s": 0.6, "s1": 2.4, "life": 0.32, "c": 0xffb070}))
		"diezmar":
			if not _pago(wd, 30):
				return
			Snd.sfx("heavy")
			fx.p.spin(P.x, P.y + 1.05, P.z, 4.4, 0xff7040, 0.35, P)
			if j.manos != null:
				j.manos._barrido(4.4, Color.html("ff7040"), 0.35)
			j.sacudida = maxf(j.sacudida, 0.45)
			var n = 0
			for e in cerca(P.x, P.z, 4.4):
				var fuera = dist(e) > 2.1
				pegar(e, dano(W) * (1.9 if fuera else 0.6), con(W, "fuego") if fuera else W, 6, fuera)
				if fuera:
					n += 1
					fx.chispas(Vector3(e.x, alto(e) * 0.6, e.z), 10, Color("a01010"), 3.0)
			if n:
				P.hp = minf(S.hp, P.hp + S.hp * 0.045 * mini(n, 3))
		"torbellino":
			if not _pago(wd, 22):
				return
			_embestir(0.3, 0.35, 0.4)
			P.tor = {"hit": {}, "t": 0.34}
			Snd.sfx("dash")
			Snd.sfx("swing")
			fx.p.spin(P.x, P.y + 1.05, P.z, 2.2, 0xffd0a0, 0.34, P)
		"batazo":
			if not _pago(wd, 28):
				return
			var f = atan2(-sin(P.yaw), -cos(P.yaw))
			Snd.sfx("heavy")
			j.sacudida = maxf(j.sacudida, 0.45)
			var n = 0
			for e in vivos():
				var d = dist(e)
				if d - e.r() > wd.get("rng", 3.0) * 1.15 * S.reach:
					continue
				if d > e.r() + 0.4 and absf(angle_difference(f, atan2(e.x - P.x, e.z - P.z))) > 0.9:
					continue
				pegar(e, dano(W) * 1.6, W, 32, true)
				fx.chispas(Vector3(e.x, alto(e) * 0.7, e.z), 16, Color("fff0c8"), 4.0)
				n += 1
			if n:
				Snd.sfx("slam")
		"muro":
			if not _pagar_mp(26):
				return
			P.altCd = wd.get("altCd", 8.0) * S.get("cdr", 1.0)
			P.an += 1
			_muro()
		"desgarrar":
			var L = vivos().filter(func(e): return e.jav > 0 and dist(e) < 24)
			if L.is_empty():
				_no()
				return
			P.altCd = wd.get("altCd", 4.0) * S.get("cdr", 1.0)
			P.an += 1
			Snd.sfx("hit")
			Snd.sfx("heavy")
			for e in L:
				var n = e.jav
				e.jav = 0
				fx.chispas(Vector3(e.x, alto(e) * 0.7, e.z), 6 + n * 2, Color("a01010"), 3.0)
				fx.p.fx("slash_02", e.x, alto(e) * 0.6, e.z, {"s": 0.8, "s1": 1.4, "life": 0.2, "c": 0xffd0a0})
				pegar(e, dano(W) * 0.9 * (1 + (n - 1) * 0.75), W, 2, n >= 4)
		"plantar":
			if not _pagar_st(26):
				return
			P.altCd = wd.get("altCd", 18.0) * S.get("cdr", 1.0)
			P.an += 1
			_anim(0.45)
			_plantar(W)
		"rebote":
			if not discos.is_empty() or not _pagar_st(30):
				return
			P.altCd = wd.get("altCd", 5.0) * S.get("cdr", 1.0) / S.fast
			P.an += 1
			var n = 1 + S.salva
			for i in n:
				_disco(W, 1.3, 3, (i - (n - 1) / 2.0) * 0.22, true)
		"canalroca":
			if P.atk != null or not _pagar_mp(22):
				return
			P.altCd = wd.get("altCd", 8.0) * S.get("cdr", 1.0)
			P.an += 1
			P.roca = {"t": 0.0, "W": W}
			Snd.sfx("stoneRise")
			_anim(1.2, 1)
			j.msg("Canalización pétrea")

# clic derecho de hechizos (SALT) y curación
func hechizo(W, wd):
	if wd.has("heal"):
		_curarse(W)
		return
	if P.altCd > 0 or P.swap > 0:
		return
	var coste = {"fuego": [26, 3], "hielo": [28, 5], "rayo": [30, 4], "baculo": [22, 4], "grimorio": [30, 8], "calaveras": [30, 4], "drenar": [24, 4], "hueso": [28, 4], "vacio": [15, 2], "colonia": [25, 9]}
	if not coste.has(W.b):
		return
	if P.mp < coste[W.b][0]:
		_no()
		return
	var pw = (1 + 0.11 * (W.lvl - 1)) * S.get("nova", 1.0) * sqrt(j.RAR_M[W.r])
	if not _lanzar_hechizo(W, wd, pw):
		_no()
		return
	P.mp -= coste[W.b][0]
	P.altCd = coste[W.b][1] * S.get("cdr", 1.0)
	if j.manos != null and W.b in ["rayo", "hielo"]:
		j.manos.sosten = 1.1
	P.an += 1

func _curarse(W):
	if P.mp < 30 or P.hp >= S.hp:
		Snd.sfx("no")
		P.cd = 0.35
		return
	P.mp -= 30
	P.cd = 1.1
	P.an += 1
	_anim(0.5)
	var v = S.hp * minf(0.4, 0.24 * S.get("heal", 1.0) * (1 + 0.03 * (W.lvl - 1)))
	P.hp = minf(S.hp, P.hp + v)
	j.coop.curar_aliados(P.x, P.z, 6.0, 0.2)
	Snd.sfx("heal")
	fx.chispas(Vector3(P.x, 0.4, P.z), 30, Color("6dff8a"), 2.0, 0.08, 0.8, -2.0)
	fx.p.cura(P.x, P.y, P.z)
	fx.efk("luz", Vector3(P.x, 0.05, P.z))
	j.msg("+%d de vida" % roundi(v))

func _lanzar_hechizo(W, wd, pw: float) -> bool:
	var f = j._adelante()
	var d = delante()
	match W.b:
		"fuego":
			for e in vivos():
				var v = Vector2(e.x - P.x, e.z - P.z)
				var l = maxf(0.001, v.length())
				if l < 7.5 + e.r() and (v.x * f.x + v.y * f.z) / l > 0.72:
					pegar(e, 26 * pw, {"b": "fuego", "a": ["fuego"]}, 6)
			for i in range(1, 8):
				var s = randf_range(-0.5, 0.5) * i * 0.7
				fx.chispas(Vector3(P.x + d.x * i - d.y * s, 0.8, P.z + d.y * i + d.x * s), 6, Color("ff6a20"), 2.0, 0.1 + i * 0.02, 0.45, -3.0)
			for i in range(1, 8):
				for k in 2:
					var s = randf_range(-0.5, 0.5) * i * 0.7
					fx.p.fx("flame_02" if k else "fire_01", P.x + d.x * i - d.y * s, 0.6 + randf() * 0.6, P.z + d.y * i + d.x * s, {"s": 0.9 + i * 0.12, "s1": 0.3, "life": 0.45, "c": 0xff6a20, "vy": 1.2})
			fx.anillo(P.x + d.x * 3.5, P.z + d.y * 3.5, 3.5, Color("ff6a20"))
			Snd.sfx("fire")
			Snd.sfx("boom", 5)
		"hielo":
			for i in 14:
				var a = float(i) / 14 * TAU
				fx.p.fx("star_08", P.x + sin(a) * 3, 1, P.z + cos(a) * 3, {"s": 0.6, "s1": 1.4, "life": 0.5, "c": 0xbff4ff})
			for e in cerca(P.x, P.z, 6.5):
				pegar(e, 16 * pw, {"b": "hielo", "a": ["hielo"]}, 3, true)
			fx.anillo(P.x, P.z, 6.5, Color("bff4ff"))
			fx.efk("hielo", Vector3(P.x + d.x * 2.5, 0.05, P.z + d.y * 2.5), 1.5)
			fx.chispas(Vector3(P.x, 1, P.z), 40, Color("bff4ff"), 6.0)
			Snd.sfx("frz")
			Snd.sfx("ice")
		"rayo":
			var actual = apuntar(14).e
			if actual == null:
				var bd = 10.0
				for e in vivos():
					var v = Vector2(e.x - P.x, e.z - P.z)
					if v.length() < bd and v.normalized().dot(d) > 0.5:
						bd = v.length()
						actual = e
			if actual == null:
				return false
			var dados = {}
			var desde = mano()
			var k = 0
			while k < 5 and actual != null:
				dados[actual.id] = true
				var a = actual
				var hasta = Vector3(a.x, alto(a) * 0.6, a.z)
				fx.rayo(desde, hasta, Color("9ec8ff"), 0.35, 0.05)
				fx.p.haz("rayo", desde, hasta)
				fx.efk("rayo", Vector3(a.x, 0.05, a.z))
				pegar(a, 26 * pw, null, 3, true)
				desde = hasta
				actual = null
				var bd = 6.5
				for o in vivos():
					var dd = Vector2(o.x - a.x, o.z - a.z).length()
					if not dados.has(o.id) and dd < bd:
						bd = dd
						actual = o
				k += 1
			Snd.sfx("zap")
			j.sacudida = maxf(j.sacudida, 0.25)
		"baculo":
			var l = 0.0
			var s = 0.3
			while s <= 7.0:
				if not j._libre(P.x + d.x * s, P.z + d.y * s, 0.42, j._sala_bloqueada(), true):
					break
				l = s
				s += 0.3
			fx.chispas(ojos(), 20, Color("d040ff"), 3.0)
			fx.p.fx("magic_03", P.x, 1.2, P.z, {"s": 1.4, "s1": 0.2, "life": 0.35, "c": 0xd040ff})
			j.mover(P, d.x * l, d.y * l, 0.42, j._sala_bloqueada(), true)
			P.inv = maxf(P.inv, 0.35)
			fx.anillo(P.x, P.z, 4.5, Color("a050ff"))
			fx.p.fx("magic_03", P.x, 1.2, P.z, {"s": 0.4, "s1": 2.6, "life": 0.4, "c": 0xd040ff})
			for e in cerca(P.x, P.z, 4.5):
				pegar(e, 20 * pw, null, 9, true)
			Snd.sfx("portal")
		"grimorio":
			P.guard = maxf(P.guard, 4.0)
			fx.efk("escudo", Vector3(P.x, 0.05, P.z), 1.2)
			fx.chispas(Vector3(P.x, 1, P.z), 30, Color("e8dcc0"), 2.0, 0.08, 0.8, -1.0)
			for i in 10:
				var a = float(i) / 10 * TAU
				fx.p.fx("spark_01", P.x + sin(a) * 1.2, 1 + randf(), P.z + cos(a) * 1.2, {"s": 0.5, "s1": 0.1, "life": 0.8, "c": 0xe8dcc0, "vy": 0.6})
			j.msg("Égida de huesos: recibes menos daño")
			Snd.sfx("bone")
			Snd.sfx("block")
		"calaveras":
			for i in 8:
				disparar(W, {"dmg": dano(W) * 0.8, "sp": wd.sp, "pr": wd.pr, "pierce": S.pierce, "hom": true, "yw": i / 8.0 * TAU, "life": 2.6})
			Snd.sfx("dark")
		"drenar":
			var t = apuntar(12)
			if t.e == null:
				return false
			var dm = 48 * pw
			pegar(t.e, dm, null, 2, true)
			var cura: float = minf(S.hp * 0.25, dm * 0.5)
			P.hp = minf(S.hp, P.hp + cura)
			j.flotantes.append({"pos": Vector3(P.x, P.y + 2.0, P.z) + j._adelante() * 1.5, "t": 0.0, "s": "+%d" % roundi(cura), "c": Color("ff6a8a")})
			fx.rayo(mano(), t.p, ROJO, 0.6, 0.07, ROJO.lightened(0.2))
			fx.p.haz("drenar", mano(), t.p)
			fx.efk("oscuro", Vector3(t.p.x, 0.05, t.p.z), 0.8)
			fx.p.cura(P.x, P.y, P.z)
			Snd.sfx("drain")
			Snd.sfx("dark")
		"hueso":
			for e in vivos():
				var v = Vector2(e.x - P.x, e.z - P.z)
				var a = v.dot(d)
				if a > 0 and a < 10.5 and absf(v.x * d.y - v.y * d.x) < 1.3 + e.r():
					pegar(e, 30 * pw, null, 9, true)
			var s = 1.0
			while s <= 10.0:
				fx.chispas(Vector3(P.x + d.x * s, 0.15, P.z + d.y * s), 6, Color("e8dcc0"), 3.0, 0.1, 0.45)
				fx.p.fx("spark_01", P.x + d.x * s, 0.3, P.z + d.y * s, {"s": 0.7, "s1": 0.1, "life": 0.5, "c": 0xe8dcc0, "vy": 2.5})
				s += 0.8
			Snd.sfx("bone")
			Snd.sfx("slam")
			j.sacudida = maxf(j.sacudida, 0.3)
		"vacio":
			if vacios.is_empty():
				return false
			for o in vacios:
				_implosion(o, 1.5)
			vacios.clear()
		"colonia":
			if nubes.is_empty():
				return false
			frenesi = j.tiempo + 5
			Snd.sfx("summon")
	return true

# clic derecho que se mantiene: ballesta cargada y ancla
func cargando(dt: float, W, wd, pulsado: bool):
	var es_ancla = wd.alt == "garfio"
	var coste = 28.0 if es_ancla else AIM_ST
	var tope = ANC_T if es_ancla else wd.get("chgT", 1.0)
	if P.carga == null:
		if pulsado and not P.cargaH and P.altCd <= 0 and P.cd <= 0 and P.swap <= 0 and (not es_ancla or (ancla == null and P.gancho == null)):
			if P.st < j._st_coste(coste):
				_no(0.4)
			else:
				P.carga = {"t": 0.0}
				Snd.sfx("swing")
		P.cargaH = pulsado
		return
	P.cargaH = pulsado
	var c = P.carga
	if es_ancla:
		# mientras se carga, el brazo se queda atrás y un aro marca hasta dónde llegará
		var k0: float = minf(1.0, c.t / tope)
		P.atk = {"t": k0 * 0.42 * 0.9, "dur": 0.9, "hd": 9.0, "done": true, "alt": 0, "anc": 1, "fn": Callable()}
		if pulsado:
			_marcar_ancla(6.0 + 14.0 * k0, k0 >= 1.0)
	if pulsado:
		var antes = c.t < tope
		c.t = minf(tope, c.t + dt)
		if randf() < dt * 14:
			var f = j._adelante()
			fx.p.fx("spark_05", P.x + f.x * 0.8, P.y + 1.4, P.z + f.z * 0.8, {"s": 0.25 + (c.t / tope) * 0.3, "s1": 0.05, "life": 0.25, "c": 0xffd27a, "a": 0.8})
		if antes and c.t >= tope:
			fx.p.carga(P.x, P.z, 1, wd.get("col", 0xffd27a))
			Snd.sfx("pick")
		return
	var k = c.t / tope
	P.carga = null
	P.st -= j._st_coste(coste)
	P.stDelay = 0.6
	P.cd = 0.45 if not es_ancla else 0.5
	P.an += 1
	if es_ancla:
		P.altCd = wd.get("altCd", 5.0) * S.get("cdr", 1.0)
		_anim(0.5)
		_lanzar_ancla(W, 6.0 + 14.0 * k)
		return
	P.altCd = 0.9 * S.get("cdr", 1.0) / S.fast
	var ff = j._adelante()
	fx.p.fx("flare_01", P.x + ff.x, P.y + 1.45, P.z + ff.z, {"s": 0.5 + k, "s1": 0.2, "life": 0.12, "c": 0xffd27a})
	var lleno = k >= 0.99
	var m = wd.get("chgM", 2.4) * (0.35 + 0.65 * k)
	var n = 1 + S.salva
	for i in n:
		disparar(W, {"dmg": dano(W) * m * (1.15 if lleno else 1.0), "sp": wd.sp * 1.45, "pr": wd.pr * 1.3, "pierce": 2 + roundi(k * 4) + S.pierce, "kn": wd.get("kn", 3.0) * (1 + k), "life": 2.4, "yw": (i - (n - 1) / 2.0) * 0.07})
	Snd.sfx(wd.get("snd", "shoot"))
	Snd.sfx("heavy")
	j.sacudida = maxf(j.sacudida, 0.15 + k * 0.25)

func abanico(W, wd):
	if P.altCd > 0 or P.cd > 0 or P.swap > 0 or not _pagar_st(ALT_ST * 0.8):
		return
	P.altCd = wd.get("fanCd", 2.6) * S.get("cdr", 1.0) / S.fast
	P.cd = 0.5
	P.an += 1
	_anim(0.5)
	var n = int(wd.get("fanN", 5)) + S.salva
	Snd.sfx(wd.get("snd", "throw"))
	for i in n:
		disparar(W, {"dmg": dano(W) * wd.get("fanD", 0.9), "sp": wd.sp, "pr": wd.pr, "pierce": int(wd.get("pierce", 0)) + S.pierce, "kn": wd.get("kn", 0.0), "yw": (i - (n - 1) / 2.0) * wd.get("fanS", 0.11), "life": 2.0})

# como shoot(): proyectil del jugador desde la mano
func disparar(W, o: Dictionary):
	if not o.has("k"):
		o["k"] = W.b
	var dir = j._adelante().rotated(Vector3.UP, o.get("yw", 0.0))
	var wd = D.WP[W.b]
	o["W"] = W
	o["pr"] = o.get("pr", 0.2)
	o["kn"] = o.get("kn", 0.0)
	o["pierce"] = o.get("pierce", 0)
	if not o.has("color"):
		o["color"] = D.col(wd.get("col", wd.get("hand", 0xffd9a0)))
	j._proyectil("yo", ojos() + dir * 0.5, dir * o.sp, o.dmg, o)

# ---------- objetos propios
func _plantar(W):
	var d = delante()
	var x = P.x + d.x * 1.4
	var z = P.z + d.y * 1.4
	for b in banderas:
		b.m.queue_free()
	banderas.clear()
	var g = Node3D.new()
	fx.add_child(g)
	g.position = Gen.sube(Vector3(x, 0, z))
	var arma = MeshInstance3D.new()
	arma.mesh = j.manos._guardada("arma:estandarte", j.manos.datos.armas.estandarte)
	var mat = Modelos.material_color()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	arma.material_override = mat
	arma.scale = Vector3.ONE * 1.3
	arma.position.y = 0.604 * 1.3
	arma.rotation.y = P.yaw    # el paño mira a quien lo planta
	g.add_child(arma)
	var aro = MeshInstance3D.new()
	var tm = TorusMesh.new()
	tm.inner_radius = 4.88
	tm.outer_radius = 5.0
	aro.mesh = tm
	aro.material_override = Efectos.mat(Color("ffd27a"), 0.45)
	aro.position.y = 0.04
	g.add_child(aro)
	banderas.append({"x": x, "z": z, "fin": j.tiempo + 10, "tick": 0.0, "m": g, "pw": 1 + 0.03 * (W.lvl - 1)})
	Snd.sfx("altar")
	Snd.sfx("slam")

func _malla_disco() -> Node3D:
	if j.manos != null and j.manos.datos.armas.has("disco"):
		var d = Lanzables.disco(j.manos._guardada("arma:disco", j.manos.datos.armas.disco))
		fx.add_child(d)
		return d
	var mi = MeshInstance3D.new()
	var tm = TorusMesh.new()
	tm.inner_radius = 0.16
	tm.outer_radius = 0.3
	mi.mesh = tm
	mi.material_override = Efectos.mat(Color("c8e8ff"))
	fx.add_child(mi)
	return mi

func _disco(W, pw: float, rebotes: int, yo: float, alt: bool):
	var wd = D.WP[W.b]
	var f = j._adelante().rotated(Vector3.UP, yo)
	var v = 24.0 * S.fast
	var p = Vector3(P.x, P.y + 1.35, P.z) + f * 0.6 + Vector3(cos(P.yaw), 0, -sin(P.yaw)) * 0.2
	discos.append({"p": p, "v": f * v, "sp": v, "out": 0.5 / S.fast, "back": false, "hit": {}, "W": W, "dmg": dano(W) * pw, "rb": rebotes, "m": _malla_disco(), "life": 4.0, "alt": alt})
	Snd.sfx(wd.get("snd", "throw"))
	_anim(0.35)

func _vacio(W, wd, pw: float):
	var f = j._adelante()
	var m = MeshInstance3D.new()
	var sm = SphereMesh.new()
	sm.radius = 0.32
	sm.height = 0.64
	m.mesh = sm
	m.material_override = Efectos.mat(Color("07020c"))
	var tm = TorusMesh.new()
	tm.inner_radius = 0.46
	tm.outer_radius = 0.54
	var aro = MeshInstance3D.new()
	aro.mesh = tm
	aro.material_override = Efectos.mat(Color("b070ff"), 0.8)
	m.add_child(aro)
	fx.add_child(m)
	vacios.append({"p": ojos() + f * 0.8, "v": f * 8.0, "t": 2.2, "tick": 0.1, "dmg": dano(W) * pw, "m": m})
	Snd.sfx(wd.get("snd", "dark"))
	_anim(0.35, P.an % 2)

func _implosion(o, k: float):
	Snd.sfx("boom", Vector2(o.p.x - P.x, o.p.z - P.z).length() + 4)
	fx.anillo(o.p.x, o.p.z, 3.8, Color("a050ff"))
	fx.efk("vacio", Vector3(o.p.x, 0.05, o.p.z), 1.2)
	fx.chispas(o.p, 40, Color("b070ff"), 5.0, 0.14, 0.6, 1.0)
	for e in cerca(o.p.x, o.p.z, 3.8):
		var v = Vector2(o.p.x - e.x, o.p.z - e.z).normalized() * 4.0
		j._golpe_directo(e, o.dmg * k, v.x, v.y)
	o.m.queue_free()

func _invocar(W, pw: float):
	var f = j._adelante()
	var c = Vector3(P.x + f.x * 1.6, P.y + 1.7, P.z + f.z * 1.6)
	var g = Node3D.new()
	fx.add_child(g)
	g.position = Gen.sube(c)
	var ala = PrismMesh.new()
	ala.size = Vector3(0.45, 0.12, 0.03)
	var bichos = []
	for i in 12:
		var m = MeshInstance3D.new()
		m.mesh = ala
		m.material_override = Efectos.mat(Color("355c44"))
		g.add_child(m)
		bichos.append({"m": m, "a": randf() * TAU, "r": randf_range(0.35, 1.1), "h": randf_range(-0.35, 0.35), "s": randf_range(2.2, 4.4) * (1.0 if randf() < 0.5 else -1.0), "f": randf() * 9})
	nubes.append({"g": g, "b": bichos, "p": c, "fin": j.tiempo + BAT_T, "dmg": dano(W) * pw, "bite": 0.3})
	while nubes.size() > 2 + j._b("n_alma"):
		nubes.pop_front().g.queue_free()
	Snd.sfx("summon")
	fx.chispas(c, 22, Color("7fffa8"), 2.4)
	_anim(0.4, P.an % 2)

func _muro():
	var d = delante()
	var c = Vector2(P.x + d.x * 5, P.z + d.y * 5)
	var p = Vector2(-d.y, d.x)
	Snd.sfx("bone")
	Snd.sfx("slam")
	var m = Node3D.new()
	fx.add_child(m)
	m.position = Gen.sube(Vector3(c.x, -1.4, c.y))
	for i in range(-4, 5):
		var cono = CylinderMesh.new()
		cono.top_radius = 0.0
		cono.bottom_radius = randf_range(0.16, 0.24)
		cono.height = randf_range(1.2, 1.9)
		var b = MeshInstance3D.new()
		b.mesh = cono
		b.material_override = Efectos.mat(Color("cfc4a8"))
		b.position = Vector3(p.x * i * 0.62, 0.5, p.y * i * 0.62)
		b.rotation = Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2))
		m.add_child(b)
	muros.append({"c": c, "p": p, "t": 0.0, "m": m})
	fx.chispas(Vector3(c.x, 0.1, c.y), 30, Color("d8c0ff"), 4.0, 0.12, 0.7, 8.0)

func _lanzar_ancla(W, alcance: float):
	_soltar_ancla()
	var f = j._adelante()
	# se lanza el mismo modelo que se lleva en la mano
	var m = MeshInstance3D.new()
	m.mesh = j.manos._guardada("arma:ancla", j.manos.datos.armas.ancla)
	m.material_override = Modelos.material_color()
	fx.add_child(m)
	P.atk = {"t": 0.42 * 0.9, "dur": 0.9, "hd": 9.0, "done": true, "alt": 0, "anc": 1, "fn": Callable()}
	ancla = {"p": ojos() + f * 0.7, "f": f, "d": 0.0, "rng": alcance, "W": W, "back": false, "wait": 0.0, "m": m, "spin": 0.0, "cadena": null}
	_colocar_ancla(ancla)
	Snd.sfx("throw")
	Snd.sfx("swing")

func _colocar_ancla(a):
	var b := Basis(Vector3.RIGHT, a.spin) * Basis(Vector3.UP, atan2(a.f.x, a.f.z)) * Basis(Vector3.BACK, 0.4)
	a.m.transform = Transform3D(b * Basis.from_scale(Vector3.ONE * 2.4), a.p)

func _marcar_ancla(alcance: float, lleno: bool):
	if not is_instance_valid(marca_ancla):
		var aro := TorusMesh.new()
		aro.inner_radius = 0.85
		aro.outer_radius = 1.0
		marca_ancla = MeshInstance3D.new()
		marca_ancla.mesh = aro
		fx.add_child(marca_ancla)
	var f: Vector3 = j._adelante()
	var plano := Vector2(f.x, f.z).normalized()
	var fin := Vector2(P.x, P.z)
	var d := 0.5
	while d <= alcance:
		var q: Vector2 = Vector2(P.x, P.z) + plano * d
		if j.F.cell_at(q.x, q.y) == -1:
			break
		fin = q
		d += 0.5
	marca_ancla.material_override = Efectos.mat(Color("ffd27a") if lleno else Color("9fd0ff"))
	marca_ancla.position = Gen.sube(Vector3(fin.x, 0.08, fin.y))
	marca_ancla.scale = Vector3.ONE * (0.6 + 0.25 * sin(j.tiempo * 10) * (1.0 if lleno else 0.3))
	marca_ancla.visible = true

func _soltar_ancla():
	if ancla == null:
		return
	ancla.m.queue_free()
	if ancla.cadena:
		ancla.cadena.queue_free()
	ancla = null

# proyectil del jugador que termina (hacha voladora cae al suelo)
func fin_proyectil(p: Dictionary):
	if p.get("k", "") == "hacha_v":
		var m = Node3D.new()
		fx.add_child(m)
		m.position = Gen.sube(Vector3(p.pos.x, 0.25, p.pos.z))
		if Modelos.mx("w_hachaA") != null:
			m.add_child(Modelos.pieza("w_hachaA"))
		hachas.append({"p": Vector2(p.pos.x, p.pos.z), "t": 0.0, "m": m})

# ---------- cada fotograma
func tick(dt: float):
	for i in range(luegos.size() - 1, -1, -1):
		if j.tiempo >= luegos[i][0]:
			var fn = luegos[i][1]
			luegos.remove_at(i)
			fn.call()
	var W = P.w[P.cur]
	var wd = D.WP[W.b]
	_tick_cuerpo(dt, W, wd)
	_tick_banderas(dt)
	_tick_discos(dt)
	_tick_vacios(dt)
	_tick_nubes(dt)
	_tick_muros(dt)
	_tick_ancla(dt)
	for i in range(hachas.size() - 1, -1, -1):
		var a = hachas[i]
		a.t += dt
		a.m.rotation.y += dt * 2
		var cogida = Vector2(P.x - a.p.x, P.z - a.p.y).length() < 1.4
		if cogida:
			P.altCd = 0.0
			Snd.sfx("pick")
			j.msg("Hacha recogida: lista otra vez")
		if cogida or a.t > 8:
			a.m.queue_free()
			hachas.remove_at(i)

func _tick_cuerpo(dt: float, W, wd):
	P.spin = maxf(0, P.spin - dt)
	P.leapT = maxf(0, P.leapT - dt)
	P.prot = maxf(0, P.prot - dt)
	if P.chg != null:
		fx.p.carga(P.x, P.z, P.yaw, wd.get("col", 0xffb070))
		for e in vivos():
			if not P.chg.has(e.id) and dist(e) < 1.5 + e.r():
				P.chg[e.id] = true
				pegar(e, dano(W) * (2.2 if wd.has("dual") else (1.05 if wd.has("heavy") else 1.5)), W, 16, true)
				j.sacudida = maxf(j.sacudida, 0.35)
		if P.dash <= 0:
			P.chg = null
			fx.anillo(P.x, P.z, 2.0, D.col(wd.get("col", 0xffb070)))
	if P.spinS != null:
		var s = P.spinS
		var avance = 1 - (P.leapT / LEAP_T - 0.28) / 0.72 if P.leap != null else 1 - P.spin / SPIN_T
		var a = TAU * clampf(avance, 0, 1)
		var fin = not (P.spin > 0 or P.leapT > LEAP_T * 0.28)
		for e in vivos():
			if s.hit.has(e.id) or dist(e) > s.R + e.r():
				continue
			var q = angle_difference(s.yaw, atan2(-(e.x - P.x), -(e.z - P.z)))
			if q < -0.5:
				q += TAU
			if q <= a or fin:
				s.hit[e.id] = true
				pegar(e, dano(W) * s.k, W, 20, true)
				j.sacudida = maxf(j.sacudida, 0.3)
		for p in j.proys:
			if p.own == "foe" and Vector2(p.pos.x - P.x, p.pos.z - P.z).length() < s.R:
				p.life = 0.0
				fx.chispas(p.pos, 8, Color("ffe0a0"), 4.0, 0.08, 0.3)
		var w = s.yaw + a
		fx.chispas(Vector3(P.x - sin(w) * s.R * 0.9, P.y + 1.1, P.z - cos(w) * s.R * 0.9), 2, D.col(wd.get("col", 0xbcd4ff)), 0.6, 0.12, 0.35)
		if fin:
			P.spinS = null
	if P.mcar != null:
		var s = P.mcar
		s.t -= dt
		P.inv = maxf(P.inv, 0.15)
		for e in vivos():
			if not s.hit.has(e.id) and dist(e) < 1.5 + e.r():
				s.hit[e.id] = true
				pegar(e, dano(W) * 0.4, W, 10)
				Snd.sfx("block")
		if s.t <= 0 or P.down:
			P.mcar = null
			P.dash = 0.0
			if not P.down:
				var d = delante()
				var c = Vector2(P.x + d.x * 1.6, P.z + d.y * 1.6)
				P.inv = maxf(P.inv, 0.25)
				_anim(0.45)
				for e in cerca(c.x, c.y, 2.4):
					pegar(e, dano(W) * 2, W, 16, true)
				Snd.sfx("heavy")
				Snd.sfx("hit")
				j.sacudida = maxf(j.sacudida, 0.6)
				_golpe_suelo(c.x, c.y, 3.2, Color("ffd070"))
				fx.p.fx("circle_05", c.x, 0.15, c.y, {"s": 0.8, "s1": 3.2, "life": 0.4, "c": 0xffe08a})
	if P.tor != null:
		P.tor.t -= dt
		if P.tor.t <= 0:
			P.tor = null
		else:
			for e in vivos():
				if not P.tor.hit.has(e.id) and dist(e) < 2.2 + e.r():
					P.tor.hit[e.id] = true
					pegar(e, dano(W) * 1.5, con(W, "fuego"), 4)
					fx.chispas(Vector3(e.x, alto(e) * 0.6, e.z), 8, Color("a01010"), 3.0)
	P.coraza = 0.0 if P.down else maxf(0.0, P.coraza - dt)
	if P.roca != null:
		if P.down or W.b != "geoda":
			P.roca = null
		else:
			P.roca.t += dt
			P.mp = minf(S.mp, P.mp + 10 * dt)
			fx.chispas(Vector3(P.x, P.y + 0.9, P.z), 1, Color("9b8a70"), 1.6, 0.14, 0.55, 3.0)
			if P.roca.t >= 1.2:
				var w = P.roca.W
				P.roca = null
				P.prot = 10.0
				P.protK = 0.65
				P.coraza = 10.0
				_golpe_suelo(P.x, P.z, 5.5, Color("9b8a70"))
				Snd.sfx("heavy")
				j.sacudida = maxf(j.sacudida, 0.55)
				for e in cerca(P.x, P.z, 5.5):
					pegar(e, dano(w) * 1.45, w, 22, true)
	if P.gancho != null:
		var h = P.gancho
		h.t += dt
		var e = h.e
		if not j.enemigos.has(e.id) or h.t > 0.9 or P.down:
			P.gancho = null
		else:
			var v = Vector2(e.x - P.x, e.z - P.z)
			var l = v.length()
			var R = e.r() + 1.1
			fx.rayo(mano(), Vector3(e.x, alto(e) * 0.6, e.z), Color("9aa0a8"), 0.03, 0.03)
			if l > R:
				var paso = minf(l - R, 26 * dt)
				var x0 = P.x
				var z0 = P.z
				j.mover(P, v.x / l * paso, v.y / l * paso, 0.42, j._sala_bloqueada(), true)
				P.vx = 0.0
				P.vz = 0.0
				P.inv = maxf(P.inv, 0.2)
				if Vector2(P.x - x0, P.z - z0).length() > paso * 0.3:
					return
			P.gancho = null
			P.vy = 3.0
			P.y = maxf(P.y, 0.01)
			Snd.sfx("slam")
			Snd.sfx("heavy")
			j.sacudida = maxf(j.sacudida, 0.55)
			_golpe_suelo(P.x, P.z, 3.2, Color("9fb8d8"))
			for q in cerca(P.x, P.z, 3.2):
				pegar(q, dano(h.W) * 0.8, h.W, 9, true)

# al tocar el suelo tras el salto de la guadaña
func aterrizar():
	var L = P.leap
	var W = P.w[P.cur]
	var wd = D.WP[W.b]
	P.leap = null
	P.leapT = 0.0
	P.spinS = null
	P.slamT = 0.4
	var x = P.x + L.x * 1.3
	var z = P.z + L.z * 1.3
	_golpe_suelo(x, z, L.R, D.col(wd.get("col", 0xb070ff)))
	fx.chispas(Vector3(x, 0.3, z), 30, Color("b070ff"), 6.0, 0.16, 0.7, 4.0)
	Snd.sfx("slam")
	Snd.sfx("boom", 5)
	j.sacudida = 0.9
	for e in cerca(x, z, L.R):
		pegar(e, dano(W) * 1.35, W, 14, true)

func _tick_banderas(dt: float):
	for i in range(banderas.size() - 1, -1, -1):
		var b = banderas[i]
		if j.tiempo > b.fin:
			b.m.queue_free()
			banderas.remove_at(i)
			continue
		if randf() < dt * 20:
			var a = randf() * TAU
			var r = randf() * 5
			fx.chispas(Vector3(b.x + sin(a) * r, 0.1, b.z + cos(a) * r), 1, Color("ffd27a"), 0.3, 0.07, 0.7, -3.0)
		b.tick -= dt
		if b.tick > 0:
			continue
		b.tick = 1.0
		if not P.down and Vector2(P.x - b.x, P.z - b.z).length() < 5:
			P.hp = minf(S.hp, P.hp + S.hp * 0.03 * b.pw * S.get("heal", 1.0))
		j.coop.curar_aliados(b.x, b.z, 5.0, 0.03 * b.pw)
		for e in cerca(b.x, b.z, 5):
			e.slow = maxf(e.slow, 1.2)

func _tick_discos(dt: float):
	for i in range(discos.size() - 1, -1, -1):
		var d = discos[i]
		d.life -= dt
		if d.back or d.out <= 0:
			if not d.back:
				d.back = true
				d.hit.clear()
			var v = Vector3(P.x, P.y + 1.3, P.z) - d.p
			if v.length() < 1.1 or d.life <= 0:
				d.m.queue_free()
				discos.remove_at(i)
				Snd.sfx("pick")
				continue
			d.v = v.normalized() * d.sp * 1.1
		else:
			d.out -= dt
		var n = maxi(1, int(ceil(Vector2(d.v.x, d.v.z).length() * dt / 0.4)))
		for q in n:
			d.p += d.v * dt / n
			if d.p.y < 0.22:
				d.p.y = 0.22
				if not d.back:
					d.v = Vector3(d.v.x * 0.85, absf(d.v.y) * 0.3 + 3.2, d.v.z * 0.85)
					d.out = minf(d.out, 0.28)
					Snd.sfx("block", 6)
			if not d.back and j.F.cell_at(d.p.x, d.p.z) == -1:
				d.back = true
				d.hit.clear()
				fx.chispas(d.p, 8, Color("ffe0a0"), 2.0, 0.05, 0.3)
				break
			for e in vivos():
				if d.hit.has(e.id) or Vector2(d.p.x - e.x, d.p.z - e.z).length() >= e.r() + 0.45 or d.p.y >= alto(e) + 0.2:
					continue
				d.hit[e.id] = true
				pegar(e, d.dmg, d.W, 3)
				if d.rb > 0:
					d.rb -= 1
					var nx = null
					var bd = 9.0
					for o in vivos():
						var dd = Vector2(o.x - e.x, o.z - e.z).length()
						if not d.hit.has(o.id) and dd < bd:
							bd = dd
							nx = o
					if nx:
						d.v = (Vector3(nx.x, alto(nx) * 0.6, nx.z) - d.p).normalized() * d.sp
						d.out = 1.0
					else:
						d.rb = 0
						d.back = true
						d.hit.clear()
		d.m.position = Gen.sube(d.p)
		d.m.rotate_y(dt * 24)

func _tick_vacios(dt: float):
	for i in range(vacios.size() - 1, -1, -1):
		var o = vacios[i]
		o.t -= dt
		if o.t <= 0:
			_implosion(o, 1.0)
			vacios.remove_at(i)
			continue
		var q = o.p + o.v * dt
		if j.F.cell_at(q.x, q.z) != -1 and q.y > 0.4 and q.y < 8:
			o.p = q
		else:
			o.v = Vector3.ZERO
		o.tick -= dt
		if o.tick <= 0:
			o.tick = 0.3
			for e in cerca(o.p.x, o.p.z, 4.5):
				var v = Vector2(o.p.x - e.x, o.p.z - e.z)
				var k = v.normalized() * minf(6.0, v.length() * 2.2)
				j._golpe_directo(e, o.dmg * 0.1, k.x, k.y, true)
		o.m.position = Gen.sube(o.p)
		o.m.get_child(0).rotate_x(dt * 3)
		o.m.get_child(0).rotate_z(dt * 2)

func _tick_nubes(dt: float):
	var fr = 2.0 if frenesi > j.tiempo else 1.0
	for i in range(nubes.size() - 1, -1, -1):
		var c = nubes[i]
		if j.tiempo > c.fin:
			fx.chispas(c.p, 16, Color("7fffa8"), 2.0, 0.06, 0.4)
			c.g.queue_free()
			nubes.remove_at(i)
			continue
		var cercanos = [] if P.down else vivos().filter(func(e): return e.hp > 0 and dist(e) < BAT_R)
		cercanos.sort_custom(func(a, b): return dist(a) < dist(b))
		var tg = cercanos[i % cercanos.size()] if not cercanos.is_empty() else null
		var meta: Vector3
		if tg:
			meta = Vector3(tg.x, alto(tg) * 0.7, tg.z)
		else:
			var a = P.yaw + (i - (nubes.size() - 1) / 2.0) * 0.8
			meta = Vector3(P.x + sin(a) * 2.2, P.y + 2.8 + sin(j.tiempo * 1.3 + i) * 0.2, P.z + cos(a) * 2.2)
		c.p = c.p.lerp(meta, 1 - exp(-dt * (3.2 if tg else 2.2) * fr))
		c.bite -= dt * fr
		if tg and c.bite <= 0 and Vector2(tg.x - c.p.x, tg.z - c.p.z).length() < tg.r() + 1.1:
			c.bite = 0.6
			fx.chispas(Vector3(tg.x, alto(tg) * 0.7, tg.z), 5, Color("b02020"), 1.6, 0.07, 0.4)
			j._golpe_directo(tg, c.dmg * randf_range(0.9, 1.1) * (1.25 if frenesi > j.tiempo else 1.0), 0, 0)
		c.g.position = Gen.sube(c.p)
		for o in c.b:
			o.a += o.s * dt
			o.f += dt * 26
			o.m.position = Vector3(cos(o.a) * o.r, o.h + sin(o.f * 0.23) * 0.12, sin(o.a) * o.r)
			o.m.rotation.y = -o.a
			o.m.scale.x = 0.35 + 0.65 * absf(sin(o.f))

func _tick_muros(dt: float):
	for i in range(muros.size() - 1, -1, -1):
		var w = muros[i]
		w.t += dt
		w.m.position.y = Gen.alto(w.c.x, w.c.y) + minf(0, -1.4 + w.t * 7) - maxf(0, w.t - 4.6) * 4
		for e in vivos():
			var v = Vector2(e.x - w.c.x, e.z - w.c.y)
			if absf(v.dot(w.p)) < 3 and absf(v.x * w.p.y - v.y * w.p.x) < 1.2:
				e.slow = maxf(e.slow, 0.6)
				e.vuln = j.tiempo + 3
		if w.t > 5:
			w.m.queue_free()
			muros.remove_at(i)

func _tick_ancla(dt: float):
	if P.carga != null and P.swap > 0:
		P.carga = null
		if P.atk != null and P.atk.has("anc"):
			P.atk = null
	if P.carga == null and is_instance_valid(marca_ancla):
		marca_ancla.visible = false
	if ancla == null:
		return
	var a = ancla
	if P.down:
		_soltar_ancla()
		return
	var mia = Vector3(P.x, P.y + 1.4, P.z)
	if not a.back:
		var paso = minf(36.0 * dt, a.rng - a.d)
		a.p += a.f * paso
		a.d += paso
		a.p.y = maxf(0.15, a.p.y)
		for e in vivos():
			if Vector2(e.x - a.p.x, e.z - a.p.z).length() < e.r() + 0.8 and a.p.y < alto(e) + 0.4:
				var w = a.W
				_soltar_ancla()
				Snd.sfx("gate")
				Snd.sfx("hit")
				fx.chispas(Vector3(e.x, alto(e) * 0.6, e.z), 14, Color("c8d0d8"), 3.0)
				P.inv = maxf(P.inv, 0.6)
				P.gancho = {"e": e, "t": 0.0, "W": w}
				P.atk = null
				return
		if j.F.cell_at(a.p.x, a.p.z) == -1 or a.d >= a.rng - 0.01 or a.p.y <= 0.16:
			a.back = true
			a.wait = 0.25
			Snd.sfx("slam", Vector2(a.p.x - P.x, a.p.z - P.z).length())
			fx.chispas(a.p, 18, Color("8a7a60"), 3.5, 0.1, 0.6, 7.0)
	elif a.wait > 0:
		a.wait -= dt
	else:
		var v = mia - a.p
		if v.length() < 0.8:
			_soltar_ancla()
			Snd.sfx("pick")
			return
		a.p += v.normalized() * minf(v.length(), 30 * dt)
	a.spin += dt * (9 if a.back else 16)
	_colocar_ancla(a)
	if a.cadena:
		a.cadena.queue_free()
	a.cadena = Node3D.new()
	fx.add_child(a.cadena)
	fx.linea(mia, a.p, Color("9aa0a8"), 0.045, a.cadena)

# al cambiar de planta o revivir
func limpiar():
	luegos.clear()
	for o in banderas + discos + vacios + muros + hachas:
		o.m.queue_free()
	for c in nubes:
		c.g.queue_free()
	banderas.clear()
	discos.clear()
	vacios.clear()
	muros.clear()
	hachas.clear()
	nubes.clear()
	_soltar_ancla()
	fx.limpiar()
