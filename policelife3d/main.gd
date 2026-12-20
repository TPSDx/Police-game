extends Node3D
# POLICE LIFE: CITY PATROL — Киберпатруль (Godot 4.3, всё строится кодом из примитивов)

const Gfx = preload("res://gfx.gd")
const SH = [["красной", Color("e5484d")], ["синей", Color("3b82f6")], ["зелёной", Color("22a06b")], ["жёлтой", Color("e8c13a")], ["серой", Color("8a94a6")], ["белой", Color("e8edf5")]]
const FN = ["Иван", "Пётр", "Анна", "Мария", "Олег", "Дарья", "Игорь", "Нина"]
const SN = ["Орлов", "Белов", "Громов", "Ильин", "Крылов", "Лисин", "Носов", "Седов"]
const MD = ["Nova X2", "Pixel Q", "Orbit 5", "Vega S"]
const INFO = ["Ночные подключения к зарубежным узлам", "Оператор: Мираж-Связь", "Недавно менял SIM", "Часто в публичных сетях", "Нет подозрительных записей"]
const SAY = ["Что-то случилось, офицер?", "Я спешу, это надолго?", "Пожалуйста, быстрее.", "Телефон? Ну проверяйте."]
const BLOCKS = ["Северный квартал", "Торговый центр", "Парк", "Жилой район", "Центр", "Порт", "Старый город", "Участок", "Деловой квартал"]
const TXT = {"on": "VPN обнаружен", "off": "VPN выключен — нарушения нет", "none": "VPN не обнаружен", "unknown": "Не удалось определить", "sus": "Подозрительное соединение"}
const PC_POS = Vector3(0, 1, 56.5)
const MISSIONS = [
	{"id": 1, "title": "Первый вызов", "desc": "Отдел цифровых расследований принимает первый сигнал.", "b": 0, "acc": 2, "on": 1, "tw": "", "rw": 300, "df": 1, "tm": 420, "story": "Первое задержание подтвердило: в городе работает сеть посредников.", "clue": "Оператор: Мираж-Связь"},
	{"id": 2, "title": "Тень в торговом центре", "desc": "Подозреваемый скрывается среди покупателей.", "b": 1, "acc": 2, "on": 1, "tw": "", "rw": 400, "df": 2, "tm": 420, "story": "В телефоне найден след общего кошелька для выплат.", "clue": "Кошелёк: ZX-19"},
	{"id": 3, "title": "Ложный след", "desc": "Анонимный источник назвал нового нарушителя в порту.", "b": 5, "acc": 1, "on": 0, "tw": "false", "rw": 350, "df": 2, "tm": 420, "story": "Ориентировка оказалась ложной. Кто-то подбросил её намеренно.", "clue": "Нет записей"},
	{"id": 4, "title": "Сеть «Мираж»", "desc": "Двое посредников встречаются в парке. Они ведут к куратору.", "b": 2, "acc": 3, "on": 2, "tw": "", "rw": 800, "df": 3, "tm": 480, "story": "Оба связаны с «Миражем». Нити ведут к куратору — продолжение следует.", "clue": "Сеть: Мираж"}]

var S = {"rep": 0, "cash": 0, "done": [], "stats": {"chk": 0, "vpn": 0, "clean": 0, "fines": 0, "wrong": 0, "miss": 0}, "fines": [], "archive": [], "db": {}, "resolved": {}}
var player: CharacterBody3D
var pmodel: Node3D
var pcol: CollisionShape3D
var car: CharacterBody3D
var in_car = false
var speed = 0.0
var camp: Node3D
var cam: Camera3D
var yaw = 0.0
var pitch = -0.25
var ui
var npcs = []
var active = null
var zone: Node3D = null
var cur_npc = null
var paused = false
var act_info = null
var tt = 0.0

class Npc extends Node3D:
	var d = {}
	var home = Vector3.ZERO
	var goal = Vector3.ZERO
	var frozen = false
	var model: Node3D
	var along = Vector3.RIGHT
	var across = Vector3.BACK
	var tag: Label3D

# ---------- утилиты ----------
func mat(c: Color, emis := false) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	if emis:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 1.6
	return m

func mbox(parent: Node, pos: Vector3, size: Vector3, c: Color, solid := true, emis := false) -> Node3D:
	var n: Node3D
	if solid:
		var b = StaticBody3D.new()
		var cs = CollisionShape3D.new()
		var sh = BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		b.add_child(cs)
		n = b
	else:
		n = Node3D.new()
	var mi = MeshInstance3D.new()
	var bm = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat(c, emis)
	n.add_child(mi)
	n.position = pos
	parent.add_child(n)
	return n

