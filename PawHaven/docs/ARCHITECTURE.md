# PawHaven - Architektur und Schnittstellen

Dieses Dokument ist verbindlich für alle Module. Code und Kommentare sind Englisch, alle Texte für Spieler Deutsch.

## Grundregeln

1. **Server entscheidet.** Der Client schickt nur Absichten (IDs), nie Preise, Mengen an Belohnung, Drop-Ergebnisse oder Positionen, denen man blind vertraut.
2. **Remotes nur über `Shared/Net`.** Definition in `Shared/Remotes/<Domain>.luau` mit Validatoren (`Util/Check`) und Rate-Limit. Function-Handler liefern `(ok, resultOderDeutscheMeldung)`.
3. **Daten:** `DataService.Get(player)` holen, *ohne Yield* prüfen und ändern, danach `DataService.MarkDirty(player, key, subKey?)`. Nach jedem Yield neu holen. Nur String-Keys in Maps, keine Instanzen/Vector3 speichern. Neue Felder: `Types.luau` + `DataTemplate.luau`.
4. **Geld** nur über `EconomyService` (`Add`, `TrySpend`, `Balance`), **stapelbare Items** nur über `InventoryService` (`Add`, `TryRemove`, `Count`), **Pets** nur über `PetService`.
5. **Kein direkter Require-Zyklus.** Schichten: Data → Notify/Economy/Inventory/Zone/Interaction → Pet/Vehicle/Housing → Egg/Fusion/Needs → Reward → Shop/Quest/Daily/Trade. Nach "oben" kommuniziert man über `Bus` (Eventliste in `server/Bus.luau`).
6. Loader: jedes ModuleScript direkt in `Services`, `Controllers`, `Menus` wird automatisch geladen. `Init()` (Handler registrieren, kein Yield) → `Start()` → `LateStart()`. Hilfsmodule gehören in Unterordner oder nach `World/`, `Builders/`.
7. `--!strict`, keine globalen Variablen, `task.*` statt `wait/spawn/delay`, Verbindungen aufräumen (`Maid`), keine Schleifen pro Pet/Spieler auf dem Server, wenn eine gemeinsame reicht.
8. Nur eigene Inhalte. Keine Asset-IDs erfinden: Modelle entstehen aus Parts, Symbole sind Emojis, Sounds nur `rbxasset://sounds/...`.

## Öffentliche Server-APIs (Signaturen sind fest)

```lua
PetService.Create(player, petId, { Kind?, Xp?, Origin }) -> PetData?   -- feuert Bus PetObtained, pflegt Journal
PetService.Get(player, uid) -> PetData?
PetService.Remove(player, uid) -> PetData?      -- legt ab und löscht (Fusion, Freilassen, Handel)
PetService.Insert(player, pet: PetData) -> ()   -- fügt vorhandenes Pet ein (Handel), pflegt Journal
PetService.AddXp(player, uid, amount)           -- XpRate, Level-/Altersevents
PetService.GetEquipped(player) -> { string }    -- uids, max. 2
PetService.SetAction(player, uid, action: string?, duration?, itemId?)  -- sichtbare Aktion: "Eat","Drink","Sleep","Shower","Play","Sit","Stroke","Trick_*", nil
EggService.AddProgress(player, amount)          -- 1 pro erfülltem Bedürfnis; EggService hört selbst auf Bus NeedCompleted
NeedsService.Progress(player, needId, ownerKey?) -> boolean  -- startet/beendet ein aktives Bedürfnis über eine Station
NeedsService.UseItem(player, needId, ownerKey) -> boolean    -- erfüllt ein aktives Bedürfnis sofort (Futter/Spielzeug)
VehicleService.Grant(player, vehicleId) -> uid?
HousingService.GrantHouse(player, houseId) -> boolean
RewardService.Grant(player, reward, reason) -> { string }  -- Klartextliste für UI
ZoneService.IsIn(player, zoneId) -> boolean
InteractionService.Register(type, handler(player, part, id))
NotifyService.Send(player, text, kind?) / OpenMenu(player, menuName, args?)
```

Reward-Tabelle: `{ Cash = 100?, Gems = 5?, Items = { [catalogId] = n }?, Pet = petId?, Vehicle = vehicleId? }`
(Eier, Futter, Möbel, Geschenke = `Items`).

`Shop_Buy (id, count)` ist der **einzige** Kaufweg für alles im `Catalog` (Ei, Futter, Spielzeug, Möbel, Pet, Haus, Fahrzeug). Alle Shop-Menüs rufen ihn auf.

## Pets in der Welt

Der Server erzeugt **keine** Pet-Modelle. `PetService` pflegt `ReplicatedStorage.PetState` (Folder) → pro ausgerüstetem Pet eine `Configuration` mit Name = uid und Attributen
`OwnerId (number)`, `PetId`, `Kind`, `Age (1-6)`, `DisplayName`, `Slot (1|2)`, `Action (string, "" = folgen)`, `ActionUntil (workspace:GetServerTimeNow-Zeit, 0 = offen)`, `ActionItem (Futter/Spielzeug der Aktion, sonst nil)`, `StrokeBy (UserId, nur bei "Stroke")`.

