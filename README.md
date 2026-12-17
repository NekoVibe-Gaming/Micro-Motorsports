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
