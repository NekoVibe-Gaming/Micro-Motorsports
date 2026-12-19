# Motorsport Legacy – Claude-Regeln (Godot 4.4, GDScript)

## Vision
3D-Motorsport-Management-, Tuning- und Rennspiel im Stil von *iRacing Arcade* / *Circuit Superstars*: Diorama-Look, ~45° Kamera, warme Golden-Hour-Beleuchtung, weiche Schatten, eigene Low-/Mid-Poly-Assets aus Blender (mit Bevels).

### Welt: thematische Open-Diorama-Welt
Keine leeren Bau-Grids, sondern eine zusammenhängende Motorsport-Welt mit Regionen:
1. **Club-Tal:** Heim-Garage & Go-Kart-Rundkurs (Basis).
2. **Hafen / Alter Flugplatz:** 1/4-Meile Drag-Strip mit Startampel (Tree) & Spezialisten-Viertel (Motor-, Reifen-, Aero-Tuner).
3. **Container-Hafen:** Technischer Drift-Parcours mit Haarnadeln.
4. **Wald & Gebirge:** Rallye-Etappe (Point-to-Point Schotter/Asphalt) & steiles Schotter-Bergrennen (Hillclimb bis zum Gipfel).
5. **Grand-Prix-Komplex:** Breite Profi-Strecke für Tourenwagen, Superbikes/MotoGP, GT-Supersport, Truck-Racing.
6. **Optional:** Dirt-Oval (Buggys/Stockcars) & Eis-See.
- **Lebendige Welt:** Deko-Verkehr (Renntransporter, Besucher) auf festen `Path3D`-Routen, animierte Zuschauergruppen, rotierende Windräder/Radar, Kamera-Drohne über aktiven Rennen.
- **Sichtbarer Fahrer:** Anpassbar (Helm, Anzug), sitzt in jedem Fahrzeug; Schräglage bei Superbikes, Lenkbewegung im Cockpit.
- Teile ändern Stats (`top_speed`, `acceleration`, `cornering_grip`, `braking`, `weight`), Meshes und Motorsound.
- **Progression:** Preisgelder schalten Fahrzeugklassen, Regionen und Spezialisten-Teile frei.

### Fahrzeugklassen & Disziplinen
Alle Klassen nutzen dieselbe Kern-Architektur (`VehicleClassResource.gd` + `ModularVehicle.gd`), unterscheiden sich in Fahrphysik-Parametern und Strecke:
- **Kart:** Hohe Agilität, enge Kurven.
- **Drag (Dragster / Muscle / Hypercar):** Launch-Control, Schaltpunkte (`gear_ratios`), Top-Speed, Wheelie-Bar/Bremsschirm.
- **Drift-Car:** Hoher `drift_angle`, langer Slide-Erhalt, Drift-Punkte-Multiplikator, starker Reifenrauch.
- **Rallye & Hillclimb (Schotter):** Hohe Bodenfreiheit, Staub (`GPUParticles3D`), Point-to-Point-Zeitfahren statt Rundkurs.
- **Tourenwagen & GT-Supersport:** Windschatten-Duelle, Bremszonen-Präzision, Boxenstopps.
- **Superbikes / MotoGP:** Schmalere Spurbreite (`lane_offset`), sichtbare Neigung (`roll_angle`) von Bike und Fahrer.
- **Race-Trucks:** Hohes Gewicht, lange Bremswege, bullige Optik.
- Racing allgemein: Ideallinie/`h_offset`, Überholen, Windschatten, Bremszonen, Drift-Partikel. Arcade-Fahren und/oder Management-Modus.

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
- `scenes/world/diorama_world.tscn` (`DioramaWorld`): Welt -> Werkstatt -> Rennen -> Ergebnis -> Werkstatt. Titelmenü-Button „Garage & Rennen (Prototyp)“.
- `CameraDirector` (Modi WORLD/GARAGE/RACE, weiche Blends), `GarageUI` (Teile per Klick, Stat-Balken), `RaceHUD`.
- `KartFactory`: Kart als ModularVehicle aus .glb + Teilekatalog je Kategorie Serie (0 $) + Pro (Twin-Turbo 650 $, Slicks 450 $, Carbon-Flügel 550 $; Meshes aus `tools/blender/kart_parts_pro.py`, Reifen per `mesh`/`mesh_rear`-Tausch). Test: `tests/garage_loop_test.gd`.
- Autoload `EconomyManager` (getrennt vom alten `Economy`): Startgeld 500 $, Preisgeld P1–6 (`PRIZES`), gekaufte Teile, Speicherstand `user://career.cfg`. In Tests `persist = false`.

