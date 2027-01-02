# Phase 0: Messwerte

## Automatisch gemessen (Lune, 30.12.2026)

Diese Werte prüfen nur die reine Logik. Sie ersetzen keine Messung in Roblox.

| Frage | Ziel | Ergebnis |
|---|---|---|
| Volumen aller 10 Werkzeuge, gerade und schräg | < 5 % | höchstens 0,97 % Abweichung |
| Löcher nach Speichern und Laden | gleich | alle Füllstände gleich, auch nach mehreren Runden |
| Speichergröße nach 500 gemischten Bissen | < 4.194.304 Zeichen | 313.336 |
| Speichergröße im schlimmsten Fall | < 4.194.304 Zeichen | 1.406.304 |
| Bagger-Biss, nur Berechnung ohne Terrain | < 5 ms | 0,62 ms im Mittel, 0,91 ms höchstens |

## In Roblox gemessen

Studio, 30.12.2026, Labytoby. Client und Server liefen auf demselben PC, das Place war noch nicht bei Roblox gespeichert.

| Frage | Ziel | Studio | Handy / echter Server |
|---|---|---|---|
| Teelöffel-Biss sieht gut aus | weiches Loch | **verfehlt**, ein einzelner Biss ist kaum zu sehen | offen |
| Terrain nach „Speichern und neu laden“ | 0 Voxel anders | 0 von 1.048.576 | offen |
| Löcher nach echtem Rejoin | gleich | Prüfsumme über alle 1.048.576 Voxel zweimal gleich | offen |
| Eigene Berechnung: Volumen | < 5 % | höchstens 1,86 % | – |
| Roblox-Fill: Volumen | < 5 % | **verfehlt**, 1,3 % (Bagger) bis 101,7 % (Teelöffel) | – |
| Bagger-Biss: Serverzeit | < 5 ms | 4,7 ms im Mittel, 7,0 ms höchstens | offen |
| Donut-Bohrer: Serverzeit | (kein eigenes Ziel) | 6,0 ms im Mittel, 12,9 ms höchstens | offen |
| 6 Spieler graben | stabil 60 Hz | 60,0 Hz im Mittel, längster Frame 184 ms | offen |
| FPS | ≥ 30 | – | offen |
| Größe 1, 4, 8, 16 | kein Schleudern, kein Einsinken | im Stand gut, bei 8 und 16 tauchen die Füße beim Laufen über Löcher kurz ein | offen |
| Wachsen beim Laufen | keine Sprünge | keine Sprünge | offen |
| Schlimmsten Stand laden | < 5 s | 0,63 s | offen |

Diese Werte gelten für die alten Werkzeuggrößen (Teelöffel 2,5 Studs). Der Nutzer hat danach 4 Studs gewählt, die Stufen 2 bis 4 beider Planeten sind mitgewachsen. Bagger und Donut-Bohrer sind gleich geblieben.

### Zweiter Lauf mit den neuen Größen (Studio, 30.12.2026)

| Frage | Ergebnis |
|---|---|
| Teelöffel, 1 Biss | als weiche Mulde zu sehen, 4,5 Studs tief |
| Teelöffel, 5 Bisse auf dieselbe Stelle | 9 Studs tief |
| Esslöffel, 1 Biss | 5,6 Studs tief |
| Terrain nach „Speichern und neu laden“ | 0 von 1.048.576 Voxeln anders |
| Eigene Berechnung: Volumen | höchstens 0,72 % Abweichung |
| Roblox-Fill: Volumen | 1,3 % (Bagger) bis 79,3 % (Strohhalm) |
| Bagger-Biss | 4,7 ms im Mittel, 7,9 ms höchstens. Das Ziel < 5 ms gilt nur im Mittel |
| Donut-Bohrer-Biss | 5,5 ms im Mittel, 8,9 ms höchstens |
| Schlimmsten Stand laden | 0,81 s |
| Esslöffel im Stehen, mehrere Bisse | nach 2 bis 3 Bissen ist der Grund außer Reichweite, siehe unten |

### Langer Frame im 6-Spieler-Test

Der Ruckler kam vom Füllen der Testbereiche, nicht vom Graben: `countEaten` ging jedes Mal durch alle 1.048.576 Voxel. Jetzt zählt es nur veränderte Chunks und verteilt die Arbeit auf mehrere Frames. Je zwei Läufe:

| | vorher | nachher |
|---|---|---|
| Längster Frame beim Füllen | 143 und 412 ms | 74 und 60 ms |
| Längster Frame beim Graben | 45 und 83 ms | 39 und 41 ms |
| Server im Mittel | 58,7 und 55,0 Hz | 59,7 und 58,2 Hz |

Frames von 30 bis 55 ms gab es auch ohne Test. Vermutlich liegt das am Test-PC mit vier offenen Studio-Fenstern. Ob 60 Hz stabil sind, muss ein echter Roblox-Server zeigen.

### Warum der Esslöffel im Stehen aufhört (Studio, 30.12.2026)

