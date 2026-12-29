extends RefCounted
# Lo que se queda entre partidas: huesos, reliquias, logros, dificultades y la partida guardada (logros.js, reliquias.js)
var archivo := "user://progreso.json"
var antiguo := "user://meta.dat"      # formato anterior: se pasa a JSON solo
var carpeta := "user://jugadores"     # copias del progreso de quienes juegan contigo
var nombre := ""                      # se pide una vez y no cambia
var partida := "user://partida.dat"
const PLANTA_FINAL := 9
# claves del personaje que se guardan con la partida
const GUARDAR := ["cls", "lv", "xp", "boons", "w", "cur", "hp", "st", "mp", "flasks", "kills", "lvQ", "alma", "ash", "eq", "altar", "cirio", "tienda_planta", "comprado", "hpCut", "golpes", "eco_vigilia", "pacto", "ev_planta", "comprado_ev", "cofres", "caidas", "t", "ulti", "ulv", "uown", "elem", "elems"]
const LOGROS := [
	["sangre", "Progreso", "Primera sangre", "Mata a tu primer enemigo.", 5],
	["carnicero", "Progreso", "Carnicero", "Mata a 100 enemigos en una partida.", 15],
	["segador", "Progreso", "Segador de almas", "Mata a 400 enemigos en una partida.", 40],
	["p3", "Progreso", "Bajo tierra", "Llega a la planta 3.", 10],
	["p6", "Progreso", "Más hondo", "Llega a la planta 6.", 20],
	["p9", "Progreso", "Ante el trono", "Llega a la planta 9.", 30],
	["p15", "Progreso", "El pozo sin fondo", "Sigue descendiendo hasta la planta 15.", 80],
	["nivel10", "Progreso", "Curtido", "Sube a nivel 10 en una partida.", 15],
	["j_sepulturero", "Jefes", "Piel por piel", "Vence al Desollado.", 15],
	["j_novia", "Jefes", "Descanse la Madre", "Vence a la Madre Pálida.", 20],
	["j_rey", "Jefes", "El Rey duerme", "Vence al Rey sin Vigilia.", 60],
	["j_arbol", "Jefes", "Leña del árbol caído", "Vence al Árbol de Carne.", 40],
	["legendaria", "Retos", "Hoja de leyenda", "Lleva un arma legendaria.", 25],
	["templada", "Retos", "Mil veces templada", "Templa un arma hasta +5.", 15],
	["rico", "Retos", "Montaña de ceniza", "Junta 1000 de ceniza a la vez.", 15],
	["dones", "Retos", "Bendecido", "Ten 15 dones en una partida.", 20],
	["cofres", "Retos", "Saqueador de tumbas", "Abre 10 cofres en una partida.", 10],
	["intacto", "Retos", "Nadie me toca", "Llega a la planta 6 sin caer ni una vez.", 30],
	["clases", "Retos", "Muchas caras", "Llega a la planta 6 con tres clases distintas.", 50],
	["cliente", "Retos", "Buen cliente", "Compra 10 cosas al mercader.", 10],
	["salvador", "Grupo", "No te vas todavía", "Levanta a un compañero caído.", 10],
	["angel", "Grupo", "Ángel de la guarda", "Levanta a compañeros 15 veces.", 30],
	["curandero", "Grupo", "Manos santas", "Cura con la luz 10 vidas enteras de tus compañeros.", 25],
	["cuatro", "Grupo", "La compañía completa", "Juega una partida con 4 personas.", 15],
	["h10", "Horda", "Resiste", "Aguanta 10 oleadas en Horda.", 20],
	["horda", "Horda", "Tierra arrasada", "Supera las 20 oleadas de la Horda.", 60]]

var j
var d := {"bones": 0, "up": {}, "best": 0, "wins": 0, "dmax": 0, "logros": {}, "cf": {}, "compras": 0}
var reloj := 0.0
var guardar_disco := true   # las autopruebas lo apagan para no tocar tu progreso

func _init(juego):
	j = juego
	var v = _leer(archivo)
	if v is Dictionary and v.get("meta") is Dictionary:
		nombre = str(v.get("nombre", ""))
		d.merge(limpiar(v.meta), true)
	elif FileAccess.file_exists(antiguo):
		var f = FileAccess.open(antiguo, FileAccess.READ)
		var viejo = f.get_var() if f != null else null
		if viejo is Dictionary:
			d.merge(viejo, true)

