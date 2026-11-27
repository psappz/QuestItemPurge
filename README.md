# Quest Item Purge (QIP)

WoW Forever addon (Interface 16001) that marks quest items no quest in your log needs any more, keeps leftovers of turned-in quests visible and lets you delete them safely – only checked stacks, each confirmed separately, never items with a vendor price.

- Requires [QuestieDB](https://github.com/Questie/QuestieDB) (contract 4).
- Works with Blizzard's bags, Baganator and – without addon-specific code – every bag addon that uses Blizzard's secure container item buttons (Bagnon, AdiBags, BetterBags, ArkInventory, ElvUI, EllesmereUI, LiteBag, Inventorian, …).
- Languages: enUS/enGB, deDE, frFR, esES/esMX, itIT, ptBR.

User documentation: [docs/curseforge-description.md](docs/curseforge-description.md) (English), [docs/README-de.txt](docs/README-de.txt) (Deutsch, mit allen Regeln).

## Files

| File | Purpose |
|---|---|
| `Classifier.lua` | QuestieDB index and all classification rules (frame-free) |
| `Locale.lua` | **Generated** by `tools/tests/build_locales.py` – do not edit by hand |
| `UI.lua` | Own panels, buttons and check boxes |
| `List.lua` | Bag/bank scan, checklist, vendor protection, deletion run. The only inventory mutation is `DeleteConfirmed` |
| `QuestItemPurge.lua` | Init, events, tooltips, borders/triangles, Blizzard/Baganator/generic bag addon support, slash commands |

## Development

```sh
python3 -m venv tools/tests/venv
tools/tests/venv/bin/pip install -r tools/tests/requirements-dev.txt
tools/tests/venv/bin/python tools/tests/run_tests.py      # behaviour + real QuestieDB data
tools/tests/venv/bin/python tools/tests/test_locales.py   # all locales
tools/tests/venv/bin/python tools/tests/build_locales.py  # regenerate Locale.lua
```

`run_tests.py` reads the installed QuestieDB from the WoW Forever AddOns folder; set `QIP_QUESTIEDB=/path/to/QuestieDB` (a generated build with `QuestieDB_Forever.toc`) elsewhere.

New strings: add the `L("Deutsch", "English")` call, the catalog entry (`locale_catalog.json`, append at the end) and one TSV row for frFR/esES/itIT/ptBR, then run `build_locales.py`. See [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) for the rules that must not be weakened.

## Releases

Pushing a tag builds the CurseForge file via the webhook (`.pkgmeta`). The CurseForge changelog is `RELEASE_NOTES.md` (current version only); `CHANGELOG.md` keeps the history.

## License

GPL-3.0-or-later, see [LICENSE](LICENSE).
