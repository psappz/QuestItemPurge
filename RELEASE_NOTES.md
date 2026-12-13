## 1.7.3

### Changed
- QIP now gets QuestieDB through `GetLibQuestieDB` (QuestieDB contract 6) instead of the `LibQuestieDB` global, as requested by the QuestieDB maintainers. QuestieDB can then tell you by name when QIP needs an update. With a QuestieDB older than 1.1.12, QIP still works as before.