Client: `PetRender/Animator` (reine Mathematik: Gangarten, Gewohnheiten beim Warten, Aktionen), `Props` + `PropModels` (Napf, Futter, Spielzeug; neues Futter oder Spielzeug braucht dort ein Modell, ein Test prüft das), `Flight` (Arten mit `Flight` in `PetLooks` fliegen beim Folgen statt zu laufen: Start, Flügelschlag, Gleiten, Landung, Anlegen der Flügel; Aktionen beginnen erst nach der Landung), `StrokePose` (Haltung des streichelnden Spielers), `StrokeController` (Antippen, Hand-Knopf → Remote `Pet_Stroke`). Vorschau als Video: `tools/PetClip.luau` + `tools/clip.js`.
Während ein Ei im Inkubator ist, gibt es zusätzlich eine `Configuration` namens `egg_<userId>` mit `OwnerId`, `EggId`, `Progress (0..1)`.
`PetRenderController` (Client) baut daraus lokale Modelle, lässt sie folgen und animiert sie für alle sichtbaren Spieler.
`PetModelBuilder.Build(petId, kind?, age?) -> Model` (verankert, PrimaryPart = Körper, Blickrichtung -Z, Füße auf der Unterseite der Bounding Box) wird auch von der UI für Vorschauen benutzt.

## Welt

`Shared/Config/WorldLayout.luau`: Bereiche, Grundstücke, Innenräume (Schlüssel sind fest, Werte darf nur das Weltmodul ändern).
Tags (CollectionService):
- `Zone`: unsichtbares, nicht kollidierendes Part mit Attribut `ZoneId` (= Bereichs-ID in `WorldLayout.Areas`).
- `Interact`: Part mit `InteractType`, `InteractId`, `PromptText?`, `ObjectText?`, `HoldTime?`, `Range?`. Typen:
  `Menu` (öffnet Client-Menü InteractId), `Need` (Bedürfnis-Station, InteractId = needId), `HouseDoor` und `Mailbox` (InteractId = Lot-Index), `HouseExit`, `Secret` (InteractId = secretId), `Gift`-/weitere Typen registriert das jeweilige Modul.
`WorldService` baut die Karte in `Init` nach `workspace.Map`; `HousingService` baut Häuser nach `workspace.Houses` und Innenräume nach `workspace.Interiors`; Fahrzeuge liegen in `workspace.Vehicles`.

## Client

- `ClientData.Get()` (nur lesen), `ClientData.OnChanged(key, fn(value, subKey?))`.
- `Net.Call(name, ...) -> ok, result`; `Toast.Call` zeigt Fehlermeldungen automatisch; `Toast.Show(text, kind)`.
- `MenuController.Register/Open/Close/Toggle`. UI nur mit `UI/UIKit` + `UI/Theme` bauen, Designpixel für 1280x720 (skaliert automatisch), Touch-Ziele ≥ 40 px, Listen in `UIKit.Scroll`.
- 3D-Vorschauen sind teuer: `UIKit.ItemCard` nur für sichtbare/gefilterte Listen; Listen inkrementell oder mit Limit aufbauen.

Menünamen: `Main`, `Inventory` (Pets + Items), `PetDetails` (args `{Uid}`), `Journal`, `EggShop`, `Fusion`, `PetShop`, `Shop` (Supermarkt), `Premium`, `FurnitureShop`, `Housing`, `VehicleShop`, `Vehicles`, `Trade`, `TradeHistory`, `Tasks` (Aufgaben + Erfolge), `Daily`, `Profile`, `Settings`, `Map`.

Attribute am `LocalPlayer`: `TitleScreen`, `Driving`, `Decorating` (HUD tritt zurück), `HomeLot`, `InHouseLot`, `CanDecorate`, `HouseTravel` (Text des schwarzen Ladebildschirms während eines Teleports), `HouseTravelTo` (Haus, das er zeigt) (vom Server gesetzt). Automatisch öffnende Fenster warten, bis `TitleScreen` nicht mehr true ist.

Weitere Server-APIs: `VehicleService.Exit(player)` vor jedem Teleport, `HousingService.GetLot(player)` (Grundstück des Hauses, in dem der Spieler gerade ist; das eigene steht im Attribut `HomeLot`), `PetService.HasSpace/SetLocked/IsLocked`.

## Tests

`tests/journey.spec.luau` spielt das ganze Spiel mit zwei Clients durch. Specs aus `NO_TOWN` in `tests/run.luau` laufen ohne Stadt, alle anderen mit.

`tools/check.sh [typfilter] [testfilter]` prüft Typen gegen die echte Roblox-API und führt `tests/*.spec.luau` in einem Simulator aus (`tests/sim.luau`, virtuelle Zeit, mehrere Spieler, echte Server- und Client-Skripte). Jedes Modul bekommt eigene Specs.