func bc(i: int) -> Vector3:
	return Vector3((i % 3 - 1) * 50, 0, (i / 3 - 1) * 50)

func player_pos() -> Vector3:
	return car.global_position if in_car else player.global_position

func make_beep(freq: float, dur: float) -> AudioStreamWAV:
	var n = int(22050 * dur)
	var d = PackedByteArray()
	d.resize(n * 2)
	for i in n:
		d.encode_s16(i * 2, int(sin(TAU * freq * i / 22050.0) * 12000 * (1.0 - float(i) / n)))
	var s = AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = 22050
	s.data = d
	return s

# ---------- мир (графика в gfx.gd) ----------
var env_nodes = {}
var car_vis: Node3D
var traffic = []
var cam_dist_want = 4.6
var cam_hit = 99.0

func _ready() -> void:
	load_game()
	env_nodes = Gfx.setup_environment(self)
	Gfx.build_city(self)
	Gfx.build_station(self)
	build_player()
	build_car()
	Gfx.parked_cars(self)
	build_traffic()
	build_civilians()
	camp = Node3D.new()
	add_child(camp)
	cam = Camera3D.new()
	cam.position = Vector3(0, 0.3, 4.6)
	cam.near = 0.1
	cam.far = 1200
	cam.fov = 68
	camp.add_child(cam)
	var cl = CanvasLayer.new()
	add_child(cl)
	ui = load("res://ui.gd").new()
	ui.g = self
	cl.add_child(ui)
	camp.global_position = player.global_position + Vector3(0, 1.6, 0)

func build_player() -> void:
	player = CharacterBody3D.new()
	pcol = CollisionShape3D.new()
	var cs = CapsuleShape3D.new()
	cs.radius = 0.35
	cs.height = 1.8
	pcol.shape = cs
	pcol.position = Vector3(0, 0.9, 0)
	player.add_child(pcol)
	pmodel = Gfx.human(Color(0.56, 0.72, 0.92), Color(0.05, 0.1, 0.25), Color("2a1d14"), Color("e0b48f"), true, false, 0)
	player.add_child(pmodel)
	add_child(player)
	player.position = Vector3(0, 0.2, 52)

func build_car() -> void:
	car = CharacterBody3D.new()
	var cs = CollisionShape3D.new()
	var sh = BoxShape3D.new()
	sh.size = Vector3(1.9, 1.3, 4.2)
	cs.shape = sh
	cs.position = Vector3(0, 0.8, 0)
	car.add_child(cs)
	car_vis = Gfx.car(true, Color(0.95, 0.96, 0.98))
	car.add_child(car_vis)
	add_child(car)
	car.position = Vector3(8, 0.1, 27)
	car.rotation.y = -PI / 2

func ring_pos(s: float) -> Array:
	var L = 72.5
	s = fposmod(s, 8.0 * L)
	var seg = int(s / (2.0 * L))
	var u = s - seg * 2.0 * L - L
	if seg == 0:
		return [Vector3(u, 0.1, -L), Vector3(1, 0, 0)]
	if seg == 1:
		return [Vector3(L, 0.1, u), Vector3(0, 0, 1)]
	if seg == 2:
		return [Vector3(-u, 0.1, L), Vector3(-1, 0, 0)]
	return [Vector3(-L, 0.1, -u), Vector3(0, 0, -1)]

func build_traffic() -> void:
	var cols = [Color(0.75, 0.15, 0.15), Color(0.17, 0.24, 0.31), Color(0.95, 0.77, 0.06), Color(0.09, 0.63, 0.52)]
	for i in 4:
		var b = AnimatableBody3D.new()
		b.sync_to_physics = true
		var cs = CollisionShape3D.new()
		var sh = BoxShape3D.new()
		sh.size = Vector3(1.9, 1.3, 4.2)
		cs.shape = sh
		cs.position = Vector3(0, 0.8, 0)
		b.add_child(cs)
		var v = Gfx.car(false, cols[i])
		b.add_child(v)
		add_child(b)
		var s0 = i * 145.0
		var rp = ring_pos(s0)
		b.global_position = rp[0]
		b.rotation.y = atan2(-rp[1].x, -rp[1].z)
		traffic.append({"n": b, "v": v, "s": s0})

