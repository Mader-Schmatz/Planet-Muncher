# CLAUDE.md – Planet Muncher

## Projektziel
**Planet Muncher** ist ein Incremental Game für Roblox. Die Welt besteht zu 100 % aus Kuchen. Man startet winzig mit einem Teelöffel, gräbt und isst sich
durch die Schichten, wächst durch Kalorien und kauft immer größere Werkzeuge. Ist die Erde aufgegessen, geht es klein, aber mit
dauerhaftem Bonus auf dem nächsten Planeten weiter.

- **Zielgruppe:** 8–12 Jahre, Handy zuerst.
- **Stil:** bunter Low-Poly-Comic. Modelle zuerst aus einfachen Parts, später austauschbar.
- **Sprachen:** Deutsch und Englisch.

Das Projekt läuft in Phasen. **Jede Phase beginnt erst nach Freigabe durch den Nutzer.**

---

## Entscheidungen

### Vom Nutzer festgelegt (nicht ohne Rückfrage ändern)
| Thema | Entscheidung |
|---|---|
| Kuchen abbauen | Echte Löcher und Tunnel im Boden |
| Wachstum | Stufenlos auf einer Karte |
| Weltform | Flache, tiefe Karte mit Schichten bis zum Kern |
| Währung | Kalorien kaufen Werkzeuge |
| Bremsen | Voller Magen, härtere Schichten und steigende Preise |
| Planet leer | Neuer Planet, Neustart klein, dauerhafter Bonus |
| Mehrspieler | Eigener Kuchenbereich pro Spieler, Besuche möglich |
| Gäste | Abbauen nur mit Erlaubnis, es zählt das schwächere Werkzeug |
| Kalorien bei Besuch | Gast bekommt pro Menge gleich viel wie der Besitzer, Besitzer zusätzlich 5 % |
| Werkzeuge pro Planet | Jeder Planet hat eigene Werkzeuge, die sich anders spielen |
| Pets | Aus Eiern, die man beim Graben findet |
| Monetarisierung | Game Passes, Boosts und Kosmetik (Pets, Trails, Werkzeuge) |
| Erste Version | Mittel: Grundspiel, Pets, Besuche und zweiter Planet |

Alle übrigen Werte in dieser Datei hat der Nutzer für die erste Version bestätigt. Zahlen bleiben in der Config änderbar.
Es gibt keinen Offline-Fortschritt.

### Name
- Spielname in allen Sprachen: **Planet Muncher**. Untertitel: „Iss die Kuchen-Erde!“ / “Eat the Cake Earth!”
- „Kuchen-Erde“ (englisch “Cake Earth”) ist nur der Name des ersten Planeten.
- Der Name steht an einer Stelle in `Locale/`, nicht verstreut im Code. Projektname in Rojo: `planet-muncher`.

---

## Architekturregeln (nicht verhandelbar)
1. **Der Server ist autoritativ.** Der Client sendet nur Absichten („grabe in diese Richtung“). Kalorien, Volumen, Käufe, Funde und Größe berechnet der Server.
2. **Jede Remote** prüft Typen (auch NaN/Inf), Reichweite, Cooldown und Berechtigung. Alle Remotes stehen in `Net.luau`.
3. **Spielerdaten nur über `DataService`** (ProfileStore). `PlayerData.version` plus Migration und Test bei jeder Schemaänderung.
4. **Reine Logik in `shared/Core/`** ohne Roblox-APIs, damit sie ohne Studio testbar ist.
5. **Alle Zahlen in `shared/Config/`**, keine Magic Numbers im Code.
6. **`ProcessReceipt` ist idempotent:** `PurchaseId` speichern, `PurchaseGranted` erst nach erfolgreichem Speichern zurückgeben.
7. **Keine Spiellogik im UI-Code.**

---

## Spielmechanik

### Graben und Kalorien
- Umsetzung mit Roblox-Terrain. Ein Biss entfernt die Form des Werkzeugs (`FillBall`/`FillCylinder`/`FillBlock` mit `Air` oder eigene Occupancy-Berechnung, siehe Phase 0).
- Der Server misst Occupancy **vor und nach** dem Biss. Kalorien = tatsächlich entferntes Volumen × Kaloriendichte der Schicht. Luft bringt nichts.
- Die Bissform ist Teil der Werkzeugdaten (`ball`, `cylinder`, `block`). `DigMath` und `DigService` behandeln alle Formen gleich, ohne Sonderfälle pro Werkzeug.
- Ein Biss entfernt nur Schichten, für die das Werkzeug reicht. Härtere Voxel in der Bissform bleiben stehen, mit Hinweis „Besseres Werkzeug nötig“.
- Boden und Außenwände des Bereichs sind unzerstörbar.

