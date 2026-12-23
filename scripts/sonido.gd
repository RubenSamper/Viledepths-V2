extends Node
# Muestras de sounds.js y sounds2.js: efectos, voces, pasos, ambiente por zona y música generada
# smap.json: la tabla del juego web (suceso -> [muestras, volumen, tono, ¿también la síntesis?])
var SMAP := {}
var sintesis := {}
var cache_s := {}
const VOX = {"esqueleto":[[["knight_ksight"],["hknight_grunt"],["knight_khurt","h_rt0","h_rt1","h_rt2","h_rt3","h_rt4","h_rt5","h_rt6","h_rt7","h_rt8","h_rt9"],["knight_kdeath","h_bn1","h_bn2","h_bn3","h_bn5","h_bn8","h_bn9"],["knight_idle","h_rt0","h_rt1","h_rt2","h_rt3","h_rt4","h_rt5","h_rt6","h_rt7","h_rt8","h_rt9"]],0.9],"arquero":[[["knight_ksight"],[],["knight_khurt","h_rt0","h_rt1","h_rt2","h_rt3","h_rt4","h_rt5","h_rt6","h_rt7","h_rt8","h_rt9"],["knight_kdeath","h_bn1","h_bn2","h_bn3","h_bn5","h_bn8","h_bn9"],["knight_idle","h_rt0","h_rt1","h_rt2","h_rt3","h_rt4","h_rt5","h_rt6","h_rt7","h_rt8","h_rt9"]],1.15],"esbirro":[[["zombie_z_pain","v_zy1","v_zy3"],["zombie_z_miss","v_zy5","v_zy9"],["zombie_z_pain","v_zy6","v_zy8"],["zombie_z_fall","v_zd1","v_zd2","v_zd3","v_zd4"],["zombie_z_idle","v_zy8","v_breath"]],1.35],"guerrero":[[["ogre_ogwake","v_troll_01","v_grunt_01"],["ogre_ogsawatk1","v_grunt_01","v_grunt_03"],["ogre_ogpain1","v_hurt_05","v_grunt_05"],["knight_kdeath"],["ogre_ogidle"]],1.15],"nigromante":[[["wizard_wsight"],["wizard_wattack","m_cast"],["wizard_wpain"],["wizard_wdeath"],["wizard_widle2"]],0.85],"reptante":[[["dog_dsight","v_gr3","v_gr5"],["dog_dattack1","v_monster_03","v_gr7"],["dog_dpain1","v_hurt_01","v_hurt_03"],["dog_ddeath","v_scream_01"],["zombie_z_idle1"]],0.85],"penitente":[[["wizard_wsight"],["wizard_wattack"],["wizard_wpain"],["wizard_wdeath"],["wizard_widle2","v_breath"]],1],"ahorcada":[[["shalrath_sight","v_ghost"],["shalrath_attack"],["shalrath_pain"],["shalrath_death"],["shalrath_idle","v_breath","v_ghost"]],1.15],"verdugo":[[["ogre_ogwake","v_roar_01","v_troll_01"],["ogre_ogsawatk1","v_grunt_05","v_grunt_03"],["ogre_ogpain1","v_hurt_05"],["ogre_ogdth","v_roar_03"],["ogre_ogidle"]],0.85],"hueco":[[["hknight_sight1"],["hknight_attack1"],["hknight_pain1","h_rt0","h_rt1","h_rt2","h_rt3","h_rt4","h_rt5","h_rt6","h_rt7","h_rt8","h_rt9"],["hknight_death1","h_bn1","h_bn2","h_bn3","h_bn5","h_bn8","h_bn9"],["hknight_idle","h_rt0","h_rt1","h_rt2","h_rt3","h_rt4","h_rt5","h_rt6","h_rt7","h_rt8","h_rt9"]],0.95],"craneo":[[["demon_sight2"],["demon_djump","v_mo1","v_mo5"],["demon_dpain1","v_mo2","h_rt0","h_rt1","h_rt2","h_rt3","h_rt4","h_rt5","h_rt6","h_rt7","h_rt8","h_rt9"],["demon_ddeath","h_bn1","h_bn2","h_bn3","h_bn5","h_bn8","h_bn9"],["demon_idle1_alt"]],1.4],"hinchado":[[["blob_sight1","v_gr10","v_monster_07"],["blob_hit1"],["blob_hit1"],["blob_death1"],["zombie_z_idle1"]],0.9],"campanera":[[["shalrath_sight"],[],["wizard_wpain"],["wizard_wdeath"],["wizard_widle2"]],0.8],"sombra":[[[],["demon_djump","v_mo4","v_mo9"],["shalrath_pain"],["shalrath_death","v_scream_02"],[]],1.3],"gargola":[[["demon_sight2","v_roar_02","v_gr1"],["demon_djump","v_gr12","v_gr9"],["demon_dpain1","v_gr6","v_mo7"],["demon_ddeath","v_howl"],["demon_idle1_alt"]],0.65],"sepulturero":[[["shambler_ssight","v_roar_01"],["shambler_melee1"],["shambler_shurt2","v_gr14"],["shambler_sdeath"],["shambler_sidle"]],0.9],"novia":[[["shalrath_sight","v_ghost"],["shalrath_attack"],["shalrath_pain","v_scream_02"],["boss2_death"],["boss2_idle"]],0.75],"rey":[[["boss1_sight1","v_roar_03"],["boss1_throw"],["boss1_pain","v_gr2"],["boss1_death"],["shambler_sidle"]],0.9],"arbol":[[["boss2_sight","v_monster_05"],["boss2_idle","v_gr14","v_monster_07"],["blob_hit1","v_gr12"],["boss2_death"],["boss2_idle"]],0.8],"planidera":[[["wizard_wsight"],[],["wizard_wpain"],["wizard_wdeath"],["wizard_widle2"]],1.3]}
const AMBS = {"0":[["ambience_drip1",0.5],["a_dungeon",0.55]],"1":[["ambience_drip1",0.6],["ambience_water1",0.5],["a_dungeon",0.55]],"2":[["ambience_fire1",0.8],["a_dungeon",0.55]],"3":[["ambience_wind2",0.8]],"4":[["ambience_wind2",0.45],["ambience_swamp1",0.5]],"5":[["ambience_wind2",1]],"6":[["ambience_drip1",0.35],["ambience_wind2",0.2],["a_dungeon",0.55]]}
const PASOS = {"0":["s_st0","s_st1","s_st2","s_st3","s_st4","s_st5","s_st6"],"1":["s_st0","s_st1","s_st2","s_st3","s_st4","s_st5","s_st6"],"2":["s_st0","s_st1","s_st2","s_st3","s_st4","s_st5","s_st6","s_wd0","s_wd1","s_wd2"],"3":["s_sa0","s_sa1","s_sa2","s_sa3","s_sa4","s_sa5"],"4":["s_lv0","s_lv1","s_lv2","s_sa0","s_sa1","s_sa2"],"5":["s_gr0","s_sa0","s_sa1","s_sa2","s_sa3","s_sa4","s_sa5"],"6":["s_st0","s_st1","s_st2","s_st3","s_st4","s_st5","s_st6"]}
const EQUIPO = [["s_mt0","s_mt1","s_mt2","s_mt3"],["s_lt0","s_lt1","s_lt2"],["s_cl0","s_cl1","s_cl2"],["s_lt0","s_lt1","s_lt2"],["s_cl0","s_cl1","s_cl2"]]
const PROG = [[0, 3, 7], [-4, 0, 3], [-7, -4, 0], [-5, -1, 2], [0, 3, 7], [1, 5, 8], [-2, 2, 5], [-5, -1, 2]]
const HZ := 11025
var datos = {}
var cache = {}
var voces = []
var ultimo = {}
var ambiente_p = []
var zona := -1
var musica = {}
var hilo: Thread
var intensidad := 0.0
var jefe := false
var volumen := 0.8
var vol_musica := 0.7

