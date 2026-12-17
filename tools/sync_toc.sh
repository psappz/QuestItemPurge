#!/bin/sh
# The WoW Forever client of some players only lists addons with a QuestItemPurge_Camelot.toc.
# Keep it identical to QuestItemPurge.toc (run before every release).
cd "$(dirname "$0")/.." && cp QuestItemPurge.toc QuestItemPurge_Camelot.toc && echo "QuestItemPurge_Camelot.toc synced"
