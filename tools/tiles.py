# OSM .pbf faylını 0.02 dərəcəlik JSON kvadratlarına bölür
import sys, json, os, re, math, collections, osmium
src, out = sys.argv[1], sys.argv[2]
S = 0.02
KEEP = re.compile(r'^(highway|building.*|barrier|leisure|landuse|natural|amenity|shop|name.*|brand|operator|lanes|oneway|maxspeed|width|height|roof.*|addr:.*|surface|bridge|layer|religion|cuisine|junction|sidewalk)$')
def tags(o): return {t.k: t.v for t in o.tags if KEEP.match(t.k)}
def want(t, kind):
    if 'shop' in t or re.search('fuel|parking|school|hospital|clinic|pharmacy|cafe|restaurant|bank|police|place_of_worship', t.get('amenity', '')): return True
    if kind == 'node': return t.get('natural') == 'tree' or t.get('highway') in ('traffic_signals', 'bus_stop', 'crossing', 'stop', 'give_way')
    if kind == 'relation': return 'building' in t
    return any(k in t for k in ('highway', 'building', 'barrier')) or t.get('leisure') in ('park', 'garden', 'pitch', 'playground') or t.get('landuse') in ('grass', 'forest', 'cemetery') or t.get('natural') in ('water', 'wood', 'coastline')
need = set()
for o in osmium.FileProcessor(src, osmium.osm.RELATION):
    if want(tags(o), 'relation'):
        need.update(m.ref for m in o.members if m.type == 'w' and m.role == 'outer')
geo, tiles = {}, collections.defaultdict(list)
def add(e, b):
    for x in range(math.floor(b[1] / S), math.floor(b[3] / S) + 1):
        for y in range(math.floor(b[0] / S), math.floor(b[2] / S) + 1):
            tiles[f'{y}_{x}'].append(e)
def bounds(g):
    a = [p['lat'] for p in g]; o = [p['lon'] for p in g]
    return (min(a), min(o), max(a), max(o))
def obj(kind, o, t, b):
    return {'type': kind, 'id': o.id, 'tags': t, 'bounds': dict(zip(('minlat', 'minlon', 'maxlat', 'maxlon'), b))}
for o in osmium.FileProcessor(src).with_locations():
    t = tags(o)
    if o.is_node():
        if t and want(t, 'node'):
            la, lo = round(o.location.lat, 6), round(o.location.lon, 6)
            add({'type': 'node', 'id': o.id, 'tags': t, 'lat': la, 'lon': lo}, (la, lo, la, lo))
    elif o.is_way():
        ok = bool(t) and want(t, 'way')
        if not ok and o.id not in need: continue
        g = [{'lat': round(n.location.lat, 6), 'lon': round(n.location.lon, 6)} for n in o.nodes if n.location.valid()]
        if not g: continue
        if o.id in need: geo[o.id] = g
        if ok: add(dict(obj('way', o, t, bounds(g)), geometry=g), bounds(g))
    elif o.is_relation() and want(t, 'relation'):
        ms = [{'type': 'way', 'role': 'outer', 'geometry': geo[m.ref]} for m in o.members if m.ref in geo and m.role == 'outer']
        if ms:
            b = bounds([p for m in ms for p in m['geometry']])
            add(dict(obj('relation', o, t, b), members=ms), b)
os.makedirs(out, exist_ok=True)
for k, v in tiles.items():
    with open(f'{out}/{k}.json', 'w', encoding='utf8') as f: json.dump(v, f, ensure_ascii=False, separators=(',', ':'))
with open(f'{out}/index.json', 'w') as f: json.dump(list(tiles), f)
assert len(tiles) > 100, 'Kvadrat sayı çox azdır'
print('Kvadrat sayı:', len(tiles))
