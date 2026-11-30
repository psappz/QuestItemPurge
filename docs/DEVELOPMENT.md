# Entwicklungsregeln (aus der Übergabe 1.5.0)

Diese Entscheidungen sind festgelegt und dürfen nicht beiläufig geändert werden.

## Klassifikation
- Echtes Questitem: Itemklasse 12 oder Bindung 4 (Client), oder bekannte Startquest; QuestieDB-Klasse als Rückfall. Questbelohnung allein zählt nicht.
- Aktiv = `C_QuestLog.IsOnQuest`; abgegeben = `C_QuestLog.IsQuestFlaggedCompleted`.
- Status: `loading`, `unknown`, `unrelated`, `active`, `active_material` (grün), `orphan` (rot/blau), `pending` (bernstein, ab 1.6.0), `ignored` (ab 1.6.0).
- Ab 1.6.0 (nur wenn der Klassifikator `isCompleted` bekommt): `pending` = kein aktive Quest, keine abgegeben, mind. eine für den Charakter erreichbar. Nicht erreichbar (`IsUnavailable`, dauerhaft): andere Fraktion (Rassenmaske ohne Rasse der eigenen Fraktion); andere Rasse der eigenen Fraktion bzw. andere Klasse NUR bei gebundenem Item (Bindung 1/4), sonst könnte ein Twink es nutzen; `requiredMaxLevel`, `exclusiveTo` abgegeben/aktiv, `nextQuestInChain`/`breadcrumbForQuestId` abgegeben/aktiv, `availableUntilCompleted` abgegeben. Fehlende Vorquests sind KEINE Unerreichbarkeit.
- Liste ab 1.6.0: zusätzlich zugelassen, wenn ALLE zugehörigen Quests unerreichbar sind; Starter: jede gestartete Quest abgegeben+einmalig ODER unerreichbar.
- Wiederholbar umfasst ab 1.6.0 auch Feiertags-/Dunkelmond-Sortierungen (`zoneOrSort`). Rest nur mit wiederholbaren Quests → blauer Rand.
- Zweite Quelle Client: Itemziele des Questlogs (Name aus „Name: x/y“) schützen als aktiv; `GetContainerItemQuestInfo.questID` wird als Startquest gelernt.
- Schlüssel (Klasse 13/Schlüsselbund) und Items mit Benutzen-Effekt: in der Liste mit Hinweis, nie in „Alle wählen“.
- Ignorierliste `QIPDB.ignore[itemID]` (accountweit): weder Markierung noch Liste.
- Gelernt `QIPDB.learned[itemID][questID]` (accountweit) aus Questlog-Zielen + Taschen; nach Abgabe Rest. Quest nicht in QuestieDB → Hinweis, nicht in „Alle wählen“.
- Ab 1.6.2: Questitem ohne Verknüpfung → Name (≥5 Zeichen) im `objectivesText` einer Quest = Zuordnung (`GetSource`="text", Hinweis). Sonst `questRewards` → Status `reward` (graues ?, nie rot; Liste nach Abgabe mit Hinweis).
- Ab 1.7.0: `IsQuestItem` → "strong" (Klasse 12, Bindung 4, Starter, Client-`isQuestItem`) oder "probable" (Klasse 15 Unterklasse 0/4, Verkaufspreis 0, kein Berufsmaterial, keine Händler, kein `teachesSpell`). "probable" ohne Questbezug bleibt `unrelated` (Ruhestein!).
- Ab 1.7.0: benutzbar (`GetItemSpell`) + Status orphan/reward/unknown → `keep` (blau, nie Liste).
- Graues „?“ für Questitems ohne jede Zuordnung; `QIPDB.tooltip=false` schaltet Tooltip-Zeilen ab.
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
- Fremde Frames nur nach `Accessible()` (CanBeAccessedInContext, IsForbidden, beides per pcall) anfassen; Kandidatenprüfung, Elternkette und Hover laufen in pcall; der Frame-Scan läuft in pcall und gibt sich nach Fehlern frei (1.7.1, Spielerbericht).
- Aktualisierung: Hook auf `SetTexture` des Itemsymbols; Baganator weiter über seine öffentliche Skins-API.

## Sprachen
- `Locale.lua` wird generiert. Katalog (`locale_catalog.json`, Reihenfolge = TSV-Index) und TSV gemeinsam pflegen; neue Schlüssel ans Ende.

## Persistenz
- `QIPDB` (enabled, width, minimapAngle, ignore, learned, tooltip), `QIPCharacterDB` (bank, bankScanned). Nie pauschal zurücksetzen.

## Datenreport
- `tools/tests/report_questiedb.py` zeigt für Beispielcharaktere, wie viele Questitems „steht noch aus“, „nur unerreichbar“, „nur wiederholbar“ sind.
