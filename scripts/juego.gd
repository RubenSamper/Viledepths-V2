extends Node3D
const Armas = preload("res://scripts/armas.gd")
const Ultis = preload("res://scripts/ultis.gd")
const Relicario = preload("res://scripts/relicario.gd")
const Cielo = preload("res://scripts/cielo.gd")
const Efectos = preload("res://scripts/efectos.gd")
const Trampas = preload("res://scripts/trampas.gd")
const Ambiente = preload("res://scripts/ambiente.gd")
const SalaSeleccion = preload("res://scripts/sala_seleccion.gd")
const Cine = preload("res://scripts/cine.gd")
const Aspecto = preload("res://scripts/aspecto.gd")
var cine: Node3D       # llegada por el portal y cinemáticas de jefe
var sala_sel: Node3D   # cripta de la selección de personaje
var motas: Node3D
const Opciones = preload("res://scripts/opciones.gd")
const Manos = preload("res://scripts/manos.gd")
const Efk = preload("res://scripts/efk.gd")
const Lanzables = preload("res://scripts/lanzables.gd")
const Botin = preload("res://scripts/botin.gd")
const IA = preload("res://scripts/ia.gd")
const Meta = preload("res://scripts/meta.gd")
const Horda = preload("res://scripts/horda.gd")
const Clima = preload("res://scripts/clima.gd")
const Coop = preload("res://scripts/coop.gd")
var coop
# Reglas principales (port por fases de game.js, data.js, magia.js)
enum {SPAWN, MOVE, WIND, REC, STAG, RUSH, CAST, SUM, RAIN}
const T = 3.0
const COMBO_PAUSE = 0.6
const DASH_CD = 2.4
var TECLAS = {"fwd": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "dash": KEY_SHIFT, "jump": KEY_SPACE, "use": KEY_E, "flask": KEY_F, "swap": KEY_Q, "ab": KEY_R, "ulti": KEY_T}
const RAR_M = [1.0, 1.2, 1.45, 1.8]

var P := {}
var S := {}
var F: Gen
var nivel: Nivel
var cam: Camera3D
var hud: Hud
var arma_vista: Node3D
var manos = null
var opciones = null
var enemigos := {}
var proys := []
var zonas := []      # avisos en el suelo (tele / meteoro)
var andado := 0.0
var caido_k := 0.0
var ver_mapa := false
var ver_panel := false
var cartas_extra := {}
var cartas_ocultas := {}
# demás jugadores de la partida: {nombre, cls, lv, w, cur, eq, boons}; los rellenará el multijugador
var companeros: Array = []
var oleadas := {}
var activas := {}
var limpias := {}
var vistas := {}
var planta := 1
var dif := 0
var semilla := 0
var modo := "menu"   # menu, play, cartas, pausa, fin
var cartas := []
var cartas_titulo := ""
var cartas_sub := ""
var cartas_cerrable := false
var botin
var ia
var meta
var horda
var modo_horda := false
var orbes := []
var huesos_ganados := 0
var fin_espera := 0.0
var cartas_volver := "play"
var ondas := []
var punto := {}       # punto de reaparición de la sala de la estatua
var flotantes := []
var aviso := ""
var aviso_t := 0.0
var tiempo := 0.0
var vidas := 3
var sig_id := 1
var sacudida := 0.0
var rojo := 0.0
var espera_muerte := 0.0
var clase_menu := 0
var pozo: Node3D
var armas: Armas
var efectos: Efectos
var der_antes := false
var trampas: Node3D
var luz: OmniLight3D
var velo: ShaderMaterial
var tiempo_ui := 0.0
var fondo_menu := false   # la escena del altar detrás de los menús
var figura: Modelo = null
var figura_clave := ""

func _ready():
	RenderingServer.set_default_clear_color(Color.BLACK)
	cam = Camera3D.new()
	cam.fov = 80
	cam.near = 0.06
	cam.far = 90
	add_child(cam)
	# la luz que llevas (no toca los brazos, que van en la capa 2 con la suya)
	luz = OmniLight3D.new()
	luz.light_color = D.col(0xffb06a)
	luz.light_energy = 5.4
	luz.omni_range = 17
	luz.omni_attenuation = 1.6
	luz.light_cull_mask = 1
	luz.position = Vector3(-0.35, -0.15, -0.3)
	cam.add_child(luz)
	var luz_mano = OmniLight3D.new()
	luz_mano.light_color = D.col(0xffa860)
	luz_mano.light_energy = 1.4
	luz_mano.omni_range = 4
	luz_mano.light_cull_mask = 2
	luz_mano.position = Vector3(-0.5, 0.25, -0.2)
	cam.add_child(luz_mano)
	get_tree().node_added.connect(func(n):
		if n is VisualInstance3D and not n is Light3D and cam.is_ancestor_of(n):
			n.layers = 2)
	_velo()
	efectos = Efectos.new()
	add_child(efectos)
	armas = Armas.new(self, efectos)
	botin = Botin.new(self)
	ia = IA.new(self)
	meta = Meta.new(self)
	opciones = Opciones.new(self)
	horda = Horda.new(self)
	coop = Coop.new(self)
	trampas = Trampas.new(self)
	add_child(trampas)
	cine = Cine.new(self)
	add_child(cine)
	arma_vista = Node3D.new()
	cam.add_child(arma_vista)
	var capa = CanvasLayer.new()
	add_child(capa)
	hud = Hud.new()
	hud.juego = self
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.add_child(hud)
	add_child(load("res://scripts/actualizador.gd").new(self))
	ultis = Ultis.new(self)
	add_child(ultis)
	relicario = Relicario.new(self)
	var escena := get_tree().current_scene   # las autopruebas entran sin presentación
	if escena != null and escena.scene_file_path.ends_with("principal.tscn"):
		add_child(load("res://scripts/presentacion.gd").new(self))

var ultis
var relicario

func msg(t: String):
	aviso = t
	aviso_t = 2.6

# ---------- partida
func nueva_partida(cls: int, semilla_ := -1):
	var C = D.CLS[cls]
	P = {"cls": cls, "lv": 1, "xp": 0.0, "boons": {}, "w": [], "cur": 0, "hp": 0.0, "st": 0.0, "mp": 0.0, "flasks": 3, "kills": 0, "lvQ": 0, "alma": 0,
		"x": 0.0, "y": 0.0, "z": 0.0, "vy": 0.0, "yaw": 0.0, "pitch": 0.0, "vx": 0.0, "vz": 0.0, "cd": 0.0, "dash": 0.0, "dashCd": 0.0, "dashU": 0, "inv": 0.0, "block": 0.0, "down": false, "atk": null, "an": 0, "stDelay": 0.0, "swap": 0.0, "dx": 0.0, "dz": 0.0, "combo": 0, "comboT": 0.0, "emb": 0.0, "ab": 0.0, "ucd": 0.0, "ucdT": 1.0, "furia": 0.0, "sombra": 0.0, "sombraA": 0.0, "ardiendo": 0.0, "lava_t": 0.0, "guard": 0.0, "safe": null,
		"altCd": 0.0, "spin": 0.0, "spinS": null, "leapT": 0.0, "leap": null, "chg": null, "mcar": null, "tor": null, "roca": null, "coraza": 0.0, "slamT": 0.0, "gancho": null, "carga": null, "cargaH": false, "prot": 0.0, "protK": 0.55, "rage": 0, "rageT": 0.0,
		"ash": 0, "eq": [null, null, null, null, null, null, null, null, null], "abiertos": {}, "altar": -1, "cirio": false, "tienda_planta": -1, "comprado": {}, "hpCut": 0, "golpes": 0, "matados": 0, "eco_vigilia": -1, "pacto": 0, "ev_planta": -1, "comprado_ev": 0, "cofres": 0, "caidas": 0, "t": 0.0,
		"ulti": -1, "ulv": [0, 0, 0], "uown": [false, false, false], "elem": 0, "elems": [true, false, false, false]}
	for b in C.w:
		P.w.append({"b": b, "r": 0, "lvl": 1, "a": []})
	_recalc()
	P.hp = S.hp
	P.st = S.st
	P.mp = S.mp
	P.flasks = S.fl
	P.ash = 20 * meta.up("diezmo")
	semilla = semilla_ if semilla_ >= 0 else randi()
	vidas = 3 + meta.up("cirio")
	coop.empezar()
	horda.h = null
	horda.limpiar()
	if modo_horda:
		horda.empezar()
	_cargar_planta(1)
	modo = "play"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _b(k: String) -> int:
	return P.boons.get(k, 0)

func _bs(a: Array) -> int:
	var n = 0
	for k in a:
		n += _b(k)
	return n

func _recalc():
	var C = D.CLS[P.cls]
	S = {
		"hp": C.hp + 20.0 * _b("vigor"),
		"st": C.st + 22.0 * _bs(["t_aire", "b_aire"]) + 20.0 * _b("c_aire"),
		"stR": 32.0 * (1 + 0.12 * _b("c_aire")),
		"mp": C.mp + 20.0 * _bs(["h_fe", "n_fe"]),
		"mpR": 7.0 * (1 + 0.15 * _bs(["h_fe", "n_fe"])) * (1.75 if C.mp > 90 else 1.0),
		"dmg": 1 + 0.12 * _bs(["t_filo", "c_filo", "h_filo", "b_filo", "n_filo"]),
		"leech": 0.02 * _b("t_sed"),
		"burn": 0.2 * _bs(["c_veneno", "h_ascua", "n_plaga"]),
		"ice": 0.18 * _bs(["h_frio", "n_tumba"]),
		"stun": 0.1 * _b("b_aturde"),
		"sp": C.sp * (1 + 0.06 * _b("c_vel")),
		"crit": 0.05 + 0.07 * _b("c_ojo") + 0.06 * _bs(["b_crit", "n_ojo"]),
		"critD": 2 + 0.3 * _b("c_letal"),
		"thorns": 25.0 * _b("t_puas"),
		"red": pow(0.93, _b("egida")) * pow(0.94, _b("b_piel")),
		"last": 1.4 + 0.35 * _bs(["t_remate", "b_brutal"]),
		"reach": 1 + 0.1 * _b("t_ancha"),
		"voto": 12.0 * _b("t_voto"),
		"caza": 0.22 * _b("c_caza"),
		"rabia": 0.22 * _b("b_rabia"),
		"festin": 3.0 * _b("b_sed"),
		"hambre": 1 + 0.35 * _b("n_drena"),
		"abN": _bs(["t_juicio", "c_sombra", "h_meteoro", "b_grito", "n_siega"]),
		"salva": _bs(["c_salva", "h_doble", "b_salva", "n_alma"]),
		"pierce": _bs(["c_perf", "n_perf"]),
		"dashCd": DASH_CD * pow(0.85, _b("c_pies")),
		"emb": 0.4 * _b("c_emb"),
		"fast": 1 + 0.08 * _b("ritmo"),
		"pausa": COMBO_PAUSE * pow(0.78, _b("ritmo")),
		"tanda": 3 + _b("tanda"),
		"dashN": 1 + _b("doble"),
		"cosecha": 5.0 * _bs(["h_cosecha", "n_cosecha"]),
	}
	var suerte = _b("suerte")
	S.merge({"ash": 1 + 0.1 * suerte, "cadena": _b("h_cadena"), "heal": 1 + 0.35 * _b("h_luz"), "giro": 0.4 * _b("b_giro"), "estalla": 0.2 * _b("n_estalla"), "onda": 0.4 * _b("t_onda"), "parry": 1.2 * (1 + 0.6 * _b("t_parry")), "parryH": 6.0 * _b("t_parry"), "blockC": 1 - 0.25 * _b("t_muro"), "radio": 1 + 0.25 * _b("h_radio"), "nova": 1 + 0.5 * _b("h_nova"), "cdr": 1.0, "rebote": _b("rebotar"), "sangrado": 0.3 * _b("desangrar"), "arco": 1 + 0.15 * _b("filo")})
	S.crit += 0.02 * suerte
	S.reach *= 1 + 0.12 * _b("filo")
	S.ab = 1 + 0.3 * S.abN
	S.abCd = C.ab.cd * pow(0.88, S.abN)
	botin.aplicar_equipo()
	meta.aplicar(S)
	S.hp = maxi(8, roundi(S.hp * (1 - P.hpCut / 100.0)))
	S.fl = 3 + meta.up("frasco")
	var pacto: int = P.pacto
	if pacto & 1:
		S.dmg *= 1.45
	if pacto & 2:
		S.festin += S.hp * 0.05
	if pacto & 4:
		S.st *= 1.4
		S.stR *= 1.4
	if pacto & 8:
		S.mp *= 1.5
		S.mpR *= 1.5
		S.abCd *= 0.85
	if pacto & 16:
		S.sp *= 1.12
		S.ice += 0.25
	if pacto & 32:
		S.crit += 0.12
		S.critD += 0.5
	if pacto & 64:
		S.red *= 0.85
		S.thorns += 15
	if pacto & 128:
		S.fl += 2
		S.leech += 0.04
	if botin.unica("matador"):
		S.dmg *= 1 + 0.02 * mini(20, P.matados)
	P.hp = minf(P.hp, S.hp)
	P.st = minf(P.st, S.st)
	P.mp = minf(P.mp, S.mp)

