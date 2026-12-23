extends Node
# Autoprueba de trampas: en cada planta se pone al jugador sobre cada trampa y lava
var f := 1
var i := 0
var cuadro := 0
var dano := 0.0
var vistos := {}

func _process(_dt):
	var j = get_parent()
	j.meta.guardar_disco = false
	if cuadro == 0 and i == 0 and f == 1:
		j.nueva_partida(0, 12345)
	cuadro += 1
	j.modo = "play"
	var puntos = []
	for t in j.F.traps:
		puntos.append([t.k, t.x, t.z])
	for o in j.trampas.lava:
		puntos.append(["lava", o.x, o.z])
	if i < puntos.size():
		var p = puntos[i]
		if p[0] == "pendulo" or cuadro < 400:
			j.P.x = p[1]
			j.P.z = p[2]
		if p[0] != "foso":
			j.P.y = 0.0
			j.P.vy = 0.0
		j.P.inv = 0.0
		if j.P.hp < j.S.hp:
			vistos[p[0]] = true
			j.P.hp = j.S.hp
			cuadro = 9999
		j.P.down = false
		if cuadro > 700:
			i += 1
			cuadro = 0
		return
	print("PLANTA %d: %d peligros, lava %d, gas %d, dañan %s" % [f, puntos.size(), j.trampas.lava.size(), j.F.rooms.filter(func(r): return r.gas > 0).size(), str(vistos.keys())])
	vistos.clear()
	f += 1
	i = 0
	cuadro = 0
	if f > 9:
		print("PRUEBA TERMINADA")
		set_process(false)
		return
	j._cargar_planta(f)