## Region 2: Gebirge / Hillclimb (Klasse 2)
- Blender: `tools/blender/mm_lib.py` (gemeinsame Helfer + `build_driver`), `rally_car.py` -> `assets/models/cars/rally/`, `track_hillclimb.py` -> `assets/models/tracks/hillclimb/` (Terrain, Schotterband, Leitplanken, Felsen, Nadelbäume, `Spectators_N`, Start-/Zielbogen, Mittellinie `"closed": false` + `start_s`/`finish_s`), `hillclimb_props.py` -> `buildings/workshop_gravel.glb` (Empty `Mount_CAR`) + `vehicles/transporter.glb`.
- `RallyFactory` (gleiche API wie KartFactory): Sauger/Turbo 900 $, Straßen-/Schotter-Reifen 600 $, Dachspoiler/Großer Heckflügel 750 $. `GarageUI.set_factory()` wechselt Katalog.
- `TrackController.point_to_point`: Einzelstart (`start_interval`), Wertung nach Etappenzeit, `surface_grip` (Schotter 0.8). `GravelDust` (GPUParticles3D an Hinterrädern). `TrafficLoop` (Path3D-Schleife Club-Tal <-> Berg-Basis, 2 Transporter).
- `DioramaWorld.event` (&"kart" | &"hillclimb"), MP über `NetworkManager.start_race(event)`, Lobby-Konfig `"rally"`. Test: `tests/hillclimb_test.gd`, Screens: `tools/screenshot_hillclimb.gd` (xvfb + mesa-vulkan, sonst überbelichtet).

## Welt: Diorama-Insel & Hauptstraße
- Layout zentral in `tools/blender/world_layout.py` (Godot-Weltkoordinaten): `ROAD_CTRL` (Küste/Fähre -> Garage/Kartbahn -> Schotter-Tuner -> Bergstart), Vorplätze `GARAGE_LOT`/`WORKSHOP_LOT`/`PIT_LANE`/`PADDOCK`, Inselform `island_d()`, `keep_out()` für Deko, `traffic_loop()`.
- `world_island.py` -> `assets/models/world/island.glb` (Insel, Strand, Wasser-Tablett mit Erdkante, Straße, Parkplätze, Anleger), `kart_dressing.glb` (Tribünen + `Spectators_K*`, Zäune, Zelte, Bäume, Parkautos), `vehicles/visitor_car.glb`, `world/main_road.json` (Verkehrsschleife). `track_hillclimb.py` nutzt dasselbe Layout (Terrain am Inselrand/unter der Straße flach, Fels-Gruppen, dichte Nadelbäume, Zelte/Zäune an Haarnadeln).
- `TrafficLoop.path_json` + `vehicle_scenes` (6 Fahrzeuge reihum). Licht: `DioramaWorld._build_environment` (ACES, SSAO, Golden-Hour-Sonne, Schatten 250 m). Screens: `tools/screenshot_world.gd`.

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

## Arbeits- & Token-Spar-Regeln (strikt)
1. **Kein Full-File-Rewrite:** Nie vollständige Dateien ausgeben, wenn bestehender Code geändert wird. Nur die geänderte Funktion mit max. 2 Zeilen Kontext davor/danach.
2. **Kein Smalltalk:** Keine Einleitungen, Zusammenfassungen, Erklärungen oder Abschlussfloskeln. Direkt Code oder präzise Lösung.
3. **Nur Relevantes lesen/anfordern:** Nie `.tscn`-, `.tres`-, `.import`- oder Asset-Dateien anfordern; `.godot/` komplett ignorieren.
4. **Schrittweiser Ausbau:** Immer nur die explizit angefragte Motorsportart oder Zone implementieren.
5. **Godot 4 Standard:** Typisiertes GDScript (`@export`, `@onready`, Signale statt harter Node-Pfade).