func move_traffic(dt: float) -> void:
	for t in traffic:
		t.s += 8.0 * dt
		var rp = ring_pos(t.s)
		t.n.global_position = rp[0]
		t.n.rotation.y = lerp_angle(t.n.rotation.y, atan2(-rp[1].x, -rp[1].z), minf(1.0, 3.0 * dt))
		Gfx.car_update(t.v, 8.0, 0.0, dt, false, tt)

func cam_ray() -> void:
	var base = camp.global_position
	var to = base + camp.global_transform.basis.z * cam_dist_want
	var q = PhysicsRayQueryParameters3D.create(base, to, 1, [player.get_rid(), car.get_rid()])
	var hr = get_world_3d().direct_space_state.intersect_ray(q)
	cam_hit = (base.distance_to(hr.position) - 0.35) if not hr.is_empty() else 99.0

func heading() -> float:
	return car.rotation.y if in_car else pmodel.rotation.y

func act_kind() -> String:
	return "" if act_info == null else act_info.k

func mission_text() -> String:
	if active == null:
		return "Заданий нет. Зайдите в участок и подойдите к компьютеру."
	if left() == 0:
		return "Вернитесь к компьютеру в участке и сдайте отчёт."
	var d = player_pos().distance_to(bc(active.m.b))
	return "%s: найдите цель (%d). Район: %s. До зоны: %d м" % [active.m.title, left(), BLOCKS[active.m.b], maxi(0, int(d) - 22)]

func spawn_npc(id: String, pos: Vector3, truth: String, disp: String, shirt_i: int, target: bool, r: RandomNumberGenerator, clue := "") -> Npc:
	var n = Npc.new()
	n.d = {"id": id, "name": FN[r.randi() % FN.size()] + " " + SN[r.randi() % SN.size()], "model": MD[r.randi() % MD.size()], "truth": truth, "disp": disp, "scans": 0, "target": target, "shirt": shirt_i, "info": clue if clue != "" else INFO[r.randi() % INFO.size()]}
	var hairs = [Color("1a1410"), Color("4a3020"), Color("8a6a3a"), Color("b0b0b0"), Color("a0451e")]
	var pantsl = [Color("2b3040"), Color("3b3a55"), Color("4a4036")]
	var skins = [Color("f0c8a0"), Color("e0b48f"), Color("b98560"), Color("7a5236")]
	n.model = Gfx.human(SH[shirt_i][1], pantsl[r.randi() % 3], hairs[r.randi() % 5], skins[r.randi() % 4], false, r.randf() < 0.45, r.randi() % 3)
	n.add_child(n.model)
	n.tag = Label3D.new()
	n.tag.text = "проверен"
	n.tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	n.tag.pixel_size = 0.006
	n.tag.font_size = 48
	n.tag.position = Vector3(0, 2.1, 0)
	n.tag.visible = false
	n.add_child(n.tag)
	add_child(n)
	n.position = pos
	n.home = pos
	n.goal = pos
	npcs.append(n)
	return n

func side_pos(c: Vector3, r: RandomNumberGenerator) -> Array:
	var t = r.randf_range(-12, 12)
	var side = r.randi() % 4
	var p = Vector3(t, 0, 15) if side == 0 else Vector3(t, 0, -15) if side == 1 else Vector3(15, 0, t) if side == 2 else Vector3(-15, 0, t)
	var along = Vector3.RIGHT if side < 2 else Vector3.BACK
	return [c + p, along]

func place_npc(n: Npc, sp: Array) -> void:
	n.position = sp[0]
	n.home = sp[0]
	n.goal = sp[0]
	n.along = sp[1]
	n.across = Vector3.BACK if sp[1] == Vector3.RIGHT else Vector3.RIGHT

func build_civilians() -> void:
	var r = RandomNumberGenerator.new()
	r.seed = 777
	for i in 9:
		if i == 7:
			continue
		for k in 2:
			var t = r.randf()
			var tr = "on" if t < 0.25 else "off" if t < 0.5 else "none"
			var q = r.randf()
			var dp = "sus" if q < 0.12 else "unknown" if q < 0.22 else tr
			var n = spawn_npc("c%d_%d" % [i, k], Vector3.ZERO, tr, dp, r.randi() % 6, false, r)
			place_npc(n, side_pos(bc(i), r))

