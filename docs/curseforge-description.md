![Quest Item Purge](https://raw.githubusercontent.com/psappz/QuestItemPurge/main/docs/banner.png)

## 🎒 Your bags are full of quest items you no longer need. QIP shows you which ones.

Turned-in quests leave things behind: a letter that started a chain, a relic nobody asked for, the fifth copy of an item from a quest you finished weeks ago. They look exactly like the items you still need.

**Quest Item Purge** compares every quest item in your **bags and bank** with your quests, marks what is left over, and lets you clean up **safely – one confirmed stack at a time**.

> Made for **WoW Forever** · Requires **QuestieDB** · Works with **any bag addon**

---

## 🔍 See it at a glance

![What the markings mean](https://raw.githubusercontent.com/psappz/QuestItemPurge/main/docs/legend.png)

| Marking | Meaning |
|---|---|
| 🟥 **Red border** | **Leftover.** A quest it belongs to is turned in, or none of its quests can be done by your character. |
| 🟧 **Thin amber border** | **Still ahead.** The quest is not done and not accepted yet, but you can still do it. Keep it. |
| 🟦 **Blue border** | **Keep.** Only repeatable quests or yearly events use it – or it is **usable** without an open quest (summons a boss, creates an item, is a tool). Never offered for deletion. |
| 🟩 **Green border** | **Needed now.** A normal trade good an *active* quest asks for. |
| ⚠️ **Yellow / blue triangle** | **Other uses.** Another quest you have not turned in still needs this item (blue: only repeatable ones). |
| ❔ **Grey "?"** | **Unknown.** A quest item no quest is known for – QIP never suggests deleting it. |

Hover any item: the tooltip names the quests, their state and their **level in quest-log colours**.

---

## 🧹 The checklist

**Left-click the minimap icon.** Every leftover stack from your bags and bank, with amount, place and the quest it came from.

![Safe deletion in three steps](https://raw.githubusercontent.com/psappz/QuestItemPurge/main/docs/safe-delete.png)

- ✅ **Select all** or tick single stacks
- 🛡️ Right before every question **and** again before every deletion QIP re-checks checkbox, slot, item, amount, quest state, bank access, combat and vendor price
- 💰 **Items with a vendor price are never deleted** – QIP tells you to sell them and shows the stack value
- 🔑 Keys and usable items are listed with a caution and are **never part of Select all**
- 🙈 **Ignore** in a row: QIP never marks or lists that item again, on any character

---

## 🧠 Smart about your character

| QIP knows… | so that… |
|---|---|
| which quests you **can still do** | items for quests ahead of you are not called junk |
| quests of the **other faction**, closed **alternatives** and finished **chains** | their items count as leftovers even without a turn-in |
| that **alts** exist | tradeable items for another race or class of your faction are kept |
| **repeatable** and **yearly** quests | their items get the blue "comes back" border |
| your **quest log** | items named in objectives are protected – and remembered after turn-in, even for quests QuestieDB does not know |
| **quest starters** | they are only listed when every quest they start is done for good |
| what a **quest item** is | besides the "Quest" class it uses the game's quest-item flag, quest text and item type: miscellaneous items without vendor value that are no reagent and not sold anywhere – never trade goods, gear, consumables or recipes |
| **usable** items | boss summons, crafting components and tools stay in your bags – blue border, never in the checklist |

---

## 🎨 Works with your bag addon

QIP has **no code for any particular bag addon** and no dependency on one. Every bag addon uses Blizzard's secure item buttons – QIP recognises them, reads bag and slot the way Blizzard does, and only marks a button when the slot really holds the item it shows.

Built for **Blizzard bags · Baganator · Bagnon · AdiBags · BetterBags · ArkInventory · ElvUI · EllesmereUI · LiteBag · Inventorian** – and to keep working when they update.

- 👥 Views of your **other characters** are never compared with your quest log
- 🏦 Warband/account and guild banks are not touched
- ⚡ No polling – QIP only looks at new buttons when they are created

No markings in your bag addon? Hover an item and type `/qip hover` – QIP explains how it read that button.

---

## ⌨️ Commands

| Command | |
|---|---|
| `/qip` | Status |
| `/qip list` | Open or close the checklist |
| `/qip on` · `/qip off` | Show or hide markings (also: right-click the minimap icon) |
| `/qip width 1-6` | Border width |
| `/qip ignore <ID>` | Stop or resume marking an item · `/qip ignore` lists them |
| `/qip tooltip` | Turn QIP's tooltip lines off or on |
| `/qip audit` | Every item with a quest relation and the state of its quests |
| `/qip item <ID>` | The quests of one item |
| `/qip hover` | How QIP read the item button under the mouse |
| `/qip perf` | Update timings since `/qip perf reset` (for bug reports) |
| `/qip refresh` | Re-read QuestieDB |

🖱️ Minimap icon: **left-click** checklist · **right-click** markings on/off · **drag** to move

---

## 🌍 Languages

English · Deutsch · Français · Español (EU & LatAm) · Italiano · Português (Brasil). Other clients use English. Quest and item names come from the game and QuestieDB.

---

## ℹ️ Good to know

- A red border means *left over for this character*. It does not promise the game will never use the item again – read the tooltip before you delete.
- QIP reads QuestieDB. If an association is missing or wrong there, please report it to QuestieDB.
- QIP never sells anything and never deletes without your confirmation.

## 💬 Feedback

Item marked wrongly or a bag addon without markings? Open an issue on [GitHub](https://github.com/psappz/QuestItemPurge/issues) with `/qip audit` or the `/qip hover` line.

More addons for WoW Forever: [psappz on CurseForge](https://www.curseforge.com/members/psappz/projects)
