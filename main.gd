extends Node3D
const SPAWN := Vector3(6.5,49.8,-22.4)
var car := CharacterBody3D.new()
var cam := Camera3D.new()
var speed := 0.0
var touches := {}
var loaded := false
var info := Label.new()

func _ready():
	var first := CanvasLayer.new()
	add_child(first)
	info.position = Vector2(40, 80)
	info.add_theme_font_size_override("font_size", 36)
	info.text = "Yüklənir..."
	first.add_child(info)
	await get_tree().process_frame
	await get_tree().process_frame
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_density = 0.0012
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120
	add_child(sun)
	for t in ["X0_Y0", "X1_Y0", "X2_Y0", "X0_Y1", "X1_Y1", "X2_Y1"]:
		info.text = "Yüklənir: " + t
		await get_tree().process_frame
		var res = load("res://assets/Tile_%s.glb" % t)
		if res == null:
			info.text = "Xəritə faylı tapılmadı: " + t
			return
		var tile = res.instantiate()
		add_child(tile)
		for m in tile.find_children("*", "MeshInstance3D", true, false):
			var n := String(m.name)
			if n.begins_with("Terrain") or n.begins_with("Roads") or n.begins_with("Buildings_Walls"):
				m.create_trimesh_collision()
	var col := CollisionShape3D.new()
	col.shape = SphereShape3D.new()
	col.shape.radius = 0.9
	col.position.y = 0.9
	car.add_child(col)
	part(Vector3(1.9, 0.6, 4.4), Vector3(0, 0.7, 0), Color(0.03, 0.03, 0.04))
	part(Vector3(1.7, 0.55, 2.2), Vector3(0, 1.25, 0.2), Color(0.1, 0.14, 0.18))
	for x in [-0.95, 0.95]:
		for z in [-1.4, 1.4]:
			part(Vector3(0.3, 0.7, 0.7), Vector3(x, 0.38, z), Color(0.02, 0.02, 0.02))
	car.position = SPAWN
	car.floor_snap_length = 1.0
	add_child(car)
	cam.far = 1500
	add_child(cam)
	cam.position = SPAWN + Vector3(0, 4, 9)
	var ui := CanvasLayer.new()
	add_child(ui)
	var help := Label.new()
	help.text = "Sol: < >     Sağ: Tormoz | Qaz"
	help.position = Vector2(20, 20)
	ui.add_child(help)
	info.text = ""
	loaded = true

func part(size: Vector3, pos: Vector3, color: Color):
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.5
	mat.roughness = 0.25
	box.material = mat
	mi.mesh = box
	mi.position = pos
	car.add_child(mi)

func _input(e):
	if e is InputEventScreenTouch:
		if e.pressed:
			touches[e.index] = e.position
		else:
			touches.erase(e.index)
	elif e is InputEventScreenDrag:
		touches[e.index] = e.position

func _physics_process(dt):
	if not loaded:
		return
	var gas := Input.is_action_pressed("ui_up")
	var brake := Input.is_action_pressed("ui_down")
	var steer := Input.get_axis("ui_right", "ui_left")
	var w := get_viewport().get_visible_rect().size.x
	for p in touches.values():
		if p.x < w * 0.2: steer = 1.0
		elif p.x < w * 0.45: steer = -1.0
		elif p.x > w * 0.75: gas = true
		elif p.x > w * 0.55: brake = true
	if gas: speed = move_toward(speed, 30.0, 8.0 * dt)
	elif brake: speed = move_toward(speed, -6.0, 18.0 * dt)
	else: speed = move_toward(speed, 0.0, 3.0 * dt)
	car.rotate_y(steer * clamp(speed / 12.0, -1.0, 1.0) * 1.3 * dt)
	var forward := -car.global_transform.basis.z
	car.velocity.x = forward.x * speed
	car.velocity.z = forward.z * speed
	car.velocity.y = -1.0 if car.is_on_floor() else car.velocity.y - 20.0 * dt
	car.move_and_slide()
	if car.position.y < -50:
		car.position = SPAWN
		speed = 0.0
	var want := car.position - forward * 9.0 + Vector3(0, 4, 0)
	cam.position = cam.position.lerp(want, min(1.0, 6.0 * dt))
	cam.look_at(car.position + Vector3(0, 1.2, 0))