func _cargar_planta(f: int):
	ultis.limpiar()   # antes de cambiar de mapa: algunas dejan cosas en la sala
	cine.fin()
	cine.pedido = []
	_salir_sala()
	planta = f
	_medir_escala()
	ver_mapa = false
	ver_panel = false
	cartas_ocultas = {}
	for e in enemigos.values():
		e.m.queue_free()
	enemigos.clear()
	ia.limpiar()
	ondas.clear()
	for p in proys:
		p.m.queue_free()
	proys.clear()
	armas.limpiar()
	for k in ["spinS", "leap", "chg", "mcar", "tor", "roca", "gancho", "carga", "atk"]:
		P[k] = null
	P.spin = 0.0
	P.leapT = 0.0
	for z in zonas:
		z.m.queue_free()
	zonas.clear()
	flotantes.clear()
	oleadas.clear()
	activas.clear()
	limpias.clear()
	vistas = {0: true}
	fondo_menu = false
	_quitar_figura()
	cam.fov = 80
	arma_vista.visible = true
	if nivel:
		remove_child(nivel)
		nivel.queue_free()
	if pozo:
		pozo.queue_free()
		pozo = null
	F = horda.generar(semilla) if horda.h != null else Gen.generar(semilla, f)
	nivel = Nivel.new()
	nivel.j = self
	add_child(nivel)
	nivel.construir(F)
	if horda.h != null:
		horda.decorar(nivel, F)
	for o in orbes:
		o.m.queue_free()
	orbes.clear()
	_ambiente()
	Snd.ambiente(F.biome)
	trampas.construir(F)
	_a_la_entrada()
	P.abiertos = {}
	punto = {}
	botin.nueva_planta()
	_montar_arma()
	msg("Planta %d · %s" % [f, F.nombre])
	meta.guardar()

# viñeta, grano, golpe en rojo y trama de color del original (postMat)
func _velo():
	var capa = CanvasLayer.new()
	capa.layer = 0
	add_child(capa)
	var r = ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	velo = Nivel.shader("""shader_type canvas_item;
uniform sampler2D pantalla : hint_screen_texture, filter_nearest;
uniform float hurt = 0.0;
uniform float low = 0.0;
float h(vec2 p){return fract(sin(dot(p,vec2(12.9898,78.233)))*43758.5453);}
float bay(vec2 p){p=mod(floor(p),4.);float a=mod(p.x,2.),b=mod(p.y,2.),c=floor(p.x/2.),d=floor(p.y/2.);float m=a+b-2.*a*b,n=c+d-2.*c*d;return (8.*m+4.*b+2.*n+d)/16.;}
void fragment(){
	vec2 c=SCREEN_UV-.5;float r=dot(c,c);
	vec3 k=texture(pantalla,SCREEN_UV).rgb;
	float l=dot(k,vec3(.3,.59,.11));k=max(vec3(0.),mix(vec3(l),k,1.12));k=mix(k,vec3(l)*vec3(1.05,.9,.88),low*.6);
	k*=1.-smoothstep(.16,.7,r)*.75;
	k=mix(k,vec3(.42,.0,.01),clamp(hurt*smoothstep(.02,.42,r)*1.5+hurt*.12,0.,.9));
	k+=(h(SCREEN_UV+fract(TIME))-.5)*.022;
	k=floor(k*44.+bay(FRAGCOORD.xy))/44.;
	COLOR=vec4(k,1.);
}""")
	r.material = velo
	capa.add_child(r)

func _ambiente():
	if motas:
		motas.queue_free()
	motas = Ambiente.motas(F.biome)
	add_child(motas)
	var BM = Nivel.salas().biomas[F.biome]
	var we = get_node_or_null("Entorno")
	if we == null:
		we = WorldEnvironment.new()
		we.name = "Entorno"
		add_child(we)
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = D.col(BM.fog)
	# luz de hemisferio del original (cielo + suelo, 2.6) y su exposición ACES
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = D.col(BM.amb).lerp(D.col(BM.ground), 0.3)
	e.ambient_light_energy = 0.85
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 0.95
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_hdr_threshold = 0.9
	e.fog_enabled = true
	e.fog_light_color = D.col(BM.fog)
	e.fog_density = BM.dens * BM.dens * 22.0
	var espesa: bool = F.mut != null and F.mut.id == "niebla"
	if espesa:
		e.fog_density *= 1.9
	if F.out:
		# al aire libre la bruma se cierra antes de donde acaba la vista (cam.far), para que no se vea cargar
		var bruma: Color = D.col(BM.sky).lerp(D.col(BM.fog), 0.45)
		e.background_color = bruma
		e.fog_light_color = bruma
		e.fog_mode = Environment.FOG_MODE_DEPTH
		e.fog_depth_begin = 4.0 if espesa else 7.0
		e.fog_depth_end = 30.0 if espesa else 52.0
		e.fog_depth_curve = 0.9
		e.fog_density = 1.0
		cam.far = 90
		if F.rooms[0].kind == "horda":
			# campo abierto: nada aparece al acercarse, solo una bruma suave a lo lejos
			e.fog_depth_begin = 18.0 if espesa else 30.0
			e.fog_depth_end = 80.0 if espesa else 170.0
			e.fog_depth_curve = 1.0
			cam.far = 300
	else:
		cam.far = 90
	we.environment = e

# ondas y gotas alrededor de los pies al andar por el agua
func _salpicar():
	var f := _adelante()
	var x: float = P.x + f.x * 0.7
	var z: float = P.z + f.z * 0.7
	efectos.p.fx("circle_05", x, 0.19, z, {"flat": true, "s": 0.35, "s1": 2.1, "life": 0.8, "c": 0x9fe8e0, "a": 0.6})
	for i in 9:
		efectos.p.fx("light_02", x + randf_range(-0.3, 0.3), 0.2, z + randf_range(-0.3, 0.3), {"s": 0.11, "s1": 0.04, "life": randf_range(0.3, 0.55), "c": 0xc8f4f0, "a": 0.9, "vx": randf_range(-1.2, 1.2), "vy": randf_range(1.2, 2.8), "vz": randf_range(-1.2, 1.2), "g": 9.0})

func _a_la_entrada():
	P.x = F.start.x
	P.z = F.start.z
	P.yaw = F.start.yaw
	P.y = 0.0
	P.vy = 0.0
	P.vx = 0.0
	P.vz = 0.0
	P.pitch = 0.0
	P.inv = 1.0

# ---------- utilidades
func _sala_bloqueada() -> int:
	var s = _sala_de(P.x, P.z)
	return s if activas.has(s) else -1

func _sala_de(x: float, z: float) -> int:
	var c = F.cell_at(x, z)
	return c if c >= 0 and c < 1000 else -1

func _dif_ang(a: float, b: float) -> float:
	return angle_difference(b, a)

func _adelante() -> Vector3:
	var c = cos(P.pitch)
	return Vector3(-sin(P.yaw) * c, sin(P.pitch), -cos(P.yaw) * c)

func _st_coste(x: float) -> float:
	return x * (0.5 if P.cls == 3 and P.furia > 0 else 1.0)

# altura del objeto bajo que hay bajo los pies (0 = suelo); solo cuenta si ya se está por encima de él
func _apoyo(y: float) -> float:
	var id = _sala_de(P.x, P.z)
	var h := 0.0
	if id >= 0:
		for c in F.rooms[id].cols:
			if c.has("h") and c.h < 1.2 and y >= c.h - 0.15 and Vector2(P.x - c.x, P.z - c.z).length() < c.r + 0.42:
				h = maxf(h, c.h)
	return h

# colisiones propias, como slide() en el original (sin motor de físicas)
func mover(o, dx: float, dz: float, rad: float, lock: int, jugador: bool) -> void:
	var n = maxi(1, int(ceil(Vector2(dx, dz).length() / 0.3)))
	for i in n:
		if _libre(o.x + dx / n, o.z, rad, lock, jugador):
			o.x += dx / n
		if _libre(o.x, o.z + dz / n, rad, lock, jugador):
			o.z += dz / n
	var id = _sala_de(o.x, o.z)
	if id < 0:
		return
	for c in F.rooms[id].cols:
		if jugador and c.has("h") and c.h < 1.2 and P.y > c.h - 0.15:
			continue
		var d = Vector2(o.x - c.x, o.z - c.z).length()
		var m = c.r + rad
		if d < m and d > 0.001:
			var px = o.x
			var pz = o.z
			o.x = c.x + (o.x - c.x) / d * m
			o.z = c.z + (o.z - c.z) / d * m
			if not _libre(o.x, o.z, rad, lock, jugador):
				o.x = px
				o.z = pz

func _libre(x: float, z: float, r: float, lock: int, jugador: bool) -> bool:
	if jugador and not coop.cerradas.is_empty() and not coop.puerta_libre(x, z):
		return false
	if jugador and P.y < -0.15:   # ya dentro del foso: no se atraviesan sus paredes
		for p in [[-0.25, -0.25], [0.25, -0.25], [-0.25, 0.25], [0.25, 0.25]]:
			if not F.pit_at(x + p[0], z + p[1]):
				return false
		return true
	for p in [[-r, -r], [r, -r], [-r, r], [r, r]]:
		var X = x + p[0]
		var Z = z + p[1]
		var c = F.cell_at(X, Z)
		if c == -1 or (not jugador and F.pit_at(X, Z)):
			return false
		if lock < 0:
			if jugador and c < 1000 and activas.has(c):
				return false
		elif c != lock:
			return false
	return true

func _dentro(x: float, z: float, id: int, m: float) -> bool:
	if _sala_de(x, z) != id:
		return false
	for d in [[m, 0], [-m, 0], [0, m], [0, -m]]:
		var c = F.cell_at(x + d[0], z + d[1])
		if c != id and c != -1:
			return false
	return true

