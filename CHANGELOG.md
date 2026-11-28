# Changelog

## 1.6.2

### New
- **Delivery items QuestieDB does not link** are found by their name in a quest's objective text ("Take Hol'anyee's Big Book of Big Lizards to …"). About 40 more quest items are recognised. Such matches carry a caution and are not part of "Select all".
- **Quest rewards with no known use** (e.g. Cache of Mau'ari, Bethor's Potion) get the grey "?" and a tooltip naming the reward quest. Once that quest is turned in they appear in the checklist with a caution – never with a red border, because such an item could be a key.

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
