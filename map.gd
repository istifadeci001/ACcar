extends Control
var game
var zoom := 0.3
var center := Vector2.ZERO
var moved := 0.0
var query := LineEdit.new()
var http := HTTPRequest.new()

func _ready():
	add_child(http)
	http.request_completed.connect(found)
	query.placeholder_text = "Məkan axtar"
	query.position = Vector2(20, 20)
	query.size = Vector2(520, 70)
	add_child(query)
	game.button(self, "Axtar", Vector2(550, 20), Vector2(150, 70)).pressed.connect(search)
	game.button(self, "+", Vector2(20, 110), Vector2(80, 80)).pressed.connect(scale_map.bind(1.4))
	game.button(self, "-", Vector2(20, 200), Vector2(80, 80)).pressed.connect(scale_map.bind(0.7))
	game.button(self, "Bağla", Vector2(20, 290), Vector2(140, 80)).pressed.connect(hide)

func open():
	center = Vector2(game.car.position.x, game.car.position.z)
	show()
	queue_redraw()

func scale_map(k: float):
	zoom *= k
	queue_redraw()

func _draw():
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.13, 0.17))
	for r in game.roads:
		var pts := PackedVector2Array()
		for p in r:
			pts.append((Vector2(p[0], p[1]) - center) * zoom + size / 2)
		draw_polyline(pts, Color(0.75, 0.75, 0.75), 3.0)
	draw_circle((Vector2(game.car.position.x, game.car.position.z) - center) * zoom + size / 2, 10, Color.RED)

func _gui_input(e):
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			moved = 0.0
		elif moved < 20.0:
			game.go_to((e.position - size / 2) / zoom + center)
			hide()
	elif e is InputEventMouseMotion and e.button_mask != 0:
		moved += e.relative.length()
		center -= e.relative / zoom
		queue_redraw()

func search():
	var url := "https://nominatim.openstreetmap.org/search?format=json&limit=1&bounded=1&viewbox=49.803,40.490,49.859,40.457&q=" + query.text.uri_encode()
	http.request(url, ["User-Agent: ACcar-game/1.0"])

func found(_result, code, _headers, body):
	var data = JSON.parse_string(body.get_string_from_utf8()) if code == 200 else null
	if data == null or data.is_empty():
		query.text = ""
		query.placeholder_text = "Tapılmadı"
		return
	var x: float = (float(data[0].lon) - 49.83093) * 111320.0 * cos(deg_to_rad(40.47366))
	var z: float = -(float(data[0].lat) - 40.47366) * 111320.0
	game.go_to(Vector2(x, z))
	hide()
