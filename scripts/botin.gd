extends RefCounted
# Cofres, armas con rareza, equipo, dones, altar y mercader (game.js, magia.js, equipo.js, dones.js)
const RAR_N = ["común", "raro", "maldito", "legendario"]
const RAR_C = ["cfc6b2", "7fb3d9", "c98adf", "f0b04a"]
const AFX = {"fuego": ["de ascuas", "quema"], "hielo": ["de escarcha", "ralentiza"], "sangre": ["sedienta de sangre", "roba un 4 % de vida"], "filo": ["cruel", "+12 % de crítico"], "prisa": ["veloz", "+15 % de velocidad de ataque"]}
const WCH = {"boss": 1.0, "elite": 1.0, "exit": 0.12, "chest": 0.25}
const RANURAS = [["anillo", "Anillo"], ["anillo", "Anillo"], ["amuleto", "Amuleto"], ["armadura", "Armadura"], ["guantes", "Guanteletes"], ["botas", "Botas"], ["yelmo", "Yelmo"], ["capa", "Capa"], ["cinturon", "Cinturón"]]
const EQM = [1.0, 1.35, 1.7, 2.2]
const CLAVE = ["dmg", "crit", "critD", "fast", "sp", "cdr"]
# mejora: [valor base, texto (%s = valor), tipo de texto: 0 %, 1 número]
const EQS = {
	"dmg": [0.06, "+%s de daño", 0], "crit": [0.03, "+%s de crítico", 0], "critD": [0.15, "+%s de daño crítico", 0], "hp": [12.0, "+%s de vida", 1],
	"red": [0.05, "−%s de daño recibido", 0], "sp": [0.04, "+%s de velocidad", 0], "st": [15.0, "+%s de aguante", 1], "stR": [0.1, "+%s de recuperación de aguante", 0],
	"mp": [15.0, "+%s de maná", 1], "mpR": [0.12, "+%s de recuperación de maná", 0], "leech": [0.012, "Robas un %s de vida", 0], "abCd": [0.07, "−%s de recarga de la habilidad", 0],
	"cdr": [0.06, "−%s de recarga de todo", 0], "dashCd": [0.08, "−%s de recarga de la esquiva", 0], "ash": [0.12, "+%s de ceniza", 0], "thorns": [10.0, "Devuelves %s de daño al recibir golpes", 1],
	"heal": [0.15, "+%s a las curas", 0], "burn": [0.06, "+%s de prender fuego", 0], "fast": [0.04, "+%s de velocidad de ataque", 0]}
const EQB = {
	"hueso": ["Anillo de hueso", "anillo", "crit"], "verdugo": ["Sello del verdugo", "anillo", "dmg"], "sangre": ["Anillo de sangre", "anillo", "leech"], "cera": ["Anillo de cera", "anillo", "mpR"], "alianza": ["Alianza rota", "anillo", "critD"], "ascuas": ["Anillo de ascuas", "anillo", "burn"],
	"relicario": ["Relicario", "amuleto", "hp"], "rosario": ["Rosario negro", "amuleto", "cdr"], "medallon": ["Medallón de ceniza", "amuleto", "ash"], "vidrio": ["Ojo de vidrio", "amuleto", "crit"], "diente": ["Diente de santo", "amuleto", "heal"],
	"malla": ["Cota de malla", "armadura", "red"], "coraza": ["Coraza de hueso", "armadura", "thorns"], "sobrevesta": ["Sobrevesta de penitente", "armadura", "hp"], "escamas": ["Peto de escamas", "armadura", "red"],
	"penitente": ["Anillo del penitente", "anillo", "fast"], "horas": ["Reloj de las horas", "amuleto", "cdr"], "garras": ["Guanteletes de garras", "guantes", "dmg"], "ligeros": ["Guantes de ladrón", "guantes", "fast"], "hierro": ["Guanteletes de hierro", "guantes", "st"],
	"visera": ["Yelmo de visera", "yelmo", "red"], "capucha": ["Capucha del sepulturero", "yelmo", "crit"], "espinas": ["Corona de espinas", "yelmo", "critD"], "vigia": ["Yelmo del vigía", "yelmo", "hp"],
	"viaje": ["Capa de viaje", "capa", "sp"], "cenizas": ["Manto de cenizas", "capa", "ash"], "monje": ["Capa del monje", "capa", "mpR"], "sudario": ["Sudario", "capa", "dashCd"],
	"cuero": ["Cinturón de cuero", "cinturon", "st"], "faja": ["Faja de penitente", "cinturon", "stR"], "reliquias": ["Cinto de reliquias", "cinturon", "heal"], "trofeos": ["Cinturón de trofeos", "cinturon", "dmg"],
	"onice": ["Anillo de ónice", "anillo", "fast"], "talisman": ["Talismán de ascuas", "amuleto", "burn"], "plomo": ["Botas de plomo", "botas", "thorns"],
	"difunto": ["Botas de difunto", "botas", "sp"], "peregrino": ["Sandalias de peregrino", "botas", "dashCd"], "grebas": ["Grebas de hierro", "botas", "stR"],
	"brasas": ["Botas de brasas", "botas", "sp", "Al esquivar dejas un rastro de fuego que quema a los enemigos"],
	"decimo": ["Anillo del décimo golpe", "anillo", "dmg", "Cada décimo golpe es crítico seguro"],
	"vigilia": ["Amuleto de la segunda vigilia", "amuleto", "hp", "Una vez por planta, un golpe mortal te deja con media vida"],
	"ejecutor": ["Guanteletes del verdugo", "guantes", "crit", "Rematas de un golpe a los enemigos con menos del 15 % de vida"],
	"sombra": ["Capa de la sombra", "capa", "dashCd", "Al esquivar te vuelves invisible 1 segundo"],
	"eco": ["Yelmo del eco", "yelmo", "abCd", "Al usar tu habilidad recuperas todo el aguante y el maná"],
	"matador": ["Cinturón del matador", "cinturon", "dmg", "Cada enemigo que matas te da +2 % de daño hasta que bajas de planta (máximo +40 %)"],
	"compartido": ["Relicario compartido", "amuleto", "heal", "Al beber un frasco, tus compañeros cercanos se curan"]}
