# Wirtschaft der Kuchen-Erde

Vom Nutzer freigegeben am 02.01.2027. Alle Zahlen stehen in `src/shared/Config/`.

## Werkzeuge

| Stufe | Werkzeug | Preis (Kalorien) | Pause zwischen Bissen | Gekauft nach (langsam / normal / schnell) | Größe beim Kauf |
|---|---|---|---|---|---|
| 1 | Teelöffel | frei | 0,25 s | Start | 0,6 |
| 2 | Esslöffel | 400 | 0,30 s | 2,9 / 2,2 / 1,9 min | 0,7 |
| 3 | Tortenheber | 7.000 | 0,35 s | 22 / 17 / 14 min | 2,5 |
| 4 | Schaufel | 70.000 | 0,45 s | 48 / 39 / 34 min | 6,4 |
| 5 | Bagger | 900.000 | 0,60 s | 94 / 74 / 66 min | 11,5 |
| – | Planet geschafft (80 %) | – | – | 173 / 132 / 115 min | 15,9 |

Mittelwerte aus 4 (langsam) und je 5 Durchläufen. Der langsamste Esslöffel-Kauf lag bei 3,2 min.

## Schichten

| Schicht | Kalorien pro Voxel | Inhalt der Schicht | Nächstes Werkzeug | Inhalt ÷ Preis | nach Gästen (75 %) |
|---|---|---|---|---|---|
| Sahne | 1 | 131.072 | 400 | 328 | 246 |
| Teig | 3 | 688.128 | 7.000 | 98 | 74 |
| Schokolade | 8 | 1.835.008 | 70.000 | 26 | 20 |
| Karamell | 20 | 4.587.520 | 900.000 | 5,1 | 3,8 |
| Kern | 50 | 11.468.800 | – | – | – |

Die Regel „mindestens das 3-Fache“ ist überall erfüllt.

## Upgrades

| Upgrade | Stufen | Wirkung | Preise |
|---|---|---|---|
| Magen | 12 | 150 bis 20.000 Voxel | 80 bis 470.000 |
| Verdauungstempo | 10 | 30 bis 6.000 Voxel pro Sekunde an der Station | 150 bis 570.000 |
| Automatisches Verdauen | 5 | 0,2 bis 1,3 % des Stationstempos, überall | 1.500 bis 380.000 |

Der Magen zählt Menge, nicht Kalorien. Tiefere Schichten lohnen sich dadurch bei jeder Füllung mehr.

## Größe

`MIN_SCALE` 0,6, `MAX_SCALE` 16, `k` = 4,7, `c0` = 8.000. Der Größen-Bonus macht Bisse schneller (bis 25 %), nicht größer. So bleibt die Serverzeit pro Biss gleich.

## Simulation

`lune run tests/simulate [Seeds] [slow|normal|fast] [guests]`. Ein Bot gräbt den ganzen Planeten mit der echten Grabberechnung, läuft zur Station, verdaut und kauft ein. Ohne Pets, Boosts und Käufe.

**Annahmen, nicht gemessen:** Spieler beißen 50, 70 oder 85 % der möglichen Zeit. Gedrückt halten gräbt weiter, auch am Handy. Jeder Gang zur Station kostet 3 s plus Laufweg. Echte Kinder probieren herum und brauchen vermutlich länger.

**Mit Gästen**, die vorher 25 % jeder Schicht gegessen haben: geschafft in 109 min (Mittel aus 5 Durchläufen), kein Softlock.

**1.000 Seeds (02.01.2027), normaler Spieler:** 0 Fehlschläge, der Krümelregen wurde nie gebraucht.

| | Planet geschafft | Esslöffel |
|---|---|---|
| ohne Gäste | 133 min (126 bis 140) | 2,1 min, höchstens 2,9 |
| mit Gästen | 109 min (102 bis 115) | 2,2 min, höchstens 2,7 |

**Krümelregen:** Reichen Kuchen, Mageninhalt und Guthaben nicht für das nächste Werkzeug, steigen die Kalorien in höchstens 90 s bis zum Preis. Sie zählen nicht für die Größe.
