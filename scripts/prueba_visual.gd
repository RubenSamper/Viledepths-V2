extends Node
# Recorre las armas atacando y guarda capturas en res://registro/capturas. Abrir prueba_visual.tscn y pulsar F6 (unos 50 s).
var ARMAS := []
const FOTOS := {20: "reposo", 36: "preparar", 41: "golpe", 46: "despues", 72: "derecho"}
var cuadro := 0
var i := 0

func _ready():
	Engine.max_fps = 60
	DirAccess.make_dir_recursive_absolute("res://registro/capturas")

func _process(_dt):
	var j = get_parent()
	j.meta.guardar_disco = false
	cuadro += 1
	if cuadro == 2:
		for b in D.WP:
			if D.WP[b].has("t"):
				ARMAS.append(b)
		j.nueva_partida(0, 12345)
	if cuadro < 90 or i >= ARMAS.size():
		return
	if j.modo == "cartas":
		j._elegir(0)
	j.modo = "play"
	j.P.hp = j.S.hp
	var f = (cuadro - 90) % 90
	if f == 0:
		j.P.cls = 0
		j.P.w[j.P.cur] = {"b": ARMAS[i], "r": 1, "lvl": 1, "a": []}
		j._montar_arma()
		j.P.atk = null
	if f == 20:
		for e in j.enemigos.values():
			e.m.queue_free()
		j.enemigos.clear()
		var d = j.armas.delante()
		for n in 3:
			j._crear(0, j.P.x + d.x * (3.0 + n), j.P.z + d.y * (3.0 + n), 0, maxi(0, j._sala_de(j.P.x, j.P.z))).st = 1
	if f == 30 or f == 62:
		j.P.cd = 0
		j.P.altCd = 0
		j.P.mp = j.S.mp
		j.P.st = j.S.st
	if f == 30:
		j._atacar(j.P.w[j.P.cur], D.WP[ARMAS[i]])
	if f == 62:
		j.armas.clic_derecho(j.P.w[j.P.cur], D.WP[ARMAS[i]])
	if FOTOS.has(f) and DisplayServer.get_name() != "headless":
		_foto("%02d_%s_%s" % [i, ARMAS[i], FOTOS[f]])
	if f == 89:
		print(ARMAS[i], " hecho")
		i += 1
		if i == ARMAS.size():
			print("PRUEBA TERMINADA")
			if DisplayServer.get_name() != "headless":
				get_tree().quit()

func _foto(nombre: String):
	await RenderingServer.frame_post_draw
	var img = get_viewport().get_texture().get_image()
	img.resize(960, int(960.0 * img.get_height() / img.get_width()))
	img.save_png("res://registro/capturas/%s.png" % nombre)
