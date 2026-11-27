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
suite = suite.replace('return passed', deletion_suite + '\n' + bag_suite + '\nreturn passed')
count = lua.execute(suite)
print(f'PASS: {count} behavioral checks (Lua 5.1, simulated WoW UI and inventory).')

# Load the installed provider's actual schema and read layer against its baked
# metadata. Decode using Python equivalents of the client's CBOR/base64/zlib APIs.
real = LuaRuntime(unpack_returned_tuples=True)
provider = real.table()
def load_provider(relative):
    function = real.eval('function(code,name) return assert(loadstring(code,name)) end')((QDB / relative).read_text(), relative)
    return function('QuestieDB', provider)

load_provider('src/meta/normalize.lua')
load_provider('src/meta/itemMeta.lua')
load_provider('src/meta/questMeta.lua')
load_provider('src/read/shared.lua')
metadata = dict(re.findall(r'^## ([^:]+):\s*(.*)$', (QDB / 'QuestieDB_Forever.toc').read_text(), re.M))
def stored(key):
    value = metadata.get(key)
    if value and value.startswith('~'):
        value = ''.join(metadata[key + '-' + str(i)] for i in range(1, int(value.strip('~')) + 1))
    return value
def convert(value):
    if isinstance(value, dict):
        result = real.table()
        for key, child in value.items():
            if child is not None: result[key] = convert(child)
        return result
    if isinstance(value, (list, tuple)):
        result = real.table()
        for i, child in enumerate(value, 1):
            if child is not None: result[i] = convert(child)
        return result
    if isinstance(value, bytes): return value.decode('utf-8')
    return value

for entity in ['Quest', 'Item']:
    prefix = f'X-{entity}-'
    ids = cbor2.loads(zlib.decompress(base64.b64decode(stored(prefix + 'IDS'))))
    ids_table, ids_map = convert(ids), convert({item_id: True for item_id in ids})
    cache = {}
    def read_field(item_id, field, prefix=prefix, cache=cache):
        key = prefix + str(item_id)
        if item_id not in cache:
            encoded = stored(key + '-S')
            cache[item_id] = cbor2.loads(base64.b64decode(encoded)) if encoded else {}
        scalar = cache[item_id]
        if isinstance(scalar, list):
            if 1 <= field <= len(scalar): return convert(scalar[field - 1])
        elif field in scalar:
            return convert(scalar[field])
        encoded = stored(key + '-' + str(field))
        return convert(cbor2.loads(base64.b64decode(encoded))) if encoded else None
    backend = real.table()
    backend.readField = read_field
    backend.getAllIds = lambda ids_table=ids_table, ids_map=ids_map: (ids_table, ids_map)
    provider[entity] = provider.shared.CreateEntity(provider.Meta[entity], backend)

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
checks = 0
shared_checks = 0
starter_checks = 0
for item_id, quest_set in classifier.reverse.items():
    status, relations = classifier.Classify(classifier, item_id)
    quest_item = classifier.IsQuestItem(classifier, item_id)
    assert status == ('orphan' if quest_item else 'unrelated'), (item_id, status)
    quest_id = next(iter(quest_set))
    active_ids.add(quest_id)
    classifier.Invalidate(classifier)
    status, _ = classifier.Classify(classifier, item_id)
    assert status == ('active' if quest_item else 'active_material'), (item_id, quest_id, status)
    assert not classifier.IsCompletedItem(classifier, item_id, lambda _: True)
    active_ids.clear()
    classifier.Invalidate(classifier)
    assert classifier.IsCompletedItem(classifier, item_id, lambda _: True) == expected_eligible(item_id, quest_item, lambda _: True)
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
    assert classifier.IsQuestItem(classifier, item_id)
    assert classifier.IsCompletedItem(classifier, item_id, lambda _: True) == expected_eligible(item_id, True, lambda _: True), item_id
    assert not classifier.IsCompletedItem(classifier, item_id, lambda _: False)
    starter_checks += 1
print(f'PASS: {starter_checks} actual quest-starting items checked against both provider relation directions.')