# ---------- entrada
func _unhandled_input(ev):
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_F11:
		opciones.alternar_pantalla()
		return
	if modo == "play" and cine.activo():   # cualquier tecla o clic la salta
		if ((ev is InputEventKey and not ev.echo) or ev is InputEventMouseButton) and ev.pressed and cine.c.t > 0.4:
			cine.fin()
		return
	if mirando and modo == "play" and ev.is_pressed():
		if ev is InputEventMouseButton and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			coop.cambiar_de_jugador(1 if ev.button_index == MOUSE_BUTTON_LEFT else -1)
			return
		if ev is InputEventJoypadButton and ev.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			coop.cambiar_de_jugador(1 if ev.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
			return
	if ev is InputEventJoypadButton and ev.pressed:
		opciones.boton(ev.button_index)
		return
	if opciones.esperando != "" and ev is InputEventKey and ev.pressed and not ev.echo:
		opciones.tecla_nueva(ev.physical_keycode)
		return
	if ev is InputEventMouseMotion or ev is InputEventKey:
		opciones.mando = false
	if ev is InputEventMouseMotion and modo == "play" and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		P.yaw -= ev.relative.x * 0.0023 * opciones.sens
		P.pitch = clampf(P.pitch - ev.relative.y * 0.0023 * opciones.sens, -1.45, 1.45)
	# logros: la rueda y las flechas mueven el deslizador
	if modo == "cartas" and cartas_extra.get("tipo", "") == "logros" and ev.is_pressed():
		var paso := 0
		if ev is InputEventMouseButton and ev.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_RIGHT]:
			paso = 1
		elif ev is InputEventMouseButton and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT]:
			paso = -1
		elif ev is InputEventKey and ev.physical_keycode in [KEY_RIGHT, KEY_D]:
			paso = 1
		elif ev is InputEventKey and ev.physical_keycode in [KEY_LEFT, KEY_A]:
			paso = -1
		if paso != 0:
			hud.desliz += paso
			return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and modo != "play" and hud.clic(ev.position):
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and modo == "cartas":
		for i in hud.zonas_cartas.size():
			if hud.zonas_cartas[i].has_point(ev.position):
				_elegir(i)
				break
		return
	if ev is InputEventMouseButton and ev.pressed and modo == "play" and ver_panel:
		# clic fuera del panel lo cierra
		if ev.button_index == MOUSE_BUTTON_LEFT and not hud.clic(ev.position) and not hud.caja_panel.has_point(ev.position / hud.s):
			cerrar_panel()
		return
	if ev is InputEventMouseButton and ev.pressed and modo == "play" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	if (meta.nombre == "" or D.lengua.idioma == "") and en_menu():   # primero, el nombre
		return
	var k = ev.physical_keycode
	match modo:
		"intro":
			if k in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
				hud.avanzar()
		"menu":
			if hud.pantalla == "grupo":
				if k == KEY_ESCAPE:
					hud.pantalla = "titulo"
				return
			if hud.pantalla == "elegir" and k == KEY_ESCAPE:
				hud.pantalla = "titulo"
				opciones.probando = false
			elif hud.pantalla == "elegir" and k in [KEY_ENTER, KEY_KP_ENTER]:
				hud.descender()
			elif hud.pantalla == "elegir" and k in [KEY_LEFT, KEY_RIGHT]:
				hud.clase = posmod(hud.clase + (1 if k == KEY_RIGHT else -1), D.CLS.size())
			elif k >= KEY_1 and k <= KEY_5:
				if opciones.probando:
					opciones.empezar_practica()
					opciones.probando = false
				nueva_partida(k - KEY_1)
				if opciones.activa:
					opciones.armeria()
				else:
					cine.entrada()
			elif k == KEY_P:
				opciones.probando = not opciones.probando
			elif k == KEY_O:
				opciones.menu()
			elif k == KEY_C:
				meta.continuar()
			elif k == KEY_H:
				modo_horda = not modo_horda
			elif k == KEY_R:
				menu_reliquias()
			elif k == KEY_L:
				menu_logros()
			elif k == KEY_TAB:
				dif = (dif + 1) % (meta.dificultad_max() + 1)
		"cartas":
			if k >= KEY_1 and k < KEY_1 + cartas.size():
				_elegir(k - KEY_1)
			elif k == KEY_ESCAPE or k == TECLAS.use:
				salir_cartas()
			elif k == KEY_V and not cartas_cerrable and cartas_extra.get("tipo", "") != "fin":
				ocultar_cartas()
			elif k == KEY_T:
				botin.recambiar()
		"fin":
			if k == KEY_ENTER:
				modo = "menu"
		"pausa":
			if k == KEY_ESCAPE or k == KEY_P:
				modo = "play"
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			elif k == KEY_BACKSPACE:
				coop.salir()
				modo = "menu"
		"play":
			if (ver_panel or ver_mapa) and (k == KEY_ESCAPE or k == TECLAS.use):
				cerrar_panel()
				ver_mapa = false
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			elif k == KEY_ESCAPE or k == KEY_P:
				modo = "pausa"
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			elif P.down:
				return
			elif k == KEY_TAB and opciones.activa:
				opciones.armeria()
			elif k == KEY_V and not cartas_ocultas.is_empty():
				ver_cartas()
			elif k == KEY_M:
				cerrar_panel()
				ver_mapa = not ver_mapa
			elif k == KEY_C:
				alternar_panel()
			elif k == TECLAS.dash:
				_esquivar()
			elif k == TECLAS.jump and (P.y == 0 or P.get("apoyado", false)):
				P.vy = 7.4
				P.y += 0.01
				P.apoyado = false
				Snd.sfx("jump")
			elif k == TECLAS.flask:
				if P.flasks <= 0 or P.hp >= S.hp:
					return
				P.flasks -= 1
				P.hp = minf(S.hp, P.hp + S.hp * 0.05 * meta.up("pozo"))
				P.hp = minf(S.hp, P.hp + S.hp * 0.4)
				Snd.sfx("flask")
			elif k == TECLAS.swap:
				P.cur ^= 1
				P.swap = 0.28
				P.atk = null
				_montar_arma()
			elif k == TECLAS.ab:
				_habilidad()
			elif k == TECLAS.ulti:
				ultis.pulsar()
			elif k == TECLAS.use:
				var u = botin.usable()
				if not u.is_empty():
					u.f.call()
				elif coop.junto_al_pozo() and coop.jugadores() > 1:
					pass   # en grupo se mantiene pulsada (coop._tick_grupo)
				elif coop.junto_al_pozo():
					Snd.sfx("portal")
					_cargar_planta(planta + 1)

func _esquivar():
	if P.dashU >= S.dashN or P.dash > 0 or P.st < _st_coste(15):
		return
	var v = Vector2(P.vx, P.vz).length()
	P.dx = P.vx / v if v > 1 else sin(P.yaw)
	P.dz = P.vz / v if v > 1 else cos(P.yaw)
	P.dash = 0.2
	P.inv = maxf(P.inv, 0.3)
	if P.dashU == 0:
		P.dashCd = S.dashCd
	P.dashU += 1
	P.st -= _st_coste(15)
	P.stDelay = 0.5
	botin.al_esquivar()
	if S.emb > 0:
		P.emb = 2.2

# ---------- escena de los menús
func en_menu() -> bool:
	return modo == "menu" or (modo == "cartas" and cartas_volver == "menu") or (modo == "intro" and hud.vuelve == "menu")

func _quitar_figura():
	if figura:
		figura.queue_free()
		figura = null
	figura_clave = ""

func _montar_fondo():
	cine.fin()
	cine.pedido = []
	for e in enemigos.values():
		e.m.queue_free()
	enemigos.clear()
	for lista in [proys, zonas, orbes]:
		for o in lista:
			o.m.queue_free()
		lista.clear()
	oleadas.clear()
	if pozo:
		pozo.queue_free()
		pozo = null
	if nivel:
		remove_child(nivel)
		nivel.queue_free()
	planta = 1
	F = Gen.generar(7, 1)
	nivel = Nivel.new()
	nivel.j = self
	add_child(nivel)
	nivel.construir(F)
	_ambiente()
	trampas.construir(F)
	fondo_menu = true

# la cámara se mece ante el altar; al elegir clase, tu personaje posa a la derecha
func _tick_menu():
	if not fondo_menu:
		_montar_fondo()
	arma_vista.visible = false
	velo.set_shader_parameter("hurt", 0.0)
	velo.set_shader_parameter("low", 0.0)
	var r = F.rooms[0]
	var c := Vector3(r.x, 0, r.z)
	for q in r.cols:
		if q.t == "altar":
			c = Vector3(q.x, 0, q.z)
	var f := Vector3(-sin(F.start.yaw), 0, -cos(F.start.yaw))
	var d := Vector3(-f.z, 0, f.x)
	cam.fov = 62
	cam.position = c - f * 8.2 + d * (sin(tiempo_ui * 0.13) * 0.7) + Vector3.UP * (2.1 + sin(tiempo_ui * 0.21) * 0.08)
	cam.look_at(c - d * 1.3 + Vector3.UP * 2.0)
	var cls: int = hud.clase if hud.pantalla == "elegir" and modo == "menu" else -1
	if cls < 0:
		_salir_sala()
		return
	_entrar_sala()
	var arma: String = hud.arma_sobre if hud.arma_sobre != "" else D.CLS[cls].w[0]
	var clave := "%d_%s_%s" % [cls, arma, Aspecto.de(meta, cls)]
	if motas:
		motas.visible = false   # las luciérnagas del fondo no entran en la cripta
	if clave != figura_clave:
		_quitar_figura()
		figura_clave = clave
		var piel: Dictionary = Modelos.mon_datos().SKINS["aliado%d" % cls].duplicate()
		piel.erase("R")
		piel.erase("L")
		if Modelos.mx_datos().has("w_" + arma):
			piel.R = "w_" + arma
		if D.WP[arma].get("sh", 0) and Modelos.mx_datos().has("w_escudo"):
			piel.L = "w_escudo"
		piel.tinte = [cls] + Aspecto.de(meta, cls)
		figura = Modelo.new()
		figura.montar_esqueleto(piel)
		sala_sel.add_child(figura)
	cam.fov = 58
	cam.position = sala_sel.position + Vector3(sin(tiempo_ui * 0.13) * 0.18, 1.75 + sin(tiempo_ui * 0.21) * 0.05, 4.6)
	cam.look_at(sala_sel.position + Vector3(0, 1.45, 0))
	figura.position = SalaSeleccion.PUESTO
	var hacia = cam.position - sala_sel.position - figura.position
	figura.rotation.y = atan2(hacia.x, hacia.z) - 0.2
	figura.animar("idle", tiempo_ui, true)

func _entrar_sala():
	if sala_sel == null:
		sala_sel = SalaSeleccion.new()
		sala_sel.position = Vector3(0, -80, 0)
		add_child(sala_sel)
	if sala_sel.visible and nivel and not nivel.visible:
		return
	sala_sel.visible = true
	sala_sel.process_mode = Node.PROCESS_MODE_INHERIT
	nivel.visible = false
	trampas.visible = false
	if motas:
		motas.visible = false
	get_node("Entorno").environment = SalaSeleccion.entorno()

func _salir_sala():
	if sala_sel == null or not sala_sel.visible:
		return
	_quitar_figura()
	sala_sel.visible = false
	sala_sel.process_mode = Node.PROCESS_MODE_DISABLED
	nivel.visible = true
	trampas.visible = true
	if motas:
		motas.visible = true
	_ambiente()

# ---------- bucle
func _process(dt):
	dt = minf(dt, 0.05)
	aviso_t -= dt
	hud.queue_redraw()
	opciones.tick(dt)
	tiempo_ui += dt
	if en_menu():
		_tick_menu()
	coop.tick(dt)
	# en grupo el mundo no se detiene al abrir las cartas o la pausa
	if modo != "play" and not (coop.en_partida() and modo in ["cartas", "pausa"]):
		return
	var dt_real: float = dt
	if cine.lento > 0:
		cine.lento -= dt
		dt *= 0.3
	tiempo += dt
	sacudida = maxf(0, sacudida - dt * 2.5)
	cine.esperar_jefe(dt)
	if cine.bloquea():
		rojo = 0.0
		velo.set_shader_parameter("hurt", 0.0)
		if not coop.invitado():
			ia.preparar(dt)
			for e in enemigos.values():
				if e.st == SPAWN:
					ia.paso(e, dt)
		else:
			coop.tick_copias(dt)
		_tick_modelos(dt)
		cine.tick(dt_real)
		return
	rojo = maxf(0, rojo - dt * 1.6)
	velo.set_shader_parameter("hurt", rojo * 0.6)
	velo.set_shader_parameter("low", 1.0 if not P.is_empty() and P.hp < S.hp * 0.3 else 0.0)
	luz.light_energy = 5.4 * (1 + 0.07 * sin(tiempo * 13) + 0.05 * sin(tiempo * 29))
	if not cine.activo():
		_tick_jugador(dt)
	else:
		P.inv = maxf(P.inv, 0.6)
	_tick_salas(dt)
	trampas.tick(dt)
	_tick_musica(dt)
	botin.tick(dt)
	meta.tick(dt)
	if coop.invitado():
		horda.tick_invitado(dt)
	else:
		horda.tick(dt)
	_tick_orbes(dt)
	if fin_espera > 0:
		fin_espera -= dt
		if fin_espera <= 0:
			_victoria()
	P.t += dt
	_tick_ondas(dt)
	if coop.invitado():
		coop.tick_copias(dt)
	else:
		ia.preparar(dt)
		for e in enemigos.values():
			if enemigos.has(e.id):
				ia.paso(e, dt)
	_tick_modelos(dt)
	ultis.tick(dt)
	Cielo.tick(self)
	_tick_proys(dt)
	_tick_zonas()
	for i in range(flotantes.size() - 1, -1, -1):
		flotantes[i].t += dt
		if flotantes[i].t > 0.9:
			flotantes.remove_at(i)
	# los dones se eligen con la sala ya limpia, nunca en mitad del combate
	var en_combate: bool = not activas.is_empty() or (horda.h != null and horda.h.s == 1)
	if modo == "play" and P.lvQ > 0 and not en_combate and not P.down and cartas_ocultas.is_empty() and not cine.activo():
		botin.cartas_dones()
	# balanceo al andar, inclinación al ir de lado, caída y giro del cuerpo (camPlay)
	var andar := 0.0
	var vuelta := 0.0
	if manos != null:
		andar = absf(sin(manos.bob)) * 0.07 * clampf(Vector2(P.vx, P.vz).length() / 6.0, 0, 1)
		vuelta = manos.giro_cuerpo()
		manos.barrer(dt)
	caido_k = lerpf(caido_k, 1.0 if P.down else 0.0, 1 - exp(-dt * 5))
	var lado: float = P.vx * cos(P.yaw) - P.vz * sin(P.yaw)
	cam.position = Gen.sube(Vector3(P.x, P.y + 1.65 - caido_k * 1.3 + andar, P.z))
	P.slamT = maxf(0.0, P.slamT - dt)
	cam.rotation = Vector3(P.pitch - P.slamT * 0.35, P.yaw + vuelta, randf_range(-1, 1) * sacudida * 0.03 - lado * 0.0035 + caido_k * 0.5 + sin(vuelta) * 0.05)
	_camara_de_caido()
	if cine.activo():
		cine.tick(dt_real)
	else:
		_animar_arma(dt)