func escribir(subir := true):
	if not guardar_disco:
		return
	if subir:
		d.rev = int(d.get("rev", 0)) + 1   # cuanto mayor, más avanzada es la copia
	_volcar(archivo, {"nombre": nombre, "meta": d})

func poner_nombre(n: String):
	if nombre == "" and n != "":
		nombre = n
		escribir()

static func _leer(ruta: String):
	if not FileAccess.file_exists(ruta):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(ruta))

# se escribe aparte y se cambia al final, para no perder nada si se corta a medias
static func _volcar(ruta: String, datos: Dictionary):
	var f = FileAccess.open(ruta + ".tmp", FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(datos, "  "))
	f.close()
	DirAccess.rename_absolute(ruta + ".tmp", ruta)

# JSON devuelve todo como decimales y claves de texto
static func _enteros(v):
	if v is float and v == floorf(v):
		return int(v)
	if v is Array:
		return v.map(_enteros)
	if v is Dictionary:
		var o := {}
		for k in v:
			o[k] = _enteros(v[k])
		return o
	return v

func limpiar(m: Dictionary) -> Dictionary:
	var o: Dictionary = _enteros(m)
	for k in o.keys():
		if d.has(k) and (d[k] is Dictionary) != (o[k] is Dictionary):
			o.erase(k)
	if o.get("cf") is Dictionary:   # por clase: claves numéricas
		var cf := {}
		for k in o.cf:
			cf[int(k)] = o.cf[k]
		o.cf = cf
	return o

# ---------- copias de los compañeros (las guarda el anfitrión)
func _ruta_de(n: String) -> String:
	return carpeta + "/" + n.to_lower().validate_filename() + ".json"

func de_jugador(n: String) -> Dictionary:
	var v = _leer(_ruta_de(n))
	return v.meta if v is Dictionary and v.get("meta") is Dictionary else {}

func guardar_de_jugador(n: String, m: Dictionary):
	if not guardar_disco:
		return
	DirAccess.make_dir_recursive_absolute(carpeta)
	_volcar(_ruta_de(n), {"nombre": n, "meta": m})

# el anfitrión tenía una copia más avanzada que la mía
func recibir(m: Dictionary) -> bool:
	if int(m.get("rev", 0)) <= int(d.get("rev", 0)):
		return false
	d.merge(limpiar(m), true)
	escribir(false)
	return true

func up(k: String) -> int:
	return int(d.up.get(k, 0))

func dificultad_max() -> int:
	return mini(D.DIFS.size() - 1, maxi(int(d.dmax), int(d.wins)))

# ---------- partida guardada
func hay_partida() -> bool:
	return FileAccess.file_exists(partida)

# en grupo cada uno guarda su personaje: el anfitrión en una ranura y el invitado en otra
func ruta_grupo() -> String:
	return partida.get_basename() + "_grupo.dat"

func ruta_invitado() -> String:
	return partida.get_basename() + "_invitado.dat"

func leer_partida(ruta: String):
	var f = FileAccess.open(ruta, FileAccess.READ) if FileAccess.file_exists(ruta) else null
	var r = f.get_var() if f != null else null
	return r if r is Dictionary and r.has("p") else null

func guardar():
	if not guardar_disco or j.P.is_empty() or j.vidas <= 0:
		return
	var p := {}
	for k in GUARDAR:
		if j.P.has(k):
			p[k] = j.P[k]
	p.abiertos = j.P.abiertos
	var ruta := partida
	if j.coop.activo():
		ruta = ruta_invitado() if j.coop.invitado() else ruta_grupo()
	var f = FileAccess.open(ruta, FileAccess.WRITE)
	if f != null:
		f.store_var({"v": 1, "dif": j.dif, "semilla": j.semilla, "planta": j.planta, "vidas": j.vidas, "limpias": j.limpias, "hz": 0 if j.horda.h == null else j.horda.h.w, "p": p})

# el invitado que vuelve a la misma partida recupera su personaje
func unirse_con_guardado(cls: int, semilla: int):
	var r = leer_partida(ruta_invitado())
	if r != null and int(r.semilla) != semilla:
		r = null
	j.nueva_partida(int(r.p.cls) if r != null else cls, semilla)
	if r != null:
		_poner_personaje(r)
		j.botin.nueva_planta()
		guardar()
		j.msg("Partida recuperada")

func _poner_personaje(r: Dictionary):
	for k in r.p:
		if k != "abiertos":
			j.P[k] = r.p[k]
	j._recalc()
	if j.P.hp <= 0:
		j.P.hp = j.S.hp * 0.5
	j._montar_arma()

