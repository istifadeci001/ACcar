extends Node3D
const SPAWN := Vector3(6.5,49.8,-22.4)
var car := CharacterBody3D.new()
var cam := Camera3D.new()
var speed := 0.0
var touches := {}
var loaded := false
var roads: Array = []
var pads := {}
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
	build_car()
	car.position = SPAWN
	car.floor_snap_length = 1.0
	add_child(car)
	cam.far = 1500
	add_child(cam)
	cam.position = SPAWN + Vector3(0, 4, 9)
	await get_tree().physics_frame
	await get_tree().physics_frame
	roads = JSON.parse_string(FileAccess.get_file_as_string("res://assets/roads.json"))
	build_houses()
	build_ui()
	info.text = ""
	go_to(Vector2(SPAWN.x, SPAWN.z))
	loaded = true
	var extra = load("res://extras.gd").new()
	extra.game = self
	add_child(extra)

func fit(path: String, length: float, wheel := false) -> Node3D:
	var holder := Node3D.new()
	var m: Node3D = load(path).instantiate()
	holder.add_child(m)
	var box := bounds(holder)
	if not wheel and box.size.x > box.size.z:
		m.rotation.y = PI / 2
		box = bounds(holder)
	m.scale *= length / (max(box.size.x, box.size.y, box.size.z) if wheel else box.size.z)
	m.position -= bounds(holder).get_center()
	return holder

func bounds(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var t: Transform3D = mi.transform
		var p = mi.get_parent()
		while p != root:
			t = p.transform * t
			p = p.get_parent()
		var box: AABB = t * mi.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out

func build_car(body_path := "res://assets/car.glb", wheel_path := "res://assets/wheel.glb"):
	if car.has_node("shell"):
		var old := car.get_node("shell")
		car.remove_child(old)
		old.queue_free()
	var shell := Node3D.new()
	shell.name = "shell"
	shell.rotation.y = PI
	car.add_child(shell)
	var body := fit(body_path, 4.55)
	body.position.y = bounds(body).size.y / 2 + 0.2
	shell.add_child(body)
	for x in [0.85, -0.85]:
		for z in [1.375, -1.375]:
			var w := fit(wheel_path, 0.7, true)
			var d := bounds(w).size
			var side := Node3D.new()
			side.add_child(w)
			if d.z < d.x and d.z < d.y: w.rotation.y = PI / 2
			elif d.y < d.x: w.rotation.z = PI / 2
			side.position = Vector3(x, 0.35, z)
			if x < 0: side.rotation.y = PI
			shell.add_child(side)

func ground(x: float, z: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 300, z), Vector3(x, -100, z))
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.position.y if hit else 40.0

func go_to(target: Vector2):
	var best := target
	var dist := INF
	var dir := Vector2(0, -1)
	for r in roads:
		for i in range(1, r.size()):
			var a := Vector2(r[i - 1][0], r[i - 1][1])
			var b := Vector2(r[i][0], r[i][1])
			var p := Geometry2D.get_closest_point_to_segment(target, a, b)
			if p.distance_squared_to(target) < dist:
				dist = p.distance_squared_to(target)
				best = p
				dir = (b - a).normalized()
	car.position = Vector3(best.x, ground(best.x, best.y) + 1.0, best.y)
	car.rotation.y = atan2(-dir.x, -dir.y)
	car.velocity = Vector3.ZERO
	cam.position = car.position + car.basis.z * 9.0 + Vector3(0, 4, 0)

func build_houses():
	var used := {}
	for r in roads:
		for i in range(1, r.size()):
			var a := Vector2(r[i - 1][0], r[i - 1][1])
			var b := Vector2(r[i][0], r[i][1])
			for k in int(a.distance_to(b) / 4.0) + 2:
				var q := a.move_toward(b, k * 4.0)
				used[Vector2i(floori(q.x / 8), floori(q.y / 8))] = true
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	img.fill(Color(0.82, 0.74, 0.6))
	img.fill_rect(Rect2i(16, 14, 32, 36), Color.WHITE)
	img.fill_rect(Rect2i(19, 17, 26, 30), Color(0.2, 0.3, 0.4))
	var wall := StandardMaterial3D.new()
	wall.albedo_texture = ImageTexture.create_from_image(img)
	wall.uv1_triplanar = true
	wall.uv1_world_triplanar = true
	wall.uv1_scale = Vector3.ONE / 3.0
	var box := BoxMesh.new()
	box.size = Vector3(8, 6, 8)
	box.material = wall
	var roof := PrismMesh.new()
	roof.size = Vector3(8.8, 2.4, 8.8)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.55, 0.22, 0.15)
	roof.material = red
	for r in roads:
		for i in range(1, r.size()):
			var a := Vector2(r[i - 1][0], r[i - 1][1])
			var b := Vector2(r[i][0], r[i][1])
			var d := (b - a).normalized()
			for k in range(1, int(a.distance_to(b) / 16.0)):
				for off in [-13.0, 13.0]:
					var p: Vector2 = a + d * k * 16.0 + d.orthogonal() * off
					var cell := Vector2i(floori(p.x / 8), floori(p.y / 8))
					if used.has(cell): continue
					used[cell] = true
					var y := ground(p.x, p.y)
					for part in [[box, 3.0], [roof, 7.2]]:
						var mi := MeshInstance3D.new()
						mi.mesh = part[0]
						mi.position = Vector3(p.x, y + part[1], p.y)
						mi.rotation.y = atan2(d.x, d.y)
						mi.visibility_range_end = 250.0
						add_child(mi)

