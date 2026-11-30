"""How the 1.6.0 rules classify the installed QuestieDB for a fresh character.

Run: QIP_QUESTIEDB=/path/to/QuestieDB python3 tools/tests/report_questiedb.py
Read-only statistics, no assertions; used to judge rule changes before release.
"""
from pathlib import Path
from qdb_loader import load_questiedb

ROOT = Path(__file__).resolve().parents[2]
real, provider = load_questiedb()
ns = real.table()
real.execute((ROOT / 'Classifier.lua').read_text(), 'QuestItemPurge', ns)

HORDE, ALLIANCE = 2 + 16 + 32 + 128, 1 + 4 + 8 + 64
CHARACTERS = [('Horde: Orc Warrior', 2, 1, HORDE), ('Horde: Undead Mage', 5, 8, HORDE),
              ('Alliance: Human Paladin', 1, 2, ALLIANCE), ('Alliance: Night Elf Druid', 4, 11, ALLIANCE)]
SEASONAL = {-404, -402, -378, -376, -375, -374, -370, -369, -366, -364, -41, -22, -21}

for label, race, klass, faction in CHARACTERS:
    completed = set()
    c = ns.NewClassifier(provider, lambda q: False, None, lambda q: q in completed)
    c.Begin(c)
    while not c.Step(c, 500): pass
    c.SetCharacter(c, race, klass, 60, faction)  # item binding unknown offline: race/class of own faction stay possible
    counts = dict(quest_items=0, pending=0, unavailable_only=0, repeatable_only=0, seasonal=0, keys=0, unknown=0)
    for item_id in list(provider.Item.GetAllIds().values()):
        r = c.IsQuestItem(c, item_id)
        if not (r[0] if isinstance(r, tuple) else r):
            continue
        status, quests = c.Classify(c, item_id)
        if status == 'unknown':
            counts['unknown'] += 1
            continue
        if status not in ('orphan', 'pending'):
            continue
        counts['quest_items'] += 1
        ids = list(quests.keys())
        if status == 'pending':
            counts['pending'] += 1
        elif all(c.IsUnavailable(c, q) for q in ids):
            counts['unavailable_only'] += 1
        if ids and all(c.IsRepeatableQuest(c, q) for q in ids):
            counts['repeatable_only'] += 1
        if any(provider.Quest.Get(q, 'zoneOrSort') in SEASONAL for q in ids):
            counts['seasonal'] += 1
        if provider.Item.Get(item_id, 'class') == 13:
            counts['keys'] += 1
    print(f"{label}: {counts['quest_items']} quest items with quests · "
          f"{counts['pending']} still ahead (amber, not red) · "
          f"{counts['unavailable_only']} only unavailable quests (listable without turn-in) · "
          f"{counts['repeatable_only']} only repeatable/seasonal (blue) · "
          f"{counts['seasonal']} seasonal · {counts['keys']} keys · {counts['unknown']} without any relation")
