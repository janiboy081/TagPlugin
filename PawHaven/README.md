# PawHaven

Ein Social-Roleplay-Spiel für Roblox, in dem man Haustiere sammelt, aufzieht und tauscht. Alle Namen, Modelle, Texte und Inhalte sind eigene Entwürfe; die Modelle entstehen aus Parts im Code. „PawHaven“ ist ein Arbeitstitel.

## In Roblox Studio öffnen

**Schnellster Weg:** `build/PawHaven.rbxl` in Roblox Studio öffnen und **Play** (F5) drücken. Stadt, Häuser, Pets und Oberfläche baut das Spiel beim Start selbst auf. Im Bearbeitungsmodus ist die Welt deshalb leer.

**Zum Weiterentwickeln (Rojo):**
1. [Rojo 7](https://rojo.space) und das Rojo-Plugin für Studio installieren.
2. Im Ordner `PawHaven` `rojo serve` starten und in Studio über das Plugin verbinden.
3. Neue Platzdatei bauen: `rojo build -o build/PawHaven.rbxl`

## Einmalig einrichten

1. Spiel veröffentlichen: **File → Publish to Roblox**.
2. **Game Settings → Security → Enable Studio Access to API Services** einschalten. Ohne das speichert Studio nur für die laufende Sitzung (es erscheint eine Warnung).
3. **Game Settings → Avatar:** R15.
4. **Maximale Spielerzahl: 16.** So viele Grundstücke gibt es.
5. Optional:
   - Robux-Produkte und Gamepässe auf create.roblox.com anlegen und die IDs in `src/shared/Config/Products.luau` eintragen. Bei ID 0 steht im Spiel „Bald verfügbar“.
   - Musik: Audio-ID in `MUSIC_ID` in `src/client/Controllers/SoundController.luau` eintragen.
   - Promo-Codes: `CODES` in `src/server/Services/CodeService.luau`.

Werden Gems für Robux verkauft und Eier für Gems, gelten Roblox' Regeln für bezahlte Zufallsitems. Die Chancen zeigt der Eierladen an. Prüfe vor der Freischaltung die aktuellen Richtlinien (siehe `TODO.md`).

## Mehrere Spieler testen

In Studio unter **Test → Clients and Servers** zwei Spieler starten, um Handel, Besuche und Mitfahren auszuprobieren.

## Aufbau

| Ordner | Inhalt |
|---|---|
| `src/shared` | Konfiguration, Regeln, Modell-Baukästen, Remote-Definitionen |
| `src/server` | Services (Daten, Wirtschaft, Pets, Handel, Häuser, Fahrzeuge …), Weltbau |
| `src/client` | Controller, Menüs, UI-Kit, Effekte |
| `tests` | Automatische Tests samt Roblox-Simulator |
| `docs/ARCHITECTURE.md` | Verbindliche Regeln und Schnittstellen |

Inhalte erweitern: neue Einträge in `src/shared/Config` (`Pets` + `PetLooks`, `Eggs`, `Items`, `Furniture`, `Houses`, `Vehicles`, `Quests`). Bestehende IDs nie umbenennen, sie stehen in den Spielständen.

## Tests

`tools/check.sh` prüft alle Typen gegen die echte Roblox-API und führt die Tests aus (etwa eine halbe Minute). Bilder wie auf einem Handy: `tools/SceneExport.luau <Ordner> 844x390`. `tools/check.sh '<Typfilter>' trade` beschränkt den Lauf auf eine Spec. Benötigt werden `rojo`, `lune` und `luau-lsp` im PATH.

Der Simulator führt den echten Server- und Client-Code mit virtueller Zeit aus. **Nicht** simuliert werden Physik, Rendering, Touch-Bedienung und das echte Roblox-Netzwerk. Dafür gibt es die Studio-Checkliste in `TODO.md`.