const BNEED = {"t_parry": ["espada"], "t_muro": ["espada"], "h_radio": ["fuego", "baculo"], "h_doble": ["fuego", "hielo", "baculo"], "h_cadena": ["rayo"], "h_luz": ["luz"], "c_salva": ["ballesta", "cuchillos", "jabalinas", "disco"], "c_perf": ["ballesta", "cuchillos", "jabalinas"], "b_salva": ["arrojadiza"], "n_alma": ["calaveras", "grimorio", "hueso", "colonia"], "n_perf": ["calaveras", "grimorio", "hueso"], "n_drena": ["drenar", "guadana"]}

var j
var cofres := []
var fuego := []      # rastro de las botas de brasas
var rastro := 0.0
var cola := []       # cartas pendientes (arma y luego equipo)

func _init(juego):
	j = juego

var P: Dictionary:
	get: return j.P
var S: Dictionary:
	get: return j.S

# ---------- armas
func nombre_arma(w) -> String:
	var n = D.WP[w.b].n
	var a = w.get("a", [])
	if not a.is_empty() and not D.WP[w.b].has("heal"):
		n += " " + AFX[a[0]][0]
	if w.lvl > 1:
		n += " +%d" % (w.lvl - 1)
	return n

func desc_arma(w) -> String:
	var d = D.WP[w.b]
	var t = "Cura, sin daño" if d.has("heal") else "%d de daño" % roundi(j._dano_arma(w))
	t += ", %s" % (("%.1f de maná" % d.mana) if d.has("mana") else "%d de aguante" % d.get("st", 0))
	if d.has("e"):
		t += ". " + d.e
	for a in w.get("a", []):
		t += " · " + AFX[a][1]
	return t

func rareza() -> int:
	var x = randf() * (1 - 0.06 * j._b("suerte"))
	var f = j.planta
	var r = 3 if x < 0.03 + f * 0.01 else (2 if x < 0.14 + f * 0.025 else (1 if x < 0.45 + f * 0.02 else 0))
	if r < 3 and randf() < 0.03 * j.meta.up("liebre"):
		r += 1
	return r

func tirar_arma(mejor: bool, R = null) -> Dictionary:
	var azar = func() -> float: return R.f() if R != null else randf()
	var f = j.planta
	var armas = D.WP.keys().filter(func(b): return int(D.WP[b].c) == int(P.cls))
	var q = azar.call() + minf(0.16, f * 0.012) + (0.3 if mejor else 0.0) + 0.03 * j._b("suerte")
	var r = 3 if q > 1.22 and f > 4 else (2 if q > 0.95 else (1 if q > 0.55 else 0))
	var afijos = AFX.keys()
	var orden = []
	for k in afijos:
		orden.append([azar.call(), k])
	orden.sort_custom(func(a, b): return a[0] < b[0])
	var a = orden.slice(0, mini(2, r)).map(func(x): return x[1])
	var k = armas[int(azar.call() * armas.size()) % armas.size()]
	var lv = maxi(maxi(1, roundi(f * 0.85)), int(ceil(P.lv * 0.6)))
	for w in P.w:
		lv = maxi(lv, w.lvl)
	return {"b": k, "r": r, "lvl": lv, "a": [] if D.WP[k].has("heal") else a}

# ---------- equipo
func tirar_equipo(mejor := false) -> Dictionary:
	var nomp = D.CLS[P.cls].has("nomp")
	var vale = func(k): return not (nomp and k in ["mp", "mpR"])
	var r = (3 if randf() < 0.35 else 2) if mejor else rareza()
	var unicas = EQB.keys().filter(func(k): return EQB[k].size() > 3 and vale.call(EQB[k][2]))
	var normales = EQB.keys().filter(func(k): return EQB[k].size() < 4 and vale.call(EQB[k][2]))
	var lista = unicas if r == 3 and randf() < 0.4 else normales
	var b = lista.pick_random()
	var principal = EQB[b][2]
	var m = [[principal, EQS[principal][0] * EQM[r]]]
	var extra = EQS.keys().filter(func(k): return k != principal and vale.call(k))
	for i in r:
		if extra.is_empty():
			break
		var total = 0.0
		for k in extra:
			total += 2.0 if k in CLAVE else 1.0
		var t = randf() * total
		var n = 0
		while n < extra.size() - 1:
			t -= 2.0 if extra[n] in CLAVE else 1.0
			if t <= 0:
				break
			n += 1
		var k = extra.pop_at(n)
		m.append([k, EQS[k][0] * EQM[r] * 0.6])
	return {"b": b, "r": r, "m": m}

func desc_equipo(it) -> String:
	var t = []
	if EQB[it.b].size() > 3:
		t.append("Pieza única: " + EQB[it.b][3])
	for par in it.m:
		var e = EQS[par[0]]
		var v = str(roundi(par[1])) if e[2] == 1 else "%d %%" % roundi(par[1] * 100)
		if par[0] == "leech":
			v = "%.1f %%" % (par[1] * 100)
		t.append(e[1] % v)
	return " · ".join(t)

func aplicar_equipo():
	for it in P.eq:
		if it == null:
			continue
		var hechas = {}
		for par in it.m:
			var k = par[0]
			var v = par[1]
			if hechas.has(k):
				continue
			hechas[k] = true
			match k:
				"dmg", "sp", "stR", "mpR", "ash", "fast":
					S[k] *= 1 + v
				"crit", "critD", "leech", "heal", "burn":
					S[k] += v
				"hp", "st", "mp", "thorns":
					S[k] += roundi(v)
				"red":
					S.red *= 1 - v
				"abCd", "dashCd":
					S[k] *= 1 - v
				"cdr":
					S.cdr *= 1 - v
					S.abCd *= 1 - v
					S.dashCd *= 1 - v

func unica(k: String) -> bool:
	return P.eq.any(func(it): return it != null and it.b == k)

# ---------- cartas de botín
func _op(n: String, d: String, f: Callable, c := Color("e8dcc0"), x := false, i := "", v := "") -> Dictionary:
	return {"n": n, "d": d, "f": f, "c": c, "x": x, "i": i, "v": v}

