# Projekt-Kontext: Motorsport Legacy (Godot 4.4 + Blender)

## 1. Verbindlicher Grafik- & Art-Direction-Standard (10/10 Pflicht)
Lebendiger, hochdetaillierter Cartoon-Diorama-Look (Referenzbild Küsten-Tal/Kleinstadt/Gebirge, *Art of Rally*, *Circuit Superstars*). Ausnahme zur Referenz: keine Straßen, die im Nichts enden – sie führen sauber ins Bergdorf.
- **Keine harten Übergänge & keine leeren Flächen:**
  - Terrain-Materialien (Gras, Sand/Ufer, Fels, Schnee) über weiche Shader-Übergänge (`Height/Slope-Blending`) mischen, nie als harte geometrische Schnittkanten.
  - Jede Straßenkante, jedes Flussufer, jeder Bergfuß und Gebäuderand wird mit **Fels-Gruppen, Büschen, Grasbüscheln/Wildblumen (`MultiMeshInstance3D`), Leitplanken oder Holzzäunen** eingebettet.
  - Straßen führen immer logisch von Ort zu Ort (keine Sackgassen ins Nichts).
- **Lebendige Welt (Wuselfaktor):**
  - Kleinstädte: Pflasterstein-Plätze, Marktschirme, Straßenlaternen, geparkte Autos, Passanten auf Gehwegen, fahrende Zivilautos, Polizei (Blaulicht-Glow) und Feuerwehr.
  - Küsten und Flüsse: kleine Holzstege, Boote, Uferfelsen, weiche Wasser-Shader mit Uferschaum.
- **Blender-Qualitätsstandard:** Alle Meshes mit **Bevels**, harmonische Farbvariationen (z. B. mehrere überlappende Baumkronen in abgestuften Grüntönen), `SSAO`-freundliche Kontaktflächen.
- **Godot-Rendering:** Warmes Golden-Hour-`DirectionalLight3D` mit weichen Schatten, aktives **SSAO**, **ACES**, **Glow/Bloom**, subtiler Diorama-Tilt-Shift (`DOF`).

## 2. Biom-Architektur (jede Motorsportart hat ihr eigenes großes Biom)
Große, weit auseinanderliegende Themensphären, verbunden durch geschwungene Überlandstraßen (Ausbau Schritt für Schritt):
1. **Küsten-Tal & Kleinstadt (Start-Biom):** Satte Wiesen, Fluss mit Steinbrücke, Hafen-Piers, Kleinstadt (Polizei, Feuerwehr, Tankstelle), Heim-Garage & Go-Kart-Arena.
2. **Alpen- & Schotter-Gebirge:** Nadelwälder, schroffe Felsen, schneebedeckte Gipfel, Bergdorf mit Schotter-Tuner & breite Schotter-Serpentinen (Hillclimb & Rallye).
3. **Japan-Neon-Metropole / Hafen-Docks (zukünftig):** Nacht-/Abend-Biom, Kirschbäume, Neon, Autobahn-Rampen & Container-Hafen für **Drifter**.
4. **Wüsten-Canyon & Alter Flugplatz (zukünftig):** Roter Sandstein, Kakteen, 1/4-Meile-Landebahn für **Drag Race** & Staub-Oval.
5. **Grand-Prix-Komplex (zukünftig):** Profi-Rundkurs für **Tourenwagen, Superbikes/MotoGP, GT & Race-Trucks**.

## 3. Renn-Gameplay & Multiplayer
- **Echtes Racing:** Breite Strecken (`>= 12 m`), dynamische Überhol-KI (`lateral_offset`), Windschatten-Boost, intensive Ego-Kamera mit Lenkrad-/Fahrer-Animation.
- **Multiplayer (`NetworkManager.gd`):** Host-authoritative P2P (`ENetMultiplayerPeer` / Steam-ready), Sync von Tuning-Teilen, Fahrer-Farben und Renn-Positionen.

## 4. Strikte Arbeits- & Token-Spar-Regeln
1. **Kein Full-File-Rewrite:** Nie vollständige Dateien ausgeben, wenn bestehender Code geändert wird. Nur die geänderte Funktion mit max. 2 Zeilen Kontext davor/danach.
2. **Kein Smalltalk:** Keine Einleitungen, Zusammenfassungen, Erklärungen oder Abschlussfloskeln.
3. **Nur Relevantes lesen/anfordern:** Nie `.tscn`-, `.tres`-, `.import`- oder Asset-Dateien anfordern; `.godot/` komplett ignorieren.
4. **Modulare Antworten:** Immer nur exakt den angefragten Teilbereich in höchster Qualität lösen.
5. **Godot 4 Standard:** Typisiertes GDScript (`@export`, `@onready`, Signale).