Protokoll pro Grabanfrage bei Größe 1. Ursache ist die **Reichweite** (18 Studs × 1,1 = 19,8), kein Fehler im Graben. Jede Anfrage kam an, und jeder Biss in Reichweite entfernte Kuchen. Läuft die Figur dem Loch nach, zählten alle 14 Bisse. Das Spiel zeigt jetzt „Zu weit weg, geh näher ran“.

| Werkzeug, Figur steht, Blick schräg nach vorn | Bisse bis zum Stopp | Abstand danach |
|---|---|---|
| Teelöffel | 4 bis 5 | 20,6 bis 21,3 Studs |
| Esslöffel | 2 bis 3 | 21,7 bis 22,9 Studs |
| Bagger | 1 | 34,4 bis 38,0 Studs |

**Teelöffel senkrecht nach unten:** Der Schacht ist zu eng. Bei 4 von 5 Startpunkten blieb die Figur oben hängen, in 2 der 5 Fälle kam sie in 4 s auch mit Laufen und Springen nicht heraus. Mit dem Esslöffel fiel sie in 5 von 5 Fällen mit.

### Warum Füße über Löchern eintauchen (Studio, 30.12.2026)

Roblox stellt die Figur nach dem Boden unter der **Körpermitte** auf, die Füße stehen beim Laufen aber über dem höheren Lochrand.

| Größe | Flacher Boden, tiefster Fuß | Über Löcher, tiefster Fuß |
|---|---|---|
| 1 | -0,02 Studs | -5,20 Studs |
| 8 | -0,07 Studs | -12,02 Studs |
| 16 | -0,16 Studs | -6,47 Studs |

Vorschlag, nicht getestet: Beine auf dem Client mit `IKControl` auf die Bodenhöhe unter dem jeweiligen Fuß setzen.

### Startgröße 0,6, Hinweis und Ego-Ansicht (Studio, 30.12.2026, Stand 7f91eee)

| Prüfung | Ergebnis |
|---|---|
| Teelöffel-Schacht senkrecht, Größe 0,6 | 5 von 5 Startpunkten: Die Figur fällt mit (bei Größe 1 nur 1 von 5) |
| Aus dem Schacht heraus | Springen reicht nicht. „Nach oben“ half in 5 von 5 Fällen |
| Stehen, Laufen, Springen bei 0,6 | Füße höchstens 0,09 Studs im Boden, 11,7 Studs/s, Sprung 4,4 Studs hoch |
| Im Stehen graben bei 0,6, 5 Studs voraus | Teelöffel 5 Bisse, Esslöffel 2, Tortenheber 1, dann „Zu weit weg“ |
| Hinweis „Zu weit weg, geh näher ran“ | erscheint und verschwindet nach 2,4 s |
| Ansicht wechseln | funktioniert. Am PC ist die Maus in der Ego-Ansicht gefangen, zurück geht es mit V |
| Sicht im engen Tunnel | von hinten sieht man mehr |
| Sicht bei Größe 16 | Ego-Ansicht ist besser, die Figur verdeckt das Loch nicht |
| Handy quer, iPhone 7 und Galaxy A06 | Der Sprungknopf überdeckte Schaltflächen. Seitdem liegen sie in einer Reihe oben |
| Knopfleiste oben, quer und hoch (Emulator) | Sprungknopf und Roblox-Leiste sind frei. Der Hinweis steht jetzt unter der Leiste |
| Lange Werkzeugnamen, Handy hoch | Texte schrumpfen, bis sie passen. „Zuckerguss-Kanone“ ist dann sehr klein |

### Echter Rejoin im Roblox-Place (Studio, 30.12.2026, Stand 7f91eee)

Speicher „echt“. Gegraben mit Teelöffel, Esslöffel (dabei ein Tunnel), Bagger und Donut-Bohrer, danach zweimal beendet und neu gestartet.

| | Vorher | Rejoin 1 | Rejoin 2 |
|---|---|---|---|
| Prüfsumme 1 | 1587169637 | 1587169637 | 1587169637 |
| Prüfsumme 2 | 1884159591 | 1884159591 | 1884159591 |
| Leere Voxel | 670 | 670 | 670 |
| Angebissene Voxel | 1.161 | 1.161 | 1.161 |
| Ladezeit | – | 0,39 s | 0,49 s |

Kurz nach dem Laden zeichnet Roblox entfernte Löcher noch grob, wenige Sekunden später fein. Die Daten sind dabei schon gleich.

## Erkenntnisse

- Volumen immer selbst berechnen. Die Fill-Funktionen von Roblox sind bei kleinen Werkzeugen unbrauchbar ungenau.
- Roblox zeichnet die Terrain-Oberfläche etwa 2 Studs außerhalb des gefüllten Volumens (`SURFACE_OFFSET`).
- Ein Biss nimmt seinen Anteil vom **Rest** eines Voxels. Sonst bleibt ein dünner Rest stehen, den Roblox als festen Boden zeichnet, und kleine Werkzeuge hängen fest.
- Nach `Model:ScaleTo` skaliert Roblox die Hüftbewegung der Animation doppelt. `Rig.luau` gleicht das aus.

