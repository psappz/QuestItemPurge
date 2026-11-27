"""Load the installed QuestieDB (generated Forever build) into Lua 5.1 with the
provider's own schema and read layer; the client's CBOR/base64/zlib APIs are
replaced by Python equivalents."""
import base64, os, re, zlib
from pathlib import Path
import cbor2
from lupa.lua51 import LuaRuntime

QDB = Path(os.environ.get('QIP_QUESTIEDB', '/Applications/World of Warcraft/_forever_/Interface/AddOns/QuestieDB'))

def load_questiedb():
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

    return real, provider
