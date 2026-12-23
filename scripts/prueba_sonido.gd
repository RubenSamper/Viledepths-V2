extends Node
# Autoprueba del sonido: muestras de todos los sucesos, voces, pasos, ambiente y música
var t := 0.0
var fase := 0

func _ready():
	var faltan := []
	for l in Snd.SMAP.values().map(func(m): return m[0]) + Snd.PASOS.values() + Snd.EQUIPO:
		for k in l:
			if Snd.flujo(k) == null:
				faltan.append(k)
	for v in Snd.VOX.values():
		for l in v[0]:
			for k in l:
				if Snd.flujo(k) == null:
					faltan.append(k)
	print("muestras que faltan: ", faltan)
	var sin_sonido := []
	var usados := RegEx.create_from_string('sfx(?:\\.bind)?\\("(\\w+)"')
	for a in DirAccess.get_files_at("res://scripts"):
		for m in usados.search_all(FileAccess.get_file_as_string("res://scripts/" + a)):
			var n = m.get_string(1)
			if not Snd.SMAP.has(n) and not Snd.sintesis.has(n):
				sin_sonido.append(n)
	for w in D.WP.values():
		if w.has("snd") and not Snd.SMAP.has(w.snd) and not Snd.sintesis.has(w.snd):
			sin_sonido.append(w.snd)
	print("sucesos sin sonido: ", sin_sonido)
	print("sintetizados: ", Snd.sintesis.size(), ", zap ", Snd.SMAP.zap[0], ", fuego ", Snd.SMAP.fire[0], ", bus ", AudioServer.get_bus_index("Efectos"))

func _process(dt):
	var j = get_parent()
	j.meta.guardar_disco = false
	t += dt
	if fase == 0 and t > 0.3:
		fase = 1
		j.nueva_partida(0, 12345)
	elif fase == 1:
		if j.modo == "cartas":
			j._elegir(0)
		j.P.hp = j.S.hp
		if t > 8:
			for n in Snd.musica:
				var p = Snd.musica[n]
				print("música ", n, ": ", p.stream != null, " sonando ", p.playing)
			print("ambiente zona ", Snd.zona, ", capas ", Snd.ambiente_p.filter(func(p): return p.stream != null).size())
			Snd.paso(0, 0, true)
			Snd.voz("esqueleto", 0, 3.0, 0.6, true)
			print("PRUEBA TERMINADA")
			set_process(false)