func _info_arma(w: Dictionary) -> Dictionary:
	return {"i": "w_" + w.b, "t": nombre_arma(w) + " · " + RAR_N[w.r], "c": Color(RAR_C[w.r]), "d": desc_arma(w)}

# fundir no se puede deshacer: se pregunta antes. «No» devuelve las cartas de antes
func confirmar_fundir(que: String, valor: int, info: Dictionary):
	var antes = {"t": j.cartas_titulo, "s": j.cartas_sub, "ops": j.cartas, "c": j.cartas_cerrable, "x": j.cartas_extra}
	var ops = [
		_op("No, volver", "Aún no lo fundas", func():
			j.mostrar_cartas(antes.t, antes.s, antes.ops, antes.c, antes.x), Color("e8dcc0"), false, "puerta"),
		_op("Sí, fundir", "Se destruye y ganas %d de ceniza" % valor, func():
			P.ash += valor
			Snd.sfx("pick")
			j.cerrar_cartas(), Color("ff8a6a"), false, "fundir")]
	j.mostrar_cartas("¿Fundir %s?" % que, "No se puede deshacer", ops, false, {"info": info})

func carta_arma(w: Dictionary, nota := "", precio := 0, pagar := Callable(), volver := Callable()):
	var cerrar = func():
		j.cerrar_cartas()
		if volver.is_valid():
			volver.call()
	var valor = roundi(18 + 8 * j.planta * j.RAR_M[w.r])
	var ops = []
	for i in 2:
		ops.append(_op("Soltar la %s: %s" % [["principal", "secundaria"][i], nombre_arma(P.w[i])], desc_arma(P.w[i]), func():
			if pagar.is_valid() and not pagar.call():
				return
			P.w[i] = w
			j._recalc()
			j._montar_arma()
			Snd.sfx("pick")
			cerrar.call(), Color(RAR_C[P.w[i].r]), false, "w_" + P.w[i].b))
	if precio == 0 and not pagar.is_valid():
		ops.append(_op("Fundirla", "No te la quedas: +%d de ceniza" % valor, func():
			confirmar_fundir(nombre_arma(w), valor, _info_arma(w)), Color("e8dcc0"), false, "fundir"))
	else:
		ops.append(_op("No comprar", "Volver a la tienda" if volver.is_valid() else "No pagas nada", cerrar, Color("e8dcc0"), false, "puerta"))
	j.mostrar_cartas(nombre_arma(w), nota.strip_edges(), ops, false, {"info": _info_arma(w)})

func carta_equipo(it: Dictionary, nota := ""):
	var tipo = EQB[it.b][1]
	var ranuras = range(RANURAS.size()).filter(func(i): return RANURAS[i][0] == tipo)
	var libres = ranuras.filter(func(i): return P.eq[i] == null)
	var valor = roundi(15 + 6 * j.planta * EQM[it.r])
	var poner = func(i):
		P.eq[i] = it
		j._recalc()
		Snd.sfx("pick")
		j.cerrar_cartas()
		j.msg("Te pones " + EQB[it.b][0])
	var ops = []
	if not libres.is_empty():
		ops.append(_op("Ponértelo", "Va a la ranura libre de " + RANURAS[libres[0]][1].to_lower(), poner.bind(libres[0]), Color(RAR_C[it.r]), false, "e_" + tipo))
	else:
		for i in ranuras:
			ops.append(_op("Quitarte " + EQB[P.eq[i].b][0], desc_equipo(P.eq[i]), poner.bind(i), Color(RAR_C[P.eq[i].r]), false, "e_" + tipo))
	ops.append(_op("Fundirlo", "No te lo quedas: +%d de ceniza" % valor, func():
		confirmar_fundir(EQB[it.b][0], valor, {"i": "e_" + tipo, "t": EQB[it.b][0] + " · " + RAR_N[it.r], "c": Color(RAR_C[it.r]), "d": desc_equipo(it)}), Color("e8dcc0"), false, "fundir"))
	j.mostrar_cartas(EQB[it.b][0], nota.strip_edges(), ops, false, {"info": {"i": "e_" + tipo, "t": RANURAS[ranuras[0]][1] + " · " + RAR_N[it.r], "c": Color(RAR_C[it.r]), "d": desc_equipo(it)}})

func xp_falta(lv: int) -> float:
	return 75 + 48 * lv + 4 * lv * lv

