# Micro Motorsports
Godot 4.4+. GDD: https://claude.ai/artifact/3mfYyggBwiJSFKeWtREcqJ
Autoloads: GameClock, Economy, TrafficSim, OrderManager, EventManager, SaveSystem.
Tests: godot --headless --fixed-fps 60 --script res://tests/event_test.gd
M4: Toon-Shader (shaders/toon.gdshader), Art-Helper (scripts/art.gd), HUD (ui/hud.gd), Heatmap.
Tests: `godot --headless -s tests/<name>.gd`. Screenshot: `xvfb-run godot -s tools/screenshot.gd -- out.png`.
M5 Vertical Slice: Save/Load (F5/F9, Autosave pro Woche, user://save.json v2), Titel-/Pausemenü (Esc), Ziele-Panel, Kreisel [K], Abriss [X], Straßenunterhalt, Telemetrie user://playtest.csv, export_presets.cfg.
Docs: docs/playtest.md, docs/steam_page.md. Tests: chain_test, event_test, ui_test, slice_test.
M6: Progress-Autoload (Tier 1–3 Lizenzen, Regionen Hügelland/Küste/Gebirge, Wolkendecke), Lizenz-Panel [L], Gebäude setzen (Werkstatt T2, Tuner/Depot T3),
Schnellstraße [S] (2 Spuren, T3), Tuning (Qualität 2: mehr Belohnung + Pace), Team-Level, Event-Arten je Region (Langstrecke/Bergrennen), Gebirge-Straßen ×2.
Balancing gestrafft: Tier 2 per Bot frühestens Woche 5 (vorher 2). Save v3. Tests: + balance_test, progress_test. Screenshot: tools/screenshot_m6.gd.
M7 (0.7.0-ea): Tier 4 Hersteller (Fabrik, Autotransporter ×3, Wagenverkauf an Städte, Überführung [U]), Tier 5 Motorsport-Manager
(eigene Strecke, Streckeneditor [E] mit Bewertung, Rennserie mit Kalender/Meisterschaft im Lizenz-Panel, Sponsoren, Streckenmiete),
Regionen Steppe (Rallye) + Metropole (Stadtkurs), Wochenbericht über alle Strecken, Save v4. Balancing per Bot: T2 W5, T3 W17, T4 W33, T5 W55.
Tests: + manager_test, progression_test (Tier-Korridore). Screenshot: tools/screenshot_m7.gd. EA-Plan: docs/early_access.md.
0.8: Audio-Autoload (prozedurale Lo-Fi-Musik + SFX, Busse Music/SFX), Settings-Autoload (user://settings.cfg), Einstellungsmenü, Tutorial (ui/tutorial.gd). Test: audio_test.
0.9: Ampel [G] (T1, Last 60 %, Rotphase hält), Brücke [B] / Tunnel [T] (T2, kreuzungsfrei, Tunnel ohne Gebirgsaufschlag), Prioritätsspur [P] (T3, Event-Wochenende staufrei außer Fans).
   Fleet-Autoload: Sim-LOD + MultiMesh-Fahrzeuge (2.000 ≈ 4 ms/Frame headless). Weather-Autoload: Tag/Nacht (3 Spieltage), Wetter je Tag (Regen ×0.85, Nebel ×0.92).
   Lokalisierung: locale/loc.gd (DE-Quelltexte = Schlüssel, EN), Sprache im Einstellungsmenü. Tests: + traffic_test, perf_test. Screenshot: tools/screenshot_09.gd.
0.9.1: Tastenbelegung (Settings.keys → InputMap, Menü), Motorgeräusch (Audio.engine, Bus Engine), Steam-Autoload hinter Flag [steam] enabled/app_id, Nacht wärmer, Brücke mit Geländer. Schnellstraße [V], Editor [N]. Test: polish_test.
0.10 (Playtest-Umbau): Straßennetz als ein Mesh (Gehweg, Asphalt, Markierungen, Haltelinien an Kreuzungen), Fahrspuren (Rechtsverkehr, Kurvenbögen),
Abstandshaltung/Stau-Schlangen (Fleet.blocked), Ampel-Haltelinie. Logistik: Teile gebündelt (Transporter 3, LKW 6, Ladezeit 5 s), Wagen auf passendem
Transport (Kart → Pickup + Anhänger, Rennwagen → Renntransporter), Fans 3 je PKW. Maßstab GRID 6 m, Gebäude ×1,9. Strecken mit echtem Layout
(TrafficSim.blocked), sichtbare Rennen (scripts/race_view.gd: WE 8 Fahrzeuge, sonst 2). Grafik: sattere Palette, SSAO, Glow, Kontrast. Screenshot: tools/screenshot_10.gd.

## 0.11 Neubau (ersetzt das Raster-System)
- **Straßen** (autoload/roads.gd): freie Knoten + Bézier-Kanten. Gerade [R] in jedem Winkel, Kurve [C] (Start → Bogenpunkt → Ende), Abriss [X], Shift = 15°-Raster.
  Kreuzungen entstehen automatisch beim Kreuzen/Anschließen. Prüfung: Mindestradius, Mindestwinkel, Gebäude, Kreuzungsabstand. Stauansicht [H].
- **Mesh** (scripts/road_view.gd): Asphalt, Gehwege mit Bordstein, Mittel-/Randlinien, Kreuzungsflächen mit Eckradien, Haltelinien, Zebrastreifen, Wendekreise.
- **Verkehr** (autoload/traffic.gd): Rechtsverkehr auf Spuren, Kreuzungsbögen, Abstand/Stau, Kurvenbremsen, Staukosten im Routing.
- **Firma** (autoload/company.gd): Anno-Kategorien (Straßen/Produktion/Werkstätten/Motorsport/Team), Lieferant → Tuner (Teil + Ziel wählbar) → Werkstatt,
  Garage mit sichtbaren Wagen (Teile ein-/ausbauen, Werte, Kauf/Verkauf), Fahrer (Akademie), Rennkalender, Anmeldung Fahrer+Wagen, Rennsim nach Werten.
- **Grafik**: Kenney-Kits (CC0, assets/kenney: Car, Racing, City Suburban/Industrial/Roads, Nature) + prozedurale Garagen/Strecken.
- Tests: `godot --headless -s tools/run.gd -- core_test`. Screenshots: `xvfb-run godot -s tools/run.gd -- shot_world /tmp/w`.

## 0.13–0.15 Neubau Konzept v2 (Raster + Tuning-Kern)
- 0.15: **Verkehr ohne Fehlbewegung** – Kreuzungen und Kurven je Fahrbeziehung reserviert (nicht kollidierende Richtungen fahren gleichzeitig), Vorrang für den am längsten Wartenden, Vorausschau-Bremsen über mehrere Zellen, „Kreuzung erst räumen“ (Heck muss in der Ausfahrt Platz haben), Abbiege-Schwenkbereich wird geprüft, Kurven als echte Bögen mit Vorder-/Hinterachse, Abstand entlang der Spur, Einfahren nur bei freiem Platz. Notlösung (halbtransparent) nur noch bei echtem Warte-Zyklus.
  **Renn-KI**: Ideallinie, Bremspunkte, Windschatten-Folgen, Überholen auf der freien Seite, Fahrfehler, kein Seitenkontakt (Sicherheitsnetz in `race_track.gd`).
  Anno-Baumenü mit Kategorien (Straßen/Logistik/Werkstätten/Motorsport). Fan-Menge pro Rennen begrenzt, Ticketpreis steigt mit Ruhm.
  Prüfwerkzeug: `godot --headless --fixed-fps 60 -s tools/run.gd -- move_audit <sek> <tempo>` (Sprünge, Drehsprünge, Seitwärts/Rückwärts, Überlappung mit echten Modellmaßen, Hänger, Rennkontakt).
- 0.14: Klassen Kart → Rallye (Ruhm 90) → GT (Ruhm 200) per Umbau in der Werkstatt; Strecken Rallye-Etappe (Schotter) und GT-Ring; Welt 72×50 mit 2. Stadt.
- **Raster/Routing**: `autoload/grid_manager.gd` (Vector2i-Raster, Straßen/Flächen/Deko), `autoload/path_manager.gd` (AStarGrid2D, Stau-Gewichte, Reservierung je Zelle/Richtung bzw. je Fahrbeziehung in Kreuzungen/Kurven).
- **Tuning**: `scripts/data/car_part_data.gd` (Resource, 12 Teile in `data/parts/*.tres`), `car_setup.gd` (Teile + Verschleiß), `scripts/customizable_car.gd` (Marker3D-Mounts, Teile-Meshes live).
- **Gebäude**: `workshop.gd` (Kart, Kisten, Wartung, Teamtransporter), `parts_depot.gd` (Lkw-Lieferung), `race_track.gd` (Layout, Kalender, Rennen, Rekorde, Tickets), `town.gd` (Zuschauer, Stadtverkehr).
- **Rennen**: `race_runner.gd` (Kurvenlimit aus Grip, Drift-Eindrehen, Rauch, Reifenspuren, Rundenzeiten). Follow-Cam per Klick (`camera_rig.gd`).
- **Optik**: `scripts/props.gd` (Garage, Lager, Tribüne, Boxen, Portal, Reifenstapel), `scripts/world.gd` (Diorama-Platte, Teich, Terrassen-Hügel, Felder, Waldgruppen).
- Tasten: R Straße (links ziehen, rechts löschen), X Abriss, T Gebäude drehen, G Werkstatt, Leertaste/1–3 Tempo, F5/F9 Speichern/Laden, Esc Kamera lösen.
- Test: `godot --headless -s tools/run.gd -- core_test`. Screenshots: `xvfb-run godot -s tools/run.gd -- shot /tmp/s`.