# caído en grupo: la cámara sigue a un compañero en tercera persona; el ratón la gira
var mirando := false
func _camara_de_caido():
	var a = coop.espectado()
	if a == null:
		if mirando:
			mirando = false
			arma_vista.visible = true
		return
	mirando = true
	arma_vista.visible = false
	var p := clampf(P.pitch, -1.0, 0.35)
	var c := cos(p)
	var k := 3.6
	while k > 0.8 and F.cell_at(a.x + sin(P.yaw) * c * k, a.z + cos(P.yaw) * c * k) == -1:
		k -= 0.3
	cam.position = Gen.sube(Vector3(a.x + sin(P.yaw) * c * k, maxf(0.4, a.y + 1.9 - sin(p) * k), a.z + cos(P.yaw) * c * k))
	cam.rotation = Vector3(p, P.yaw, 0)

func _tick_jugador(dt):
	if P.dashU > 0:
		P.dashCd -= dt
		if P.dashCd <= 0:
			P.dashU -= 1
			P.dashCd = S.dashCd if P.dashU > 0 else 0.0
	for k in ["cd", "inv", "swap", "stDelay", "comboT", "emb", "ab", "ucd", "furia", "sombra", "sombraA", "guard", "altCd"]:
		P[k] = maxf(0, P[k] - dt)
	if P.comboT == 0:
		P.combo = 0
	if P.down:
		if coop.jugadores() > 1:   # en grupo te levanta un compañero (coop._tick_grupo)
			return
		espera_muerte += dt
		if espera_muerte > 2.6:
			_revivir()
		return
	var W = P.w[P.cur]
	var wd = D.WP[W.b]
	var manda: bool = modo == "play"
	var mx = float(Input.is_physical_key_pressed(TECLAS.right)) - float(Input.is_physical_key_pressed(TECLAS.left))
	var mz = float(Input.is_physical_key_pressed(TECLAS.fwd)) - float(Input.is_physical_key_pressed(TECLAS.back))
	var palanca = opciones.mover_palanca()
	mx = clampf(mx + palanca.x, -1, 1)
	mz = clampf(mz - palanca.y, -1, 1)
	if not manda:
		mx = 0.0
		mz = 0.0
	var ml = Vector2(mx, mz).length()
	if ml > 1:
		mx /= ml
		mz /= ml
	var s = sin(P.yaw)
	var c = cos(P.yaw)
	var sp = S.sp * (0.82 if trampas.gas_k > 0.5 else 1.0) * (0.93 if F.biome == 1 and P.y <= 0 else 1.0) * (1.5 if P.sombra > 0 else 1.0) * (0.5 if P.block > 0 else 1.0) * (0.75 if P.atk != null and wd.has("heavy") else 1.0)
	P.dash -= dt
	if P.dash > 0:
		P.vx = P.dx * 17
		P.vz = P.dz * 17
	else:
		var k = 1 - exp(-dt * (5 if P.y > 0 and not P.get("apoyado", false) else 13))
		P.vx = lerpf(P.vx, (-s * mz + c * mx) * sp, k)
		P.vz = lerpf(P.vz, (-c * mz - s * mx) * sp, k)
	var sala = _sala_de(P.x, P.z)
	if P.carga != null:
		P.vx *= 0.9
		P.vz *= 0.9
	var antes = Vector2(P.x, P.z)
	mover(P, P.vx * dt, P.vz * dt, 0.42, sala if activas.has(sala) else -1, true)
	if horda.h != null:
		var viento: Vector2 = Clima.empuje(horda.h)
		if viento != Vector2.ZERO:
			mover(P, viento.x * dt, viento.y * dt, 0.42, -1, true)
	if (P.y <= 0 or P.get("apoyado", false)) and P.dash <= 0:
		andado += antes.distance_to(Vector2(P.x, P.z))
		var mojado: bool = F.biome == 1 and P.y <= 0.2   # Cisternas: suelo anegado
		if andado > (1.6 if mojado else 2.1):
			andado = 0.0
			Snd.paso(F.biome, P.cls, mojado)
			if mojado:
				_salpicar()
	if P.leap != null:
		P.vx = P.leap.x * 6
		P.vz = P.leap.z * 6
	if P.rage > 0 and tiempo > P.rageT:
		P.rage -= 1
		P.rageT = tiempo + 0.6
	var suelo = _apoyo(P.y)   # con la altura de antes de caer: así no se atraviesa lo que hay debajo
	P.vy -= 21 * dt
	P.y += P.vy * dt
	P.apoyado = false
	if suelo > 0.0 and P.y <= suelo and P.vy <= 0:
		if P.leap != null:
			armas.aterrizar()
		if P.vy < -6:
			Snd.sfx("land")
		P.y = suelo
		P.vy = 0.0
		P.apoyado = true
	elif P.y <= 0 and (P.y < -0.3 or _sobre_foso()):
		# se cae conservando el impulso; las paredes del foso lo frenan (_libre)
		if P.y < -2.7:
			_caer_foso()
	elif P.y <= 0:
		if P.dash <= 0 and not F.pit_at(P.x, P.z):
			P.safe = Vector2(P.x, P.z)
		if P.leap != null:
			armas.aterrizar()
		if P.vy < -6:
			Snd.sfx("land")
		P.y = 0.0
		P.vy = 0.0
		P.apoyado = true
	_tick_lava(dt)
	if P.stDelay <= 0 and P.block == 0:
		P.st = minf(S.st, P.st + S.stR * dt)
	P.mp = minf(S.mp, P.mp + S.mpR * dt)
	if manda:
		_entrada_raton(dt, W, wd)
	else:
		P.block = 0.0
	armas.tick(dt)
	if P.atk != null:
		var a = P.atk
		a.t += dt
		if not a.done and a.t >= a.hd:
			a.done = true
			a.fn.call()
		if a.t >= a.dur:
			P.atk = null
	var r = _sala_de(P.x, P.z)
	if r >= 0:
		vistas[r] = true

# pisar lava quema sin parar; al salir sigues en llamas unos segundos
func _tick_lava(dt: float):
	var dentro: bool = not F.lava.is_empty() and P.y <= 0.15 and P.dash <= 0 and P.leap == null and F.lava_at(P.x, P.z)
	if dentro:
		if P.ardiendo <= 0.0:
			Snd.sfx("fire")
			P.lava_t = 0.0
		P.ardiendo = 3.0
	elif P.ardiendo > 0.0:
		var llueve: bool = horda.h != null and horda.h.c == Clima.LLUVIA
		P.ardiendo = maxf(0.0, P.ardiendo - dt * (2.5 if llueve else 1.0))
	if P.ardiendo <= 0.0:
		return
	P.lava_t -= dt
	if P.lava_t <= 0.0:
		P.lava_t = 0.45 if dentro else 0.7
		var antes: float = P.inv
		P.inv = 0.0
		_herir((9.0 if dentro else 4.0) * _dm_mul(_amenaza()), null, true)
		P.inv = antes
	if randf() < dt * 30:
		var d := _adelante()
		efectos.p.fx("flame_02" if randf() < 0.5 else "fire_01", P.x + d.x * 0.9 + randf_range(-0.7, 0.7), P.y + randf_range(0.0, 0.8), P.z + d.z * 0.9 + randf_range(-0.7, 0.7), {"s": 0.5, "s1": 0.1, "life": 0.45, "c": 0xff7020, "vy": 2.0})

func _entrada_raton(dt: float, W, wd):
	var der = (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not ver_panel) or opciones.gatillo(false)
	var pulso = der and not der_antes
	der_antes = der
	var alt = wd.get("alt", "")
	if alt == "cargado" or alt == "garfio":
		P.block = 0.0
		armas.cargando(dt, W, wd, der)
	elif alt == "abanico":
		P.block = 0.0
		if pulso:
			armas.abanico(W, wd)
	elif alt != "":
		P.block = 0.0
		if pulso:
			armas.clic_derecho(W, wd)
	elif wd.t == "melee":
		if der and P.st > 2 and P.atk == null:
			if P.block == 0:
				P.block = 0.001
			P.block += dt
		else:
			P.block = 0.0
	else:
		P.block = 0.0
		if pulso and P.cd <= 0:
			armas.hechizo(W, wd)
	if ((Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not ver_panel) or opciones.gatillo(true)) and P.cd <= 0 and P.block == 0 and P.swap <= 0 and P.carga == null and P.spin <= 0 and P.chg == null and P.leap == null:
		_atacar(W, wd)

# como overPit() del original: hay que estar dentro del todo, y la esquiva y el salto cruzan
func _sobre_foso() -> bool:
	if F.pits.is_empty() or P.dash > 0 or P.leap != null or not F.pit_at(P.x, P.z):
		return false
	for d in [[0.3, 0.0], [-0.3, 0.0], [0.0, 0.3], [0.0, -0.3]]:
		if not F.pit_at(P.x + d[0], P.z + d[1]):
			return false
	return true

func _caer_foso():
	if P.safe != null:
		P.x = P.safe.x
		P.z = P.safe.y
	P.y = 0.0
	P.vy = 0.0
	P.inv = 0.0
	_herir(14 * _dm_mul(_amenaza()), null, true)

func _revivir():
	espera_muerte = 0.0
	vidas -= 1
	P.caidas += 1
	if vidas <= 0:
		huesos_ganados = meta.fin_derrota()
		modo = "fin"
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	for e in enemigos.values():
		e.m.queue_free()
	enemigos.clear()
	for id in activas:
		nivel.cerrar_sala(id, false)
	activas.clear()
	oleadas.clear()
	armas.limpiar()
	for k in ["spinS", "leap", "chg", "mcar", "tor", "roca", "gancho", "carga"]:
		P[k] = null
	P.down = false
	P.hp = S.hp
	P.st = S.st
	P.mp = S.mp
	if horda.h != null:
		horda.h.s = 0
		horda.h.t = 8.0
	_a_la_entrada()
	if not punto.is_empty():
		P.x = punto.x
		P.z = punto.z
		P.yaw = punto.yaw
	msg("Te levantas. Quedan %d vidas" % vidas)

# ---------- ataque y daño
func _dano_arma(w) -> float:
	return D.WP[w.b].dmg * RAR_M[w.r] * (1 + 0.11 * (w.lvl - 1))

func _atacar(W, wd):
	# el disco es uno solo: hasta que no vuelve a la mano no se puede lanzar otro
	if W.b == "disco" and not armas.discos.is_empty():
		return
	var rapido = S.fast * (1.3 if P.furia > 0 else 1.0) * (1 + 0.035 * P.rage) * (1.15 if "prisa" in W.get("a", []) else 1.0)
	var mana = wd.get("mana", 0.0)
	if (P.mp < mana) if mana else (P.st < _st_coste(wd.get("st", 0))):
		P.cd = 0.35
		return
	if mana:
		P.mp -= mana
	else:
		P.st -= _st_coste(wd.get("st", 0))
		P.stDelay = maxf(P.stDelay, 0.45)
	P.an += 1
	var fin = false
	if not wd.has("slow"):
		P.combo += 1
		fin = P.combo >= S.tanda
	P.cd = wd.rate / rapido + (S.pausa if fin else 0.0)
	P.comboT = wd.rate / rapido + 0.7
	if fin:
		P.combo = 0
		P.comboT = 0.0
	var pw = S.last if fin else 1.0
	if P.emb > 0:
		pw *= 1 + S.emb
		P.emb = 0.0
	if wd.t == "melee":
		Snd.sfx("heavy" if wd.has("heavy") else "swing")
		P.atk = {"t": 0.0, "dur": wd.rate / rapido * 0.95, "hd": wd.hd / rapido, "done": false, "alt": P.an % 2, "fn": _golpe.bind(W, wd, pw, fin)}
	elif not armas.especial(W, wd, pw):
		if wd.has("lanzar"):
			var dur: float = 0.6 / rapido
			P.atk = {"t": 0.0, "dur": dur, "hd": dur * 0.44, "done": false, "alt": P.an % 2, "fn": _disparo.bind(W, wd, pw)}
		else:
			P.atk = {"t": 0.0, "dur": minf(0.35, wd.rate * 0.8), "hd": 9.0, "done": true, "alt": P.an % 2, "fn": Callable()}
			_disparo(W, wd, pw)

func _disparo(W, wd, pw: float):
	Snd.sfx("fire" if wd.has("hand") else "shoot")
	var n = int(wd.get("n5", wd.get("fan", 1))) + S.salva
	var base = wd.get("spread", 0.06)
	for i in n:
		var giro = 0.0 if n == 1 else (i - (n - 1) / 2.0) * base
		var dir = _adelante().rotated(Vector3.UP, giro)
		var cura = wd.has("heal")
		_proyectil("yo", Vector3(P.x, P.y + 1.48, P.z) + dir * 0.5, dir * wd.get("sp", 30.0), _dano_arma(W) * pw * (0.75 if n > 1 else 1.0),
			{"pr": wd.get("pr", 0.2), "pierce": int(wd.get("pierce", 0)) + S.pierce, "kn": wd.get("kn", 0.0), "hom": wd.has("hom"), "splash": wd.get("splash", 0.0), "W": W, "cura": cura, "k": W.b,
			"color": D.col(wd.get("col", wd.get("hand", 0xffd9a0)))})