# ---------- цикл ----------
func _physics_process(dt: float) -> void:
	if paused:
		return
	cam_ray()
	move_traffic(dt)
	var inp: Vector2 = ui.joy
	inp += Vector2(int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A)), int(Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_W)))
	inp = inp.limit_length(1.0)
	if not in_car:
		var dir = Basis(Vector3.UP, yaw) * Vector3(inp.x, 0, inp.y)
		var il = inp.length()
		var ws = 0.0 if il < 0.08 else (2.4 if il < 0.55 else 2.4 + (il - 0.55) / 0.45 * 4.0)
		if il > 0.01:
			dir = dir.normalized()
		player.velocity.x = dir.x * ws
		player.velocity.z = dir.z * ws
		player.velocity.y = 0.0 if player.is_on_floor() else player.velocity.y - 20 * dt
		player.move_and_slide()
		if ws > 0.1:
			pmodel.rotation.y = lerp_angle(pmodel.rotation.y, atan2(-dir.x, -dir.z), 12 * dt)
		Gfx.animate(pmodel, Vector2(player.velocity.x, player.velocity.z).length(), dt)
	else:
		var thr = -inp.y
		if thr > 0.1:
			speed = move_toward(speed, 22.0 * thr, 14 * dt)
		elif thr < -0.1:
			speed = move_toward(speed, 8.0 * thr, 20 * dt)
		else:
			speed = move_toward(speed, 0, 8 * dt)
		car.rotation.y -= inp.x * 1.6 * dt * clampf(speed / 5.0, -1.0, 1.0)
		var f = -car.global_transform.basis.z
		car.velocity.x = f.x * speed
		car.velocity.z = f.z * speed
		car.velocity.y = 0.0 if car.is_on_floor() else car.velocity.y - 20 * dt
		car.move_and_slide()
		if car.get_slide_collision_count() > 0 and absf(speed) > 3:
			speed *= 0.4

func _process(dt: float) -> void:
	tt += dt
	Gfx.car_update(car_vis, speed if in_car else 0.0, ui.joy.x if in_car else 0.0, dt, in_car, tt)
	env_nodes.clouds.global_position = Vector3(cam.global_position.x, 230, cam.global_position.z)
	if not paused:
		yaw -= ui.look.x * 0.005
		pitch = clampf(pitch - ui.look.y * 0.004, -0.9, 0.1)
		ui.look = Vector2.ZERO
		if in_car and absf(speed) > 2.0:
			yaw = lerp_angle(yaw, car.rotation.y, 1.2 * dt)
		var tgt = player_pos()
		camp.global_position = camp.global_position.lerp(tgt + Vector3(0, 1.6, 0), minf(1.0, 10 * dt))
		camp.rotation = Vector3(pitch, yaw, 0)
		cam_dist_want = 8.0 if in_car else 4.6
		cam.position.z = lerpf(cam.position.z, maxf(1.0, minf(cam_dist_want, cam_hit)), minf(1.0, 8.0 * dt))
		var tf = 68.0 + clampf(absf(speed) / 22.0, 0.0, 1.0) * 14.0 if in_car else 68.0
		cam.fov = lerpf(cam.fov, tf, minf(1.0, 3.0 * dt))
		for n in npcs:
			if n.frozen:
				Gfx.animate(n.model, 0.0, dt)
				continue
			if n.position.distance_to(n.goal) < 0.3 and randf() < 0.02:
				n.goal = n.home + n.along * randf_range(-5, 5) + n.across * randf_range(-2, 2)
			var v = n.goal - n.position
			var sp = 0.0
			if v.length() > 0.3:
				n.position += v.normalized() * 1.2 * dt
				n.model.rotation.y = lerp_angle(n.model.rotation.y, atan2(-v.x, -v.z), 8 * dt)
				sp = 1.2
			Gfx.animate(n.model, sp, dt)
		if active != null:
			active.left -= dt
			if active.left <= 0:
				fail_mission("время истекло")
	act_info = find_action()

func find_action():
	if paused:
		return null
	if in_car:
		return {"k": "exit", "l": "Выйти"}
	var p = player.global_position
	var best = null
	var bd = 99.0
	var dpc = p.distance_to(PC_POS)
	if dpc < 3.2:
		best = {"k": "pc", "l": "Компьютер"}
		bd = dpc
	var dc = p.distance_to(car.global_position)
	if dc < 3.6 and dc < bd:
		best = {"k": "car", "l": "Сесть в машину"}
		bd = dc
	for n in npcs:
		var dn = p.distance_to(n.global_position)
		if dn < 2.5 and dn < bd:
			best = {"k": "npc", "n": n, "l": "Проверен" if S.resolved.has(n.d.id) else "Остановить"}
			bd = dn
	return best

