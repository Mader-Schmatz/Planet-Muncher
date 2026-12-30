# Planet Muncher

Incremental Game für Roblox: Iss die Kuchen-Erde! Spezifikation und Regeln stehen in [CLAUDE.md](CLAUDE.md).

**Stand:** Phase 0 (Technik-Test). Das ist noch kein Spiel, sondern eine Testkarte.

```bash
rokit install                      # Toolchain
rojo build -o build.rbxl           # Place bauen
lune run tests/run                 # Unit-Tests
selene src && stylua --check src tests
```

- Testen: [docs/spike-checklist.md](docs/spike-checklist.md)
- Messwerte: [docs/spike-results.md](docs/spike-results.md)