func _golpe(W, wd, pw: float, fin: bool):
	var f = atan2(-sin(P.yaw), -cos(P.yaw))
	var n = 0
	for e in enemigos.values():
		if e.st == SPAWN:
			continue
		var d = Vector2(e.x - P.x, e.z - P.z).length()
		var R = e.r()
		if d - R > wd.rng * S.reach:
			continue
		if d > R + 0.4 and absf(_dif_ang(atan2(e.x - P.x, e.z - P.z), f)) > wd.arc * S.arco:
			continue
		_golpear(e, _dano_arma(W) * pw, W, wd.kn * (1.6 if fin else 1.0), wd.has("heavy") or fin)
		n += 1
	if fin and S.giro > 0:
		efectos.anillo(P.x, P.z, 3.3, Color("ff6a40"), 0.3)
		for e in enemigos.values():
			if e.st != SPAWN and Vector2(e.x - P.x, e.z - P.z).length() < 3.3 + e.r():
				_golpear(e, _dano_arma(W) * S.giro, W, 6, false, true)
	if fin and S.onda > 0:
		armas.disparar(W, {"dmg": _dano_arma(W) * S.onda, "sp": 22.0, "pr": 0.7, "pierce": 6, "kn": 4.0, "life": 0.7})
	if n:
		sacudida = maxf(sacudida, 0.35 if wd.has("heavy") else 0.16)

func _golpear(e: Enemigo, dmg: float, W, kn: float, pesado: bool, sin_efectos := false):
	if not enemigos.has(e.id) or e.st == SPAWN or ia.invulnerable(e):
		return
	var dx = e.x - P.x
	var dz = e.z - P.z
	var l = maxf(0.001, Vector2(dx, dz).length())
	dmg *= S.dmg * randf_range(0.92, 1.08) * (1.35 if P.furia > 0 else 1.0) * (1 + S.rabia * (1 - clampf(P.hp / S.hp, 0, 1))) * (1 + S.caza if e.hp / e.vida < 0.4 else 1.0)
	var wd = D.WP.get(W.b, {}) if W != null else {}
	var estados = W.get("a", []) if W != null else []
	if not sin_efectos:
		if botin.unica("ejecutor") and not e.T.has("boss") and e.hp / e.vida < 0.15:
			dmg = e.vida * 3
		if botin.unica("decimo"):
			P.golpes += 1
	if e.vuln > tiempo:
		dmg *= 1.25
	if P.cls == 3 and P.rage > 0:
		P.hp = minf(S.hp, P.hp + dmg * 0.004 * P.rage)
	if P.cls == 3 and wd.get("c", -1) == 3:
		P.rage = mini(10, P.rage + 1)
		P.rageT = tiempo + 3.5
	var crit = not sin_efectos and (P.sombra > 0 or (botin.unica("decimo") and P.golpes % 10 == 0) or randf() < S.crit + wd.get("crit", 0.0) + (0.12 if "filo" in estados else 0.0))
	if crit:
		dmg *= S.critD
	var bloqueado = false
	if e.T.has("shield") and not pesado and not crit and e.st == MOVE and absf(_dif_ang(e.yaw, atan2(-dx, -dz))) < 1:
		dmg *= 0.25
		bloqueado = true
		kn *= 0.3
	var arde = "fuego" in estados or randf() < S.burn + wd.get("bleed", 0.0)
	var hiela = "hielo" in estados or wd.has("ice") or randf() < S.ice
	var aturde = pesado or randf() < S.stun
	var robo = S.leech + wd.get("leech", 0.0) * S.hambre + (0.04 if "sangre" in estados else 0.0)
	if robo:
		P.hp = minf(S.hp, P.hp + minf(dmg * robo, S.hp * 0.05))
	Snd.sfx("block" if bloqueado else ("crit" if crit else "hit"))
	if not bloqueado and randf() < 0.55:
		Snd.voz(e.T.k, 2, Vector2(e.x - P.x, e.z - P.z).length(), 0.55)
	flotantes.append({"pos": Vector3(e.x + randf_range(-0.25, 0.25), e.m.alto * e.sc * 0.85, e.z), "t": 0.0, "s": str(roundi(dmg)), "c": Color("ffcf5a") if crit else (Color("8a9098") if bloqueado else Color("f2e8d0"))})
	if coop.invitado():   # el daño lo aplica el anfitrión
		coop.red.emitir("h", [e.id, dmg, dx / l * kn, dz / l * kn, (1 if arde else 0) | (2 if hiela else 0) | (4 if aturde else 0)])
		if S.sangrado > 0 and wd.get("t", "") == "melee" and not sin_efectos:
			e.sangre = maxf(dmg * S.sangrado * (2.0 if W.b in ["dagas", "hoz"] else 1.0) / 4, e.sangre if e.sangra > 0 else 0.0)
			e.sangra = 4.0
		e.flash = 0.12
		efectos.p.golpe(e.x - dx / l * 0.4, e.m.alto * e.sc * 0.62, e.z - dz / l * 0.4, 0xfff0d0, bloqueado)
		if not sin_efectos and not wd.is_empty():
			efectos.p.golpe_arma(e.x, e.m.alto * e.sc * 0.6, e.z, wd, atan2(dx, dz))
		return
	var jefe = e.T.has("boss")
	var peso = 0.06 if jefe else (0.4 if e.elite else (0.35 if e.T.k == "verdugo" else 1.0))
	if e.elite == 2:
		dmg *= 0.6
	e.hp -= dmg
	if S.sangrado > 0 and wd.get("t", "") == "melee" and not sin_efectos:
		var dps = dmg * S.sangrado * (2.0 if W.b in ["dagas", "hoz"] else 1.0) / 4
		e.sangre = maxf(dps, e.sangre if e.sangra > 0 else 0.0)
		e.sangra = 4.0
	e.flash = 0.12
	var alto_e: float = e.m.alto * e.sc
	efectos.p.golpe(e.x - dx / l * 0.4, alto_e * 0.62, e.z - dz / l * 0.4, 0xffd08a if bloqueado else 0xfff0d0, bloqueado)
	if not sin_efectos and not wd.is_empty():
		efectos.p.golpe_arma(e.x, alto_e * 0.6, e.z, wd, atan2(dx, dz))
	e.kx += dx / l * kn * peso
	e.kz += dz / l * kn * peso
	if arde:
		e.burn = 3.0
	if hiela:
		e.slow = 0.6 if jefe else 2.4
	if not jefe and e.st != RUSH and ((aturde and not e.elite) or dmg > e.vida * 0.34) and e.st != STAG:
		_estado(e, STAG)
	# los que parpadean, a veces escapan al recibir un golpe
	if e.T.has("blink") and not jefe and e.hp > 0 and e.st != WIND and randf() < 0.3:
		ia._parpadeo(e)
	if e.hp <= 0:
		_matar(e)

# daño sin críticos ni efectos de arma (orbe del vacío, murciélagos)
func _golpe_directo(e: Enemigo, dmg: float, kx: float, kz: float, callado := false):
	if not enemigos.has(e.id) or e.st == SPAWN or ia.invulnerable(e):
		return
	dmg *= S.dmg * randf_range(0.92, 1.08)
	if not callado:
		flotantes.append({"pos": Vector3(e.x + randf_range(-0.25, 0.25), e.m.alto * e.sc * 0.85, e.z), "t": 0.0, "s": str(roundi(dmg)), "c": Color("f2e8d0")})
	if coop.invitado():
		coop.red.emitir("h", [e.id, dmg, kx, kz, 0])
		e.flash = 0.12
		return
	if not e.T.has("boss"):
		e.kx += kx
		e.kz += kz
	e.hp -= dmg
	e.flash = 0.12
	if e.hp <= 0:
		_matar(e)

func _herir(d: float, src, puro := false) -> bool:
	if P.down or P.inv > 0 or (modo != "play" and not coop.en_partida()):
		return false
	if opciones.activa:
		P.hp = S.hp
		return false
	d *= S.red * (0.6 if P.guard > 0 else 1.0) * (0.8 if P.furia > 0 else 1.0)
	if P.prot > 0:
		d *= P.protK
	if P.roca != null:    # canalizando la roca también protege
		d *= 0.65
	if not puro and P.block > 0 and src != null:
		var a = atan2(src.x - P.x, src.z - P.z)
		var f = atan2(-sin(P.yaw), -cos(P.yaw))
		if absf(_dif_ang(a, f)) < 1.2:
			if P.block < 0.22:
				Snd.sfx("parry")
				P.st = minf(S.st, P.st + 20)
				P.hp = minf(S.hp, P.hp + S.parryH)
				_golpear(src, _dano_arma(P.w[P.cur]) * S.parry, P.w[P.cur], 8, true)
				return false
			Snd.sfx("block")
			P.st -= _st_coste((d * 0.8 + 8) * S.blockC)
			P.stDelay = 0.7
			sacudida = 0.2
			if P.st > 0:
				d *= 0.15
			else:
				P.st = 0.0
				d *= 0.6
				P.block = 0.0
	P.hp -= d
	if ultis.inmortal():   # Última sangre
		P.hp = maxf(P.hp, 1.0)
	P.inv = 0.25
	rojo = minf(1, rojo + 0.35 + d / S.hp)
	sacudida = maxf(sacudida, 0.3 + d / S.hp)
	Snd.sfx("hurt")
	if S.thorns > 0 and src != null:
		_golpear(src, S.thorns, null, 3, false, true)
	if P.hp <= 0:
		if botin.unica("vigilia") and P.eco_vigilia != planta:
			P.eco_vigilia = planta
			P.hp = S.hp * 0.5
			P.inv = 2.0
			msg("La segunda vigilia te levanta")
			return true
		if _b("alma") and P.alma != planta:
			P.alma = planta
			P.hp = S.hp * 0.4
			P.inv = 2.0
			msg("La última vela te devuelve")
			return true
		P.hp = 0.0
		P.down = true
		P.atk = null
		espera_muerte = 0.0
		coop.al_derribar()
		Snd.sfx("death")
	return true

# golpe de un compañero (hostHit)
func golpe_remoto(id: int, dmg: float, kx: float, kz: float, fl: int):
	var e = enemigos.get(id)
	if e == null or e.st == SPAWN or ia.invulnerable(e):
		return
	var jefe: bool = e.T.has("boss")
	var peso = 0.06 if jefe else (0.4 if e.elite else (0.35 if e.T.k == "verdugo" else 1.0))
	dmg = clampf(dmg, 0.0, 1e5)
	if e.elite == 2:
		dmg *= 0.6
	e.hp -= dmg
	e.flash = 0.12
	e.kx += clampf(kx, -20, 20) * peso
	e.kz += clampf(kz, -20, 20) * peso
	if fl & 1:
		e.burn = 3.0
	if fl & 2:
		e.slow = 0.6 if jefe else 2.4
	if not jefe and e.st != RUSH and ((fl & 4 and not e.elite) or dmg > e.vida * 0.34) and e.st != STAG:
		_estado(e, STAG)
	if e.T.has("blink") and not jefe and e.hp > 0 and e.st != WIND and randf() < 0.3:
		ia._parpadeo(e)
	if e.hp <= 0:
		_matar(e)

# copia de un enemigo del anfitrión
func _crear_copia(id: int, t: int, x: float, z: float, elite: int, sala: int, lv: int) -> Enemigo:
	var T_ = D.ET[t]
	var e = Enemigo.new()
	e.T = T_
	e.id = id
	e.lv = lv
	e.x = x
	e.z = z
	e.room = sala
	e.elite = elite
	e.sc = T_.get("sc", T_.get("sc0", 1.0)) * (1.28 if elite else 1.0)
	e.m = Modelos.crear(T_.get("md", T_.k))
	e.m.scale = Vector3.ONE * e.sc
	e.m.position = Vector3(x, 0, z)
	add_child(e.m)
	_adornar(e)
	e.ph = randf() * 6
	enemigos[id] = e
	_estado_copia(e, SPAWN)
	if T_.has("boss") and horda.h == null:
		cine.pedir(id)
	return e

func _estado_copia(e: Enemigo, s: int):
	e.st = s
	e.st_t = 0.0
	e.done = false
	var lejos = Vector2(e.x - P.x, e.z - P.z).length()
	if s == WIND:
		Snd.voz(e.T.k, 1, lejos)
	elif s == MOVE and not e.visto:
		e.visto = true
		if randf() < 0.6:
			Snd.voz(e.T.k, 0, lejos, 0.65, e.T.has("boss"))

