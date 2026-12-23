# TODO

## In Roblox Studio prüfen (hier nicht testbar)
- [ ] Fahrgefühl, Einsteigen, Kamera, Kollision mit Wänden, Sitzhöhen, Stehpose auf Rollern und Hoverboard
- [ ] Pets: Folgen auf Hängen, in Häusern und hinter Fahrzeugen; Neon- und Mega-Leuchten; Größe der Namensschilder
- [ ] Hatching und Neon-Labor: Kameraabstand, Risse, Aufplatzen des Eis
- [ ] Welt: Licht, Streaming beim Teleport, Laufwege, Beleuchtung der Innenräume
- [ ] Handy: Größe der Schaltflächen, Scrollen langer Pet-Listen, Abstand zu Joystick und Sprungtaste, Einrichten per Touch
- [ ] Wegweiser-Strahl, Emotes, eingebaute Sounds, Körpergröße der Rolle „Kind“
- [ ] Bildrate mit vollem Server (16 Spieler, 32 Pets)
- [ ] Speichern und Handel mit echten DataStores (veröffentlichtes Spiel, zwei Accounts)
- [ ] Spielbalance: Zeit bis zum ersten Basis-Ei (Ziel 10-15 Minuten), Einnahmen aus Aufgaben

## Noch einzurichten
- [ ] Robux-Produkt-IDs und Gamepässe
- [ ] Musik (Audio-ID) und Motorgeräusche
- [ ] Rechtslage für bezahlte Zufallsitems prüfen, bevor Gems für Robux verkauft werden
- [ ] Eigenes Spiel-Icon und Thumbnails; Name auf Verfügbarkeit prüfen

## Ideen für später
- [ ] Fahrzeuge handeln und Gegenstände verkaufen
- [ ] Möbel auf Tischen, Farben für Möbel, Einrichten mit Gamepad
- [ ] Emojis durch eigene Icon-Grafiken und Part-Modelle durch Meshes ersetzen
- [ ] Familien und Partys, Saison-Events und wechselnde Eier
- [ ] Übersetzungen (Texte sind derzeit fest auf Deutsch)

## Tier-Animationen in Studio prüfen
- [ ] Tier antippen (Handy) und anklicken (PC): Tier kommt, Figur geht in die Hocke, Hand liegt auf dem Kopf (auch mit großen und kleinen Avataren)
- [ ] Fremdes Tier streicheln, beide Spieler sehen es
- [ ] Füttern, Trinken und Spielzeug mit einem kleinen und einem großen Tier
- [ ] Bildrate auf dem Handy mit vielen fressenden Tieren

## Briefkasten und Ladebildschirm in Studio prüfen
- [ ] Briefkasten: Haus kaufen, gleich einziehen, Haus auf dem Grundstück wechselt
- [ ] Haus betreten und verlassen: der Bildschirm ist schwarz, bevor die Figur versetzt wird (auch mit schlechter Verbindung)
- [ ] Start: Splash (`src/first`) erscheint sofort und geht ohne Sprung in den Titelbildschirm über; das laufende Tier ruckelt nicht
- [ ] Fliegende Tiere: Höhe, Flügelschlag und Landung mit echter Laufgeschwindigkeit ansehen; unter Brücken und in Läden prüfen
- [ ] Noppen: Sind sie auf Wiese, Bäumen und Häusern zu sehen (`Config/Studs.luau`, Style "Surface")? Wenn nicht, Style auf "Model" stellen
- [ ] Block-Gelände: Bildrate auf einem Handy in Park und Wald messen (bis zu 20.000 Teile auf der Karte); wenn es ruckelt, `TREES` in `World/Nature.luau` oder `StreamingTargetRadius` senken

## Handy-Ansicht in Studio prüfen (Geräte-Emulator und echtes Handy)
- [ ] Fenster nutzen die ganze Höhe, liegen neben den Roblox-Knöpfen und nicht unter einer Kerbe (`MenuController._fit`)
- [ ] Bei offenem Fenster verschwinden die übrigen Knöpfe und kommen beim Schließen zurück
- [ ] Unsichtbare Tippfläche um das rote Kreuz, die Reiter und die Bedürfnisse (`UIKit.TouchArea`)
- [ ] „Grafik automatisch“: schaltet unter 25 Bildern pro Sekunde nach etwa 25 Sekunden um; Schwelle in `DetailController`
- [ ] Streaming mit Radius 384: tauchen Häuser oder der Höhlenberg beim Fahren störend spät auf? Speicher im Auge behalten (F9)

## Neue Oberfläche in Studio prüfen
- [ ] Schnellleiste: Tasten 1–5, B für den Rucksack; stört die Roblox-Standardleiste nicht
- [ ] Handy: Leiste und Knopfspalte liegen frei von Daumenstick und Sprungtaste, Rucksackfenster passt
- [ ] Rucksack: Info-Karte steht neben der Kachel (Maus) und bleibt beim Scrollen im Fenster
- [ ] Handel mit zwei Spielern: Sätze, Wünsche mit „Dazulegen“, Tauschalbum des anderen ansehen
- [ ] Symbole (`UI/Icons.luau`): Umrisse, Dächer und Edelstein in Studio ansehen (abgeschnittene, gedrehte Rahmen); eigene PNGs dort in `IMAGES` eintragen

## Wohngebiet und Portal in Studio prüfen
- [ ] Start im Wohngebiet; durch das Portal in die Stadt und zurück: Ladebildschirm kommt rechtzeitig, niemand fällt durch den Boden
- [ ] Mit einem Fahrzeug durch das Portal: man steigt aus und kommt allein an
- [ ] Wegweiser führt zuerst zum Portal und danach weiter zum Ziel
- [ ] Map im Bearbeitungsmodus: Workspace → Map ist sichtbar, etwas verschieben, speichern, Play: die Änderung ist im Spiel
- [ ] Windmühle, Karussell und Portalstrahlen drehen sich um ihre Mitte
