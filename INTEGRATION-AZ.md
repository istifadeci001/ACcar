# ACcar — Integrated source update

This is the ACcar Godot project with the requested features wired into the project source.

## Changes
- Replaced the custom-only map panel with a live OpenStreetMap raster-tile view (Slippy Map tiles).
- OSM map supports zoom, pan, Nominatim place search, click-to-position/drive-to mapped coordinates, vehicle marker and attribution.
- Added an in-game garage selection panel using ACcar's existing sedan/Prado 3D GLB assets.
- Added Baku district/area selection menu (including Binəqədi, Nərimanov, Yasamal, etc.).
- Garage reuses ACcar's bundled sedan and Prado GLB models.

## Notes / limitations
- The district menu entries use approximate game-world offsets based on the existing local ACcar map, not verified geographic centerpoints. The OSM map itself uses real coordinates.
- OSM/Nominatim requests require internet. OSM tile service usage policies and attribution apply; this implementation includes attribution on-screen but uses a public tile endpoint.
- Garage is implemented in Godot UI; the actual physics/handling remains ACcar's existing driving model.
- Exact Real Car Driving APK internal assets and code were not transplanted: the uploaded file was split APKs, and the integration uses compatible GLB assets from the supplied Aaa project rather than copying proprietary game code.
- This source ZIP has not been built/tested in Godot within this environment. Open project.godot in Godot 4.3 and run the main scene. If parser/runtime issues appear, send the error text for a targeted fix.
