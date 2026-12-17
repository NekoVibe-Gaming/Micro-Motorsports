# Micro Motorsports
Godot 4.4+. GDD: https://claude.ai/artifact/3mfYyggBwiJSFKeWtREcqJ
Autoloads: GameClock, Economy, TrafficSim, OrderManager, EventManager, SaveSystem.
Tests: godot --headless --fixed-fps 60 --script res://tests/event_test.gd
M4: Toon-Shader (shaders/toon.gdshader), Art-Helper (scripts/art.gd), HUD (ui/hud.gd), Heatmap.
Tests: `godot --headless -s tests/<name>.gd`. Screenshot: `xvfb-run godot -s tools/screenshot.gd -- out.png`.