func _matar(e: Enemigo):
	if not enemigos.has(e.id) or coop.invitado():
		return
	coop.red.emitir("d", [e.id])
	_matar_local(e)

# lo que pasa en cada máquina cuando muere un enemigo
func _matar_local(e: Enemigo):
	enemigos.erase(e.id)
	var lejos = Vector2(e.x - P.x, e.z - P.z).length()
	Snd.sfx("die", lejos)
	Snd.voz(e.T.k, 3, lejos, 0.75, true)
	efectos.p.muerte(e.x, e.z, e.m.alto * e.sc, e.T.has("boss"), e.T.has("bony"))
	var tw = e.m.create_tween()
	tw.tween_property(e.m, "rotation:x", -PI / 2, 0.45)
	tw.tween_interval(1.5)
	tw.tween_property(e.m, "position:y", Gen.alto(e.x, e.z) - 2.0, 0.6)
	tw.tween_callback(e.m.queue_free)
	if e.T.has("boss"):
		cine.jefe_cae(e)
		meta.dar("j_" + e.T.k)
		if not coop.invitado() and vidas < 3 + meta.up("cirio") and randf() < 0.08 + 0.02 * _b("suerte"):
			vidas += 1
			msg("Milagro: el jefe deja un cirio encendido. Una vida más")
			Snd.sfx("altar")
	P.kills += 1
	P.matados += 1
	if botin.unica("matador"):
		_recalc()
	if S.estalla > 0 and randf() < S.estalla and Vector2(e.x - P.x, e.z - P.z).length() < 14:
		var ex = e.x
		var ez = e.z
		var dm = e.vida * 0.35
		efectos.anillo(ex, ez, 3.0, Color("8aff6a"), 0.4)
		armas.luego(0.15, func():
			for o in enemigos.values():
				if Vector2(o.x - ex, o.z - ez).length() < 3.0 + o.r():
					_golpe_directo(o, dm, 0, 0))
	P.mp = minf(S.mp, P.mp + S.cosecha)
	P.st = minf(S.st, P.st + S.voto)
	if S.festin and not P.down:
		P.hp = minf(S.hp, P.hp + S.festin)
	var xp = e.T.xp * (1 + 0.14 * (planta - 1)) * (3 if e.elite else 1) * (0.8 if e.T.has("boss") else 0.45)
	if e.T.has("huye"):
		var botin_ := roundi((220 + 35 * planta) * D.DIFS[dif].r * S.ash)
		var exp_: float = (75 + 48 * P.lv + 4 * P.lv * P.lv) * 1.1
		P.ash += botin_
		_exp(exp_)
		_orbe(e.x, e.z)
		efectos.chispas(Vector3(e.x, 1.2, e.z), 60, Color("ffd24a"), 5.0, 0.12, 1.2)
		Snd.sfx("coins")
		msg("¡Ladrón cazado! +%d de ceniza" % botin_)
		xp = 0.0
	elif horda.h != null:
		horda.alma(xp * 2, e.x, e.z)
	else:
		_exp(xp)
	P.ash += roundi((80.0 if e.T.has("boss") else e.T.xp * 0.18) * (1 + 0.1 * (planta - 1)) * D.DIFS[dif].r * S.ash * (3 if e.elite else 1))
	if randf() < 0.075 * (4 if e.elite else 1) or e.T.has("boss"):
		_orbe(e.x, e.z)
	if e.T.has("boss"):
		msg(e.T.n + " ha caído")
		for o in enemigos.values():
			if o.room == e.room:
				_matar(o)
		oleadas[e.room] = []
	if e.elite == 3 and not e.T.has("boss") and not coop.invitado():
		_zona(e.x, e.z, 3.2, 0.6, _dano_enemigo(e), null)

func _exp(x: float):
	P.xp += x * (1 + 0.05 * meta.up("libro"))
	while P.xp >= 75 + 48 * P.lv + 4 * P.lv * P.lv:
		P.xp -= 75 + 48 * P.lv + 4 * P.lv * P.lv
		P.lv += 1
		P.lvQ += 1
		P.hp = minf(S.hp, P.hp + S.hp * 0.2)

func mostrar_cartas(titulo: String, sub: String, ops: Array, cerrable := false, extra := {}):
	if cine.activo():
		cine.fin()
	cartas_extra = extra
	cartas = ops
	cartas_titulo = titulo
	cartas_sub = sub
	cartas_cerrable = cerrable
	modo = "cartas"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func cerrar_cartas():
	cartas = []
	modo = cartas_volver
	cartas_volver = "play"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if modo == "play" else Input.MOUSE_MODE_VISIBLE
	if not botin.cola.is_empty():
		botin.cola.pop_front().call()
	elif modo == "play":
		meta.guardar()

# cofres y dones: se apartan para mirar el equipo y vuelven con V
func ocultar_cartas():
	cartas_ocultas = {"ops": cartas, "t": cartas_titulo, "s": cartas_sub, "x": cartas_extra, "v": cartas_volver}
	cartas = []
	modo = "play"
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Snd.sfx("flip")

func ver_cartas():
	var c = cartas_ocultas
	cartas_ocultas = {}
	cartas_volver = c.v
	mostrar_cartas(c.t, c.s, c.ops, false, c.x)
	Snd.sfx("flip")

# Esc o Usar con las cartas abiertas: se cierran o se ocultan
func alternar_panel():
	ver_panel = not ver_panel
	ver_mapa = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if ver_panel else Input.MOUSE_MODE_CAPTURED
	Snd.sfx("flip")

func cerrar_panel():
	if ver_panel:
		alternar_panel()

func salir_cartas():
	if cartas_cerrable:
		Snd.sfx("flip")
		cerrar_cartas()
	elif cartas_extra.get("tipo", "") != "fin":
		ocultar_cartas()

func _elegir(i: int):
	if i >= cartas.size():
		return
	if cartas[i].x:
		Snd.sfx("no")
		return
	cartas[i].f.call()

# ---------- habilidades de clase (tecla R)
func _alrededor(rad: float, fn: Callable) -> int:
	var n = 0
	for e in enemigos.values():
		if e.st != SPAWN and Vector2(e.x - P.x, e.z - P.z).length() < rad + e.r():
			fn.call(e)
			n += 1
	return n

func _habilidad():
	if not ultis.acto.is_empty():   # con el arcabuz fuera, R también dispara
		ultis.pulsar()
		return
	if P.ab > 0:
		return
	var nivel_arma = 1 + 0.11 * (maxi(P.w[0].lvl, P.w[1].lvl) - 1)
	var pw = S.ab * nivel_arma
	P.ab = S.abCd
	if botin.unica("eco"):
		P.st = S.st
		P.mp = S.mp
	sacudida = 0.5
	Snd.sfx(["holy", "dark", "boom", "rage", "dark"][int(P.cls)])
	match int(P.cls):
		0:
			_alrededor(6.5, func(e): _golpear(e, 46 * pw, null, 12, true))
			P.hp = minf(S.hp, P.hp + S.hp * 0.1)
			P.guard = 5.0
			efectos.efk("santo", Vector3(P.x, 0.05, P.z), 1.4)
		1:
			msg("Los enemigos te pierden de vista")
			P.sombra = 4.0 + S.abN
			P.sombraA = SOMBRA_ANIM
			efectos.efk("oscuro", Vector3(P.x, 0.05, P.z), 1.2)
			P.dashU = 0
			P.inv = maxf(P.inv, 0.6)
		2:
			var p = Vector3(P.x, 1.6, P.z)
			var d = _adelante()
			var t = 16.0
			if d.y < -0.05:
				t = minf(t, 1.6 / -d.y)
			var q = p + d * t
			_zona(q.x, q.z, 4.0, 0.7, 78 * pw, "jugador")
		3:
			P.furia = 7 + 1.5 * S.abN
			_alrededor(7, func(e): _golpear(e, 12 * pw, null, 9, true))
		4:
			var n = _alrededor(7.5, func(e): _golpear(e, 40 * pw, null, 2, true))
			efectos.efk("oscuro", Vector3(P.x, 0.05, P.z), 1.6)
			P.hp = minf(S.hp, P.hp + S.hp * minf(0.36, 0.06 * n))

# ---------- avisos en el suelo
func _zona(x: float, z: float, r: float, espera: float, dmg: float, de):
	var disco = CylinderMesh.new()
	disco.top_radius = r
	disco.bottom_radius = r
	disco.height = 0.02
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 0.5, 0.1, 0.3) if de is String else Color(1, 0.12, 0.05, 0.3)
	var mi = MeshInstance3D.new()
	mi.mesh = disco
	mi.material_override = mat
	mi.position = Gen.sube(Vector3(x, 0.03, z))
	add_child(mi)
	if not de is String and espera > 0:
		efectos.p.aviso(x, z, r, espera)
	if coop.red.anfitrion and not de is String:
		coop.red.emitir("z", [x, z, r, espera, dmg, -1 if de == null else de.id])
	zonas.append({"x": x, "z": z, "r": r, "at": tiempo + espera, "dmg": dmg, "de": de, "m": mi})

func _tick_zonas():
	for i in range(zonas.size() - 1, -1, -1):
		var a = zonas[i]
		if a.de is Enemigo and not enemigos.has(a.de.id):
			a.m.queue_free()
			zonas.remove_at(i)
			continue
		if tiempo < a.at:
			continue
		if a.de is String:
			for e in enemigos.values():
				if Vector2(e.x - a.x, e.z - a.z).length() < a.r + e.r():
					_golpear(e, a.dmg, null, 6, true)
		elif Vector2(P.x - a.x, P.z - a.z).length() < a.r + 0.25 and P.y < 1.4:
			_herir(a.dmg, a.de)
		Snd.sfx("boom", Vector2(P.x - a.x, P.z - a.z).length())
		if a.de is String:
			efectos.p.aro(a.x, a.z, a.r, 0xffa040)
			efectos.efk("meteoro", Vector3(a.x, 0.05, a.z), 1.3)
		else:
			efectos.p.impacto_area(a.x, a.z, a.r)
		# mazazos de jefes y élites: además sueltan una onda que se salta (slamAt)
		if a.de is Enemigo:
			var anillo: float = 0.0
			if a.de.T.ai in ["boss", "slam"] and a.de.T.has("boss"):
				anillo = 15.0
			elif a.de.elite and a.de.T.ai in ["slam", "pounce"]:
				anillo = 8.0
			if anillo > 0:
				ondas.append({"x": a.x, "z": a.z, "r": 0.4, "max": anillo, "v": 10.0, "dmg": a.dmg * 0.6, "dado": false, "de": null})
				efectos.anillo(a.x, a.z, anillo, Color("ff6a30"), (anillo - 0.4) / 10.0)
		a.m.queue_free()
		zonas.remove_at(i)

# ---------- proyectiles
func _proyectil(own: String, pos: Vector3, vel: Vector3, dmg: float, extra := {}):
	var rel := pos
	pos = Gen.sube(rel)
	if own == "foe" and not Gen.colinas.is_empty():
		# los enemigos apuntan corrigiendo el desnivel que hay hasta ti
		var plano := Vector2(vel.x, vel.z).length()
		var lejos := Vector2(P.x - pos.x, P.z - pos.z).length()
		if plano > 0.1 and lejos > 0.5:
			vel.y += (Gen.alto(P.x, P.z) - Gen.alto(pos.x, pos.z)) * plano / lejos
	var bola = SphereMesh.new()
	bola.radius = maxf(0.08, extra.get("pr", 0.2) * 0.7)
	bola.height = bola.radius * 2
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = extra.get("color", Color(0.8, 0.5, 1.0))
	bola.material = mat
	var mi: Node3D = Lanzables.crear(extra.get("k", ""), extra.get("color", Color.WHITE)) if own != "foe" or extra.get("k", "") in ["flecha", "dardo"] else null
	var objeto: bool = mi != null
	if not objeto:
		var esfera = MeshInstance3D.new()
		esfera.mesh = bola
		mi = esfera
	mi.position = pos
	if objeto:
		Lanzables.orientar(mi, vel)
	add_child(mi)
	var p = {"objeto": objeto, "own": own, "pos": pos, "vel": vel, "dmg": dmg, "m": mi, "life": 6.0 if own == "foe" else 2.2, "hit": {}}
	p.merge(extra, true)
	proys.append(p)
	if own == "yo":
		p.pos = rel
		efectos.p.hechizo_lanzar(p)
		p.pos = pos
		if coop.activo():
			coop.red.emitir("pj", [rel.x, rel.y, rel.z, vel.x, vel.y, vel.z, extra.get("k", ""), extra.get("color", Color.WHITE).to_html(), extra.get("pr", 0.2)])
	elif own == "foe" and coop.red.anfitrion and extra.get("de") != null:
		coop.red.emitir("fp", [rel.x, rel.y, rel.z, vel.x, vel.y, vel.z, dmg, extra.get("k", "orbe"), extra.de.id, extra.get("color", Color.WHITE).to_html()])

