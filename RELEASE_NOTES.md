## 1.7.2

### Fixed
- **No more stutter when hovering bag items.** QIP no longer re-evaluates every bag slot whenever the game loads item data or updates the quest log:
  - new item data only re-evaluates that one item,
  - a burst of quest events is applied once,
  - Baganator updates only refresh their own button,
  - a shown tooltip is rebuilt only when its QIP lines would actually change. Before, a rebuild could request item data, which triggered the next refresh and the next rebuild for as long as the mouse stayed on the item.
- The quest-text match is computed once per item instead of after every refresh.
- Leaner code in frequently running paths: checks before calls instead of `pcall` wrappers, no temporary tables or closures per call. Thanks to the player who reported the stutter and pointed this out.

### New
- `/qip perf` shows how often and how long QIP's updates ran since the last `/qip perf reset`. Useful for bug reports.
