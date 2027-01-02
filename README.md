# Planet Muncher

Incremental Game für Roblox: Iss die Kuchen-Erde! Spezifikation und Regeln stehen in [CLAUDE.md](CLAUDE.md).

**Stand:** Phase 1 (Grundspiel): Kuchen-Erde mit fünf Werkzeugen, Magen, Upgrades, Wachsen und Speichern.

```bash
rokit install                      # Toolchain
rojo build -o build.rbxl           # Place bauen
lune run tests/run                 # Unit-Tests
lune run tests/simulate 5 normal   # Economy-Simulation
selene src && stylua --check src tests
```

- Preise und Spielzeit: [docs/economy.md](docs/economy.md)
- Technik-Test aus Phase 0: [docs/spike-checklist.md](docs/spike-checklist.md)
- Messwerte: [docs/spike-results.md](docs/spike-results.md)

## Veröffentlichen

Wer `release.txt` ändert und pusht, startet `.github/workflows/publish.yml`: testen, bauen, in Roblox veröffentlichen. Der Schlüssel liegt nur als GitHub-Secret `ROBLOX_API_KEY` vor, nie im Code. Nötiges Recht: `universe:publish` für dieses eine Spiel. Ohne Nutzung läuft er nach 60 Tagen ab. Das Place darf dabei nicht in Roblox Studio offen sein, sonst lehnt Roblox den Upload ab.
