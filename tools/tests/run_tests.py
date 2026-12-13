from pathlib import Path
import base64
import re
import zlib
import os
import time
import cbor2
from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[2]
ADDON = ROOT
QDB = Path(os.environ.get('QIP_QUESTIEDB', '/Applications/World of Warcraft/_forever_/Interface/AddOns/QuestieDB'))

lua = LuaRuntime(unpack_returned_tuples=True)
ns = lua.table()
def load(name, namespace=ns):
    function = lua.eval('function(code,name) return assert(loadstring(code,name)) end')((ADDON / name).read_text(), name)
    return function('QuestItemPurge', namespace)
load('Classifier.lua')
lua.globals().TEST_NS = ns
lua.globals().TEST_LOAD = load
suite = (ROOT / 'tools/tests/test_addon.lua').read_text()
deletion_suite = (ROOT / 'tools/tests/deletion_test_cases.lua').read_text()
deletion_suite = deletion_suite.replace('-- Capture the real Lua-created', (ROOT / 'tools/tests/starter_test_cases.lua').read_text() + '\n-- Capture the real Lua-created')
bag_suite = (ROOT / 'tools/tests/bag_addon_test_cases.lua').read_text()
detection_suite = (ROOT / 'tools/tests/detection_test_cases.lua').read_text()
detection_suite += '\n' + (ROOT / 'tools/tests/perf_test_cases.lua').read_text()
detection_suite += '\n' + (ROOT / 'tools/tests/questiedb_access_cases.lua').read_text()
suite = suite.replace('return passed', deletion_suite + '\n' + bag_suite + '\n' + detection_suite + '\nreturn passed')
count = lua.execute(suite)
print(f'PASS: {count} behavioral checks (Lua 5.1, simulated WoW UI and inventory).')

from qdb_loader import load_questiedb
real, provider = load_questiedb()

real_ns = real.table()
real.execute((ADDON / 'Classifier.lua').read_text(), 'QuestItemPurge', real_ns)
active_ids = set()
classifier = real_ns.NewClassifier(provider, lambda quest_id: quest_id in active_ids)
start = time.monotonic()
classifier.Begin(classifier)
while not classifier.Step(classifier, 80): pass
assert classifier.ready
assert classifier.processed > 2000
print(f'PASS: indexed {classifier.processed} quests from installed QuestieDB 1.1.6 in {time.monotonic()-start:.2f}s (offline decoder).')

# Derive starting relations independently from the provider, including items
# whose item-side record omits startQuest.
starts = {}
for quest_id in provider.Quest.GetAllIds().values():
    started_by = provider.Quest.Get(quest_id, 'startedBy')
    if started_by and started_by[3]:
        for item_id in started_by[3].values(): starts.setdefault(item_id, set()).add(quest_id)
for item_id in provider.Item.GetAllIds().values():
    start_id = provider.Item.Get(item_id, 'startQuest')
    if start_id and start_id > 0: starts.setdefault(item_id, set()).add(start_id)
def expected_eligible(item_id, quest_item, completed):
    starting = starts.get(item_id, set())
    if starting:
        return all(provider.Quest.Exists(q) and completed(q) and not classifier.IsRepeatableQuest(classifier, q) for q in starting)
    return quest_item
# Objective-text matching scans every quest text once per item, then remembers it.
named = next(i for i in provider.Item.GetAllIds().values() if len(provider.Item.Get(i, 'name') or '') >= 5)
scans = classifier.stats.textScans
first = classifier.TextQuests(classifier, named)
classifier.Invalidate(classifier)
second = classifier.TextQuests(classifier, named)
assert classifier.stats.textScans == scans + 1 and first == second, 'text match is cached across invalidations'
print('PASS: objective-text matches are cached across cache invalidations.')

# The LibQuestieDB global is read in exactly one place: the fallback for QuestieDB < 1.1.12.
global_reads = []
for path in sorted(ROOT.glob('*.lua')):
    for number, line in enumerate(path.read_text().splitlines(), 1):
        code = line.split('--')[0]
        if re.search(r'(?<![.\w])LibQuestieDB\b', code.replace('_G.LibQuestieDB', '')) is None and '_G.LibQuestieDB' not in code:
            continue
        if re.search(r'(?<![.\w])LibQuestieDB\b', code) or '_G.LibQuestieDB' in code:
            global_reads.append(f'{path.name}:{number}')
assert len(global_reads) == 1 and '_G.LibQuestieDB' in (ROOT / global_reads[0].split(':')[0]).read_text(), global_reads
print('PASS: the LibQuestieDB global is only read by the pre-1.1.12 fallback.')

def lua_first(value):
    return value[0] if isinstance(value, tuple) else value
checks = 0
shared_checks = 0
starter_checks = 0
for item_id, quest_set in classifier.reverse.items():
    status, relations = classifier.Classify(classifier, item_id)
    # Lua returns (isQuestItem, strength); lupa hands both back as a tuple.
    quest_item = bool(lua_first(classifier.IsQuestItem(classifier, item_id)))
    assert status == ('orphan' if quest_item else 'unrelated'), (item_id, status)
    quest_id = next(iter(quest_set))
    active_ids.add(quest_id)
    classifier.Invalidate(classifier)
    status, _ = classifier.Classify(classifier, item_id)
    assert status == ('active' if quest_item else 'active_material'), (item_id, quest_id, status)
    assert not classifier.IsCompletedItem(classifier, item_id, lambda _: True)
    active_ids.clear()
    classifier.Invalidate(classifier)
    assert classifier.IsCompletedItem(classifier, item_id, lambda _: True) == expected_eligible(item_id, quest_item, lambda _: True), (item_id, status, quest_item, sorted(starts.get(item_id, set())), [classifier.IsRepeatableQuest(classifier, q) for q in starts.get(item_id, set())])
    assert classifier.IsCompletedItem(classifier, item_id, lambda q: q == quest_id) == expected_eligible(item_id, quest_item, lambda q: q == quest_id)
    assert not classifier.IsCompletedItem(classifier, item_id, lambda _: False)
    assert classifier.GetSharedQuestWarning(classifier, item_id, lambda _: True) is None
    warning = classifier.GetSharedQuestWarning(classifier, item_id, lambda q: q != quest_id)
    if quest_item and len(list(relations)) > 1:
        expected = 'blue' if classifier.IsRepeatableQuest(classifier, quest_id) else 'yellow'
        assert warning[0] == expected, (item_id, warning, expected)
        assert len(warning[1]) == 1 and warning[1][1]['id'] == quest_id
        shared_checks += 1
    else:
        assert warning is None
    checks += 1
print(f'PASS: {checks} real item associations (quest items and normal materials) checked for active, completed and incomplete quest states.')
print(f'PASS: {shared_checks} real items with multiple quest associations checked for warning color and completed-quest suppression.')

for item_id, expected_starts in starts.items():
    actual = set(classifier.GetStartedQuests(classifier, item_id))
    assert actual == expected_starts, (item_id, actual, expected_starts)
    assert lua_first(classifier.IsQuestItem(classifier, item_id))
    assert classifier.IsCompletedItem(classifier, item_id, lambda _: True) == expected_eligible(item_id, True, lambda _: True), item_id
    assert not classifier.IsCompletedItem(classifier, item_id, lambda _: False)
    starter_checks += 1
print(f'PASS: {starter_checks} actual quest-starting items checked against both provider relation directions.')