## Kurztest am Handy (iPhone 18 Pro, veröffentlichtes Spiel, 02.01.2027)

| Frage | Ziel | Ergebnis |
|---|---|---|
| FPS | ≥ 30 | meist 60, niedrigster vom Nutzer gesehener Wert 51 |
| 6 Spieler graben, Lauf 1 | stabil 60 Hz | 60,0 Hz im Mittel, längster Frame 47,7 ms, längster Biss 34,72 ms |
| 6 Spieler graben, Lauf 2 | stabil 60 Hz | 59,8 Hz im Mittel, längster Frame 73,0 ms, längster Biss 63,87 ms |
| Spielstand laden | < 5 s | 33 Chunks mit Löchern in 0,36 s, Speicher „echt“ |
| Einzelne Bisse | < 5 ms | Momentwerte 1,34 ms (Bagger, 70 Voxel) und 1,73 ms (Teelöffel) |

Der Nutzer sah „manchmal sehr kurze“ Ruckler. In beiden Läufen liegen der längste Biss und der längste Server-Frame nah beieinander. Einzelne Bisse auf dem Server sind deshalb der wahrscheinlichste Grund, bewiesen ist das nicht. Die vielen kleinen Tabellen beim Zeichnen des Terrains (`CakeTerrain.draw`) sind der erste Verdacht.

Nicht gemessen: ältere und schwächere Handys, der Mittelwert der Bisszeit auf dem echten Server, ein Vergleich aller Voxel nach einem Rejoin am Handy.

## Ursache der langen Bisse (Studio, 02.01.2027, Stand f2ad344)

6 Spieler graben mit dem Bagger, zwei Läufe mit je 400 Bissen pro Variante. Werte in ms:

| | Gesamt (Mittel) | Berechnung | Tabellen | WriteVoxels | Längster Biss |
|---|---|---|---|---|---|
| Lauf 1, neue Tabellen | 7,17 | 6,58 | 0,25 | 0,34 | 14,09 |
| Lauf 1, wiederverwendet | 7,32 | 6,76 | 0,21 | 0,34 | 19,35 |
| Lauf 2, neue Tabellen | 6,84 | 6,35 | 0,21 | 0,28 | 35,82 |
| Lauf 2, wiederverwendet | 6,92 | 6,44 | 0,19 | 0,29 | 33,24 |

Der Verdacht gegen die Tabellen war falsch. Rund 92 % der Zeit braucht `DigMath.apply`, auch bei den langsamsten Bissen. Wiederverwendete Tabellen sparen nur Speicher (etwa 59 KB pro Biss).

**Änderung:** Große Werkzeuge tasten angeschnittene Voxel nicht mehr mit 64 Punkten ab, sondern rechnen den Anteil mit einer exakten Formel für die Tangentialebene aus. Nur Kanten von Zylinder und Block werden noch abgetastet. In Lune gemessen:

| | vorher | nachher |
|---|---|---|
| Bagger | 0,65 ms | 0,04 ms |
| Donut-Bohrer | 0,91 ms | 0,31 ms |
| Größte Abweichung beim Volumen | 0,97 % | 0,97 % |

Danach in Studio gemessen (Stand cc72859, gleiche Last, je 400 Bisse):

| | vorher | nachher |
|---|---|---|
| Bagger-Biss im Mittel | rund 7 ms | 0,97 und 1,07 ms |
| Längster Biss | 14 bis 36 ms | 4,62 und 4,30 ms |
| 6 Spieler: Server im Mittel | 60,0 Hz | 60,0 Hz |
| 6 Spieler: längster Frame | 39 bis 73 ms | 19,6 ms |
| Volumen, größte Abweichung | 0,72 % | 0,72 % |
| Speichern und neu laden | 0 Voxel anders | 0 Voxel anders |

Die langsamsten Bisse kommen jetzt von `WriteVoxels`, also von Roblox selbst. Die Löcher sind rund, ohne Stufen und ohne schwebende Reste. Auf einem echten Server steht die Messung noch aus.

## Empfehlung

**Phase 1 kann starten.** Echte Löcher, exaktes Speichern und das Wachsen funktionieren. Kein Ausweichplan für Bereichsgröße oder Spielerzahl ist nötig.

Diese Punkte gehen in Phase 1 mit:
1. Ursache der langen Bisse messen und beheben, bevor Magen und Werkzeuge darauf aufbauen.
2. Auf einem älteren Handy testen. Das iPhone 18 Pro sagt nichts über Mittelklasse-Geräte.
3. Ansicht von hinten als Standard, Ego-Ansicht zum Umschalten (Vorschlag, der Nutzer hat noch nicht entschieden).
4. Füße über Löchern: Vorschlag mit `IKControl` prüfen.
5. Licht im Roblox-Place klären: Helligkeit 2,98 statt 1,5 und zwei fremde Effekte (ColorGrading, Bloom).

Vor dem Release klären: Roblox führt das Erlebnis derzeit mit Altersangabe 13+, die Zielgruppe ist 8–12.

**Stopp-Punkt:** Phase 1 beginnt erst nach Freigabe durch den Nutzer.