### Kalorien: zwei Zähler
- `lifetimeCalories`: alle auf diesem Planeten verdauten Kalorien. Bestimmt die Größe und sinkt nie, außer beim Planetenwechsel.
- `calories`: Guthaben zum Ausgeben. **Ausgeben macht nie kleiner.**

### Magen
- Gegessenes landet zuerst im Magen. Ist er voll, geht kein weiterer Biss. Der letzte Biss wird auf den freien Platz begrenzt.
- Verdauen an einer Station wandelt den Inhalt in Kalorien um. Upgrades: Magengröße, Tempo, automatisches Verdauen.
- Von überall gibt es einen Knopf „Nach oben“ zur Station. Er hilft auch, wenn man im eigenen Loch feststeckt.

### Größe
- Stetig und logarithmisch: `scale = clamp(MIN_SCALE + k * log10(1 + lifetimeCalories / c0), MIN_SCALE, MAX_SCALE)`, `MIN_SCALE` = 0,6, `MAX_SCALE` = 16.
- Der kleine Start ist eine Entscheidung des Nutzers vom 30.12.2026: Bei Größe 1 blieb die Figur in senkrechten Teelöffel-Löchern stecken.
- Die **angezeigte** Größe (cm → m → km) ist eine eigene Funktion und darf unbegrenzt weiterwachsen.
- Kamera-Abstand, Laufgeschwindigkeit, Sprungkraft und Reichweite wachsen mit.

### Werkzeuge (Startwerte für die erste Version)
Jeder Planet hat ein **eigenes Werkzeug-Set mit 5 Stufen**. Neue Namen allein reichen nicht: Die Werkzeuge müssen sich durch Bissform,
Reichweite oder Bedienung anders spielen. Das Volumen pro Stufe bleibt zwischen den Planeten ähnlich, damit das Balancing vergleichbar ist.

**Kuchen-Erde: löffeln und schaufeln (Kugelform)**

| Stufe | Werkzeug | Bissradius (Studs) | Volumen ca. (Voxel) | Schafft Schicht bis |
|---|---|---|---|---|
| 1 | Teelöffel | 4 | 4 | Sahne |
| 2 | Esslöffel | 5,5 | 11 | Teig |
| 3 | Tortenheber | 8,5 | 40 | Schokolade |
| 4 | Schaufel | 13 | 144 | Karamell |
| 5 | Bagger | 20 | 524 | Kern |

Der Teelöffel hat seit dem 30.12.2026 Radius 4 statt 2,5 (Entscheidung des Nutzers): Kleinere Löcher glättet Roblox fast weg, siehe `docs/spike-results.md`.
Die Stufen 2 bis 4 sind mitgewachsen, damit jeder Kauf spürbar bleibt.

**Donut-Mond: bohren, stechen und sprengen**

| Stufe | Werkzeug | Bissform (Studs) | Volumen ca. (Voxel) | Spielgefühl | Schafft Schicht bis |
|---|---|---|---|---|---|
| 1 | Strohhalm | Zylinder, Radius 3,5, Tiefe 7 | 4 | saugt schmale Tunnel | Zuckerguss |
| 2 | Keksausstecher | Zylinder, Radius 6, Tiefe 6,2 | 11 | sticht flache Scheiben aus | Streusel |
| 3 | Nudelholz | Block 26 × 8 × 12,5 | 41 | räumt breite Bahnen ab | Donut-Teig |
| 4 | Zuckerguss-Kanone | Kugel, Radius 13 | 144 | gräbt auf Entfernung | Füllung |
| 5 | Donut-Bohrer | Zylinder, Radius 14, Tiefe 54 | 520 | bohrt tiefe Schächte | Kern |

Ideen für weitere Planeten: Spitzhacke, Tortenbohrer, Schwarzes Loch. Werkzeuge sind reine Daten in `Tools.luau`, geordnet nach `planetId` und Stufe.
Werkzeug-Skins gehören zu einem bestimmten Werkzeug. Der Shop zeigt an, auf welchem Planeten man es benutzt.

### Planeten
- Erste Version: **Kuchen-Erde** und **Donut-Mond**, je 5 Schichten mit eigener Härte und Kaloriendichte.
- Geschafft ist ein Planet, wenn 80 % des Volumens gegessen **und** der Kern geöffnet ist. 100 % wäre mühsames Krümelsuchen.
- Der Wechsel ist freiwillig und zeigt vorher, was bleibt und was verloren geht.
- **Bleibt:** Pets, Kosmetik, Käufe, Statistiken, Planeten-Bonus. **Zurück auf Start:** Kalorien, Größe, Upgrades, Löcher.
- Die alten Werkzeuge werden durch das Set des neuen Planeten ersetzt, man beginnt dort mit Stufe 1.
- Der Planeten-Bonus ist additiv (Vorschlag +50 % pro Planet), damit die Zahlen nicht explodieren.