func abrir_cofre(c: Dictionary):
	c.open = true
	P.cofres += 1
	Snd.sfx("chest")
	j.efectos.chispas(Vector3(c.x, 0.8, c.z), 40, Color("ffc46a"), 3.0, 0.12, 1.0, -1.0)
	var tipo = j.F.rooms[c.id].kind
	var ceniza = roundi((14 + 5 * j.planta) * D.DIFS[j.dif].r * S.ash)
	P.ash += ceniza
	var nota = "Ceniza ganada: +%d. " % ceniza
	if tipo in ["boss", "elite"]:
		cola.append(func(): carta_equipo(tirar_equipo(tipo == "boss"), "Del cofre. "))
		carta_arma(tirar_arma(tipo == "boss"), nota)
		return
	if randf() < WCH.get(tipo, 0.0):
		carta_arma(tirar_arma(false), nota)
		return
	var a2 = roundi(26 + 9 * j.planta)
	var x = roundi(xp_falta(P.lv) * 0.35)
	var w = P.w[P.cur]
	var it = tirar_equipo()
	var mas = w.duplicate()
	mas.lvl += 1
	var cerrar = func(sonido: String, fn: Callable):
		fn.call()
		Snd.sfx(sonido)
		j.cerrar_cartas()
	var bolsa = [
		[3.0, _op(EQB[it.b][0], "Equipo (%s): %s" % [RAR_N[it.r], desc_equipo(it)], func(): carta_equipo(it, "Del cofre. "), Color(RAR_C[it.r]), false, "e_" + EQB[it.b][1])],
		[1.4, _op("Templar " + D.WP[w.b].n.to_lower(), "El arma de tu mano sube a +%d: daño %d → %d" % [w.lvl, roundi(j._dano_arma(w)), roundi(j._dano_arma(mas))], cerrar.bind("altar", func():
			w.lvl += 1
			j._recalc()), Color("ff8a6a"), false, "w_" + w.b)],
		[0.55 if not dones_posibles().is_empty() else 0.0, _op("Un don", "Eliges una mejora nueva", cerrar.bind("pick", func(): P.lvQ += 1), Color("ffd27a"), false, "don")],
		[1.0, _op("Agua bendita", "Te cura toda la vida y el maná", cerrar.bind("heal", func():
			P.hp = S.hp
			P.mp = S.mp), Color("8dffb0"), false, "cura")],
		[1.0, _op("Un frasco", "Cura el 40 %% de tu vida. Llevas %d" % P.flasks, cerrar.bind("flask", func(): P.flasks += 1), Color("ff7a8a"), false, "frasco")],
		[0.35, _op("Dos frascos", "Llevas %d, tendrás %d" % [P.flasks, P.flasks + 2], cerrar.bind("flask", func(): P.flasks += 2), Color("ff7a8a"), false, "frasco")],
		[1.0, _op("Más ceniza", "+%d. Se gasta en el altar y en el mercader" % a2, cerrar.bind("coins", func(): P.ash += a2), Color("ffd27a"), false, "ceniza")],
		[1.0, _op("Un hueso de santo", "+%d de experiencia" % x, func():
			j.cerrar_cartas()
			j._exp(x), Color("d8b8ff"), false, "hueso")]]
	var ops = []
	var quedan = bolsa.filter(func(q): return q[0] > 0)
	while ops.size() < 3 and not quedan.is_empty():
		var total = 0.0
		for q in quedan:
			total += q[0]
		var t = randf() * total
		var n = 0
		while n < quedan.size() - 1:
			t -= quedan[n][0]
			if t <= 0:
				break
			n += 1
		ops.append(quedan.pop_at(n)[1])
	j.mostrar_cartas("Cofre", nota + "Elige además un premio:", ops)

# ---------- dones
func dones_posibles() -> Array:
	var tiene = func(b): return P.w.any(func(w): return w.b == b)
	return D.BOONS.keys().filter(func(k):
		var B = D.BOONS[k]
		if j._b(k) >= B.mx or not (int(B.c) in [int(P.cls), -1]):
			return false
		if BNEED.has(k) and not BNEED[k].any(tiene):
			return false
		if k in ["filo", "desangrar"]:
			return P.w.any(func(w): return D.WP[w.b].t == "melee")
		if k == "rebotar":
			return P.w.any(func(w): return D.WP[w.b].t == "disco" or (D.WP[w.b].t == "shot" and not D.WP[w.b].has("heal")))
		return true)

func cambios_quedan() -> int:
	return 3 - (int(P.get("rr_n", 0)) if P.get("rr_planta", -1) == j.planta else 0)

func recambiar():
	if j.cartas_extra.get("tipo", "") != "boon":
		return
	if cambios_quedan() < 1:
		Snd.sfx("no")
		return
	if P.get("rr_planta", -1) != j.planta:
		P.rr_planta = j.planta
		P.rr_n = 0
	P.rr_n += 1
	Snd.sfx("flip")
	cartas_dones(j.cartas_extra.get("ofrecidos", []))

func cartas_dones(evitar: Array = []):
	var pool = dones_posibles()
	pool.shuffle()
	var nuevos = pool.filter(func(k): return not k in evitar)
	if nuevos.size() >= 3:
		pool = nuevos
	var propios = pool.filter(func(k): return int(D.BOONS[k].c) == int(P.cls))
	var comunes = pool.filter(func(k): return int(D.BOONS[k].c) == -1)
	var R = propios.slice(0, 2)
	if not comunes.is_empty() and (propios.size() < 3 or randf() < 0.6):
		R.append(comunes[0])
	elif propios.size() > 2:
		R.append(propios[2])
	for k in pool:
		if R.size() >= 3:
			break
		if not k in R:
			R.append(k)
	if R.is_empty():
		P.lvQ = 0
		P.ash += 60
		return
	var ops = R.map(func(k):
		var B = D.BOONS[k]
		return _op(B.n, "%s  (nivel %d de %d)" % [B.d, j._b(k) + 1, B.mx], func():
			var antes = S.hp
			P.boons[k] = j._b(k) + 1
			P.lvQ -= 1
			j._recalc()
			P.hp += maxf(0, S.hp - antes)
			Snd.sfx("pick")
			j.cerrar_cartas(), Color("ffd27a"), false, k, "Común" if int(B.c) == -1 else "De " + D.CLS[P.cls].n.to_lower()))
	j.mostrar_cartas("Elige un don", "%s, nivel %d" % [D.CLS[P.cls].n, P.lv], ops, false, {"tipo": "boon", "ofrecidos": R})

# ---------- altar
func altar():
	var w = P.w[P.cur]
	var c1 = 35 + 24 * w.lvl
	var c2 = 35 + 9 * j.planta
	var c3 = 160 + 35 * j.planta
	var c4 = 500 + 120 * j.planta
	var comprar = func(c: int, fn: Callable):
		if P.ash < c:
			Snd.sfx("no")
			return
		P.ash -= c
		fn.call()
		Snd.sfx("altar")
		altar()
	var ops = [
		_op("Templar " + D.WP[w.b].n.to_lower(), "%d de ceniza · sube el arma de tu mano" % c1, comprar.bind(c1, func():
			w.lvl += 1
			j._recalc()), Color("ff8a6a"), P.ash < c1, "w_" + w.b),
		_op("Llenar un frasco", "%d de ceniza · llevas %d" % [c2, P.flasks], comprar.bind(c2, func(): P.flasks += 1), Color("ff7a8a"), P.ash < c2, "frasco"),
		_op("Recibir un don", "%d de ceniza · eliges una mejora nueva" % c3, comprar.bind(c3, func(): P.lvQ += 1), Color("ffd27a"), P.ash < c3, "don")]
	if j.vidas < 3 + j.meta.up("cirio") and not P.cirio:
		ops.append(_op("Encender un cirio", "%d de ceniza · una vida más. Solo una vez por partida" % c4, comprar.bind(c4, func():
			j.vidas += 1
			P.cirio = true), Color("ffe9a8"), P.ash < c4, "cirio"))
	j.mostrar_cartas("Altar de la vigilia", "Tienes %d de ceniza" % P.ash, ops, true, {"tipo": "altar"})

