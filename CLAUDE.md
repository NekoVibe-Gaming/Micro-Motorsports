# Motorsport Legacy – Claude-Regeln (Godot 4.4, GDScript)

## Vision
Stilisiertes 3D-Motorsport-Management/Rennspiel, Diorama-Look (iRacing Arcade / Circuit Superstars), ~45° Kamera, Golden Hour, Low-Poly.
- Feste Diorama-Map (Heim-Garage, Strecken, Spezialisten Motor/Reifen/Aero). Deko-Verkehr auf festen `Path3D`.
- Eigener sichtbarer Fahrer (Helm, Anzug), neigt sich beim Lenken.
- Teile ändern Stats (`top_speed`, `acceleration`, `cornering_grip`, `braking`, `weight`), Meshes und Motorsound.
- Klassen-Phasen: 1 Kart · 2 Sprint/Drag/Hillclimb · 3 Rallye · 4 MotoGP/Superbike · 5 Truck & GT.
- Racing: Ideallinie/`h_offset`, Überholen, Windschatten, Bremszonen, Drift-Partikel. Arcade-Fahren und/oder Management-Modus.

## Architektur
- Daten als `.tres`: `PartResource` (scripts/vehicles/part_resource.gd), `ManufacturerResource`, Rennserien.
- Fahrzeug: `ModularVehicle` (scripts/vehicles/modular_vehicle.gd) – Marker3D-Mounts, Stats, DriverNode-Neigung.
- Kleine getrennte Scripts: CareerManager, GarageController, VehicleController, AIRacer, TrackSpline, ShopSpecialist.

## Arbeitsregeln
1. Kein Full-File-Rewrite bei Änderungen; nur geänderte Funktion ±2 Zeilen.
2. Kein Smalltalk, direkt Code/Lösung.
3. Keine `.tscn/.tres/.import`/Assets anfordern, `.godot/` ignorieren; nur `.gd`.
4. Pro Antwort genau ein Teil-Feature.
5. Typisiertes GDScript 4.x, `@export`, `@onready`, Signale statt harter Node-Pfade.