### Kein Softlock
Kuchen wächst nicht nach, die Kalorien pro Planet sind also **endlich**. Daraus folgt:
- Jede Schicht enthält mindestens das 3-Fache der Kosten für das nächste Werkzeug, ohne Pets, Boosts und Käufe gerechnet.
- Alle Gäste zusammen dürfen höchstens 25 % einer Schicht essen. Danach ist sie für Gäste gesperrt.
- Notausgang: Reichen erreichbarer Kuchen, Mageninhalt und Guthaben nicht für das nächste Werkzeug, fällt Krümelregen, bis es reicht.
- Eine Simulation prüft das für jeden Planeten (siehe Tests).

### Besuche
- Standard: Gäste dürfen schauen, aber **nicht** abbauen. Der Besitzer erlaubt es pro Person und kann es jederzeit entziehen.
- **Werkzeugregel:** `effektiveStufe = min(Stufe Gast, Stufe Besitzer)`.
  - Großer besucht Kleinen: Er hat nur die Werkzeuge des Kleinen.
  - Kleiner besucht Großen: Er behält seine eigenen Werkzeuge.
- Während des Besuchs benutzt der Gast das Werkzeug-Set des besuchten Planeten in seiner effektiven Stufe.
- Für den Größen-Bonus auf den Biss gilt dasselbe `min`, sonst umgeht ein großer Gast die Regel.
- Die Figur des Gastes schrumpft für die Dauer des Besuchs höchstens auf die Größe des Besitzers.
- **Kalorien:** Für dieselbe Menge Kuchen bekommt der Gast genauso viele Kalorien, wie der Besitzer bekäme. Es zählen also die Kalorien-Boni des Besitzers, nicht die des Gastes. Sie landen im Magen des Gastes.
- Der Besitzer bekommt zusätzlich **5 %** davon direkt als Kalorien. Der Bonus wird neu erzeugt, dem Gast wird nichts abgezogen.
- **Verschiedene Planeten:** Die Kalorien werden auf den Planeten des Gastes umgerechnet, Schicht n dort zählt wie Schicht n bei ihm. Sonst überspringt ein Anfänger mit einem Besuch auf einem späteren Planeten den ganzen Fortschritt.
- Eier im Kuchen gehören dem Besitzer, Gäste können sie nicht einsammeln.
- Verlässt der Besitzer den Server, kommen Gäste sicher in ihren Bereich zurück. Berechtigungen gelten nur für die laufende Sitzung.

### Pets
- Eier sind an seeded Positionen im Kuchen versteckt. Tiefere Schichten enthalten seltenere Eier.
- Der Server legt Fund und Inhalt fest. Eipositionen gehen **nie** vorab an den Client. Geöffnete Eier werden gespeichert, Rejoin bringt keine neuen.
- Bis zu 3 Pets ausgerüstet. Boni sind additiv: Kalorien, Magengröße, Verdauungstempo.

---

## Monetarisierung und Kinderschutz
| Typ | Inhalt | Preisvorschlag (Robux) |
|---|---|---|
| Game Pass | Doppelte Kalorien | 399 |
| Game Pass | Automatisches Verdauen | 199 |
| Game Pass | +1 Pet-Platz | 249 |
| Developer Product | 2× Kalorien für 15 Minuten | 49 |
| Kosmetik | Pet-Skins, Trails, Werkzeug-Skins | 49–199 |

Produkt-IDs sind Platzhalter in `Products.luau`. Kosmetik bringt keine Spielvorteile.

**Verstößt eine Anforderung gegen diese Regeln: nicht umsetzen, Konflikt nennen und nachfragen.**
- Keine Zufallskäufe mit Robux. Auch keine Eier, kein Eier-Glück und keine Fundchancen gegen Robux.
- Jeder Kauf zeigt vorher genau, was man bekommt. Kein Kaufdruck, keine falschen Countdowns, keine Popups beim Start.
- Das Spiel ist ohne Käufe vollständig durchspielbar.
- Selbst eingegebene Texte (z. B. Pet-Namen) immer durch den Roblox-Textfilter.
- Wachsen ist reiner Comic-Spaß: keine Witze über Körper oder Gewicht, keine Diät-Themen.

---

## Technik