func usar_altar():
	if P.altar != j.planta:
		P.altar = j.planta
		P.hp = S.hp
		P.flasks = maxi(P.flasks, S.fl)
		P.mp = S.mp
		Snd.sfx("altar")
		j.msg("Punto de control: si caes, despertarás aquí")
	altar()

# ---------- mercader y huesero
func _existencias() -> Array:
	var R = Azar.new(Azar.hash2((j.semilla ^ 0x7a31) + P.cls * 7919, j.planta * 31 + 5))
	var f = j.planta
	var a = tirar_arma(false, R)
	var b = tirar_arma(true, R)
	for n in 9:
		if b.b != a.b:
			break
		b = tirar_arma(true, R)
	if b.r < 1:
		b.r = 1
		b.a = [] if D.WP[b.b].has("heal") else [AFX.keys()[R.i(0, AFX.size() - 1)]]
	var precio = func(w): return roundi((38 + 13 * f) * pow([1.0, 1.2, 1.45, 1.8][w.r], 2.2) * (1 + 0.11 * (w.lvl - 1)) / 5.0) * 5
	var arma = func(id, w): return {"id": id, "n": nombre_arma(w), "d": desc_arma(w), "c": precio.call(w), "w": w, "i": "w_" + w.b, "hp": [5, 8, 12, 17][w.r], "col": Color(RAR_C[w.r])}
	var w0 = P.w[P.cur]
	var libres = AFX.keys().filter(func(k): return not k in w0.get("a", []))
	var x = roundi(xp_falta(P.lv) * 0.4)
	var mas = [
		{"id": 2, "i": "frasco", "n": "Rellenar frasco", "d": "Rellena un frasco vacío: llevas %d de %d" % [P.flasks, S.fl], "no": P.flasks >= S.fl, "c": 28 + 6 * f, "hp": 4, "f": func(): P.flasks = mini(S.fl, P.flasks + 1)},
		{"id": 3, "i": "cura", "n": "Caldo de monja", "d": "Te cura del todo", "c": 18 + 4 * f, "no": P.hp >= S.hp, "hp": 6, "f": func(): P.hp = S.hp},
		{"id": 4, "i": "t_filo", "n": "Piedra de temple", "d": nombre_arma(w0) + ": sube dos niveles", "c": 55 + 30 * w0.lvl, "hp": 7, "f": func(): w0.lvl += 2},
		{"id": 5, "i": "encantar", "n": "Encantar el arma", "d": "Añade una propiedad al azar a " + nombre_arma(w0), "c": 85 + 20 * f, "no": w0.get("a", []).size() > 1 or libres.is_empty() or D.WP[w0.b].has("heal"), "hp": 10, "f": func():
			var k = libres.pick_random()
			w0.a = w0.get("a", []) + [k]
			w0.r = maxi(w0.r, 1)},
		{"id": 6, "i": "don", "n": "Un don", "d": "Eliges una mejora entre tres", "c": 125 + 28 * f, "hp": 12, "f": func(): P.lvQ += 1},
		{"id": 7, "i": "hueso", "n": "Hueso de santo", "d": "+%d de experiencia" % x, "c": 45 + 9 * f, "hp": 5, "f": func(): j._exp(x)}]
	var orden = []
	for o in mas:
		orden.append([R.f(), o])
	orden.sort_custom(func(p, q): return p[0] < q[0])
	return [arma.call(0, a), arma.call(1, b)] + orden.slice(0, 4).map(func(q): return q[1])

func tienda():
	var sala = j._sala_de(P.x, P.z)
	var H = sala >= 0 and j.F.rooms[sala].get("vend", 0) == 1
	if P.tienda_planta != j.planta:
		P.tienda_planta = j.planta
		P.comprado = {}
	if j.cartas_extra.get("tipo", "") != "tienda":
		Snd.sfx("shop")
	var ops = []
	for o in _existencias():
		var vendido = P.comprado.has(o.id)
		var puede = (P.hpCut + o.hp <= 50) if H else (P.ash >= o.c)
		var x = vendido or o.get("no", false) or not puede
		var etiqueta = "Vendido" if vendido else ("−%d %% de vida máx." % o.hp if H else "%d de ceniza" % o.c)
		var pagar = func() -> bool:
			if P.comprado.has(o.id):
				return false
			if H:
				P.hpCut += o.hp
				j._recalc()
			else:
				if P.ash < o.c:
					return false
				P.ash -= o.c
			P.comprado[o.id] = true
			j.meta.d.compras += 1
			Snd.sfx("coins")
			return true
		ops.append(_op(o.n, o.d, func():
			if o.has("w"):
				carta_arma(o.w, "A la venta. ", o.c, pagar, tienda)
			elif pagar.call():
				o.f.call()
				j._recalc()
				tienda(), o.get("col", Color("e8dcc0")), x, o.i, etiqueta))
	j.mostrar_cartas("El huesero" if H else "El mercader", ("Aquí se paga con vida máxima: −%d %% ya entregado" % P.hpCut) if H else "Tienes %d de ceniza" % P.ash, ops, true, {"tipo": "tienda"})

# ---------- vendedores de la aldea (modo Horda): género distinto cada oleada
const PUESTOS := {"herrero": ["El herrero", "Acero recién salido de la fragua"], "posadera": ["La posadera", "Algo caliente antes de la siguiente oleada"],
	"buhonero": ["El buhonero", "De todo un poco. No preguntes de dónde"]}

