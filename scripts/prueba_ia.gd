extends Node
# Autoprueba de la IA: cada enemigo y cada jefe peleando contra un jugador inmortal
var listo := false

func _process(_dt):
	var j = get_parent()
	if listo:
		return
	listo = true
	j.meta.guardar_disco = false
	j.nueva_partida(0, 4242)
	for i in D.ET.size():
		var T = D.ET[i]
		j.planta = 1
		j._cargar_planta(3)
		var sala = null
		for r in j.F.rooms:
			if r.kind == "boss":
				sala = r
		j.P.x = sala.x
		j.P.z = sala.z + 3
		var n = 1 if T.has("boss") else 5
		for k in n:
			var p = j._lugar(sala)
			j._crear(i, p.x, p.y, 0, sala.id)
		var estados := {}
		var danos := 0
		var inicio := {}
		var recorrido := 0.0
		var maximo := 0
		for f in 1500:
			j.P.hp = j.S.hp
			j.P.inv = 0.0
			j.P.down = false
			var antes = j.P.hp
			j.P.x = sala.x + sin(f * 0.01) * 4
			j.P.z = sala.z + cos(f * 0.013) * 4
			j.modo = "play"
			j._process(0.016)
			if j.P.hp < antes:
				danos += 1
			maximo = maxi(maximo, j.enemigos.size())
			for e in j.enemigos.values():
				estados[e.st] = true
				if T.has("boss") and e.T.has("boss"):
					if f == 400:
						e.hp = e.vida * 0.6
					if f == 900:
						e.hp = e.vida * 0.3
		var fase = 1
		for e in j.enemigos.values():
			if e.T.has("boss"):
				fase = j.ia.d_(e).fase
		var ks = estados.keys()
		ks.sort()
		print("%s (%s): estados %s, golpes al jugador %d, enemigos máx %d, fase %d" % [T.k, T.ai, ks, danos, maximo, fase])
	print("PRUEBA TERMINADA")