## Bestehende Systeme (Stand)
- Fahrzeugklassen nutzen dieselbe Kern-Architektur (`ModularVehicle.gd` + Klassen-Parameter); umgesetzt: Kart, Rallye/Hillclimb. Teile ändern Stats (`top_speed`, `acceleration`, `cornering_grip`, `braking`, `weight`) und Meshes. Preisgelder schalten Teile frei.
- Sichtbarer Fahrer (Helm, Anzug) sitzt in jedem Fahrzeug.

## Architektur
- Daten als `.tres`: `PartResource` (scripts/vehicles/part_resource.gd), `VehicleClassResource` (Klassen-Physikparameter), `ManufacturerResource`, Rennserien.
- Fahrzeug: `ModularVehicle` (scripts/vehicles/modular_vehicle.gd) – Marker3D-Mounts, Stats, DriverNode-Neigung.
- Kleine getrennte Scripts: CareerManager, GarageController, VehicleController, AIRacer, TrackSpline, ShopSpecialist.

## Assets (Blender -> Godot)
- Keine Asset-Packs (kein Kenney). Alle Modelle eigen, in Blender per Python-Skript (`tools/blender/*.py`, headless reproduzierbar) -> `.glb` nach `res://assets/models/`.
- Blender: Fahrzeug schaut nach **+Y** (glTF-Export Y-up -> Godot **-Z** vorne, +X rechts). Maßstab 1 BU = 1 m, Transforms/Modifier beim Export angewendet.
- Origin: Fahrzeuge/Gebäude Bodenmitte (0,0,0); Räder Radzentrum; Teile am Montagepunkt.
- Mountpoints als Empties `Mount_<CATEGORY>[_<POS>]` im Chassis-`.glb` (z. B. `Mount_ENGINE`, `Mount_AERO`, `Mount_TIRES_FL`, `Mount_DRIVER`) -> in Godot `Marker3D` an gleicher Position.
- Lackierbare Flächen als eigenes Mesh (`Body`, Slot `Paint`) für `paint_targets`. Material-Slots: Paint, Accent, Frame, Seat, Tire, Rim, Engine, Exhaust, Suit, SuitAccent, Helmet, Visor, Gloves.
- Starter-Kart: `assets/models/karts/starter/` (Skript `tools/blender/kart_starter.py`).
- Heim-Garage: `assets/models/buildings/garage_home.glb` (`tools/blender/garage_home.py`), Empty `Mount_KART` = Stellplatz.
- Test-Kartstrecke: `assets/models/tracks/kart_test/` (`tools/blender/track_kart_test.py`, läuft auch per `pip install bpy` mit `python3`). Mittellinie als `*_centerline.json` (Godot-Koordinaten) -> `TrackController` baut daraus den Path3D.

## Garage-Renn-Loop
- `scenes/world/diorama_world.tscn` (`DioramaWorld`, Hauptszene): Welt -> Werkstatt -> Rennen -> Ergebnis -> Werkstatt.
- `CameraDirector` (Modi WORLD/GARAGE/RACE, weiche Blends), `GarageUI` (Teile per Klick, Stat-Balken), `RaceHUD`.
- `KartFactory`: Kart als ModularVehicle aus .glb + Teilekatalog je Kategorie Serie (0 $) + Pro (Twin-Turbo 650 $, Slicks 450 $, Carbon-Flügel 550 $; Meshes aus `tools/blender/kart_parts_pro.py`, Reifen per `mesh`/`mesh_rear`-Tausch). Test: `tests/garage_loop_test.gd`.
- Autoload `EconomyManager` (getrennt vom alten `Economy`): Startgeld 500 $, Preisgeld P1–6 (`PRIZES`), gekaufte Teile, Speicherstand `user://career.cfg`. In Tests `persist = false`.

