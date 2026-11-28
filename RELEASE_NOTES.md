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