func _ready():
	SMAP = D.cargar("smap")
	sintesis = D.cargar("sintesis")
	_bus_efectos()
	get_tree().node_added.connect(_nodo)
	datos = D.cargar("sonidos")
	for i in 32:
		var p = AudioStreamPlayer.new()
		p.bus = "Efectos"
		add_child(p)
		voces.append(p)
	for i in 3:
		var p = AudioStreamPlayer.new()
		add_child(p)
		ambiente_p.append(p)
	for n in ["calma", "lucha", "jefe"]:
		var p = AudioStreamPlayer.new()
		p.volume_db = -60
		add_child(p)
		musica[n] = p
	hilo = Thread.new()
	hilo.start(_componer)

func _exit_tree():
	if hilo != null and hilo.is_started():
		hilo.wait_to_finish()

func flujo(k):
	if not cache.has(k):
		if not datos.has(k):
			return null
		var s = AudioStreamMP3.new()
		s.data = Marshalls.base64_to_raw(datos[k])
		cache[k] = s
	return cache[k]

func tocar(k: String, v: float, tono: float, dist := 0.0):
	var f = flujo(k)
	if f != null:
		_emitir(f, v, tono, dist)

func _emitir(s: AudioStream, v: float, tono: float, dist: float):
	if dist > 34:
		return
	for p in voces:
		if not p.playing:
			p.stream = s
			p.volume_db = linear_to_db(maxf(0.001, v * volumen / (1.0 + dist * 0.12)))
			p.pitch_scale = tono
			p.play()
			return

