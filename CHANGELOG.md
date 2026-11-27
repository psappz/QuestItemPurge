# Changelog

## 1.6.0

### New
- **Works with every bag addon.** Red/green borders and the warning triangle now also appear in Bagnon, AdiBags, BetterBags, ArkInventory, ElvUI, EllesmereUI, LiteBag, Inventorian and other bag replacements – without any code for a specific addon. QIP recognises item buttons by what every bag addon has to use (Blizzard's secure container item button) and only marks a button when the slot really holds the item it shows.
- Views of other characters and offline/cached views are never compared with your quest log. Warband/account and guild banks stay unmarked.
- Markings sit on the item icon, so they fit every skin, and fade with the bag search like the item itself.
- `/qip hover` explains how QIP read the item button under the mouse (source, bag, slot, item, verified). Useful when a bag addon shows no markings.
- `/qip` now lists how many item buttons are handled (Blizzard, Baganator, other bag addons).

### Changed
- The addon list shows QIP with a bag icon and a translated category.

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