### Stack
Luau (`--!strict`), Rojo, Rokit, Wally, ProfileStore, selene, StyLua. Tests der reinen Logik mit **Lune**, weil Claude Code sie ohne Studio ausführen kann.

### Maße und Speicher
- Bereich pro Spieler: 512 × 512 Studs, 256 tief = 128 × 128 × 64 Voxel = 1.048.576 Voxel.
- Höchstens 6 Spieler pro Server, Bereiche mit großem Abstand zueinander.
- Löcher speichern: Chunks mit 8 × 8 × 8 Voxeln, nur veränderte Chunks, **genauer Füllstand pro Voxel** (1 Byte, so fein wie Roblox selbst). Entscheidung des Nutzers vom 30.12.2026: Löcher müssen nach dem Rejoin genau gleich aussehen.
  - Komplett gegessene Chunks brauchen nur 3 Byte, gemischte 2 Bit pro Voxel plus 1 Byte je angebissenem Voxel.
  - Schlimmster Fall: 1.054.726 Byte, als Base64 1.406.304 Zeichen. Das DataStore-Limit liegt bei 4.194.304 Zeichen pro Key.
  - Es geht nichts durch Rundung verloren. Der gegessene Anteil wird deshalb beim Laden aus den Löchern berechnet, ein eigener Zähler ist nicht nötig.
- Laden: Schichten füllen, dann Löcher über mehrere Frames verteilt ausschneiden. Die Figur erst danach freigeben.

### Struktur
```
src/
  shared/
    Core/        Economy, Growth, DigMath, ChunkMask, VisitRules, PetRolls   (rein, getestet)
    Config/      Tools, Planets, Layers, Upgrades, Pets, Products, Balance
    Locale/      de, en
    Net.luau  Types.luau
  server/
    Services/    Data, Plot, Dig, Stomach, Growth, Shop, Planet, Visit, Pet, Monetization
    init.server.luau
  client/
    Controllers/ Input, Camera, Effects, Hud, Shop, Visit, Pets
    init.client.luau
tests/           Lune-Tests und Economy-Simulation
docs/            Doku (Deutsch)
```

### Befehle
```bash
rokit install                      # Toolchain
wally install                      # Pakete
rojo serve                         # Live-Sync mit Studio
rojo build -o build.rbxl           # Place bauen
lune run tests/run                 # Unit-Tests
lune run tests/simulate            # Economy-Simulation
selene src && stylua --check src   # Lint und Format
```

---

## Phase 0 – Spike (zuerst, vor jedem Gameplay)
Echte Löcher und stufenloses Wachstum sind die größten Risiken. Minimaler Place: ein Kuchenbereich, Graben per Tippen, Regler für die Figurgröße.

| Frage | Zielwert |
|---|---|
| Wirkt der Teelöffel-Biss trotz 4-Stud-Raster gut? | sichtbares, weiches Loch |
| `FillBall` oder eigene Occupancy: Welche Variante misst Volumen genauer? | Abweichung < 5 % |
| Zylinder und Block, auch schräg: Volumen genau gemessen? | Abweichung < 5 % |
| Bagger-Biss: Serverzeit | < 5 ms |
| 6 Spieler graben gleichzeitig | Server-Heartbeat stabil bei 60 Hz |
| FPS auf einem Mittelklasse-Handy | ≥ 30 |
| Figur bei Größe 0,6, 1, 4, 8, 16: laufen, springen, graben | kein Schleudern, kein Einsinken |
| Wachsen während des Laufens | keine Geschwindigkeitssprünge |
| Schlimmsten Speicherstand laden | < 5 s |

Der Nutzer testet nach `docs/spike-checklist.md`. Messwerte kommen in `docs/spike-results.md`.

**Ausweichpläne, falls ein Ziel verfehlt wird (nicht selbst entscheiden, sondern vorlegen):**
- Teelöffel zu grob: Startradius erhöhen oder kleine Krümel-Objekte für die ersten Minuten.
- Große Figuren instabil: `MAX_SCALE` senken und mehr über Kamera und Anzeige lösen.
- Leistung zu schwach: kleinerer Bereich oder weniger Spieler pro Server.

**Stopp-Punkt:** Empfehlung abgeben und auf Freigabe warten.

## Phase 1 – Grundspiel
Kuchen-Erde mit 5 Schichten, 5 Werkzeuge, Magen und Station, Größe, Upgrades, Speichern inklusive Löcher, HUD für Handy, erste 2 Minuten ohne Textwand erklärt.
**Vor dem Coden:** Tabelle mit Preisen, Kaloriendichten und simulierter Spielzeit zeigen. Ziel: zweites Werkzeug nach 2–3 Minuten, erster Planet nach 2–3 Stunden.

