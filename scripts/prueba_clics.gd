extends Node
# Pulsa de verdad el clic izquierdo y el derecho con cada arma y mide cuánto se mueven manos y arma.
var armas := []
var i := 0
var f := 0
var base := []
var mov := [0.0, 0.0]
var ang := [0.0, 0.0]
var atk := [0, 0]
var cuadro := 0
var efectos_max := 0

func _ready():
	Engine.max_fps = 60

func _boton(b: int, on: bool):
	var e = InputEventMouseButton.new()
	e.button_index = b
	e.pressed = on
	Input.parse_input_event(e)

func _piezas(m) -> Array:
	var out := []
	for n in [m.arma, m.otra, m.brazos[0].mano, m.brazos[1].mano, m.escudo, m.nucleo, m.orbes[0], m.orbes[1]]:
		out.append([n.visible, n.transform])
	return out

func _medir(k: int):
	var ahora = _piezas(get_parent().manos)
	for n in ahora.size():
		var a = base[n]
		var b = ahora[n]
		if a[0] != b[0]:
			mov[k] = maxf(mov[k], 9.0)
		elif b[0]:
			mov[k] = maxf(mov[k], a[1].origin.distance_to(b[1].origin))
			var q0 = a[1].basis.orthonormalized().get_rotation_quaternion()
			ang[k] = maxf(ang[k], rad_to_deg(q0.angle_to(b[1].basis.orthonormalized().get_rotation_quaternion())))
	efectos_max = maxi(efectos_max, get_parent().efectos.p.vivas.size())
	if get_parent().P.atk != null:
		atk[k] += 1

func _process(_dt):
	var j = get_parent()
	j.meta.guardar_disco = false
	cuadro += 1
	if cuadro == 2:
		for b in D.WP:
			if D.WP[b].has("t"):
				armas.append(b)
		j.nueva_partida(0, 12345)
	if cuadro < 60 or i >= armas.size():
		return
	if j.modo == "cartas":
		j._elegir(0)
	j.modo = "play"
	j.P.hp = j.S.hp * 0.5
	var b = armas[i]
	if f == 0:
		_boton(1, false)
		_boton(2, false)
		j.armas.limpiar()
		for e in j.enemigos.values():
			e.m.queue_free()
		j.enemigos.clear()
		for k in ["spinS", "leap", "chg", "mcar", "tor", "roca", "gancho", "carga", "atk"]:
			j.P[k] = null
		j.P.spin = 0.0
		j.P.leapT = 0.0
		j.P.dash = 0.0
		j.P.w[j.P.cur] = {"b": b, "r": 1, "lvl": 1, "a": []}
		j._montar_arma()
		mov = [0.0, 0.0]
		ang = [0.0, 0.0]
		atk = [0, 0]
	if f in [1, 29, 119]:
		j.P.cd = 0.0
		j.P.altCd = 0.0
		j.P.swap = 0.0
		j.P.mp = j.S.mp
		j.P.st = j.S.st
		j.P.y = 0.0
		j.P.vx = 0.0
		j.P.vz = 0.0
	if f == 25 or f == 115:
		var d = j.armas.delante()
		for n in 3:
			j._crear(0, j.P.x + d.x * (2.2 + n), j.P.z + d.y * (2.2 + n), 0, maxi(0, j._sala_de(j.P.x, j.P.z))).st = 1
	if f == 29 or f == 119:
		base = _piezas(j.manos)
	if f == 30: _boton(1, true)
	if f == 34: _boton(1, false)
	if f == 120: _boton(2, true)
	if f == 160: _boton(2, false)
	if f > 30 and f < 90: _medir(0)
	if f > 120 and f < 230: _medir(1)
	f += 1
	if f == 240:
		print("%-12s IZQ mov %.2f ang %3.0f atk %3d | DER mov %.2f ang %3.0f atk %3d | fx %d" % [b, mov[0], ang[0], atk[0], mov[1], ang[1], atk[1], efectos_max])
		efectos_max = 0
		f = 0
		i += 1
		if i == armas.size():
			print("PRUEBA TERMINADA")
