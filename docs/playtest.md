# Playtest – Vertical Slice (M5)

**Build:** Godot 4.4, `export_presets.cfg` (Windows/Linux, Templates nötig). Ziel: 20–30 min Session, Startregion.

## Ablauf
1. Ohne Erklärung starten lassen, nur Titelmenü → „Neues Spiel“.
2. Beobachten, nicht helfen. Notieren, wo gezögert wird.
3. Nach Ziel 5 („Werkstatt-Lizenz“) oder 30 min stoppen, Fragebogen.

## Telemetrie
`user://playtest.csv` (eine Zeile pro Spielwoche: Geld, Ruf, Kacheln, Kreisel, Aufträge erfüllt/abgelaufen, Fans, Plätze, Unterhalt).
Windows: `%APPDATA%/Godot/app_userdata/Micro Motorsports/`, Linux: `~/.local/share/godot/app_userdata/Micro Motorsports/`.

## Fragen
- Was war das Ziel? Wann war es klar?
- Wo gab es Stau, und was hast du dagegen getan?
- War das Wochenende (Zuschauer-Rush) spürbar/planbar?
- Was hat genervt? Was willst du als Nächstes bauen?
- Tempo 1–5 (zu langsam … zu schnell), Gemütlichkeit 1–5.

## Bekannte Punkte (Bot-Lauf `tests/slice_test.gd`)
- Bot erreicht alle 5 Ziele in 2 Wochen (≈7.200 €, 103 Ruf) → Tier-2-Schwelle evtl. zu leicht, mit echten Spielern prüfen.
- Fahrzeuge auf abgerissenen Straßen fahren ihre Route noch zu Ende.