## Etappe 2: Überholen & Renngefühl
- Kartbahn 12 m breit (`HALF_W` 6, ~364 m, 2 Haarnadeln, lange Start-Ziel-Gerade), Curbs 1,4 m (0,5 m in der Fahrbahn), Bremspunkt-Schilder 75/50/25, Reifenspuren auf der Ideallinie. JSON `ideal` = Querversatz je Punkt (minimale Krümmung) -> `TrackController.ideal_offset(s)`. `KART_RECT` reicht bis z = -80.
- `RacerMovement`: `lateral_offset` (Alias `lane_offset`, ±`TrackController.max_lateral` 5 m), Feder-Dämpfer-Querbewegung (`lateral_velocity`), KI `_plan_line` (Lücke suchen, Windschatten anstellen, `_defend`), `_side_clamp` gegen Seitenkontakt, `slipstream_boost` (+9 % Top-Speed, `slipstream` 0..1 für HUD/Kamera), `curb_contact()`.
- `CameraDirector.RaceView` CHASE/COCKPIT (Taste C): dynamisches FOV, Rütteln (Curbs/Bodenwellen), `ModularVehicle.steering_wheel` (Kart-Objekt `SteeringWheel` mit Handschuhen, dreht um lokales +Y). Screens: `tools/screenshot_overtake.gd`.

## Region 2: Gebirge / Hillclimb (Klasse 2)
- Blender: `tools/blender/mm_lib.py` (gemeinsame Helfer + `build_driver`), `rally_car.py` -> `assets/models/cars/rally/`, `track_hillclimb.py` -> `assets/models/tracks/hillclimb/` (Terrain, Schotterband, Leitplanken, Felsen, Nadelbäume, `Spectators_N`, Start-/Zielbogen, Mittellinie `"closed": false` + `start_s`/`finish_s`), `hillclimb_props.py` -> `buildings/workshop_gravel.glb` (Empty `Mount_CAR`) + `vehicles/transporter.glb`.
- `RallyFactory` (gleiche API wie KartFactory): Sauger/Turbo 900 $, Straßen-/Schotter-Reifen 600 $, Dachspoiler/Großer Heckflügel 750 $. `GarageUI.set_factory()` wechselt Katalog.
- `TrackController.point_to_point`: Einzelstart (`start_interval`), Wertung nach Etappenzeit, `surface_grip` (Schotter 0.8). `GravelDust` (GPUParticles3D an Hinterrädern). `TrafficLoop` (Path3D-Schleife Club-Tal <-> Berg-Basis, 2 Transporter).
- **Etappe 3 Gebirgspass (0.19):** Insel nach Norden erweitert (860 x 1000 m, `ISLAND_C` z -420, `MOUNTAIN_RECT` x ±205 / y -40..265 region-lokal). `track_hillclimb.py` (~3 min): 1,6 km, 126 Hm, `HW` 5,2 (10,4 m), 6 Haarnadeln R 11 m (JSON `hairpins`), Schlucht mit Bach + 3 Holzbrücken (`bridges`, Trestles), Stützmauern/Leitplanken automatisch aus Geländeversatz, Fels-Schichten, Schnee, `PineForest` (1900), `Campers` (Campingbusse), `BarrierTape` (rot-weiß), `Village` (Chalets, Kapelle, Brunnen), Gitter-`FinishArch` + `SummitStands`. `WORKSHOP_LOT` = großer Vorplatz.
- Drift: `RacerMovement.drift_angle` (lokal aus Tempo/Krümmung, nicht synchronisiert; Feder-Dämpfer, Pivot Vorderachse, Gegenlenken, Schieben nach außen, Handbremse `ui_select`), nur bei `surface_grip < 1`. `GravelDust` dichter + seitliche Fontäne (`spray`). `PhotoFlash` (Pool OmniLight + Billboard an `Spectators_*`, Rate steigt bei Vorbeifahrt). `CameraDirector.RaceView.DIORAMA` (C wechselt Chase/Ego/Diorama), Drift-Schwenk in Chase/Ego (`cockpit_offset_car` für Autos).
- `DioramaWorld.event` (&"kart" | &"hillclimb"), MP über `NetworkManager.start_race(event)`, Lobby-Konfig `"rally"`. Test: `tests/hillclimb_test.gd`, Screens: `tools/screenshot_hillclimb.gd` (xvfb + mesa-vulkan, sonst überbelichtet).

