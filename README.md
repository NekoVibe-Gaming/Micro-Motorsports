# Micro Motorsports
Godot 4.4+. GDD: https://claude.ai/artifact/3mfYyggBwiJSFKeWtREcqJ
Autoloads: GameClock, Economy, TrafficSim, OrderManager, EventManager, SaveSystem.
Tests: godot --headless --fixed-fps 60 --script res://tests/event_test.gd
M4: Toon-Shader (shaders/toon.gdshader), Art-Helper (scripts/art.gd), HUD (ui/hud.gd), Heatmap.
Tests: `godot --headless -s tests/<name>.gd`. Screenshot: `xvfb-run godot -s tools/screenshot.gd -- out.png`.
M5 Vertical Slice: Save/Load (F5/F9, Autosave pro Woche, user://save.json v2), Titel-/Pausemenü (Esc), Ziele-Panel, Kreisel [K], Abriss [X], Straßenunterhalt, Telemetrie user://playtest.csv, export_presets.cfg.
Docs: docs/playtest.md, docs/steam_page.md. Tests: chain_test, event_test, ui_test, slice_test.
