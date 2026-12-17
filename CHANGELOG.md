# Changelog

## Next version (not released yet)

### Fixed
- WoW Forever: the addon now also ships a `QuestItemPurge_Camelot.toc`. Some Forever clients only list addons that have one, so the addon could be missing from the in-game addon list.

## 1.7.3

### Changed
- QIP now gets QuestieDB through `GetLibQuestieDB` (QuestieDB contract 6) instead of the `LibQuestieDB` global, as requested by the QuestieDB maintainers. QuestieDB can then tell you by name when QIP needs an update. With a QuestieDB older than 1.1.12, QIP still works as before.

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

## 1.7.1

### Fixed
- No more Lua error "calling 'IsObjectType' on bad self (Attempt to access forbidden object …)" while QIP looks for bag buttons. Forbidden and context-restricted frames of other UI code are now skipped safely, also in `/qip hover` and the check for other characters' views. Thanks to the player who reported it with a fix.
- If anything unexpected still goes wrong while QIP looks for bag buttons, the search recovers on its own instead of stopping for the rest of the session (which could leave bag addons without markings until `/reload`).

## 1.7.0

### New
- **Better quest item detection.** Besides the "Quest" item class, quest binding, quest starters and QuestieDB, QIP now also uses:
  - the **game's own quest-item flag** for bag items,
  - the **item type**: "Miscellaneous" items without vendor value that are no crafting reagent, not sold by vendors and teach nothing are treated as quest items as soon as any quest relation is known – trade goods, equipment, consumables, reagents and recipes never are,
  - the **quest text**: delivery items QuestieDB does not link are found by their name in a quest's objective ("Take Hol'anyee's Big Book of Big Lizards to …"),
  - **quest rewards** that are quest items.
- **Keep, don't purge:** a usable quest item without an open quest – it summons a boss, creates another item or is a tool (e.g. Mallet of Zul'Farrak, Black Tome, Gahz'ridian Detector) – gets a blue border, a tooltip with its use and is never offered for deletion.
- Quest items without any known quest say so in the tooltip: QIP never suggests deleting them.
- Weaker matches (quest text, rewards) are listed with a caution and are never part of "Select all".

## 1.6.1

### Changed
- **Compact checklist:** about a quarter of the former size. One line per stack, the window grows with the list (3–12 rows), stack count and selection sit in the title bar, details are in the row tooltip.

## 1.6.0

### New
- **Works with every bag addon.** Red/green borders and the warning triangle now also appear in Bagnon, AdiBags, BetterBags, ArkInventory, ElvUI, EllesmereUI, LiteBag, Inventorian and other bag replacements – without any code for a specific addon. QIP recognises item buttons by what every bag addon has to use (Blizzard's secure container item button) and only marks a button when the slot really holds the item it shows.
- Views of other characters and offline/cached views are never compared with your quest log. Warband/account and guild banks stay unmarked.
- Markings sit on the item icon, so they fit every skin, and fade with the bag search like the item itself.
- `/qip hover` explains how QIP read the item button under the mouse (source, bag, slot, item, verified). Useful when a bag addon shows no markings.
- `/qip` now lists how many item buttons are handled (Blizzard, Baganator, other bag addons).

- **Smarter detection of leftovers**
  - **Quest still ahead:** an item whose quest you have neither turned in nor accepted, but can still do, now gets a thin amber border instead of red, and the tooltip names the quest. Red now really means "left over".
  - **Unavailable quests:** quests your character can never do (other faction, a closed alternative or follow-up, too high a level) count like turned-in quests. Items you only hold for such quests now appear in the checklist.
  - **Holidays and the Darkmoon Faire** count as repeatable: their leftovers get a blue border, because the event comes back.
  - **Client data as a second source:** item objectives in your own quest log protect items even when QuestieDB does not know the connection, and quest starters reported by the game are recognised even without a QuestieDB entry.
  - **QIP learns from your quest log:** while a quest is in your log, QIP remembers which bag item belongs to it (account-wide). After turn-in it still knows – also for quests QuestieDB has never heard of. Such leftovers carry a caution, because QIP cannot tell whether the quest repeats.
  - **Alts count:** quests for another race or class of your faction keep an item that can be traded or mailed to an alt. Only bound items count as leftovers there. Quests of the other faction never keep an item.
  - **Grey "?"** on quest items QIP cannot connect to any quest, and a tooltip line that says so.
  - Tooltips show the **quest level in quest-log difficulty colours**. `/qip tooltip` turns QIP's tooltip lines off and on.
- **Keys and usable items** (items with a use effect, the keyring) are still listed, but marked with a caution and left out of "Select all".
- **Ignore list:** "Ignore" in the checklist (or `/qip ignore <ID>`) stops QIP from marking or listing an item on all characters. `/qip ignore` lists them, the same command with the ID undoes it.
- `/qip audit` writes every item with a quest relation in your bags and bank to the chat, with its quests and their state. Please add it to bug reports.

### Changed
- The addon list shows QIP with its own icon and a translated category.

## 1.5.0
- Quest starter items are checked in both directions (item starts quest / quest started by item). A starter is only listed when every quest it starts is turned in and not repeatable.
- All Latin-script client languages: English, German, French, Spanish (EU/LatAm), Italian, Brazilian Portuguese. Other locales fall back to English.

## 1.4.0
- The delete button fixes the checked stacks for one run and asks for every stack separately, with quest names. Skip and stop are possible.
- Items with a vendor price are never deleted; QIP recommends selling them instead.
- New overview window.

## 1.3.0
- Controlled deletion of checked and confirmed stacks.

## 1.2.1
- Items stay in the checklist once at least one associated quest is turned in, even if other quests still use them.

## 1.2.0
- Renamed from ForeverQuestBorder to Quest Item Purge (QIP). Material filter, marking switch and checklist.
