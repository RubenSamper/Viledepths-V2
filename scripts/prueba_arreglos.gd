extends Node
# Autoprueba: disco (uno solo), estandarte y llamarada de escarcha
var cuadro := 0
var paso := 0
var fase := 0
var mp0 := 0.0

func _arma(j, b):
	j.P.w[j.P.cur] = {"b": b, "r": 0, "lvl": 1, "a": []}
	j._montar_arma()
	j.P.cd = 0
	j.P.st = j.S.st
	j.P.mp = j.S.mp

func _process(_dt):
	var j = get_parent()
	j.meta.guardar_disco = false
	cuadro += 1
	if cuadro == 2:
		j.nueva_partida(0, 12345)
	if cuadro < 10 or fase > 2:
		return
	if j.modo == "cartas":
		j._elegir(0)
	j.modo = "play"
	j.P.hp = j.S.hp
	paso += 1
	if fase == 0:
		if paso == 1:
			_arma(j, "disco")
		if paso == 5:
			j._atacar(j.P.w[j.P.cur], D.WP.disco)
			j.P.cd = 0
			j._atacar(j.P.w[j.P.cur], D.WP.disco)
			print("discos tras dos clics: ", j.armas.discos.size())
		if paso == 8:
			print("en vuelo: arma en mano ", j.manos.arma.visible, ", izquierda ", j.manos.otra.visible)
		if paso > 8 and j.armas.discos.is_empty() or paso > 2000:
			print("disco de vuelta en el paso ", paso)
			fase = 1
			paso = 0
	elif fase == 1:
		if paso == 1:
			_arma(j, "estandarte")
		if paso == 5:
			j._atacar(j.P.w[j.P.cur], D.WP.estandarte)
		if paso == 20:
			print("estandarte visible ", j.manos.arma.visible, ", posición válida ", j.manos.arma.transform.origin.is_finite())
			j.armas._plantar(j.P.w[j.P.cur])
			print("plantados ", j.armas.banderas.size())
			fase = 2
			paso = 0
	else:
		if paso == 1:
			_arma(j, "hielo")
			mp0 = j.P.mp
		if paso >= 5 and paso < 60 and j.P.cd <= 0:
			j._atacar(j.P.w[j.P.cur], D.WP.hielo)
		if paso == 60:
			print("escarcha: tipo ", D.WP.hielo.t, ", maná gastado ", snappedf(mp0 - j.P.mp, 0.1), ", proyectiles ", j.proys.size())
			fase = 3
			print("PRUEBA TERMINADA")
