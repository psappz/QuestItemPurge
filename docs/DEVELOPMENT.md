# Entwicklungsregeln (aus der Übergabe 1.5.0)

Diese Entscheidungen sind festgelegt und dürfen nicht beiläufig geändert werden.

## Klassifikation
- Echtes Questitem: Itemklasse 12 oder Bindung 4 (Client), oder bekannte Startquest; QuestieDB-Klasse als Rückfall. Questbelohnung allein zählt nicht.
- Aktiv = `C_QuestLog.IsOnQuest`; abgegeben = `C_QuestLog.IsQuestFlaggedCompleted`.
- Status: `loading`, `unknown`, `unrelated`, `active`, `active_material` (grün), `orphan` (rot).
- Liste (normale Questitems): `orphan` UND mindestens EINE zugehörige Quest abgegeben. Nicht auf „alle abgegeben“ umstellen.
- Queststarter (strenger): alle gestarteten bekannten Quests existieren, sind abgegeben und nicht wiederholbar; keine andere zugehörige Quest aktiv. Nicht auf normale Questitems übertragen.
- Warndreieck: ≥ 2 verschiedene Zuordnungen, mind. eine offen. Gelb vor Blau (nur wiederholbar). Wiederholbarkeit: `specialFlags` Bit 1, `questFlags` 4096/32768/65536.
- Normale Handelswaren nur bei aktiver Anforderung markieren, nie in die Löschliste.

## Löschen
- Einzige Inventarmutation: `DeleteConfirmed` in `List.lua` mit `pcall(C_Item.DeleteItem, guid)`.
- Feste Auswahl pro Durchlauf, Einzelbestätigung je Stapel, Timer öffnen nur die nächste Frage.
- Vor Nachfrage und vor Löschung alles erneut prüfen (Auswahl-Token, Bag/Slot/GUID/Anzahl, Kampf, Cursor, Bank offen, Queststatus, Starterstatus, Sperre, nativer Questhinweis, Händlerwert).
- Verkaufbares nie löschen; unbekannter Preis gilt nicht als 0.
- Echte Löschungen sind noch nicht im laufenden Client getestet.

## Taschen-Addons (ab 1.6.0)
- Keine addon-spezifische Logik. Generische Erkennung: Button mit Symbol + `GetBagID()` oder Feld `bagID/bag`; Platz über Feld `slotIndex/slotID/slot` oder `GetID()`.
- Markiert wird nur, wenn der Platz im eigenen Inventar (persönliche Taschen/Bank) das gezeigte Item enthält: Item-ID des Buttons (`info.id`, `itemID`, Link) oder – ohne solche Angabe – gleiches Symbol.
- Fremde Ansichten: `IsCached()` oder `lastCharacter ~= liveCharacter` in der Elternkette → nie markieren, kein Tooltip.
- Suche: inkrementelles `EnumerateFrames` ab dem zuletzt gesehenen Frame, Zeitbudget 2 ms; kein Polling; im Kampf keine neuen Overlays (werden nach dem Kampf angehängt).
- Aktualisierung: Hook auf `SetTexture` des Itemsymbols; Baganator weiter über seine öffentliche Skins-API.

## Sprachen
- `Locale.lua` wird generiert. Katalog (`locale_catalog.json`, Reihenfolge = TSV-Index) und TSV gemeinsam pflegen; neue Schlüssel ans Ende.

## Persistenz
- `QIPDB` (enabled, width, minimapAngle), `QIPCharacterDB` (bank, bankScanned). Nie pauschal zurücksetzen.