func genero(quien: String) -> Array:
	var ronda: int = j.horda.h.w
	var R = Azar.new(Azar.hash2((j.semilla ^ quien.hash()) + P.cls * 7919, ronda * 131 + 9))
	var f: int = j.planta
	var w0 = P.w[P.cur]
	var libres = AFX.keys().filter(func(k): return not k in w0.get("a", []))
	var x = roundi(xp_falta(P.lv) * 0.5)
	var precio = func(w): return roundi((38 + 13 * f) * pow([1.0, 1.2, 1.45, 1.8][w.r], 2.2) * (1 + 0.11 * (w.lvl - 1)) / 5.0) * 5
	var arma = func(id, raro: bool):
		var w = tirar_arma(raro, R)
		return {"id": id, "n": nombre_arma(w), "d": desc_arma(w), "c": precio.call(w), "w": w, "i": "w_" + w.b, "col": Color(RAR_C[w.r])}
	var mas := []
	var fijo := []
	match quien:
		"herrero":
			fijo = [arma.call("a", R.f() < 0.35), arma.call("b", true)]
			mas = [
				{"id": "temple", "i": "t_filo", "n": "Piedra de temple", "d": nombre_arma(w0) + ": sube dos niveles", "c": 55 + 30 * w0.lvl, "f": func(): w0.lvl += 2},
				{"id": "forja", "i": "t_filo", "n": "Forja a fondo", "d": nombre_arma(w0) + ": sube cinco niveles", "c": 140 + 60 * w0.lvl, "f": func(): w0.lvl += 5},
				{"id": "encanta", "i": "encantar", "n": "Encantar el arma", "d": "Añade una propiedad al azar a " + nombre_arma(w0), "c": 85 + 20 * f, "no": w0.get("a", []).size() > 1 or libres.is_empty() or D.WP[w0.b].has("heal"), "f": func():
					w0.a = w0.get("a", []) + [libres.pick_random()]
					w0.r = maxi(w0.r, 1)},
				{"id": "afila", "i": "t_filo", "n": "Afilado fino", "d": "+12 % de daño el resto de la partida", "c": 110 + 26 * f, "f": func(): _don_fijo(["t_filo", "c_filo", "h_filo", "b_filo", "n_filo"][P.cls])},
				{"id": "pieza", "i": "don", "n": "Pieza de armadura", "d": "Una pieza de equipo recién forjada", "c": 90 + 22 * f, "f": func(): carta_equipo(tirar_equipo(R.f() < 0.3), "Del herrero. "), "cartas": true}]
		"posadera":
			mas = [
				{"id": "cura", "i": "cura", "n": "Caldo de monja", "d": "Te cura del todo", "c": 18 + 4 * f, "no": P.hp >= S.hp, "f": func(): P.hp = S.hp},
				{"id": "frasco", "i": "frasco", "n": "Rellenar frasco", "d": "Rellena un frasco vacío: llevas %d de %d" % [P.flasks, S.fl], "no": P.flasks >= S.fl, "c": 28 + 6 * f, "f": func(): P.flasks = mini(S.fl, P.flasks + 1)},
				{"id": "extra", "i": "frasco", "n": "Frasco de reserva", "d": "Un frasco de más", "c": 70 + 10 * f, "f": func(): P.flasks += 1},
				{"id": "estofado", "i": "cura", "n": "Estofado de la casa", "d": "+20 de vida máxima", "c": 80 + 18 * f, "f": func():
					_don_fijo("vigor")
					P.hp = minf(S.hp, P.hp + 20)},
				{"id": "pan", "i": "don", "n": "Pan de centeno", "d": "+6 % de velocidad", "c": 75 + 15 * f, "f": func(): _don_fijo("c_vel")},
				{"id": "vino", "i": "don", "n": "Vino especiado", "d": "Más aguante y lo recuperas antes", "c": 70 + 14 * f, "f": func(): _don_fijo("c_aire")}]
		"buhonero":
			fijo = [arma.call("a", true)]
			var caro = arma.call("oro", true)
			caro.w.r = 3
			caro.w.lvl += 2
			caro = {"id": "oro", "n": nombre_arma(caro.w), "d": desc_arma(caro.w), "c": precio.call(caro.w), "w": caro.w, "i": "w_" + caro.w.b, "col": Color(RAR_C[3])}
			mas = [caro,
				{"id": "don", "i": "don", "n": "Un don", "d": "Eliges una mejora entre tres", "c": 125 + 28 * f, "f": func(): P.lvQ += 1},
				{"id": "hueso", "i": "hueso", "n": "Hueso de santo", "d": "+%d de experiencia" % x, "c": 55 + 11 * f, "f": func(): j._exp(x)},
				{"id": "reliquia", "i": "don", "n": "Fardo sin abrir", "d": "Una pieza de equipo de las buenas", "c": 170 + 30 * f, "f": func(): carta_equipo(tirar_equipo(true), "Del buhonero. "), "cartas": true},
				{"id": "cirio", "i": "cirio", "n": "Cirio bendito", "d": "Una vida más. Solo una vez por partida", "c": 500 + 120 * f, "no": P.cirio or j.vidas >= 3 + j.meta.up("cirio"), "f": func():
					j.vidas += 1
					P.cirio = true}]
	var orden = []
	for o in mas:
		orden.append([R.f(), o])
	orden.sort_custom(func(p, q): return p[0] < q[0])
	return fijo + orden.slice(0, 5 - fijo.size()).map(func(q): return q[1])

func _don_fijo(k: String):
	P.boons[k] = P.boons.get(k, 0) + 1
	j._recalc()

