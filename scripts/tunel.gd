extends Node
# Enlace para amigos (port de openTunnel de electron/main.js): túnel rápido de Cloudflare.
# Si el programa no está, se descarga una vez de sus publicaciones oficiales en GitHub.
const BASE := "https://github.com/cloudflare/cloudflared/releases/latest/download/"
const REGISTRO := "user://tunel.log"
const TEMPORAL := "user://cloudflared.tmp"

var estado := ""   # "", descargando, abriendo, listo, error
var url := ""
var error := ""
var pct := 0
var pid := -1
var _http: HTTPRequest
var _t := 0.0
var _mira := 0.0
var _puerto := 0
var _listo_en := -1.0   # margen para que la dirección exista en internet antes de darla

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS

func abrir(puerto: int):
	if estado in ["descargando", "abriendo", "listo"]:
		return
	_puerto = puerto
	url = ""
	error = ""
	var p := _programa()
	if p == "":
		_descargar()
	else:
		_lanzar(p)

func _destino() -> String:
	return ProjectSettings.globalize_path("user://cloudflared.exe" if OS.get_name() == "Windows" else "user://cloudflared")

# el propio, el del sistema o el que ya bajó la versión de Electron
func _programa() -> String:
	var casa := OS.get_environment("HOME")
	for p in [_destino(), "/usr/local/bin/cloudflared", "/usr/bin/cloudflared", casa + "/.config/Viledepths/cloudflared", casa + "/.config/viledepths/cloudflared"]:
		if FileAccess.file_exists(p):
			return p
	return ""

func _fallo(msg: String):
	cerrar()
	estado = "error"
	error = msg

func _descargar():
	var arq := "arm64" if Engine.get_architecture_name() == "arm64" else "amd64"
	var nombre := ""
	match OS.get_name():
		"Linux": nombre = "cloudflared-linux-" + arq
		"Windows": nombre = "cloudflared-windows-amd64.exe"
	if nombre == "":
		_fallo("Instala cloudflared para crear el enlace")
		return
	estado = "descargando"
	pct = 0
	_http = HTTPRequest.new()
	_http.download_file = TEMPORAL
	add_child(_http)
	_http.request_completed.connect(_descargado)
	if _http.request(BASE + nombre) != OK:
		_fallo("No se ha podido descargar el programa del enlace")

func _descargado(resultado: int, codigo: int, _cab: PackedStringArray, _cuerpo: PackedByteArray):
	_http.queue_free()
	_http = null
	var destino := _destino()
	if resultado != HTTPRequest.RESULT_SUCCESS or codigo != 200 or DirAccess.rename_absolute(ProjectSettings.globalize_path(TEMPORAL), destino) != OK:
		_fallo("No se ha podido descargar el programa del enlace. Comprueba tu conexión")
		return
	if OS.get_name() != "Windows":
		FileAccess.set_unix_permissions(destino, 0x1ED)   # 755
	_lanzar(destino)

func _lanzar(programa: String):
	var registro := ProjectSettings.globalize_path(REGISTRO)
	DirAccess.remove_absolute(registro)
	pid = OS.create_process(programa, ["tunnel", "--no-autoupdate", "--logfile", registro, "--url", "http://localhost:%d" % _puerto])
	if pid <= 0:
		_fallo("No se pudo iniciar cloudflared")
		return
	estado = "abriendo"
	_t = 0.0
	_listo_en = -1.0

func _process(dt: float):
	if estado == "descargando" and _http and _http.get_body_size() > 0:
		pct = int(100.0 * _http.get_downloaded_bytes() / _http.get_body_size())
	if not (estado in ["abriendo", "listo"]):
		return
	_t += dt
	_mira -= dt
	if _mira > 0:
		return
	_mira = 0.5
	if estado == "abriendo":
		var registro := FileAccess.get_file_as_string(REGISTRO)
		var m := buscar_url(registro)
		if m != "" and _listo_en < 0 and (registro.contains("Registered tunnel connection") or _t > 30.0):
			_listo_en = _t + 6.0
		if _listo_en >= 0 and _t >= _listo_en:
			url = m
			estado = "listo"
			return
		if _t > 120.0:
			_fallo("Cloudflare no ha dado ningún enlace")
			return
	if pid > 0 and not OS.is_process_running(pid):
		_fallo("El enlace se ha cerrado" if estado == "listo" else "No se pudo abrir el enlace. Comprueba tu conexión")

static func buscar_url(texto: String) -> String:
	var r := RegEx.create_from_string("https://(?!api\\.)[a-z0-9-]+\\.trycloudflare\\.com")
	var m := r.search(texto)
	return m.get_string() if m else ""

func cerrar():
	if _http:
		_http.cancel_request()
		_http.queue_free()
		_http = null
	if pid > 0 and OS.is_process_running(pid):
		OS.kill(pid)
	pid = -1
	url = ""
	error = ""
	estado = ""

func _exit_tree():
	cerrar()
