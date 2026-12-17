## Next version (not released yet)

### Fixed
- WoW Forever: the addon now also ships a `QuestItemPurge_Camelot.toc`. Some Forever clients only list addons that have one, so the addon could be missing from the in-game addon list.

## 1.7.3

### Changed
- QIP now gets QuestieDB through `GetLibQuestieDB` (QuestieDB contract 6) instead of the `LibQuestieDB` global, as requested by the QuestieDB maintainers. QuestieDB can then tell you by name when QIP needs an update. With a QuestieDB older than 1.1.12, QIP still works as before.
