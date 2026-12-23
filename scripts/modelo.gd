class_name Modelo
extends Node3D
# Un enemigo visible: por fotogramas o con huesos. animar(nombre, t, bucle) como animate() en gfx.js
var alto := 1.85
var K = {}
var _malla: MeshInstance3D
var _d = null
var _esq: Skeleton3D
var _hy := 1.5
var _ojos: StandardMaterial3D

func montar_fotogramas(d: Dictionary):
	_d = d
	K = d.K
	alto = float(K.h)
	_malla = MeshInstance3D.new()
	_malla.mesh = d.mesh
	var s = alto / (d.hi - d.lo)
	var w = float(K.get("wide", 1.0))
	_malla.scale = Vector3(s * w, s, s * w)
	_malla.position.y = -d.lo * s
	_malla.custom_aabb = AABB(Vector3(-200, -200, -200), Vector3(400, 400, 400))
	add_child(_malla)
	animar("idle", randf() * 3, true)

func montar_esqueleto(piel: Dictionary):
	K = piel
	var R = Modelos.rig_datos()
	var D_ = R.ch[K.ch]
	_esq = Skeleton3D.new()
	var skin = Skin.new()
	for i in R.bones.size():
		var b = R.bones[i]
		_esq.add_bone(b[0])
		if b[1] >= 0:
			_esq.set_bone_parent(i, int(b[1]))
		var rest = Transform3D(Basis(Quaternion(b[3][0], b[3][1], b[3][2], b[3][3]).normalized()), Vector3(b[2][0], b[2][1], b[2][2]))
		_esq.set_bone_rest(i, rest)
	_esq.reset_bone_poses()
	for i in R.inv.size():
		var m = R.inv[i]
		skin.add_bind(i, Transform3D(Vector3(m[0], m[1], m[2]), Vector3(m[4], m[5], m[6]), Vector3(m[8], m[9], m[10]), Vector3(m[12], m[13], m[14])))
	add_child(_esq)
	var mat = Modelos.material_color()
	_ojos = StandardMaterial3D.new()
	_ojos.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ojos.albedo_color = D.col(K.eye)
	var tinte: Array = K.get("tinte", [])
	if not tinte.is_empty():
		tinte = tinte + [_esq.find_bone("head"), _esq.find_bone("hand.l"), _esq.find_bone("hand.r")]
	for par in [["b", mat], ["e", _ojos]]:
		if D_.get(par[0]) == null:
			continue
		var mi = MeshInstance3D.new()
		mi.mesh = Modelos._malla_piel(D_[par[0]], par[1], tinte if par[0] == "b" else [])
		mi.skin = skin
		mi.custom_aabb = AABB(Vector3(-5, -5, -5), Vector3(10, 10, 10))
		_esq.add_child(mi)
		mi.skeleton = NodePath("..")
	for par in [["R", "handslot.r"], ["L", "handslot.l"]]:
		if K.has(par[0]):
			var at = BoneAttachment3D.new()
			at.bone_name = par[1]
			_esq.add_child(at)
			at.add_child(Modelos.pieza(K[par[0]]))
	var heroe = K.has("hero")
	var s = 0.74 if heroe else 1.95 / float(D_.h)
	_esq.scale = Vector3.ONE * s * 0.98
	# proporciones menos de muñeco: las mismas escalas que spawnSkin()
	for q in [".l", ".r"]:
		var L = 2.15 if heroe else 1.6
		_escala("upperleg" + q, Vector3(0.84 if heroe else 0.82, L, 0.84 if heroe else 0.82))
		_escala("foot" + q, Vector3(1.15, 1 / L, 1.15))
		_escala("upperarm" + q, Vector3(0.82 if heroe else 0.85, 1.5 if heroe else 1.28, 0.82 if heroe else 0.85))
		_escala("hand" + q, Vector3(0.95 if heroe else 1.1, 0.62 if heroe else 0.85, 0.95 if heroe else 1.1))
	_escala("spine", Vector3(0.84, 1.38, 0.84) if heroe else Vector3(0.92, 1.2, 0.92))
	_escala("head", Vector3(0.56, 0.4, 0.56) if heroe else Vector3(0.66, 0.58, 0.66))
	_hy = 1.95 if heroe else 1.5
	animar("idle", randf() * 3, true)

func _escala(hueso: String, v: Vector3):
	var i = _esq.find_bone(hueso)
	if i >= 0:
		_esq.set_bone_pose_scale(i, v)

func _clip_mon(n: String):
	var c = _d.c
	if c.has(n):
		return c[n]
	var alt = {"idle": "walk", "walk": "run" if c.has("run") else "idle", "run": "walk", "hit": "pain", "pain": "idle", "cast": "atk", "rush": "run"}.get(n, "")
	if c.has(alt):
		return c[alt]
	return c.get("idle", c.get("walk"))

func duracion(n: String) -> float:
	return _clip_mon(n)[1] / 10.0 if _d != null else Modelos.clip(n).T

func animar(n: String, t: float, bucle: bool, mezcla := 1.0):
	if _d != null:
		var par = _clip_mon(n)
		var a = int(par[0])
		var c = int(par[1])
		var T = c / 10.0
		var f = fposmod(t, T) / T * c if bucle else clampf(t / T, 0, 1) * (c - 1)
		var i = mini(int(f), c - 1)
		var k = (i + 1) % c if bucle else mini(i + 1, c - 1)
		_malla.set_instance_shader_parameter("fa", a + i)
		_malla.set_instance_shader_parameter("fb", a + k)
		_malla.set_instance_shader_parameter("mezcla", f - i)
		return
	var cl = Modelos.clip(n)
	var F: int = cl.F
	var f = (fposmod(t, cl.T) if bucle else clampf(t, 0, cl.T)) / cl.T * (F - 1)
	var a = mini(int(f), F - 1)
	var b = mini(a + 1, F - 1)
	var u = f - a
	var nb = _esq.get_bone_count()
	var q: PackedFloat32Array = cl.q
	var p: PackedFloat32Array = cl.p
	for i in nb:
		var x = a * nb * 4 + i * 4
		var y = b * nb * 4 + i * 4
		var qa = Quaternion(q[x], q[x + 1], q[x + 2], q[x + 3]).normalized()
		var qb = Quaternion(q[y], q[y + 1], q[y + 2], q[y + 3]).normalized()
		var obj = qa.slerp(qb, u)
		_esq.set_bone_pose_rotation(i, _esq.get_bone_pose_rotation(i).slerp(obj, mezcla).normalized())
	var h = _esq.find_bone("hips")
	var pos = Vector3(lerpf(p[a * 3], p[b * 3], u), lerpf(p[a * 3 + 1], p[b * 3 + 1], u) * _hy, lerpf(p[a * 3 + 2], p[b * 3 + 2], u))
	_esq.set_bone_pose_position(h, _esq.get_bone_pose_position(h).lerp(pos, mezcla))
