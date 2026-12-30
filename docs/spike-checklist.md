# Phase 0: Test-Checkliste

Trage die Werte in [spike-results.md](spike-results.md) ein. Alle Testergebnisse stehen auch im Output-Fenster von Studio und beginnen mit `[spike]`.

## Vorbereitung
1. Place in Studio öffnen und als **neues, privates** Erlebnis speichern (File > Save to Roblox).
2. File > Experience Settings > Security: „Enable Studio Access to API Services“ einschalten. Ohne das steht im Testmenü „Speicher: nur Test“ und Löcher überleben das Beenden nicht.
3. Play drücken. Im Testmenü muss „Speicher: echt“ stehen.

## In Studio
1. **Teelöffel:** Ein paar Mal in die Sahne klicken. Sind die Löcher sichtbar und weich?
2. **Rejoin:** Löcher und einen Tunnel mit verschiedenen Werkzeugen graben, Screenshot machen, Stop, wieder Play. Sieht alles genau gleich aus?
3. **Speichern und neu laden** drücken. Erwartet: 0 Voxel anders.
4. **Volumen messen** drücken. Erwartet: eigene Berechnung überall unter 5 %.
5. **Bisszeit messen** drücken. Erwartet: Mittel unter 5 ms.
6. **6 Spieler graben** drücken und 20 Sekunden selbst mitgraben. Erwartet: etwa 60 Hz.
7. **Schlimmsten Stand laden** drücken. Erwartet: unter 5 s. Danach sind deine eigenen Löcher wieder da.
8. **Größe:** Regler auf 0,6, 1, 4, 8 und 16. Jeweils laufen, springen und graben. Fliegt die Figur weg oder sinkt sie ein?
9. **Wachsen beim Laufen:** Vorwärtstaste halten und den Regler auf 16 ziehen. Gibt es Sprünge in der Geschwindigkeit?
10. **Ansicht:** Mit V oder „Ansicht wechseln“ in die Ego-Perspektive und zurück. In beiden Ansichten einen Tunnel graben. Was fühlt sich besser an?

Bei jedem Werkzeug gilt schon die Schichtgrenze: Der Teelöffel schafft nur Sahne, der Bagger alles.

## Auf dem Handy
1. Erlebnis veröffentlichen, aber auf **Privat** lassen. In der Roblox-App mit demselben Account öffnen.
2. Zwei Minuten graben, Kamera drehen, Größe 0,6 und 16. FPS und niedrigsten Wert oben ablesen.
3. „6 Spieler graben“ und „Bisszeit messen“ hier wiederholen. Erst das misst einen echten Roblox-Server.
4. Auch hier beide Ansichten vergleichen.
5. App schließen, neu öffnen: Sind die Löcher gleich?
