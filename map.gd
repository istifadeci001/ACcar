extends Control
var game
var zoom := 16
var center_lat := 40.47366
var center_lon := 49.83093
var moved := 0.0
var query := LineEdit.new()
var tile_textures := {}
var pending := {}
var search_http := HTTPRequest.new()
func _ready():
 add_child(search_http); search_http.request_completed.connect(found)
 query.placeholder_text = "OSM: məkan axtar (Binəqədi və s.)"
 query.position = Vector2(20,20); query.size = Vector2(500,64); add_child(query)
 game.button(self,"Axtar",Vector2(530,20),Vector2(140,64)).pressed.connect(search)
 game.button(self,"+",Vector2(20,100),Vector2(70,70)).pressed.connect(scale_map.bind(1))
 game.button(self,"-",Vector2(20,180),Vector2(70,70)).pressed.connect(scale_map.bind(-1))
 game.button(self,"QARAJ",Vector2(20,260),Vector2(140,70)).pressed.connect(game.open_garage)
 game.button(self,"RAYONLAR",Vector2(20,340),Vector2(180,70)).pressed.connect(game.open_districts)
 game.button(self,"Bağla",Vector2(20,420),Vector2(140,70)).pressed.connect(hide)
func open():
 center_lat=40.47366-game.car.position.z/111320.0
 center_lon=49.83093+game.car.position.x/(111320.0*cos(deg_to_rad(40.47366)))
 show(); load_tiles(); queue_redraw()
func scale_map(d): zoom=clampi(zoom+d,12,19); load_tiles(); queue_redraw()
func tile_xy(lat,lon,z):
 var n=pow(2.0,z); var x=(lon+180.0)/360.0*n
 var lr=deg_to_rad(clampf(lat,-85.0511,85.0511))
 var y=(1.0-log(tan(lr)+1.0/cos(lr))/PI)/2.0*n
 return Vector2(x,y)
func load_tiles():
 var c=tile_xy(center_lat,center_lon,zoom); var bx=floori(c.x); var by=floori(c.y)
 for ty in range(by-2,by+3):
  for tx in range(bx-2,bx+3):
   var key="%d/%d/%d"%(zoom,tx,ty)
   if tile_textures.has(key) or pending.has(key): continue
   var req=HTTPRequest.new(); req.timeout=15; add_child(req); pending[key]=req
   req.request("https://tile.openstreetmap.org/%d/%d/%d.png"%(zoom,tx,ty),["User-Agent: ACcar/1.0"])
   req.request_completed.connect(func(result,code,headers,body):
    if code==200 and result==HTTPRequest.RESULT_SUCCESS:
     var im=Image.new()
     if im.load_png_from_buffer(body)==OK: tile_textures[key]=ImageTexture.create_from_image(im)
    pending.erase(key); req.queue_free(); queue_redraw())
func _draw():
 draw_rect(Rect2(Vector2.ZERO,size),Color(0.12,0.14,0.17))
 var c=tile_xy(center_lat,center_lon,zoom); var bx=floori(c.x); var by=floori(c.y)
 var off=Vector2((c.x-bx)*256.0,(c.y-by)*256.0)
 for ty in range(by-2,by+3):
  for tx in range(bx-2,bx+3):
   var key="%d/%d/%d"%(zoom,tx,ty)
   if tile_textures.has(key):
    draw_texture(tile_textures[key],size/2+Vector2((tx-bx)*256.0,(ty-by)*256.0)-off)
 draw_circle(size/2,12,Color.RED); draw_circle(size/2,5,Color.WHITE)
 draw_string(ThemeDB.fallback_font,Vector2(20,size.y-20),"© OpenStreetMap contributors",HORIZONTAL_ALIGNMENT_LEFT,-1,17,Color.WHITE)
func _gui_input(e):
 if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
  if e.pressed: moved=0
  elif moved<20:
   var c=tile_xy(center_lat,center_lon,zoom)+(e.position-size/2)/256.0
   var n=pow(2.0,zoom); var lon=c.x/n*360.0-180.0
   var lat=rad_to_deg(atan(sinh(PI*(1.0-2.0*c.y/n))))
   game.go_to(Vector2((lon-49.83093)*111320.0*cos(deg_to_rad(40.47366)),-(lat-40.47366)*111320.0)); hide()
 elif e is InputEventMouseMotion and e.button_mask!=0:
  moved+=e.relative.length(); var c=tile_xy(center_lat,center_lon,zoom)-e.relative/256.0
  var n=pow(2.0,zoom); center_lon=c.x/n*360.0-180.0
  center_lat=rad_to_deg(atan(sinh(PI*(1.0-2.0*c.y/n))))
  load_tiles(); queue_redraw()
func search():
 if query.text.strip_edges().is_empty(): return
 search_http.request("https://nominatim.openstreetmap.org/search?format=json&limit=1&q="+query.text.uri_encode(),["User-Agent: ACcar/1.0"])
func found(_r,code,_h,body):
 var data=JSON.parse_string(body.get_string_from_utf8()) if code==200 else null
 if data==null or data.is_empty(): query.placeholder_text="Tapılmadı"; return
 center_lat=float(data[0].lat); center_lon=float(data[0].lon); load_tiles(); queue_redraw()
