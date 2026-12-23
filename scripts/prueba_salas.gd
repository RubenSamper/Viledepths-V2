extends Node
# Construye plantas de todas las zonas, abre rejas y pozo, y (con pantalla) guarda capturas en res://registro/capturas
var i := -1
var f := 0
var plantas := [1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 13, 14, 15]

func _ready():
	DirAccess.make_dir_recursive_absolute("res://registro/capturas")

func _process(_dt):
	var j = get_parent()
	j.meta.guardar_disco = false
	f += 1
	if f == 2:
		j.nueva_partida(0, 12345)
	if f < 10:
		return
	if (f - 10) % 90 == 0:
		i += 1
		if i == plantas.size():
			var s = Shader.new()
			s.code = "shader_type spatial;\nvoid fragment(){ALBEDO=esto_esta_roto;}"
			var m = ShaderMaterial.new()
			m.shader = s
			print("HORDA")
			j.modo_horda = true
			j.nueva_partida(0, 999)
			j.modo = "play"
			print("horda: %d nodos, %d llamas" % [j.nivel.get_child_count(), j.nivel.llamas.size()])
			return
		if i > plantas.size():
			print("PRUEBA TERMINADA")
			if DisplayServer.get_name() != "headless":
				get_tree().quit()
			set_process(false)
			return
		var t0 = Time.get_ticks_msec()
		j._cargar_planta(plantas[i])
		j.modo = "play"
		var n = j.nivel
		print("planta %d zona %d %s: %d ms, %d nodos, %d llamas, %d antorchas, %d cofres" % [plantas[i], j.F.biome, n.B.name, Time.get_ticks_msec() - t0, n.get_child_count(), n.llamas.size(), n.antorchas.size(), n.cofres.size()])
	if i < 0 or i >= plantas.size():
		if j.modo == "play":
			j.P.hp = j.S.hp
		return
	var fase = (f - 10) % 90
	j.P.inv = 9.0
	j.P.hp = j.S.hp
	if fase == 40:
		_foto("%02d_entrada" % plantas[i])
		j.nivel.cerrar_sala(1, true)
		j.nivel.abrir_pozo()
	if fase == 41:
		var r = j.F.rooms[j.F.exit]
		j.P.x = r.x
		j.P.z = r.z + 7.0
		j.P.yaw = 0.0
	if fase == 85:
		_foto("%02d_salida" % plantas[i])

func _foto(n: String):
	if DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png("res://registro/capturas/sala_%s.png" % n)
