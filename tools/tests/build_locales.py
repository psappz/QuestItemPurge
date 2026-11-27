from pathlib import Path
import json,re
catalog=json.loads(Path('tools/tests/locale_catalog.json').read_text())
keys=list(catalog)
rows=[line.split('\t') for line in Path('tools/tests/locale_translations.tsv').read_text().splitlines()]
assert len(rows)==len(keys)
tables={locale:{} for locale in ['frFR','esES','itIT','ptBR']}
for index,row in enumerate(rows):
    assert len(row)==5 and int(row[0])==index,(index,row)
    for locale,value in zip(tables,row[1:]):
        value=value.replace('\\n','\n')
        assert re.findall(r'%[sd]',keys[index])==re.findall(r'%[sd]',value),(index,locale)
        assert keys[index].count('\n')==value.count('\n'),(index,locale)
        tables[locale][keys[index]]=value
quote=lambda value:json.dumps(value,ensure_ascii=False)
lines=['local _, ns = ...','-- All Latin-script WoW client locales. esMX shares the Spanish translation.',
       '-- English is the fallback for unsupported locales and missing entries.', 'local translations = {']
for locale,table in tables.items():
    lines.append('    '+locale+' = {')
    for key,value in table.items(): lines.append('        ['+quote(key)+'] = '+quote(value)+',')
    lines.append('    },')
lines.extend(['}', 'local locale = GetLocale()', 'local dictionary = translations[locale == "esMX" and "esES" or locale]',
              'function ns.L(german, english)', '    if locale == "deDE" then return german end',
              '    return dictionary and dictionary[english] or english', 'end',''])
Path('Locale.lua').write_text('\n'.join(lines))
print(f'Generated {len(keys)} translations for each of four additional languages.')