func sfx(n, dist := 0.0):
	var t = Time.get_ticks_msec()
	if dist > 24 or t - ultimo.get(n, -1000) < 45:
		return
	ultimo[n] = t
	if SMAP.has(n):
		var m = SMAP[n]
		tocar(m[0].pick_random(), m[1], m[2] * randf_range(0.94, 1.06), dist)
		if m.size() < 4:
			return
		if n == "gate":
			get_tree().create_timer(0.48).timeout.connect(tocar.bind("plats_medplat2", 0.9, 1.0, dist))
	if sintesis.has(n):
		_emitir(_grabado(n), 1.0, 1.0, dist)

# los efectos que el juego web sintetiza, ya grabados (herramientas/sintesis.js)
func _grabado(n: String) -> AudioStreamWAV:
	if not cache_s.has(n):
		var w = AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = 22050
		w.data = Marshalls.base64_to_raw(sintesis[n])
		cache_s[n] = w
	return cache_s[n]

# la reverberación y el compresor de audio.js
func _bus_efectos():
	AudioServer.add_bus()
	var i = AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, "Efectos")
	var r = AudioEffectReverb.new()
	r.room_size = 0.75
	r.damping = 0.6
	r.dry = 1.0
	r.wet = 0.16
	AudioServer.add_bus_effect(i, r)
	var c = AudioEffectCompressor.new()
	c.threshold = -16.0
	c.ratio = 5.0
	AudioServer.add_bus_effect(i, c)

# sonidos de la interfaz: pasar por encima y pulsar un botón
func _nodo(n: Node):
	if n is BaseButton:
		n.mouse_entered.connect(func():
			if not n.disabled:
				tocar("u_hover", 0.16, 1.0))
		n.pressed.connect(tocar.bind("u_click", 0.4, 1.0))

# voces de los monstruos: 0 ver, 1 atacar, 2 dolor, 3 morir, 4 quieto
func voz(k: String, i: int, dist: float, v := 0.6, forzar := false):
	if not VOX.has(k) or VOX[k][0][i].is_empty():
		return
	var t = Time.get_ticks_msec()
	if not forzar and t - ultimo.get("_voz", -1000) < 90:
		return
	ultimo["_voz"] = t
	tocar(VOX[k][0][i].pick_random(), v, VOX[k][1] * randf_range(0.91, 1.09), dist)

var _alt := 0

func paso(bioma: int, clase: int, mojado: bool):
	var l = PASOS.get(str(bioma), PASOS["0"])
	# con el agua por los tobillos manda el chapoteo; la piedra apenas se oye debajo
	tocar(l.pick_random(), 0.14 if mojado else 0.5, randf_range(0.9, 1.1))
	tocar(EQUIPO[clase].pick_random(), 0.32 if clase == 0 else 0.2, randf_range(0.92, 1.08))
	if mojado:
		var agua = ["misc_water1", "misc_water2"]
		_alt = 1 - _alt
		tocar(agua[_alt], 0.75, randf_range(0.95, 1.2))
		tocar(agua[1 - _alt], 0.28, randf_range(1.6, 2.0))

