extends Node3D

const CITY_SIZE := 220.0
const WALK_SPEED := 5.0
var player: CharacterBody3D
var camera: Camera3D
var ui
var move_input := Vector2.ZERO
var citizens: Array[Node3D] = []
var current_citizen: Node3D
var reputation := 0
var checked := 0
var cash := 0
var message := "Патруль начинается. Найдите гражданина."
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.randomize()
	_build_world()
	_build_player()
	_build_citizens()
	ui = load("res://ui.gd").new()
	add_child(ui)
	ui.setup(self)
	_update_hud()

func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = Sky.new()
	e.sky.sky_material = ProceduralSkyMaterial.new()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.62, 0.75)
	e.ambient_light_energy = 0.8
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -25, 0)
	sun.light_energy = 1.15
	add_child(sun)
	_box(self, Vector3(0, -0.3, 0), Vector3(CITY_SIZE, 0.5, CITY_SIZE), Color("314b39"), true)
	for x in [-70.0, -25.0, 25.0, 70.0]:
		_box(self, Vector3(x, -0.02, 0), Vector3(12, 0.08, CITY_SIZE), Color("343a46"), false)
	for z in [-70.0, -25.0, 25.0, 70.0]:
		_box(self, Vector3(0, -0.01, z), Vector3(CITY_SIZE, 0.08, 12), Color("343a46"), false)
	var palette := [Color("53657b"), Color("75665b"), Color("526f70"), Color("746276"), Color("69775d")]
	for x in [-92.0, -46.0, 0.0, 46.0, 92.0]:
		for z in [-92.0, -46.0, 0.0, 46.0, 92.0]:
			if absf(x) < 20.0 or absf(z) < 20.0:
				continue
			var h := rng.randf_range(9.0, 25.0)
			var col: Color = palette[rng.randi_range(0, palette.size() - 1)]
			_box(self, Vector3(x, h / 2.0, z), Vector3(rng.randf_range(17, 24), h, rng.randf_range(17, 24)), col, true)
			_box(self, Vector3(x, h + 0.25, z), Vector3(18, 0.5, 18), Color("273344"), false)
	_build_station()

func _build_station() -> void:
	_box(self, Vector3(0, 2.0, 52), Vector3(20, 4, 14), Color("dce5ef"), true)
	_box(self, Vector3(0, 4.2, 52), Vector3(21, 0.5, 15), Color("173a73"), false)
	_box(self, Vector3(0, 2.2, 44.8), Vector3(6, 2.8, 0.2), Color("162a45"), false)
	var sign := Label3D.new()
	sign.text = "ПОЛИЦИЯ"
	sign.font_size = 100
	sign.pixel_size = 0.012
	sign.modulate = Color("38bdf8")
	sign.position = Vector3(0, 3.8, 44.55)
	sign.rotation.y = PI
	add_child(sign)

func _box(parent: Node, pos: Vector3, size: Vector3, color: Color, solid: bool) -> void:
	var root: Node3D
	if solid:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.add_child(shape)
		root = body
	else:
		root = Node3D.new()
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material_override = material
	root.add_child(mesh)
	root.position = pos
	parent.add_child(root)

func _build_player() -> void:
	player = CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.38
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	player.add_child(shape)
	_box(player, Vector3(0, 1.15, 0), Vector3(0.65, 0.85, 0.38), Color("2563a6"), false)
	_box(player, Vector3(0, 1.72, 0), Vector3(0.38, 0.38, 0.38), Color("d6a985"), false)
	add_child(player)
	player.position = Vector3(0, 0.1, 34)
	camera = Camera3D.new()
	camera.position = Vector3(0, 4.2, 7.5)
	camera.rotation_degrees.x = -18
	camera.current = true
	player.add_child(camera)

func _build_citizens() -> void:
	for i in range(18):
		var npc := Node3D.new()
		var body := MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.35
		capsule.height = 1.65
		body.mesh = capsule
		var m := StandardMaterial3D.new()
		m.albedo_color = [Color("c77b4b"), Color("3b82a8"), Color("7d6a9c"), Color("b0a15e")][i % 4]
		body.material_override = m
		npc.add_child(body)
		var head := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.23
		head.mesh = sphere
		head.position.y = 0.95
		var hm := StandardMaterial3D.new()
		hm.albedo_color = Color("d7ae91")
		head.material_override = hm
		npc.add_child(head)
		add_child(npc)
		var angle := TAU * float(i) / 18.0
		npc.position = Vector3(cos(angle) * rng.randf_range(35, 85), 0.85, sin(angle) * rng.randf_range(35, 85))
		npc.set_meta("suspicious", rng.randf() < 0.35)
		npc.set_meta("checked", false)
		citizens.append(npc)

func _physics_process(delta: float) -> void:
	var input := move_input
	input += Vector2(
		int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A)),
		int(Input.is_key_pressed(KEY_S)) - int(Input.is_key_pressed(KEY_W))
	)
	input = input.limit_length(1.0)
	var direction := Vector3(input.x, 0, input.y)
	player.velocity.x = direction.x * WALK_SPEED
	player.velocity.z = direction.z * WALK_SPEED
	if not player.is_on_floor():
		player.velocity.y -= 22.0 * delta
	else:
		player.velocity.y = 0
	player.move_and_slide()
	if direction.length() > 0.1:
		player.rotation.y = lerp_angle(player.rotation.y, atan2(-direction.x, -direction.z), 10.0 * delta)
	_find_nearest()

func _find_nearest() -> void:
	current_citizen = null
	var best := 3.2
	for npc in citizens:
		if bool(npc.get_meta("checked")):
			continue
		var d := player.global_position.distance_to(npc.global_position)
		if d < best:
			best = d
			current_citizen = npc
	if ui != null:
		ui.set_action_enabled(current_citizen != null)

func interact() -> void:
	if current_citizen == null:
		message = "Подойдите ближе к гражданину."
		_update_hud()
		return
	var suspicious := bool(current_citizen.get_meta("suspicious"))
	current_citizen.set_meta("checked", true)
	current_citizen.visible = false
	checked += 1
	if suspicious:
		reputation += 5
		cash += 250
		message = "Проверка завершена: нарушение подтверждено. +5 репутации, +250 кр."
	else:
		reputation += 2
		message = "Проверка завершена: нарушений нет. +2 репутации."
	_find_nearest()
	_update_hud()

func _update_hud() -> void:
	if ui != null:
		ui.update_status("POLICE LIFE  •  CITY PATROL\nРепутация: %d   Деньги: %d кр.   Проверено: %d/18\n%s" % [reputation, cash, checked, message])