func borrar_partida():
	if guardar_disco and hay_partida():
		DirAccess.remove_absolute(partida)

func continuar(ruta := "") -> bool:
	var r = leer_partida(partida if ruta == "" else ruta)
	if r == null:
		return false
	j.dif = r.dif
	j.modo_horda = r.get("hz", 0) > 0
	j.nueva_partida(int(r.p.cls), r.semilla)
	for k in r.p:
		j.P[k] = r.p[k]
	j.vidas = r.vidas
	if j.horda.h != null:
		j.horda.h.w = r.hz
	j._recalc()
	var abiertos = r.p.abiertos
	j._cargar_planta(r.planta)
	j.P.abiertos = abiertos
	j.botin.nueva_planta()
	j.limpias.merge(r.get("limpias", {}), true)
	for s in j.limpias:
		j.botin.cofre_premio(s)
		if s == j.F.exit:
			j._abrir_pozo(j.F.rooms[s])
	j._montar_arma()
	guardar()
	if j.horda.h != null:
		j.cine.entrada()
	j.msg("Partida recuperada")
	return true

# ---------- huesos, victorias y derrotas
func huesos_partida() -> int:
	return roundi(roundi((j.planta * 6 + j.P.kills * 0.25) * D.DIFS[j.dif].r) * (1 + 0.05 * up("urna")))

func fin_derrota() -> int:
	var b = huesos_partida()
	d.bones += b
	d.best = maxi(int(d.best), j.planta)
	if not j.coop.activo():
		borrar_partida()
	elif guardar_disco:
		var ruta: String = ruta_invitado() if j.coop.invitado() else ruta_grupo()
		if FileAccess.file_exists(ruta):
			DirAccess.remove_absolute(ruta)
	escribir()
	return b

func victoria():
	d.wins += 1
	d.dmax = maxi(int(d.dmax), mini(j.dif + 1, D.DIFS.size() - 1))
	escribir()

# ---------- reliquias
func precio(k: String) -> int:
	return int(D.META[k][3]) * (up(k) + 1)

func comprar(k: String) -> bool:
	var p = precio(k)
	if up(k) >= int(D.META[k][2]) or d.bones < p:
		return false
	d.bones -= p
	d.up[k] = up(k) + 1
	escribir()
	return true

func aplicar(S: Dictionary):
	var P = j.P
	S.hp += 10 * up("vida")
	S.dmg *= 1 + 0.05 * up("filo")
	S.st += 10 * up("aguante")
	if not D.CLS[P.cls].has("nomp"):
		S.mp += 10 * up("tinta")
	S.crit += 0.02 * up("ojo")
	S.sp *= 1 + 0.02 * up("botas")
	S.abCd *= 1 - 0.05 * up("rosario")
	S.dashCd *= 1 - 0.06 * up("pluma")
	S.thorns += 4 * up("espinas")
	S.ash *= 1 + 0.05 * up("caliz")

# ---------- logros
func dar(k: String):
	if d.logros.has(k):
		return
	for l in LOGROS:
		if l[0] == k:
			d.logros[k] = true
			d.bones += l[4]
			escribir()
			j.msg("Logro: %s  (+%d huesos)" % [l[2], l[4]])
			Snd.sfx("altar")

func tick(dt: float):
	reloj -= dt
	if reloj > 0 or j.P.is_empty():
		return
	reloj = 1.0
	var P = j.P
	var f = j.planta
	if int(d.cf.get(P.cls, 0)) < f:
		d.cf[P.cls] = f
		escribir()
	var dones := 0
	for v in P.boons.values():
		dones += int(v)
	var cond = {"sangre": P.kills >= 1, "carnicero": P.kills >= 100, "segador": P.kills >= 400, "p3": f >= 3, "p6": f >= 6, "p9": f >= 9, "p15": f >= 15,
		"nivel10": P.lv >= 10, "legendaria": P.w.any(func(w): return w.r == 3), "templada": P.w.any(func(w): return w.lvl >= 6), "rico": P.ash >= 1000, "dones": dones >= 15,
		"cofres": P.cofres >= 10, "intacto": f >= 6 and P.caidas == 0, "clases": d.cf.values().filter(func(x): return x >= 6).size() >= 3, "cliente": d.compras >= 10}
	if j.horda.h != null:
		for k in ["p3", "p6", "p9", "p15", "intacto", "clases"]:
			cond.erase(k)
	for k in cond:
		if cond[k]:
			dar(k)
