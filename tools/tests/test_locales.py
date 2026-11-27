"""Validate every localized format plus real UI flow in each client locale."""
from pathlib import Path
import re,json
from lupa.lua51 import LuaRuntime
ROOT=Path(__file__).resolve().parents[2]
ADDON=ROOT
catalog=json.loads((ROOT/'tools/tests/locale_catalog.json').read_text())
rows=[line.split('\t') for line in (ROOT/'tools/tests/locale_translations.tsv').read_text().splitlines()]
translations={}
for col,locale in enumerate(['frFR','esES','itIT','ptBR'],1):
    translations[locale]={key:row[col].replace('\\n','\n') for key,row in zip(catalog,rows)}
translations['esMX']=translations['esES']
translations['deDE']=catalog
quoted=r'"(?:[^"\\]|\\.)*"'
actual={}
for path in [ADDON/'List.lua',ADDON/'QuestItemPurge.lua']:
    for de,en in re.findall(r'\bL\(('+quoted+r'),\s*('+quoted+r')\)',path.read_text()):
        actual[json.loads(en)]=json.loads(de)
assert actual==catalog,'Translation catalog must cover all runtime strings.'
assert not re.search(r'\bde and', (ADDON/'QuestItemPurge.lua').read_text())
source=(ROOT/'tools/tests/test_addon.lua').read_text().split('check(QIPMinimapButton~=nil')[0]
source+=(ROOT/'tools/tests/locale_smoke.lua').read_text()
contexts={}
for locale in ['deDE','enUS','enGB','frFR','esES','esMX','itIT','ptBR','ruRU']:
    lua=LuaRuntime(unpack_returned_tuples=True)
    ns=lua.table()
    expected=translations.get(locale,{key:key for key in catalog})
    def load(name, namespace=ns):
        lua.execute((ADDON/name).read_text(),'QuestItemPurge',namespace)
    lua.globals().TEST_NS=ns
    lua.globals().TEST_LOAD=load
    lua.globals().TEST_LOCALE=locale
    lua.globals().EXPECTED=lua.table_from(expected)
    load('Classifier.lua')
    count=lua.execute(source)
    for key,german in catalog.items():
        result=ns.L(german,key)
        assert result==expected[key],(locale,key,result)
        # Types/order of format arguments and linebreaks must be preserved.
        placeholders=re.findall(r'%[sd]',key)
        assert re.findall(r'%[sd]',result)==placeholders,(locale,key)
        assert result.count('\n')==key.count('\n'),(locale,key)
        args=['test' if token=='%s' else 2 for token in placeholders]
        lua.eval('string.format')(result,*args)
    assert ns.L('Unbekannt','Missing translation')==('Unbekannt' if locale=='deDE' else 'Missing translation')
    contexts[locale]=(lua,ns)
    print(f'PASS: {locale}: {len(catalog)} strings/formats and {count} classifier/UI checks.')