func puesto(quien: String):
	var ronda: int = j.horda.h.w
	if P.get("compras_horda", {}).get("w", -1) != ronda:
		P.compras_horda = {"w": ronda}
	if j.cartas_extra.get("tipo", "") != "tienda":
		Snd.sfx("shop")
	var ops = []
	for o in genero(quien):
		var clave: String = quien + "/" + str(o.id)
		var vendido: bool = P.compras_horda.has(clave)
		var pagar = func() -> bool:
			if P.compras_horda.has(clave) or P.ash < o.c:
				return false
			P.ash -= o.c
			P.compras_horda[clave] = true
			j.meta.d.compras += 1
			Snd.sfx("coins")
			return true
		ops.append(_op(o.n, o.d, func():
			if o.has("w"):
				carta_arma(o.w, "A la venta. ", o.c, pagar, puesto.bind(quien))
			elif pagar.call():
				if o.has("cartas"):
					j.cerrar_cartas()
					o.f.call()
				else:
					o.f.call()
					j._recalc()
					puesto(quien), o.get("col", Color("e8dcc0")), vendido or o.get("no", false) or P.ash < o.c, o.i, "Vendido" if vendido else "%d de ceniza" % o.c))
	if quien == "buhonero":
		ops.append(_op("Ultis del velo", "Compra, equipa o mejora tus ultis, a cambio de sangre", j.relicario.abrir.bind(puesto.bind(quien)), Color("c090ff"), false, "n_tumba", "Ver"))
	j.mostrar_cartas(PUESTOS[quien][0], "%s · Tienes %d de ceniza" % [PUESTOS[quien][1], P.ash], ops, true, {"tipo": "tienda"})

# ---------- cofres en el mapa
func nueva_planta():
	cofres.clear()
	fuego.clear()
	cola.clear()
	P.matados = 0
	for r in j.F.rooms:
		for c in r.cols:
			if c.t == "chest":
				cofres.append({"id": r.id, "x": c.x, "z": c.z, "open": P.abiertos.has(r.id)})

func cofre_premio(id: int):
	var r = j.F.rooms[id]
	if not (r.kind in ["elite", "exit", "boss"]) or cofres.any(func(c): return c.id == id):
		return
	var x: float = r.x + (5.4 if r.kind in ["boss", "exit"] else 3.3)
	var z: float = r.z
	var altar := false
	for c in r.cols:
		if c.t == "premio":
			x = c.x
			z = c.z
			altar = true
	cofres.append({"id": id, "x": x, "z": z, "open": false})
	var n: Node3D = j.nivel.cofre(id, x, z, 0.42 if altar else 0.0, atan2(r.x - x, r.z - z) if altar else 0.0)
	j.nivel.aparece_premio(id, n)
	Snd.sfx("chest")
	j.efectos.chispas(Vector3(x, 0.9, z), 30, Color("ffc46a"), 3.0, 0.12, 0.8)

# lo que se puede usar (tecla E) donde estás
func usable() -> Dictionary:
	var caido: String = j.coop.caido_cerca()
	if caido != "" and not P.down:
		return {"t": "Mantén pulsado para levantar a " + j.coop.aliados[caido].nombre, "f": func(): pass}
	for c in cofres:
		if not c.open and Vector2(c.x - P.x, c.z - P.z).length() < 2.2:
			return {"t": "Abrir el cofre", "f": func():
				P.abiertos[c.id] = true
				abrir_cofre(c)}
	var id = j._sala_de(P.x, P.z)
	if id < 0:
		return {}
	var r = j.F.rooms[id]
	for c in r.cols:
		var d = Vector2(c.x - P.x, c.z - P.z).length()
		if c.t == "altar" and d < 3.2 and (j.horda.h == null or j.horda.h.s != 1):
			return {"t": "Rezar en el altar", "f": usar_altar}
		if c.t == "shop" and d < 2.8:
			return {"t": "Comerciar", "f": tienda}
		if c.t == "puesto" and d < 2.6 and j.horda.h != null:
			if j.horda.h.s == 1:
				return {"t": "Vuelve cuando acabe la oleada", "f": func(): pass}
			return {"t": "Comerciar", "f": puesto.bind(c.q)}
	if r.kind == "evento" and P.ev_planta != j.planta and Vector2(r.x - P.x, r.z - P.z).length() < 3:
		return {"t": ["Rezar ante el altar de sangre", "Acercarte a la fuente", "Hablar con el mercader oscuro"][int(r.ev)], "f": [altar_sangre, fuente, oscuro][int(r.ev)]}
	if r.kind == "estatua" and Vector2(r.x - P.x, r.z - P.z).length() < 3.2:
		return {"t": "Tocar la estatua", "f": altar}
	return {}

# ---------- efectos de las piezas únicas
func al_esquivar():
	if unica("brasas"):
		rastro = 0.3
	if unica("sombra"):
		P.sombra = maxf(P.sombra, 1.0)

func tick(dt: float):
	if rastro > 0:
		rastro -= dt
		if fuego.is_empty() or Vector2(P.x - fuego[-1].x, P.z - fuego[-1].z).length() > 0.7:
			fuego.append({"x": P.x, "z": P.z, "t": j.tiempo + 3, "k": 0.0})
	for i in range(fuego.size() - 1, -1, -1):
		var f = fuego[i]
		if j.tiempo > f.t:
			fuego.remove_at(i)
			continue
		if randf() < dt * 14:
			j.efectos.chispas(Vector3(f.x + randf_range(-0.4, 0.4), 0.1, f.z + randf_range(-0.4, 0.4)), 1, Color("ff6a20"), 1.6, 0.18, 0.5, -2.0)
		f.k -= dt
		if f.k <= 0:
			f.k = 0.4
			for e in j.enemigos.values():
				if e.st != j.SPAWN and Vector2(e.x - f.x, e.z - f.z).length() < 1.3 + e.r():
					j._golpe_directo(e, 6 + 2 * j.planta, 0, 0, true)
	# desangrar
	for e in j.enemigos.values():
		if e.sangra <= 0 or not j.enemigos.has(e.id):
			continue
		e.sangra -= dt
		e.gota -= dt
		if e.gota <= 0:
			e.gota = 0.5
			j.efectos.chispas(Vector3(e.x, e.m.alto * e.sc * 0.6, e.z), 4, Color("8a0a0a"), 1.0, 0.07, 0.5)
			j._golpe_directo(e, e.sangre * 0.5, 0, 0)

# ---------- salas de evento (eventos.js): tratos a cambio de vida
var _arma_sangre := {}
var _arma_oscura := {}

func _coste(f: float) -> int:
	return maxi(1, roundi(S.hp * f))

func _puede(f: float) -> bool:
	return P.hp > _coste(f) + 1

func _herirse(f: float):
	P.hp = maxf(1, P.hp - _coste(f))

