extends Node
# Autoprueba del botín: cofres, equipo, dones, altar, tienda y piezas únicas en todas las clases
var listo := false

func _process(_dt):
	var j = get_parent()
	if listo:
		return
	listo = true
	j.meta.guardar_disco = false
	for c in 5:
		j.nueva_partida(c, 1000 + c)
		var n := 0
		for v in 60:
			j.planta = 1 + v % 9
			j.P.cur = v % 2
			var tipos = ["chest", "elite", "boss", "exit"]
			var sala = j.F.rooms[0]
			var antes = sala.kind
			sala.kind = tipos[v % 4]
			j.botin.abrir_cofre({"id": 0, "x": j.P.x, "z": j.P.z, "open": false})
			sala.kind = antes
			var vueltas := 0
			while j.modo == "cartas" and vueltas < 8:
				j._elegir(randi() % j.cartas.size())
				vueltas += 1
			n += 1
		for v in 60:
			j.P.lvQ = 1
			j.botin.cartas_dones()
			if j.modo == "cartas":
				j._elegir(randi() % j.cartas.size())
		j.P.ash = 100000
		j.botin.usar_altar()
		for i in j.cartas.size():
			j._elegir(i)
		j.cerrar_cartas()
		for i in 6:
			j.P.tienda_planta = -1
			j.botin.tienda()
			j._elegir(i)
			if j.modo == "cartas":
				j._elegir(0)
			j.botin.cola.clear()
			j.cerrar_cartas()
		for ev in 3:
			for i in 5:
				j.planta = 2 + i
				j.P.ev_planta = -1
				j.P.hp = j.S.hp
				[j.botin.altar_sangre, j.botin.fuente, j.botin.oscuro][ev].call()
				j._elegir(i)
				if j.modo == "cartas":
					j._elegir(0)
				j.cerrar_cartas()
		print("pactos %d, vida entregada %d %%" % [j.P.pacto, j.P.hpCut])
		for i in 40:
			j._process(0.016)
		print("CLASE %d: cofres %d, equipo %d piezas, dones %d, armas %s / %s, vida %d, daño x%.2f" % [c, n, j.P.eq.filter(func(x): return x != null).size(), j.P.boons.size(), j.botin.nombre_arma(j.P.w[0]), j.botin.nombre_arma(j.P.w[1]), j.S.hp, j.S.dmg])
	print("PRUEBA TERMINADA")
