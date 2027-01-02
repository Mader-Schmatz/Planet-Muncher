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