func _fin_evento(texto: String):
	P.ev_planta = j.planta
	j.cerrar_cartas()
	j.msg(texto)

func _marchar() -> Dictionary:
	return _op("Marcharte", "No tocar nada", j.cerrar_cartas, Color("e8dcc0"), false, "puerta")

func _nueva_vida(p: int) -> int:
	return maxi(8, roundi(S.hp * (1 - (P.hpCut + p) / 100.0) / (1 - P.hpCut / 100.0)))

func _cobro(p: int) -> String:
	return "Entregas un %d %% de tu vida máxima (%d → %d)" % [p, S.hp, _nueva_vida(p)]

func _entregar(p: int):
	P.hpCut += p
	j._recalc()
	Snd.sfx("altar")

func altar_sangre():
	if _arma_sangre.get("planta", -1) != j.planta:
		var w = tirar_arma(true)
		var ks = AFX.keys()
		ks.shuffle()
		w.r = 3
		w.lvl += 2
		w.a = [] if D.WP[w.b].has("heal") else ks.slice(0, 2)
		_arma_sangre = {"planta": j.planta, "w": w}
	var w = _arma_sangre.w
	var cabe = func(p: int): return P.hpCut + p <= 50
	var fin = "La piedra bebe. Tu vida máxima baja, y algo te responde."
	var pacto = func(n: String, d: String, p: int, bit: int, fn: Callable):
		var sellado = bit > 0 and (P.pacto & bit) != 0
		return _op(n, d + ". " + _cobro(p), func():
			_entregar(p)
			fn.call()
			_fin_evento(fin), Color("e05a5a"), sellado or not cabe.call(p), "don", "Sellado" if sellado else "−%d %% de vida máx." % p)
	var ops = [
		pacto.call("Los tres dones", "Tres mejoras a elegir, cada una entre tres cartas", 18, 0, func(): P.lvQ += 3),
		_op(nombre_arma(w), desc_arma(w) + ". " + _cobro(25), func():
			carta_arma(w, "Del altar de sangre. ", 1, func() -> bool:
				if not cabe.call(25):
					return false
				_entregar(25)
				P.ev_planta = j.planta
				return true), Color(RAR_C[3]), not cabe.call(25), "w_" + w.b, "−25 % de vida máx."),
		pacto.call("Pacto del filo", "+45 % de daño el resto de la expedición", 15, 1, func():
			P.pacto |= 1
			j._recalc()),
		pacto.call("Pacto de la sed", "Cada baja te cura un 5 % de tu vida máxima", 15, 2, func():
			P.pacto |= 2
			j._recalc()),
		_marchar()]
	j.mostrar_cartas("Altar de sangre", "Lo que entregues aquí se pierde hasta el final de la expedición. Tienes %d de %d de vida" % [ceili(P.hp), S.hp], ops, true, {"tipo": "evento"})

func _trato(n: String, d: String, f: float, bit: int, fin: String) -> Dictionary:
	var sellado = (P.pacto & bit) != 0
	return _op(n, d, func():
		_herirse(f)
		P.pacto |= bit
		j._recalc()
		Snd.sfx("altar")
		_fin_evento(fin), Color("8dffb0"), sellado or not _puede(f), "don", "Sellado" if sellado else "Cuesta %d de vida" % _coste(f))

func fuente():
	var ops = [
		_trato("Aguas vivas", "Hasta el final: +40 % de aguante y de su recuperación", 0.25, 4, "Bebes y algo cambia en ti."),
		_trato("Aguas lunares", "Hasta el final: +50 % de maná y recuperación, habilidad un 15 % antes", 0.25, 8, "Bebes y algo cambia en ti."),
		_trato("Aguas gélidas", "Hasta el final: +12 % de velocidad y tus golpes congelan más", 0.25, 16, "Bebes y algo cambia en ti."),
		_op("Lavarte las manos", "Recuperas un 20 % de tu vida sin riesgo", func():
			P.hp = minf(S.hp, P.hp + S.hp * 0.2)
			Snd.sfx("heal")
			_fin_evento("Te refrescas un poco."), Color("8dffb0"), P.hp >= S.hp),
		_marchar()]
	j.mostrar_cartas("Fuente maldita", "Cada agua da algo distinto, y todas cobran sangre. Tienes %d de %d de vida" % [ceili(P.hp), S.hp], ops, true, {"tipo": "evento"})

func oscuro():
	if _arma_oscura.get("planta", -1) != j.planta:
		var w = tirar_arma(true)
		if w.r < 1:
			w.r = 1
			w.a = [] if D.WP[w.b].has("heal") else [AFX.keys().pick_random()]
		_arma_oscura = {"planta": j.planta, "w": w}
		P.comprado_ev = 0
	var w = _arma_oscura.w
	var vendido = (P.comprado_ev & 1) != 0
	var ops = [
		_op(nombre_arma(w), desc_arma(w), func():
			carta_arma(w, "Del mercader oscuro, a cambio de sangre. ", 1, func() -> bool:
				if not _puede(0.35):
					return false
				_herirse(0.35)
				P.comprado_ev |= 1
				return true), Color(RAR_C[w.r]), vendido or not _puede(0.35), "w_" + w.b, "Vendido" if vendido else "Cuesta %d de vida" % _coste(0.35)),
		_trato("Contrato de sombras", "+12 % de crítico y +0,5 de daño crítico", 0.3, 32, "El trato está sellado."),
		_trato("Piel de ceniza", "Recibes un 15 % menos de daño y devuelves 15", 0.35, 64, "El trato está sellado."),
		_trato("Frasco sin fondo", "+2 frascos máximos y robas un 4 % del daño como vida", 0.3, 128, "El trato está sellado."),
		_op("Ultis del velo", "Compra, equipa o mejora tus ultis, a cambio de sangre", j.relicario.abrir.bind(oscuro), Color("c090ff"), false, "n_tumba", "Ver"),
		_marchar()]
	j.mostrar_cartas("Mercader oscuro", "No acepta ceniza. Tienes %d de %d de vida" % [ceili(P.hp), S.hp], ops, true, {"tipo": "evento"})