func button(parent: Node, text: String, pos: Vector2, size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = size
	b.add_theme_font_size_override("font_size", 30)
	parent.add_child(b)
	return b

func build_ui():
	var ui := CanvasLayer.new()
	add_child(ui)
	var s := get_viewport().get_visible_rect().size
	for z in [["<", 0.02, 0.72], [">", 0.19, 0.72], ["TORMOZ", 0.64, 0.72], ["QAZ", 0.82, 0.72], ["DRIFT", 0.82, 0.47]]:
		var pad := button(ui, z[0], Vector2(z[1], z[2]) * s, Vector2(0.16, 0.23) * s)
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pads[z[0]] = pad
	var map = load("res://map.gd").new()
	map.size = s
	map.visible = false
	map.game = self
	ui.add_child(map)
	button(ui, "XƏRİTƏ", Vector2(s.x - 220, 20), Vector2(200, 80)).pressed.connect(map.open)
	button(ui, "QARAJ", Vector2(s.x - 220, 110), Vector2(200, 80)).pressed.connect(open_garage)
	button(ui, "RAYONLAR", Vector2(s.x - 220, 200), Vector2(200, 80)).pressed.connect(open_districts)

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
	var drift := Input.is_action_pressed("ui_accept")
	for p in touches.values():
		for n in pads:
			if pads[n].get_global_rect().has_point(p):
				if n == "<": steer = 1.0
				elif n == ">": steer = -1.0
				elif n == "QAZ": gas = true
				elif n == "TORMOZ": brake = true
				else: drift = true
	var forward := -car.basis.z
	var flat := Vector3(car.velocity.x, 0, car.velocity.z)
	speed = flat.dot(forward)
	var side := flat - forward * speed
	if gas: speed = move_toward(speed, 38.0, 10.0 * dt)
	elif brake: speed = move_toward(speed, -8.0, 20.0 * dt)
	else: speed = move_toward(speed, 0.0, 3.0 * dt)
	side *= exp(-(1.2 if drift else 9.0) * dt)
	car.rotate_y(steer * clamp(speed / 10.0, -1.0, 1.0) * (2.4 if drift else 1.4) * dt)
	var move := -car.basis.z * speed + side
	car.velocity.x = move.x
	car.velocity.z = move.z
	car.velocity.y = -1.0 if car.is_on_floor() else car.velocity.y - 20.0 * dt
	car.move_and_slide()
	if car.position.y < -50: go_to(Vector2(SPAWN.x, SPAWN.z))
	var want := car.position + car.basis.z * 9.0 + Vector3(0, 4, 0)
	cam.position = cam.position.lerp(want, min(1.0, 5.0 * dt))
	cam.look_at(car.position + Vector3(0, 1.2, 0))


var garage_layer: CanvasLayer
var district_layer: CanvasLayer

func open_garage():
	if garage_layer: garage_layer.queue_free()
	garage_layer = CanvasLayer.new()
	add_child(garage_layer)
	var panel := ColorRect.new()
	panel.color = Color(0.04,0.06,0.09,0.94)
	panel.position = Vector2(80,70)
	panel.size = Vector2(900,560)
	garage_layer.add_child(panel)
	var title := Label.new()
	title.text = "ACcar QARAJ — MAŞIN SEÇ"
	title.position = Vector2(30,20)
	title.add_theme_font_size_override("font_size",34)
	panel.add_child(title)
	var options = [
		["Standart sedan","res://assets/car.glb","res://assets/wheel.glb"],
		["Toyota Prado","res://assets/prado.glb","res://assets/prado_wheel.glb"],
		["Mercedes AMG","res://assets/amg.glb","res://assets/amg_wheel.glb"],
		["Ferrari 458","res://assets/ferrari_458.glb","res://assets/wheel.glb"]
	]
	for i in range(options.size()):
		var b := button(panel,options[i][0],Vector2(35+(i%2)*420,100+(i/2)*125),Vector2(380,90))
		var item=options[i]
		b.pressed.connect(func():
			build_car(item[1],item[2])
			garage_layer.queue_free()
			garage_layer=null)
	var close := button(panel,"BAĞLA",Vector2(650,450),Vector2(200,70))
	close.pressed.connect(func(): garage_layer.queue_free(); garage_layer=null)

func open_districts():
	if district_layer: district_layer.queue_free()
	district_layer=CanvasLayer.new()
	add_child(district_layer)
	var panel:=ColorRect.new()
	panel.color=Color(0.04,0.06,0.09,0.94)
	panel.position=Vector2(100,80); panel.size=Vector2(850,520)
	district_layer.add_child(panel)
	var title:=Label.new()
	title.text="BAKI — RAYON / ƏRAZİ SEÇİMİ"
	title.position=Vector2(25,20); title.add_theme_font_size_override("font_size",32)
	panel.add_child(title)
	var districts=[
		["Binəqədi",Vector2(-900,650)],
		["Nərimanov",Vector2(900,-500)],
		["Yasamal",Vector2(-350,-650)],
		["Nəsimi",Vector2(300,-250)],
		["Səbail",Vector2(1000,-1200)],
		["Xətai",Vector2(1700,-900)],
		["Nizami",Vector2(2000,200)],
		["Suraxanı",Vector2(2600,900)],
		["Sabunçu",Vector2(3000,1400)],
		["Qaradağ",Vector2(-2500,-2000)]
	]
	for i in range(districts.size()):
		var item=districts[i]
		var b:=button(panel,item[0],Vector2(25+(i%3)*265,95+(i/3)*105),Vector2(235,75))
		b.pressed.connect(func():
			go_to(item[1])
			district_layer.queue_free()
			district_layer=null)
	var close:=button(panel,"BAĞLA",Vector2(620,430),Vector2(180,70))
	close.pressed.connect(func(): district_layer.queue_free(); district_layer=null)
