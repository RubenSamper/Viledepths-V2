extends Node
var j

func _ready():
	j = get_parent()
	_correr()

func _espera(s: float):
	await get_tree().create_timer(s).timeout

func _tecla(k: int):
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = true
	j._unhandled_input(e)

func _correr():
	await _espera(0.5)
	j.meta.guardar_disco = false
	j.modo = "menu"
	j.menu_reliquias()
	await _espera(0.6)
	print("reliquias zonas=", j.hud.zonas_cartas.size(), " modo=", j.modo)
	j.menu_logros()
	await _espera(0.4)
	for i in 8:
		_tecla(KEY_RIGHT)
		await _espera(0.1)
	await _espera(0.3)
	print("logros desliz=", j.hud.desliz, " zonas=", j.hud.zonas.size())
	j.cerrar_cartas()
	await _espera(0.3)
	print("FIN modo=", j.modo)
