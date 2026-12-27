extends Node
var game
var engine := AudioStreamPlayer.new()
var squeal := AudioStreamPlayer.new()
var speedo := Label.new()
var mini := Control.new()
var rain := CPUParticles3D.new()
var sun: DirectionalLight3D
var env: Environment
var view := 0
var night := false
var prado := false
var traffic := []
var skids := []
var skid_mesh := BoxMesh.new()

func _ready():
	for a in [[engine, "res://audio/engine.wav"], [squeal, "res://audio/squeal.wav"]]:
		a[0].stream = load(a[1])
		add_child(a[0])
		a[0].finished.connect(a[0].play)
	engine.play()
	sun = game.find_children("*", "DirectionalLight3D", false, false)[0]
	env = game.find_children("*", "WorldEnvironment", false, false)[0].environment
	var ui := CanvasLayer.new()
	add_child(ui)
	var s := get_viewport().get_visible_rect().size
	speedo.position = Vector2(s.x * 0.43, s.y - 90)
	speedo.add_theme_font_size_override("font_size", 44)
	ui.add_child(speedo)
	mini.position = Vector2(20, 20)
	mini.size = Vector2(220, 220)
	mini.clip_contents = true
	mini.draw.connect(draw_mini)
	ui.add_child(mini)
	var x := s.x - 220.0
	for b in [["KAMERA", camera], ["GECƏ", day_night], ["YAĞIŞ", weather], ["MAŞIN", swap]]:
		game.button(ui, b[0], Vector2(x, 110 + 80 * [camera, day_night, weather, swap].find(b[1])), Vector2(200, 70)).pressed.connect(b[1])
	rain.amount = 700
	rain.lifetime = 0.8
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(20, 1, 20)
	rain.direction = Vector3.DOWN
	rain.initial_velocity_min = 25.0
	rain.initial_velocity_max = 30.0
	var drop := BoxMesh.new()
	drop.size = Vector3(0.02, 0.5, 0.02)
	rain.mesh = drop
	rain.emitting = false
	game.add_child(rain)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.03, 0.03, 0.03)
	skid_mesh.size = Vector3(0.25, 0.02, 0.8)
	skid_mesh.material = black
	for i in 8:
		var road: Array = game.roads[(i * 37) % game.roads.size()]
		var node: Node3D = game.fit("res://assets/car.glb", 4.55)
		game.add_child(node)
		traffic.append({"node": node, "road": road, "i": 1, "dir": 1, "pos": Vector2(road[0][0], road[0][1])})

func camera():
	view = (view + 1) % 3

func day_night():
	night = not night
	sun.light_energy = 0.08 if night else 1.0
	env.background_energy_multiplier = 0.08 if night else 1.0

func weather():
	rain.emitting = not rain.emitting
	env.fog_density = 0.006 if rain.emitting else 0.0012

func swap():
	prado = not prado
	if prado: game.build_car("res://assets/prado.glb", "res://assets/prado_wheel.glb")
	else: game.build_car()

func draw_mini():
	mini.draw_rect(Rect2(Vector2.ZERO, mini.size), Color(0, 0, 0, 0.6))
	var at := Vector2(game.car.position.x, game.car.position.z)
	for r in game.roads:
		for i in range(1, r.size()):
			var a := Vector2(r[i - 1][0], r[i - 1][1])
			if a.distance_squared_to(at) < 40000.0:
				mini.draw_line((a - at) * 0.8 + mini.size / 2, (Vector2(r[i][0], r[i][1]) - at) * 0.8 + mini.size / 2, Color.WHITE, 3.0)
	mini.draw_circle(mini.size / 2, 6, Color.RED)

func _process(dt):
	var car: CharacterBody3D = game.car
	var forward := -car.basis.z
	var flat := Vector3(car.velocity.x, 0, car.velocity.z)
	var v := flat.dot(forward)
	var kmh := absf(v) * 3.6
	var gear := clampi(int(kmh / 30.0) + 1, 1, 5)
	speedo.text = "%d km/s  %s" % [kmh, "R" if v < -0.5 else "D%d" % gear]
	engine.pitch_scale = 0.8 + clampf(fmod(kmh, 30.0) / 30.0 + gear * 0.15, 0.0, 1.6)
	mini.queue_redraw()
	rain.position = car.position + Vector3(0, 12, 0)
	var drifting := (flat - forward * v).length() > 3.0 and car.is_on_floor()
	if drifting and not squeal.playing: squeal.play()
	if not drifting: squeal.stop()
	if drifting:
		for x in [-0.85, 0.85]:
			var mark := MeshInstance3D.new()
			mark.mesh = skid_mesh
			mark.transform = car.transform * Transform3D(Basis(), Vector3(x, 0.03, 1.375))
			game.add_child(mark)
			skids.append(mark)
		while skids.size() > 300:
			skids.pop_front().queue_free()
	if view == 1:
		game.cam.position = car.position + forward * 0.6 + Vector3(0, 1.6, 0)
		game.cam.look_at(game.cam.position + forward)
	elif view == 2:
		game.cam.position = car.position + Vector3(0, 35, 12)
		game.cam.look_at(car.position)
	for t in traffic:
		var goal := Vector2(t.road[t.i][0], t.road[t.i][1])
		var before: Vector2 = t.pos
		t.pos = before.move_toward(goal, 9.0 * dt)
		if t.pos == goal:
			if t.i + t.dir < 0 or t.i + t.dir >= t.road.size(): t.dir = -t.dir
			t.i += t.dir
		if t.pos.distance_to(Vector2(car.position.x, car.position.z)) > 250.0:
			t.node.hide()
			continue
		t.node.show()
		t.node.position = Vector3(t.pos.x, game.ground(t.pos.x, t.pos.y) + 0.7, t.pos.y)
		var d: Vector2 = t.pos - before
		if d.length() > 0.001: t.node.rotation.y = atan2(d.x, d.y)
