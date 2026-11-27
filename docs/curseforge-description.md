# Quest Item Purge (QIP)

**Your bags are full of quest items you no longer need. QIP shows you which ones.**

Quest Item Purge marks every quest item in your bags and bank that no quest in your log needs any more. Leftovers of quests you have already **turned in** stay visible and go to a checklist where you can review and delete them safely, one confirmed stack at a time.

Made for **WoW Forever**. **Requires QuestieDB.** Works with Blizzard's bags, Baganator and every other bag addon.

---

## Why QIP?

Turned-in quests leave things behind: a letter that started a chain, a relic nobody asked for, the fifth copy of an item you looted for a quest you finished weeks ago. WoW does not tell you that these items are useless now – they look exactly like the ones you still need.

QIP reads the quest data from QuestieDB and compares it with your quest log:

- **Red border** – a real quest item that is left over: a quest it belongs to is turned in, or no quest it belongs to is available to your character.
- **Thin amber border** – the quest is still ahead of you (not done, not accepted, but available). Not a leftover.
- **Blue border** – left over, but only used by repeatable quests or yearly events, so you may need it again.
- **Green border** – a normal trade good that an *active* quest asks for. Ordinary materials are never treated as junk just because an old quest once used them.
- **Yellow triangle (!)** – other quests you have not turned in yet still use this item.
- **Blue triangle (!)** – the remaining uses are repeatable (daily, weekly, monthly) quests.

The item tooltip explains every marking and names the quests involved.

QIP also understands **which quests your character can still do**: quests of other races, classes or factions, closed alternatives and finished chains count as done. And it double-checks with the game itself – items named in your quest log's objectives are always protected, and quest starters the game reports are recognised even when QuestieDB lacks them.

---

## The checklist

Left-click the minimap icon to open the checklist. It lists every leftover quest item from quests you have already turned in – each stack separately, with amount, location (bags or bank) and the quest it came from.

- Check the stacks you want to get rid of, or use **Select all**.
- **Delete selection** asks for **every stack separately**, showing the item, amount, location and quests. **Skip** keeps a stack, **Stop review** ends the run.
- **Items with a vendor price are never deleted.** QIP tells you to sell them instead and shows the value of the stack. If the price is not known yet, the item is kept.
- Right before each question and again before each deletion QIP checks everything once more: the checkbox, slot, item, amount, quest status, bank access, combat and vendor price. Moved or changed stacks have to be checked again.
- Nothing is ever deleted without your checkbox **and** your click for that stack. No automatic selling, no automatic deletion.

Quest starter items are handled extra carefully: they are only listed when every quest they start is turned in and not repeatable, or unavailable to your character.

Keys and items with a use effect are listed with a caution and are never part of **Select all**. Anything you want to keep for good: click **Ignore** in its row – QIP will not mark or list it again on any character (`/qip ignore <ID>` undoes it).

---

## Works with your bag addon

QIP has **no code for any particular bag addon** and no dependency on one. Every bag addon has to use Blizzard's secure item buttons so that you can click an item to use it – QIP recognises those buttons, reads bag and slot the same way Blizzard does and only marks a button when the slot really holds the item it shows.

It is built to work with **Bagnon, AdiBags, BetterBags, ArkInventory, ElvUI bags, EllesmereUI bags, LiteBag, Inventorian, Baganator** and Blizzard's own bags – and to keep working when they update, because it does not rely on their internals.

- Views of your **other characters** are never compared with your quest log.
- Warband/account bank and guild bank are not touched.
- The markings sit on the item icon and fade with the bag search.
- No polling: QIP only looks at new buttons when they are created.

If a bag addon shows no markings, hover over an item and type `/qip hover` – QIP tells you how it read that button. Please include that line in a bug report.

---

## Bank

Open your bank once with QIP enabled. QIP remembers its content per character, so the checklist also shows bank leftovers while the bank is closed (clearly marked as saved). To delete a bank stack, the bank has to be open.

---

## Commands

| Command | |
|---|---|
| `/qip` | Status |
| `/qip list` | Open or close the checklist |
| `/qip on` / `/qip off` | Show or hide markings (also: right-click the minimap icon) |
| `/qip width 1-6` | Border width |
| `/qip refresh` | Re-read QuestieDB |
| `/qip item <ID>` | Show the quests of an item |
| `/qip ignore <ID>` | Stop or resume marking an item (`/qip ignore` lists them) |
| `/qip audit` | List every item with a quest relation and its quests |
| `/qip hover` | Explain the item button under the mouse |

Minimap icon: **left-click** checklist, **right-click** markings on/off, **drag** to move.

---

## Languages

English, Deutsch, Français, Español (EU and LatAm), Italiano, Português (Brasil). Other client languages use English. Quest and item names come from the game and QuestieDB.

---

## Good to know

- A red border means *the item is left over for this character*. It does not promise that the game will never use it again – read the tooltip before you delete.
- QIP uses QuestieDB's data. If an association is missing or wrong there, please report it to QuestieDB.
- QIP never sells anything and never deletes without your confirmation.

---

## Feedback

Found an item that is marked wrongly or a bag addon that shows no markings? Please open an issue on [GitHub](https://github.com/psappz/QuestItemPurge/issues) with the item ID (`/qip item <ID>`), the `/qip audit` output or the `/qip hover` line.

More addons for WoW Forever: [psappz on CurseForge](https://www.curseforge.com/members/psappz/projects)