func action_label() -> String:
	return "" if act_info == null else act_info.l

func do_action() -> void:
	if act_info == null:
		return
	match act_info.k:
		"pc":
			ui.show_pc(0)
		"car":
			in_car = true
			player.visible = false
			pcol.disabled = true
			speed = 0.0
		"exit":
			in_car = false
			speed = 0.0
			player.global_position = car.global_position + car.global_transform.basis.x * -2.4 + Vector3(0, 0.3, 0)
			player.velocity = Vector3.ZERO
			player.visible = true
			pcol.disabled = false
		"npc":
			var n = act_info.n
			n.frozen = true
			cur_npc = n
			var dv = player.global_position - n.global_position
			n.model.rotation.y = atan2(-dv.x, -dv.z)
			ui.show_phone(n)

func release_npc() -> void:
	if cur_npc != null:
		cur_npc.frozen = false
		cur_npc = null

# ---------- проверка VPN (игровая условность, без реальных сетевых данных) ----------
func scan(n) -> String:
	n.d.scans += 1
	if n.d.scans == 1:
		S.stats.chk += 1
	if n.d.scans > 1 and (n.d.disp == "sus" or n.d.disp == "unknown"):
		n.d.disp = n.d.truth
	if not S.db.has(n.d.id):
		S.db[n.d.id] = {"name": n.d.name, "model": n.d.model, "st": n.d.disp, "dec": ""}
	S.db[n.d.id].st = n.d.disp
	return n.d.disp

func decide(fine: bool) -> void:
	var n = cur_npc
	if n == null:
		return
	var ok = (fine == (n.d.truth == "on"))
	S.resolved[n.d.id] = true
	S.db[n.d.id].dec = "штраф" if fine else "отпущен"
	if n.d.truth == "on":
		S.stats.vpn += 1
	else:
		S.stats.clean += 1
	if fine:
		S.stats.fines += 1
		S.fines.push_front({"name": n.d.name, "amt": 500, "st": "активен", "ok": ok})
		if ok:
			S.cash += 500
			S.rep += 5
		else:
			S.rep -= 8
	else:
		S.rep += 2 if ok else -3
	if not ok:
		S.stats.wrong += 1
	n.tag.visible = true
	release_npc()
	var msg = "Верное решение" if ok else "Ошибочное решение: репутация снижена"
	if active != null:
		if n.d.target:
			if ok:
				active.res.append(n.d.id)
			else:
				save_game()
				fail_mission("ошибка по цели")
				return
		elif not ok:
			active.wrong += 1
			if active.wrong >= 2:
				save_game()
				fail_mission("слишком много ошибок")
				return
		if left() == 0:
			msg += ". Цели проверены — вернитесь к компьютеру"
	ui.toast(msg)
	save_game()

func appeal(i: int) -> void:
	var f = S.fines[i]
	if f.ok:
		ui.toast("Жалоба отклонена: нарушение подтверждено")
		return
	f.st = "отменён"
	S.rep += 4
	ui.toast("Штраф отменён, репутация частично восстановлена")
	save_game()

# ---------- миссии ----------
func offers() -> Array:
	var l = MISSIONS.filter(func(m): return not S.done.has(m.id))
	return l.slice(0, 1)

func left() -> int:
	if active == null:
		return 0
	var c = 0
	for id in active.tids:
		if not active.res.has(id):
			c += 1
	return c

func hint_text(m, shirt_i) -> String:
	var t = "Район: " + BLOCKS[m.b] + "."
	if m.acc >= 2:
		t += " Гражданин в куртке " + SH[shirt_i][0] + " расцветки."
	if m.acc >= 3:
		t += " Последнее местоположение отмечено жёлтым маяком."
	return t