func _tick_proys(dt):
	for i in range(proys.size() - 1, -1, -1):
		var p = proys[i]
		p.life -= dt
		if p.get("hom", false):
			var obj = null
			var bd = 12.0
			for e in enemigos.values():
				var d = Vector2(e.x - p.pos.x, e.z - p.pos.z).length()
				if d < bd and e.st != SPAWN and not p.hit.has(e.id):
					bd = d
					obj = e
			if obj:
				var v = p.vel.length()
				var hacia = (Gen.sube(Vector3(obj.x, obj.m.alto * obj.sc * 0.6, obj.z)) - p.pos).normalized() * v
				p.vel = p.vel.lerp(hacia, 1 - exp(-dt * 6)).normalized() * v
		var pasos = maxi(1, int(ceil(p.vel.length() * dt / 0.5)))
		var muerto = p.life <= 0
		if p.own == "yo":
			var alt := Gen.alto(p.pos.x, p.pos.z)
			p.pos.y -= alt
			efectos.p.hechizo_estela(p, dt)
			p.pos.y += alt
		for q in pasos:
			if muerto:
				break
			p.pos += p.vel * dt / pasos
			var c = F.cell_at(p.pos.x, p.pos.z)
			var ry: float = p.pos.y - Gen.alto(p.pos.x, p.pos.z)
			if c == -1 or ry < 0.03 or p.pos.y > 14:
				muerto = true
				break
			if c >= 0 and c < 1000:
				for o in F.rooms[c].cols:
					if Vector2(p.pos.x - o.x, p.pos.z - o.z).length() < o.r * 0.85 and ry < (99.0 if o.t in ["col", "casa"] else 1.2):
						muerto = true
			if p.own == "yo":
				if p.get("cura", false):
					for id in coop.aliados:
						var a = coop.aliados[id]
						if not muerto and not a.caido and not p.hit.has(id) and Vector2(p.pos.x - a.x, p.pos.z - a.z).length() < 0.8 and absf(ry - a.y - 1.0) < 1.3:
							p.hit[id] = true
							var frac: float = minf(0.25, 0.06 * S.heal * (1 + 0.1 * (p.W.lvl - 1)) * sqrt(RAR_M[p.W.r]))
							coop.red.emitir("hl", [id, frac])
							efectos.p.cura(a.x, a.y, a.z)
							flotantes.append({"pos": Vector3(a.x, 2.0, a.z), "t": 0.0, "s": "+%d%%" % roundi(frac * 100), "c": Color("6dff8a")})
				for e in enemigos.values():
					if not muerto and e.st != SPAWN and not p.hit.has(e.id) and Vector2(p.pos.x - e.x, p.pos.z - e.z).length() < e.r() + p.pr and ry < e.m.alto * e.sc + 0.3:
						p.hit[e.id] = true
						if p.get("k", "") == "jabalinas":
							e.jav = mini(12, e.jav + 1)
						if not p.get("cura", false):
							_golpear(e, p.dmg, p.W, p.kn, p.get("pesado", false))
						if p.pierce > 0:
							p.pierce -= 1
						elif not _rebotar(p, e):
							muerto = true
			elif p.own == "foe" and Vector2(p.pos.x - P.x, p.pos.z - P.z).length() < 0.55 and ry > P.y - 0.2 and ry < P.y + 2:
				var de = p.get("de")
				_herir(p.dmg, de if de != null and enemigos.has(de.id) else null, p.has("trampa"))
				muerto = true
		if muerto:
			p.pos.y -= Gen.alto(p.pos.x, p.pos.z)   # para los efectos del impacto
			if p.get("splash", 0.0) > 0:
				for e in enemigos.values():
					if not p.hit.has(e.id) and Vector2(p.pos.x - e.x, p.pos.z - e.z).length() < p.splash + e.r():
						_golpear(e, p.dmg * 0.6, p.W, p.kn, false)
				Snd.sfx("boom", Vector2(p.pos.x - P.x, p.pos.z - P.z).length())
			if p.own == "yo" and p.get("k", "") != "calaveras":   # las calaveras chocan sin efectos
				efectos.p.hechizo_impacto(p)
				var k: String = p.get("k", "")
				if Efk.IMPACTO.has(k):
					# los de suelo nacen en el suelo, a la altura del impacto en planta
					efectos.efk(Efk.IMPACTO[k], Vector3(p.pos.x, p.pos.y if k == "fuego" else 0.05, p.pos.z))
				efectos.p.estallido(p.pos.x, p.pos.y, p.pos.z, p.get("color", Color.WHITE), p.get("splash", 0.0) > 0)
				armas.fin_proyectil(p)
			p.m.queue_free()
			proys.remove_at(i)
		else:
			p.m.position = p.pos
			if p.get("objeto", false):
				if p.k in Lanzables.GIRAN:
					p.m.rotate_object_local(Vector3.RIGHT, dt * 22)
				else:
					Lanzables.orientar(p.m, p.vel)

# rebote: el proyectil busca al enemigo más cercano que aún no ha tocado
func _rebotar(p: Dictionary, e) -> bool:
	if p.get("cura", false) or p.get("splash", 0.0) > 0:
		return false
	if not p.has("bote"):
		p.bote = S.rebote
	if p.bote <= 0:
		return false
	var obj = null
	var bd = 9.0
	for o in enemigos.values():
		var d = Vector2(o.x - e.x, o.z - e.z).length()
		if o.st != SPAWN and not p.hit.has(o.id) and d < bd:
			bd = d
			obj = o
	if obj == null:
		return false
	p.vel = (Vector3(obj.x, obj.m.alto * obj.sc * 0.6, obj.z) - p.pos).normalized() * maxf(10, p.vel.length())
	p.bote -= 1
	p.dmg *= 0.75
	p.life = maxf(p.life, 1.2)
	p.hom = false
	return true

# ---------- final y menús de progreso
func _victoria():
	meta.victoria()
	var ops = [
		botin._op("Seguir descendiendo", "El pozo sigue abierto", cerrar_cartas, Color("f0b04a")),
		botin._op("Terminar la vigilia", "Volver al título", func():
			coop.salir()
			cartas_volver = "menu"
			huesos_ganados = meta.fin_derrota()
			cerrar_cartas(), Color("e8dcc0"))]
	mostrar_cartas("El Rey duerme", "\n".join(["El Rey cae de rodillas y, por primera vez en mil años, cierra los ojos.", "Arriba, en la abadía, las campanas dejan de tocar solas.", "Pero el pozo sigue abierto. Siempre hay algo más abajo."]), ops, false, {"tipo": "fin"})

func fin_horda():
	meta.victoria()
	huesos_ganados = meta.fin_derrota()
	modo = "fin"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# orbes rojos de vida que sueltan los muertos
func _orbe(x: float, z: float):
	var m = MeshInstance3D.new()
	var s = SphereMesh.new()
	s.radius = 0.13
	s.height = 0.26
	s.radial_segments = 6
	s.rings = 3
	m.mesh = s
	m.material_override = Efectos.mat(Color("ff3020"), 1.0)
	m.position = Gen.sube(Vector3(x, 0.7, z))
	add_child(m)
	orbes.append({"x": x, "z": z, "m": m, "t": 0.0})

func _tick_orbes(dt: float):
	for i in range(orbes.size() - 1, -1, -1):
		var o = orbes[i]
		o.t += dt
		var d = Vector2(P.x - o.x, P.z - o.z).length()
		if d < 4 and not P.down and P.hp < S.hp and d > 0.01:
			o.x += (P.x - o.x) / d * dt * 7
			o.z += (P.z - o.z) / d * dt * 7
		o.m.position = Gen.sube(Vector3(o.x, 0.7 + sin(o.t * 3) * 0.12, o.z))
		if d < 0.9 and not P.down and P.hp < S.hp:
			P.hp = minf(S.hp, P.hp + S.hp * 0.12)
			Snd.sfx("heal")
			o.m.queue_free()
			orbes.remove_at(i)

func menu_reliquias():
	var ops = D.META.keys().map(func(k):
		var M = D.META[k]
		var nivel_ = meta.up(k)
		var lleno = nivel_ >= int(M[2])
		return botin._op("%s  %d/%d" % [M[0], nivel_, int(M[2])], "%s · %s" % ["Completa" if lleno else "%d huesos" % meta.precio(k), M[1]], func():
			if meta.comprar(k):
				Snd.sfx("altar")
			menu_reliquias(), Color("d8b8ff"), lleno or meta.d.bones < meta.precio(k)))
	cartas_volver = "menu"
	mostrar_cartas("Reliquias", "", ops, true, {"tipo": "reliquias"})

func menu_logros():
	var ops = meta.LOGROS.map(func(l):
		var si = meta.d.logros.has(l[0])
		return botin._op(l[2], "%s (%s)" % [l[3], "conseguido" if si else "+%d huesos" % l[4]], menu_logros, Color("ffd27a") if si else Color("8a7e68")))
	cartas_volver = "menu"
	hud.desliz = 0
	mostrar_cartas("Logros", "", ops, true, {"tipo": "logros"})

# ---------- salas y oleadas
func _nivel_planta(f: int) -> int:
	return 1 + roundi((f - 1) * 1.7)

func _amenaza() -> int:
	var lv: float = P.lv
	if coop.activo():
		var otros: Array = coop.red.pares.values().filter(func(q): return q.has("p"))
		for q in otros:
			lv += int(q.lv)
		lv /= otros.size() + 1
	return int(D.DIFS[dif].lv) + maxi(_nivel_planta(planta), ceili(lv) + 1)

func _hp_mul(l: int) -> float:
	return (1 + 0.12 * (l - 1) + 0.0065 * (l - 1) * (l - 1)) * pow(1.04, maxi(0, l - 20))

func _dm_mul(l: int) -> float:
	return (1 + 0.08 * (l - 1)) * pow(1.035, maxi(0, l - 20))

# Cuánto aprietan los enemigos en esta planta. Se calcula al entrar en ella, a partir de los jugadores
# (cuántos, su arma, dones, equipo y vida; el nivel ya cuenta en _amenaza) y la dificultad multiplica.
var escala := {"vida": 1.0, "dano": 1.0, "cantidad": 1.0}
const HORDA_SALA := 3.0   # multiplica los enemigos de cada sala
const DANO_EXTRA := 1.15

func _n_jugadores() -> int:
	return coop.jugadores()

func _medir_escala():
	var n := _n_jugadores()
	# poder medio del grupo: el mejor arma de cada uno, sus dones y sus piezas
	var suma := _poder(P.w, P.boons, P.eq)
	if n > 1:
		for q in coop.red.pares.values():
			if q.has("p"):
				suma += _poder(q.wp, q.bo, q.eq)
	var ofensa := suma / n / (1 + 0.13 * (planta - 1))
	var aguante: float = S.hp / (D.CLS[P.cls].hp * (1 + 0.08 * (planta - 1)))
	var dif_k: float = D.DIFS[dif].dm
	var vida := (1 + 0.05 * (planta - 1)) * clampf(pow(ofensa, 0.6), 0.95, 1.9) * (1 + 0.7 * (n - 1))
	var dano := (1 + 0.02 * (planta - 1)) * clampf(sqrt(aguante), 0.95, 1.5) * (1 + 0.15 * (n - 1))
	# la dificultad elegida multiplica lo que se crece sobre la base
	escala = {"vida": 1 + (vida - 1) * dif_k, "dano": 1 + (dano - 1) * dif_k, "cantidad": 1 + 0.65 * (n - 1)}

func _poder(armas_: Array, dones_: Dictionary, piezas_: Array) -> float:
	var arma := 1.0
	for w in armas_:
		arma = maxf(arma, RAR_M[int(w.r)] * (1 + 0.11 * (int(w.lvl) - 1)))
	var dones := 0
	for v in dones_.values():
		dones += clampi(int(v), 0, 9)
	var piezas: int = piezas_.filter(func(q): return q != null).size()
	return arma * (1 + 0.035 * mini(dones, 40)) * (1 + 0.03 * piezas)

func _dano_enemigo(e: Enemigo) -> float:
	return e.T.dmg * _dm_mul(e.lv) * (1.3 if e.elite else 1.0) * D.DIFS[dif].dm * escala.dano * DANO_EXTRA * pow(1.06, maxi(0, planta - 9))

