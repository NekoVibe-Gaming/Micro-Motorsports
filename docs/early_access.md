# Early Access 0.9.1 – Umfang & Release-Checkliste

## Inhalt
- 5 Tiers: Teilelieferant → Werkstatt → Tuner & Rennteam → Hersteller → Motorsport-Manager
- 5 Regionen: Hügelland, Küste, Gebirge, Steppe, Metropole (je eigene Event-Art)
- Gebäude: Werkstatt, Tuningfirma, Depot, Fabrik, eigene Strecke (Streckeneditor)
- Straßen: Landstraße, Schnellstraße, Kreisel, Überführung
- Rennserie mit Kalender, Meisterschaft, Sponsoren, Streckenmiete
- Sandbox ohne Game Over, Save/Load (v4), Autosave pro Woche

## Lizenzen (Balancing M7)
| Tier | Kosten | Bot-Woche |
|---|---|---|
| 2 Werkstatt | 5.000 € + 50 Ruf | 5 |
| 3 Tuner | 12.000 € + 250 Ruf | 17 |
| 4 Hersteller | 50.000 € + 700 Ruf | 33 |
| 5 Manager | 200.000 € + 2.000 Ruf | 55 |
Geld war ab Tier 2 der Engpass (Tier 3 vorher Woche 57); Ruf-Schwellen daher höher, Geldkosten niedriger als im GDD.

## Vor Release offen
- ~~GodotSteam-Hooks~~ (0.9.1: autoload/steam.gd, Flag `steam/enabled` + `steam/app_id` in project.godot, aus = läuft ohne Plugin). Offen (Tim): App-ID, GodotSteam-GDExtension in addons/, Achievements in Steamworks anlegen (IDs: TIER_2..5, FIRST_RACE, FIRST_SEASON, REGION_hills/coast/mountain/steppe/metro), Steam Cloud aktivieren (Datei save.json, Quota ≥ 1 MB)
- ~~Audio~~ (0.8: prozedural, Lo-Fi-Schleife + 7 SFX); ~~Tag/Nacht + Wetter~~ (0.9); ~~Motorengeräusche~~ (0.9.1: prozedurale Schleife, Bus "Engine", Lautstärke nach Fahrzeugen im Blickfeld)
- ~~Ampel, Brücke/Tunnel, Prioritätsspur, Sim-LOD/MultiMesh (2.000 Fz.), Performance-Test~~ (0.9)
- ~~Tutorial, Einstellungen~~ (0.8: 8 Schritte; Lautstärken, Vollbild, VSync, Schatten); ~~Lokalisierung EN~~ (0.9); ~~Tastenbelegung~~ (0.9.1: Einstellungen → Tastenbelegung, InputMap, Tausch bei Doppelbelegung; neu: Schnellstraße [V], Editor [N], da S/E Kamera)
- Capsule-Art, Trailer, Steam-Store-Assets; externer Playtest
- 0.9.1 Optik: Nacht wärmer/heller (weniger Blau), Brücke höher mit Geländer + hellerer Fahrbahn. Test: polish_test