**Freigegeben am 02.01.2027:** Preise, Kaloriendichten, Upgrades und Bisspausen in `docs/economy.md`. Der Größen-Bonus auf den Biss macht schneller (bis 25 %), nicht größer. Der Magen zählt Menge pro Schicht, nicht Kalorien.

## Phase 2 – Zweiter Planet
Planetenwechsel, Donut-Mond mit eigenem Werkzeug-Set, Planeten-Bonus.

## Phase 3 – Besuche
Teleport zu anderen Bereichen, Berechtigungen, Werkzeugregel, Bonus für den Besitzer, Schichtgrenze für Gäste.

## Phase 4 – Pets
Eier im Kuchen, Ausbrüten, Ausrüsten, Sammlung.

## Phase 5 – Shop und Release
Game Passes, Boosts, Kosmetik, Analytics (Tutorial-Abbruch, Zeit bis Werkzeug n, D1-Retention).
Vor dem Release die aktuellen Roblox-Vorgaben zu Altersfreigabe und Veröffentlichung für Kinder prüfen.

---

## Bekannte Fehlerquellen (aktiv prüfen)
- **`ScaleTo` bei bewegter Figur** kann sie wegschleudern. Nur auf dem Server und in kleinen Schritten skalieren (höchstens 2× pro Sekunde), Geschwindigkeit davor sichern und danach wieder setzen.
- **Terrain-Auflösung ist fest 4 Studs.** `ReadVoxels`/`WriteVoxels` brauchen am Raster ausgerichtete Regionen mit höchstens 4.194.304 Voxeln.
- **Terrain-Materialfarben gelten für den ganzen Server.** Spieler auf verschiedenen Planeten teilen sie sich, jeder Planet braucht deshalb eigene Materialien.
- **Volumen doppelt gezählt:** Zwei Bisse auf dieselbe Stelle im selben Moment nacheinander verarbeiten.
- **Speichern beim Verlassen:** Löcher, Kalorien und Eier liegen im selben Profil und werden gemeinsam gespeichert. Sonst lassen sich Kalorien durch Rejoin duplizieren.
- **Berechtigung entzogen, Werkzeug oder Planet gewechselt:** Die Besuchsregel bei jedem Biss neu prüfen, nicht nur beim Beitritt.
- **Große Zahlen:** Anzeige mit K, M, B, T. Alle Werte bleiben unter 2^53.

---

## Tests
- `DigMath`: Luft bringt 0, harte Schichten bleiben stehen, Magenlimit greift.
- `ChunkMask`: Speichern und Laden ergibt dieselbe Maske, auch leer und komplett gegessen.
- `VisitRules`: groß zu klein, klein zu groß, gleich, ohne Erlaubnis, Erlaubnis entzogen, Schichtgrenze erreicht, gleiche Kalorien wie der Besitzer, 5 % Bonus, verschiedene Planeten.
- `Growth`: stetig, nie fallend, nie über `MAX_SCALE`.
- **Simulation:** Planet ohne Käufe und Pets durchspielbar, auch wenn Gäste ihr Limit in jeder Schicht ausschöpfen. 1.000 Seeds.
- Migrationen: Fixture pro Schemaversion.

## Abnahme der ersten Version
- Neuer Spieler kauft sein zweites Werkzeug in unter 3 Minuten, ohne Hilfe.
- 30 Minuten mit 6 Spielern auf einem Server: keine Fehler, kein stetig wachsender Speicher.
- Verlassen und wieder beitreten: Löcher, Kalorien, Größe und Pets sind unverändert.
- Großer Gast bei kleinem Besitzer gräbt mit dessen Werkzeugstufe, der kleine Gast beim großen mit seiner eigenen.

---

## Arbeitsweise für Claude Code
- Vor jeder Phase einen kurzen Plan zeigen, dann in kleinen, lauffähigen Schritten umsetzen.
- Bei Annahmen zu Terrain oder Skalierung auf `docs/spike-results.md` verweisen, nicht raten.
- Roblox-APIs im Zweifel in den Creator Docs nachschlagen.
- Bezeichner und Kommentare auf Englisch, Doku auf Deutsch, Spieltexte nur über `Locale/`.
- Assets nur mit geklärter Lizenz, eingetragen in `docs/licenses.md`.
- Kleine, thematisch saubere Commits.

**Fertig ist ein Schritt, wenn:** Lint, Format und Tests grün sind, der Server alle neuen Eingaben prüft, Zahlen in der Config stehen
und eine kurze Zusammenfassung mit offenen Punkten und manuellen Studio-Tests vorliegt.