func start_mission(id) -> void:
	var m = null
	for x in offers():
		if x.id == id:
			m = x
	if m == null or active != null:
		return
	var r = RandomNumberGenerator.new()
	r.seed = m.id * 101
	var shirt_t = r.randi() % 6
	active = {"m": m, "wrong": 0, "left": float(m.tm), "res": [], "tids": [], "nodes": [], "shirt": shirt_t}
	var c = bc(m.b)
	var truth = "off" if m.tw == "false" else "on"
	var nt = 1 if m.tw == "false" else m.on
	var first = null
	for i in nt:
		var dp = "sus" if (truth == "on" and r.randf() < 0.3) else truth
		var n = spawn_npc("t%d" % i, Vector3.ZERO, truth, dp, shirt_t, true, r, m.clue)
		place_npc(n, side_pos(c, r))
		active.tids.append(n.d.id)
		active.nodes.append(n)
		if first == null:
			first = n
	for i in 5:
		var si = (shirt_t + 1 + r.randi() % 5) % 6
		var tr = ["off", "none", "none", "on"][r.randi() % 4]
		var n2 = spawn_npc("d%d" % i, Vector3.ZERO, tr, tr, si, false, r)
		place_npc(n2, side_pos(c, r))
		active.nodes.append(n2)
	zone = Node3D.new()
	var disc = MeshInstance3D.new()
	var cm = CylinderMesh.new()
	cm.top_radius = 22
	cm.bottom_radius = 22
	cm.height = 0.2
	disc.mesh = cm
	var zm = mat(Color(0.22, 0.74, 0.97, 0.25))
	zm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc.material_override = zm
	disc.position = Vector3(0, 0.2, 0)
	zone.add_child(disc)
	mbox(zone, Vector3(0, 30, 0), Vector3(0.6, 60, 0.6), Color("38bdf8"), false, true)
	if m.acc >= 3 and first != null:
		mbox(zone, first.home - c + Vector3(r.randf_range(-3, 3), 1.5, r.randf_range(-3, 3)), Vector3(0.4, 3, 0.4), Color("fbbf24"), false, true)
	add_child(zone)
	zone.position = c
	ui.close_panel()
	ui.show_dialog("Диспетчер Орлов", m.title + ". " + m.desc + "\n" + hint_text(m, shirt_t) + "\nВремя: " + str(m.tm) + " с.")
	save_game()

func clear_mission_nodes() -> void:
	if active != null:
		for n in active.nodes:
			npcs.erase(n)
			n.queue_free()
	if zone != null:
		zone.queue_free()
		zone = null
	release_npc()

func fail_mission(why: String) -> void:
	if active == null:
		return
	S.rep -= 10
	S.archive.push_front("Провал «" + active.m.title + "»: " + why)
	clear_mission_nodes()
	active = null
	ui.close_panel()
	ui.toast("Задание провалено: " + why)
	save_game()

func cancel_mission() -> void:
	fail_mission("задание отменено")

func finish_mission() -> void:
	if active == null or left() > 0:
		return
	var m = active.m
	S.cash += m.rw
	S.rep += 10 + m.df * 3
	S.stats.miss += 1
	S.done.append(m.id)
	S.archive.push_front("«" + m.title + "»: " + m.story + " (" + m.clue + ")")
	clear_mission_nodes()
	active = null
	save_game()
	ui.show_dialog("Задание выполнено", m.story + "\nНаграда: " + str(m.rw) + " кр.")

func rank() -> String:
	if S.rep >= 100:
		return "Капитан"
	if S.rep >= 50:
		return "Лейтенант"
	if S.rep >= 15:
		return "Сержант"
	if S.rep >= 0:
		return "Патрульный"
	return "Под надзором"

func hud_text() -> String:
	var o = ""
	if active == null:
		o = "Заданий нет. Зайдите в участок и подойдите к компьютеру."
	elif left() == 0:
		o = "Вернитесь к компьютеру в участке и сдайте отчёт."
	else:
		var d = player_pos().distance_to(bc(active.m.b))
		o = "%s: найдите цель (%d). Район: %s. До зоны: %d м" % [active.m.title, left(), BLOCKS[active.m.b], maxi(0, int(d) - 22)]
	var extra = (" | %d с | ошибки %d/2" % [int(active.left), active.wrong]) if active != null else ""
	return "%s | реп. %d | %d кр.%s\n%s" % [rank(), S.rep, S.cash, extra, o]

# ---------- сохранение ----------
func save_game() -> void:
	var f = FileAccess.open("user://save.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(S))

func load_game() -> void:
	if not FileAccess.file_exists("user://save.json"):
		return
	var f = FileAccess.open("user://save.json", FileAccess.READ)
	var j = JSON.parse_string(f.get_as_text())
	if typeof(j) == TYPE_DICTIONARY:
		for k in j:
			S[k] = j[k]