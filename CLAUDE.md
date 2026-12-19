# Motorsport Legacy – Claude-Regeln (Godot 4.4, GDScript)

## Vision
Stilisiertes 3D-Motorsport-Management/Rennspiel, Diorama-Look (iRacing Arcade / Circuit Superstars), ~45° Kamera, Golden Hour, Low-/Mid-Poly mit Bevels.
- Feste Diorama-Map (Heim-Garage, Strecken, Spezialisten Motor/Reifen/Aero). Deko-Verkehr auf festen `Path3D`.
- Eigener sichtbarer Fahrer (Helm, Anzug), neigt sich beim Lenken.
- Teile ändern Stats (`top_speed`, `acceleration`, `cornering_grip`, `braking`, `weight`), Meshes und Motorsound.
- Klassen-Phasen: 1 Kart · 2 Sprint/Drag/Hillclimb · 3 Rallye · 4 MotoGP/Superbike · 5 Truck & GT.
- Racing: Ideallinie/`h_offset`, Überholen, Windschatten, Bremszonen, Drift-Partikel. Arcade-Fahren und/oder Management-Modus.

## Architektur
- Daten als `.tres`: `PartResource` (scripts/vehicles/part_resource.gd), `ManufacturerResource`, Rennserien.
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

## Multiplayer (vorbereitet, Godot High-Level MP / Steam P2P)
- Host-authoritative P2P (`ENetMultiplayerPeer` / `SteamMultiplayerPeer`), kein dedizierter Server.
- Lobby-Beitritt: Fahrzeug-Konfig (PartResource-IDs + Fahrer-Farben) einmalig als Dictionary, lokal am `ModularVehicle` zusammengebaut.
- Im Rennen per `MultiplayerSynchronizer` nur `track_progress`, `lane_offset`, `current_speed`, `steer_angle`, `lap` (`RacerMovement.SYNC_PROPS`, Synchronizer via `create_synchronizer()`).
- Racing: `TrackController` (scripts/racing/track_controller.gd: Runden, Zeiten, Platzierung) + `RacerMovement` (Spline-Fahrt, h_offset-Überholen, KI). Test: `scenes/test/track_test.tscn`, `tests/race_test.gd`.
- Host füllt leere Startplätze mit `AIRacer`-Bots.
- Alles Netzwerk/Lobby gekapselt in Autoload `NetworkManager` (autoload/network_manager.gd: host 7777 / join IP, `players`, `race_start(humans, rng_seed)`). SP = OfflineMultiplayerPeer, gleiche Renn-/Fahrzeuglogik.
- `LobbyOverlay` (scripts/garage/lobby_overlay.gd): Solo / Hosten / Beitreten, Spielerliste, Host-Rennstart. Gast-Karts stehen neben `Mount_KART`. Test: 2 Prozesse `tests/lobby_test.gd -- host|client`.

## Arbeitsregeln
1. Kein Full-File-Rewrite bei Änderungen; nur geänderte Funktion ±2 Zeilen.
2. Kein Smalltalk, direkt Code/Lösung.
3. Keine `.tscn/.tres/.import`/Assets anfordern, `.godot/` ignorieren; nur `.gd`.
4. Pro Antwort genau ein Teil-Feature.
5. Typisiertes GDScript 4.x, `@export`, `@onready`, Signale statt harter Node-Pfade.