func _crear(t: int, x: float, z: float, elite: int, sala: int) -> Enemigo:
	var T_ = D.ET[t]
	var e = Enemigo.new()
	e.T = T_
	e.id = sig_id
	sig_id += 1
	e.lv = _amenaza() + (1 if T_.has("boss") or elite else 0)
	e.x = x
	e.z = z
	e.room = sala
	e.elite = elite
	e.sc = T_.get("sc", T_.get("sc0", 1.0)) * (1.28 if elite else 1.0)
	e.m = Modelos.crear(T_.get("md", T_.k))
	e.m.scale = Vector3.ONE * e.sc
	e.m.position = Vector3(x, 0, z)
	add_child(e.m)
	_adornar(e)
	e.cd = 0.5 + randf()
	e.ph = randf() * 6
	e.vida = T_.hp * _hp_mul(e.lv) * (2.7 if elite else 1.0) * (0.85 if T_.has("boss") else 1.0) * escala.vida * pow(1.1, maxi(0, planta - 9))
	e.hp = e.vida
	e.yaw = atan2(P.x - x, P.z - z)
	enemigos[e.id] = e
	_estado(e, SPAWN)
	if T_.has("boss") and horda.h == null:
		cine.pedir(e.id)
	return e

# el ladrón brilla en dorado para que no se pierda
func _adornar(e: Enemigo):
	if not e.T.has("huye"):
		return
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.2)
	l.light_energy = 3.0
	l.omni_range = 6.0
	l.position.y = 2.2
	e.m.add_child(l)
	var p := Ambiente.particulas(40, Vector3(0.4, 0.9, 0.4), Color(1.0, 0.82, 0.25, 0.95), Vector3(0, 0.6, 0), 0.09, 1.0)
	p.position.y = 1.0
	p.local_coords = false
	e.m.add_child(p)

func _oleadas_de(r: Dictionary) -> Array:
	var f = planta
	if r.kind == "boss":
		var k = D.J.BOSSK[(f / 3 - 1) % 4]
		for i in D.ET.size():
			if D.ET[i].k == k:
				return [[[i, 0]]]
	var b = (6.4 + f * 1.05 + (2.5 if r.kind == "exit" else 0.0)) * (1.5 if F.mut != null and F.mut.id == "horda" else 1.0) * D.DIFS[dif].b * escala.cantidad * HORDA_SALA
	b = minf(b, 150)
	var av = range(D.ET.size()).filter(func(i): return not D.ET[i].has("boss") and D.ET[i].get("min", 99) <= f)
	var todos = []
	var cnt = {"far": 0, "sup": 0, "bomb": 0}
	var lejos = func(t): return t.ai in ["ranged", "support", "heal"]
	var ne = 0
	if r.kind == "elite":
		ne = 1 + (1 if f > 5 else 0)
	elif r.kind == "exit" and f > 1:
		ne = 1
	elif f > 6 and randf() < 0.3:
		ne = 1
	var fuertes = av.filter(func(i): return D.ET[i].cost >= 1.5 and D.ET[i].ai != "bomb")
	for i in ne:
		if fuertes.is_empty():
			break
		var q = fuertes.pick_random()
		todos.append([q, 1 + randi() % 4])
		b -= D.ET[q].cost * 1.6
	var mezcla = av.duplicate()
	mezcla.shuffle()
	mezcla = mezcla.slice(0, 4)
	if not mezcla.any(func(i): return not lejos.call(D.ET[i]) and D.ET[i].cost <= 1):
		mezcla.append(av[0])
	while b > 0.6 and todos.size() < 100:
		var o = mezcla.filter(func(i):
			var t = D.ET[i]
			return t.cost <= b + 0.3 and not (lejos.call(t) and cnt.far >= 2 + f / 3.0) and not (t.ai in ["support", "heal"] and cnt.sup > 0) and not (t.ai == "bomb" and cnt.bomb >= 2 + f / 4.0))
		if o.is_empty():
			break
		var q = o.pick_random()
		var t = D.ET[q]
		todos.append([q, 0])
		b -= t.cost
		if lejos.call(t):
			cnt.far += 1
		if t.ai in ["support", "heal"]:
			cnt.sup = 1
		if t.ai == "bomb":
			cnt.bomb += 1
	var w = []
	var size = clampi(11 + f, 12, 26)   # cuántos salen a la vez
	while not todos.is_empty():
		w.append(todos.slice(0, size))
		todos = todos.slice(size)
	if w.size() > 1 and w[-1].size() < 2:
		var ult = w.pop_back()
		w[-1].append_array(ult)
	return w

func _lugar(r: Dictionary) -> Vector2:
	for i in 60:
		var x = lerpf(r.x0 * T + 1.3, (r.x1 + 1) * T - 1.3, randf())
		var z = lerpf(r.y0 * T + 1.3, (r.y1 + 1) * T - 1.3, randf())
		if F.pit_at(x + 0.8, z + 0.8) or F.pit_at(x - 0.8, z - 0.8) or F.pit_at(x + 0.8, z - 0.8) or F.pit_at(x - 0.8, z + 0.8):
			continue
		if _sala_de(x, z) != r.id or _sala_de(x + 0.9, z + 0.9) != r.id or _sala_de(x - 0.9, z - 0.9) != r.id:
			continue
		if r.cols.any(func(c): return Vector2(c.x - x, c.z - z).length() < c.r + 0.9):
			continue
		if i < 45 and Vector2(P.x - x, P.z - z).length() < 5:
			continue
		return Vector2(x, z)
	return Vector2(r.x, r.z + 2.4)

func _sacar_oleada(id: int) -> bool:
	var w = oleadas.get(id, [])
	if w.is_empty():
		return false
	var r = F.rooms[id]
	for par in w.pop_front():
		var p = Vector2(r.x, r.z) if D.ET[par[0]].has("boss") else _lugar(r)
		_crear(par[0], p.x, p.y, par[1], id)
	return true

func _tick_salas(_dt):
	var aqui = _sala_de(P.x, P.z)
	if aqui >= 0 and punto.is_empty() and F.rooms[aqui].kind == "estatua":
		punto = {"x": P.x, "z": P.z, "yaw": P.yaw}
		msg("Punto de reaparición guardado")
	var grupo: bool = coop.jugadores() > 1
	if P.down and not grupo:
		return
	if coop.invitado():   # las salas las abre y cierra el anfitrión
		_tick_pinchos()
		return
	var id = _sala_de(P.x, P.z)
	var dentro: bool = _dentro(P.x, P.z, id, 1.6) if id >= 0 else false
	if grupo:
		var vivos: Array = coop.objetivos().filter(func(o): return not o.down)
		id = -1 if vivos.is_empty() else _sala_de(vivos[0].x, vivos[0].z)
		dentro = id >= 0 and coop.todos_dentro(id)
	if id >= 0 and not activas.has(id) and not limpias.has(id) and F.rooms[id].kind in ["combat", "elite", "exit", "boss"] and dentro:
		if grupo:
			_medir_escala()
		activas[id] = true
		oleadas[id] = _oleadas_de(F.rooms[id])
		_sacar_oleada(id)
		nivel.cerrar_sala(id, true)
		Snd.sfx("gate")
	for s in activas.keys():
		if enemigos.values().any(func(e): return e.room == s):
			continue
		if not _sacar_oleada(s):
			activas.erase(s)
			limpias[s] = true
			nivel.cerrar_sala(s, false)
			Snd.sfx("gate")
			botin.cofre_premio(s)
			if s == F.exit and planta == meta.PLANTA_FINAL:
				fin_espera = 4.0
			if s == F.exit:
				_abrir_pozo(F.rooms[s])
			else:
				msg("Sala purgada")
	_tick_pinchos()

func _tick_pinchos():
	for par in nivel.pinchos:
		var q = par[0]
		var t = fmod(tiempo + q.ph, 4.0)
		var k = 0.12 if t < 0.6 else ((t - 0.6) / 0.15 if t < 0.75 else (1.0 if t < 1.7 else (1 - (t - 1.7) / 0.4 if t < 2.1 else 0.0)))
		par[1].position.y = -1.0 + k
		if k > 0.7 and P.y < 0.4 and P.y > -0.5 and absf(P.x - q.x) < 1.4 and absf(P.z - q.z) < 1.4:
			if _herir(14 * _dm_mul(_amenaza()), null, true):
				P.inv = 0.9

func _abrir_pozo(r: Dictionary):
	msg("El pozo se abre")
	Snd.sfx("portal")
	pozo = Node3D.new()
	pozo.position = Vector3(r.x, 0.2, r.z)
	add_child(pozo)
	nivel.abrir_pozo()

# ---------- IA (ai() y onSt() de game.js)
func _estado(e: Enemigo, s: int):
	e.st = s
	e.st_t = 0.0
	e.done = false
	ia.al_cambiar(e, s)
	var lejos = Vector2(e.x - P.x, e.z - P.z).length()
	if s == WIND:
		Snd.voz(e.T.k, 1, lejos)
	elif s == MOVE and not e.visto:
		e.visto = true
		if randf() < 0.6:
			Snd.voz(e.T.k, 0, lejos, 0.65, e.T.has("boss"))
	if s != WIND:
		if s == REC and e.T.ai == "pounce":
			_zona(e.x, e.z, e.T.rad, 0.0, _dano_enemigo(e), e)
		return
	if e.T.ai == "bomb":
		_zona(e.x, e.z, e.T.rad, e.T.wind, _dano_enemigo(e), e)
	elif e.T.ai in ["slam", "boss"]:
		var o = e.T.off * e.sc / e.T.get("sc", 1.0)
		_zona(e.x + sin(e.yaw) * o, e.z + cos(e.yaw) * o, e.T.rad * (1.2 if e.elite else 1.0), e.T.wind, _dano_enemigo(e), e)

# ondas de choque de los jefes: avanzan por el suelo y se saltan
func _tick_ondas(dt: float):
	for i in range(ondas.size() - 1, -1, -1):
		var o = ondas[i]
		o.r += o.v * dt
		var d = Vector2(P.x - o.x, P.z - o.z).length()
		if not o.dado and absf(d - o.r) < 0.55 and P.y < 0.4:
			o.dado = true
			_herir(o.dmg, null, true)
		if o.r > o.max:
			ondas.remove_at(i)

func _tick_modelos(_dt):
	for e in enemigos.values():
		if e.st == MOVE and randf() < _dt * 0.05:
			Snd.voz(e.T.k, 4, Vector2(e.x - P.x, e.z - P.z).length(), 0.45)
		var m: Modelo = e.m
		m.position = Gen.sube(Vector3(e.x, m.K.get("fly", 0.0) * e.sc + (sin(tiempo * 2 + e.ph) * 0.1 if m.K.has("fly") else 0.0), e.z))
		m.rotation.y = e.yaw
		match e.st:
			SPAWN:
				m.position.y -= maxf(0, 1 - e.st_t / 0.9) * m.alto * e.sc
				m.animar("idle", tiempo + e.ph, true)
			MOVE:
				m.animar("run" if e.T.sp > 3.5 else "walk", tiempo + e.ph, true, 0.5)
			WIND:
				var atk = m.K.get("atk", "atk")
				m.animar(atk, m.duracion(atk) * m.K.get("hit", 0.5) * minf(1, e.st_t / maxf(0.01, e.T.wind)), false, 0.6)
			REC:
				var atk = m.K.get("atk", "atk")
				m.animar(atk, m.duracion(atk) * m.K.get("hit", 0.5) + e.st_t, false, 0.6)
			RUSH:
				m.animar("run", tiempo * 1.6, true, 0.6)
			STAG:
				m.animar("hit", e.st_t, false, 0.6)
			CAST, SUM, RAIN:
				var atk = m.K.get("atk", "atk")
				m.animar(atk, m.duracion(atk) * m.K.get("hit", 0.5) * minf(1, e.st_t / 0.6), false, 0.6)
		# la sombra casi no se ve mientras se mueve
		if e.T.has("stealth"):
			m.visible = e.st != MOVE or Vector2(e.x - P.x, e.z - P.z).length() < 4 or e.flash > 0

func _tick_musica(dt: float):
	var cerca := false
	var jefe := false
	for e in enemigos.values():
		if activas.has(e.room) or Vector2(e.x - P.x, e.z - P.z).length() < 14:
			cerca = true
			if e.T.has("boss"):
				jefe = true
	Snd.intensidad = move_toward(Snd.intensidad, 1.0 if cerca else 0.0, dt * (1.2 if cerca else 0.3))
	Snd.jefe = jefe

# ---------- arma y brazos en primera persona (manos.gd)
func _montar_arma():
	if manos == null:
		manos = Manos.new(self)
		arma_vista.add_child(manos)
	manos.vestir(P.cls, Aspecto.de(meta, P.cls))
	manos.ultima = ""

const SOMBRA_ANIM := 0.8
func _animar_arma(dt):
	if manos != null:
		manos.pose(dt)
		# al fundirse en las sombras las manos suben a cubrirse la cara y bajan
		var k := 0.0
		if not P.is_empty() and P.sombraA > 0:
			k = sin(PI * (1.0 - P.sombraA / SOMBRA_ANIM))
		manos.position = Vector3(0, 0.17 * k, 0.12 * k)
		manos.rotation = Vector3(0.35 * k, 0, 0.12 * k)