func ambiente(bioma: int):
	if bioma == zona:
		return
	zona = bioma
	var l = AMBS.get(str(bioma), [])
	for i in ambiente_p.size():
		var p = ambiente_p[i]
		p.stop()
		if i < l.size():
			var s = flujo(l[i][0])
			if s == null:
				continue
			s.loop = true
			p.stream = s
			p.volume_db = linear_to_db(maxf(0.001, l[i][1] * volumen * 0.6))
			p.play()

func _process(dt):
	var objetivo = {"calma": 1.0 - intensidad * 0.6, "lucha": intensidad, "jefe": 1.0 if jefe else 0.0}
	for n in musica:
		var p = musica[n]
		var v = objetivo[n] * vol_musica * volumen * 0.6
		p.volume_db = move_toward(p.volume_db, linear_to_db(maxf(0.001, v)), dt * 30)

# ---------- música: tres capas en bucle sintetizadas al arrancar (coro grave, combate y jefe)
static func _nota(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)

func _componer():
	var raiz := 38
	var compas := 4.0
	var n = int(HZ * compas * 8)
	var capas = {}
	for nombre in ["calma", "lucha", "jefe"]:
		var buf := PackedFloat32Array()
		buf.resize(n)
		for b in 8:
			var ac = PROG[b]
			var ini = int(b * compas * HZ)
			if nombre == "calma":
				for k in 3:
					_voz_larga(buf, ini, compas, _nota(raiz + 12 + ac[k]), 0.07 * (1 - k * 0.12))
				_voz_larga(buf, ini, compas, _nota(raiz + ac[0] - 12), 0.12)
				if b % 2 == 0:
					_golpe_tono(buf, ini + HZ, 3.0, _nota(raiz + 24 + ac[b % 3]), 0.07, 1.2)
			elif nombre == "lucha":
				var ritmo = [1.0, 0, 0, 0.45, 0, 0, 0.8, 0, 1.0, 0, 0.4, 0, 0.75, 0, 0.55, 0.55]
				for s in 16:
					var t = ini + int(s * compas / 16 * HZ)
					if ritmo[s] > 0:
						_golpe_tono(buf, t, 0.35, 60.0, 0.45 * ritmo[s], 12.0)
					if s % 2 == 0:
						_golpe_tono(buf, t, 0.3, _nota(raiz + [ac[0], ac[0], ac[2], ac[0], ac[1], ac[0], ac[2], ac[0] + 12][s / 2]), 0.12, 8.0)
			else:
				for k in 3:
					_voz_larga(buf, ini, compas, _nota(raiz + 24 + ac[k]), 0.035)
				for s in [4, 12]:
					_golpe_tono(buf, ini + int(s * compas / 16 * HZ), 0.5, _nota(raiz + 12 + (6 if s == 12 else 1)), 0.14, 5.0)
		var bytes := PackedByteArray()
		bytes.resize(n * 2)
		for i in n:
			bytes.encode_s16(i * 2, int(clampf(buf[i], -1, 1) * 32000))
		var w = AudioStreamWAV.new()
		w.format = AudioStreamWAV.FORMAT_16_BITS
		w.mix_rate = HZ
		w.data = bytes
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = n
		capas[nombre] = w
	_sonar.call_deferred(capas)

func _voz_larga(buf: PackedFloat32Array, ini: int, dur: float, f: float, vol: float):
	var n = int(dur * HZ)
	var w = TAU * f / HZ
	for i in n:
		var x = i / float(n)
		var env = minf(1.0, x * 4.0) * minf(1.0, (1.0 - x) * 4.0)
		var fase = w * i
		buf[(ini + i) % buf.size()] += (sin(fase) + 0.4 * sin(fase * 2.004) + 0.2 * sin(fase * 2.99)) * env * vol

func _golpe_tono(buf: PackedFloat32Array, ini: int, dur: float, f: float, vol: float, caida: float):
	var n = int(dur * HZ)
	var w = TAU * f / HZ
	for i in n:
		var t = i / float(HZ)
		buf[(ini + i) % buf.size()] += sin(w * i) * exp(-t * caida) * minf(1.0, i / 40.0) * vol

func _sonar(capas: Dictionary):
	for n in capas:
		musica[n].stream = capas[n]
		musica[n].play()