## Welt: 860 x 1000 m (Club-Tal -> Landstraße -> Kleinstadt -> Bucht -> Gebirge)
- Layout zentral in `tools/blender/world_layout.py` (Godot-Weltkoordinaten): `ROAD_CTRL` (Fähre Süd -> Garage/Kartbahn -> Flussbrücke -> Talhausen-Hauptstraße x = 20 -> Küste an der Bucht -> Schotter-Tuner), `MOUNTAIN` (0, -660), Vorplätze, Stadt (`TOWN_*`, `MARKET`, `GAS`, `POLICE`, `FIRE`), Fluss `RIVER_CTRL`, Bucht `BAY_*`, `island_d()`/`rect_d()`, `PolyIndex`-Distanzen (`ROAD_IDX`, `RIVER_IDX`), `keep_out()`, `traffic_loop()`.
- `world_island.py` (braucht numpy<2) -> `world/island.glb` (Terrain 4-m-Raster mit Hügeln/zerklüfteter Bergkulisse/Fluss, Wasser-Tablett, Landstraße, Brücken, Windräder `Rotor_N`), `flora.glb` + `flora.json` (Bäume als MultiMesh), `kart_dressing.glb`, `vehicles/visitor_car.glb`. `track_hillclimb.py` danach neu laufen lassen (nutzt Straße/Inselrand).
- `world_town.py` -> `world/town.glb` (Straßen, Gehwege mit Bordstein, Zebrastreifen, Marktplatz/Brunnen/Stände, Tankstelle, Polizei, Feuerwehr, Häuser mit Läden/Blumenkästen, Cafés, Laternen `LampGlow`, Props, Hafen-Steg), `vehicles/civilcar.glb`, `police_car.glb`, `fire_truck.glb` (Blaulicht-Meshes `SirenL`/`SirenR`), `world/pedestrian.glb`, `world/town_traffic.json` (`loops`: country/town_a/town_b, `junctions`, `sidewalks`).
- Godot: `TrafficLoop` (`loop_key`, gemeinsame Registry: Abstands-Check + Kreuzungs-Reservierung, Stillstand-Timeout, Blaulicht-Blinken + OmniLight), `Pedestrians` (MultiMesh, Shirt-Farbe je Instanz), `Flora` (MultiMesh). `CameraDirector`: WORLD schwenkbar (WASD/Rechtsklick) + Zoom (Mausrad), DOF via `CameraAttributesPractical`.
- Look-Pass (0.20): Terrain = ein Mesh mit weich gemischten Vertex-Farben (`terrain_colors()`: Gras-Varianten, Waldboden, Ufer-Sand, Bankett) + `WorldMaterials.apply()` -> `shaders/terrain_blend.gdshader` (Fels per Hang, Gesteinsschichten, Schnee per Höhe mit Rausch-Rand; Gebirgspass `snow_height` 150) und `shaders/water_shore.gdshader` (Tiefe -> Farbe, Uferschaum, nur Insel/Pass, nicht Stadt-Brunnen). Terrain-Faces CCW (Normale oben, sonst Backface-Culling im Shader). `flora.json`: TreeA/B/C, Pine/PineB, Grass/GrassB, FlowerY/W/P (kein Schatten), RockA/B, Bush. `build_shore()`: Stege + Ruderboote am Fluss, Holzzäune. Stadt: `parasol()`, `parked_car()`.
- Licht: `DioramaWorld._build_environment` (ACES, SSAO, SSIL, Glow Screen-Blend, Schatten 420 m / 8k, Nebel mit Luftperspektive). Test: `tests/town_test.gd`. Screens: `tools/screenshot_world.gd`.

## Multiplayer (vorbereitet, Godot High-Level MP / Steam P2P)
- Host-authoritative P2P (`ENetMultiplayerPeer` / `SteamMultiplayerPeer`), kein dedizierter Server.
- Lobby-Beitritt: Fahrzeug-Konfig (PartResource-IDs + Fahrer-Farben) einmalig als Dictionary, lokal am `ModularVehicle` zusammengebaut.
- Im Rennen per `MultiplayerSynchronizer` nur `track_progress`, `lane_offset`, `current_speed`, `steer_angle`, `lap` (`RacerMovement.SYNC_PROPS`, Synchronizer via `create_synchronizer()`).
- Racing: `TrackController` (scripts/racing/track_controller.gd: Runden, Zeiten, Platzierung) + `RacerMovement` (Spline-Fahrt, h_offset-Überholen, KI). Test: `scenes/test/track_test.tscn`, `tests/race_test.gd`.
- Host füllt leere Startplätze mit `AIRacer`-Bots (KI).
- Alles Netzwerk/Lobby gekapselt in Autoload `NetworkManager` (autoload/network_manager.gd: host 7777 / join IP, `players`, `race_start(humans, rng_seed)`). SP = OfflineMultiplayerPeer, gleiche Renn-/Fahrzeuglogik.
- `LobbyOverlay` (scripts/garage/lobby_overlay.gd): Solo / Hosten / Beitreten, Spielerliste, Host-Rennstart. Gast-Karts stehen neben `Mount_KART`. Test: 2 Prozesse `tests/lobby_test.gd -- host|client`.

## Tests
- Vor Headless-Tests einmal `godot --headless --import` (Import-Cache/Klassen registrieren), dann `godot --headless --script tests/<name>.gd`.
