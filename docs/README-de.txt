Quest Item Purge (QIP) 1.7.1
Für World of Warcraft: Forever, Interface 16001

INSTALLATION
Den Ordner QuestItemPurge nach Interface/AddOns kopieren und QuestieDB aktivieren.
Eine ältere Installation namens ForeverQuestBorder aus dem AddOns-Ordner nehmen,
damit nur QIP geladen wird. Danach WoW vollständig neu starten und QIP aktivieren.
Questie selbst ist optional. QuestieDB-Daten werden zur Laufzeit ausgelesen.

SPRACHEN / LANGUAGES
Die Oberfläche folgt automatisch der WoW-Clientsprache. Unterstützt werden alle
WoW-Clientsprachen mit lateinischer Schrift: Deutsch (deDE), Englisch (enUS/enGB),
Französisch (frFR), Spanisch (esES/esMX), Italienisch (itIT) und brasilianisches
Portugiesisch (ptBR). esMX nutzt dieselbe spanische Übersetzung wie esES.
Andere Clientsprachen und fehlende Übersetzungen fallen auf Englisch zurück.
94 Texte decken Übersicht, Auswahl, Minimap, Tooltips, Chat und Löschdialoge ab.
Quest- und Itemnamen stammen unverändert aus QuestieDB bzw. dem Client.
Schaltflächen passen ihre Breite an die übersetzte Beschriftung an.

The UI automatically uses your WoW client language: English, German, French,
Spanish (Europe/Latin America), Italian or Brazilian Portuguese. Other locales
fall back to English. Left-click the minimap icon for the checklist; right-click
toggles markings. Check individual stacks, then review each deletion separately.
Sellable items are always kept. Slash command names remain the same in all locales.

MARKIERUNGEN
Rot: Ein echtes Questitem ist übrig: Eine zugehörige Quest ist abgegeben, oder
keine zugehörige Quest ist für diesen Charakter erreichbar (ab 1.6.0).
Bernstein (dünn, ab 1.6.0): Die Quest steht noch aus – weder abgegeben noch
angenommen, aber für diesen Charakter erreichbar. Kein Rest, nicht in der Liste.
Blau (ab 1.6.0): Übrig, aber nur für wiederholbare Quests oder jährliche Events.
Graues ? (ab 1.6.0): Questitem ohne bekannte Quest oder nur als Questbelohnung
bekannt (ab 1.6.2: nach Abgabe der Belohnungsquest mit Hinweis in der Liste).
Ab 1.6.2 werden Questitems ohne QuestieDB-Verknüpfung auch über ihren Namen im
Zieltext einer Quest erkannt (Hinweis, nicht in „Alle wählen“).
Andere Fraktion zählt als nicht erreichbar; andere Rasse/Klasse der eigenen Fraktion
nur bei gebundenen Items (sonst könnte ein Twink sie nutzen).
QIP merkt sich Questlog-Ziele (accountweit) und erkennt so Reste auch nach der Abgabe.
Erfüllte, aber noch nicht abgegebene Quests zählen weiterhin als aktiv.
Ein roter Rand bedeutet nicht automatisch, dass das Item nie wieder benötigt wird.

Grün: Eine normale Handelsware wird gerade für eine aktive Quest benötigt.
Ohne aktive Quest erhalten normale Materialien keine QIP-Markierung und erscheinen
nicht in der Liste übrig gebliebener Questitems – auch nach einer Questabgabe nicht.

Als Questitems gelten die WoW-Itemklasse „Quest“, questgebundene Gegenstände und
Gegenstände, die eine Quest starten.
Ab 1.7.0 zusätzlich: vom Client als Questitem gemeldete Gegenstände und
„Verschiedenes“ ohne Händlerwert, das kein Berufsmaterial ist, nicht beim Händler
verkauft wird und nichts lehrt – sofern ein Questbezug bekannt ist (QuestieDB,
Questtext oder Questlog). Handelswaren, Ausrüstung, Verbrauchsgüter, Reagenzien und
Rezepte zählen nie.
BENUTZBAR = BEHALTEN (ab 1.7.0): Benutzbare Questitems ohne offene Quest (Boss
beschwören, Gegenstand herstellen, Werkzeug) bekommen einen blauen Rand und werden
nie zum Löschen vorgeschlagen. Itemklasse und Bindung werden beim Client
abgefragt; die QuestieDB-Itemklasse dient als Rückfallquelle. Unbekannte Items oder
Questitems ohne bekannte Zuordnung bleiben unmarkiert. Reine Questbelohnungen
zählen nicht als benötigte Questitems.

WARNUNGEN
Übrige Questitems aus bereits abgegebenen Quests behalten ihren roten Rand und
einen roten Tooltip-Hinweis. Der Tooltip nennt die abgegebenen Quests. Das gilt
auch bei einem Item, das nur einer einzigen Quest zugeordnet ist.

Bei mehreren verschiedenen Questzuordnungen erscheint oben rechts zusätzlich
ein Dreieck mit Ausrufezeichen, solange zugehörige Quests noch nicht abgegeben sind:
- Gelb: Mindestens eine offene Quest ist nicht wiederholbar.
- Blau: Die offenen Quests sind ausschließlich wiederholbar.
Bei gemischten offenen Quests hat Gelb Vorrang. Der Tooltip erläutert die Quests.
Für normale Materialien werden dabei nur aktuell aktive Quests berücksichtigt.

Sind alle zugehörigen Quests abgegeben, verschwindet das zusätzliche Dreieck.
Der rote Hinweis für das übrige Questitem bleibt bestehen. Eine schon abgegebene
wiederholbare Quest erzeugt erst wieder ein Dreieck, wenn sie erneut angenommen
wird oder WoW ihren Abschlussstatus zurücksetzt. Der Tooltip erwähnt, dass solche
Items später erneut benötigt werden können.

MINIMAP UND CHECKLISTE
Linksklick: Liste öffnen oder schließen.
Rechtsklick: Ränder und Warndreiecke ein- oder ausschalten. Die Einstellung wird
gespeichert; Checkliste und Tooltip-Informationen bleiben verfügbar.
Ziehen: Das Icon um die Minimap verschieben.

Die abhakbare Liste enthält echte Questitems ohne aktive zugehörige Quest,
wenn MINDESTENS EINE bekannte zugehörige Quest bereits abgegeben wurde.
Weitere noch nicht abgegebene Quests schließen das Item nicht aus: Das gelbe
bzw. blaue Warndreieck und der Tooltip weisen auf diese weiteren Verwendungen hin.
Items, für die noch keine zugehörige Quest abgegeben wurde, bleiben außerhalb
der Liste, auch wenn sie wegen fehlender aktiver Quest einen roten Rand haben.
Jedes Itemstapel-Vorkommen wird getrennt mit Menge und Lagerort angezeigt.
Die Auswahl erfolgt über die Häkchen oder ausdrücklich mit „Alle wählen“.
„Auswahl leeren“ entfernt alle Häkchen. Die Auswahl bleibt beim Schließen erhalten,
solange der Stapel unverändert bleibt; sie wird nicht über einen Neustart gespeichert.

QUESTSTARTENDE ITEMS
Queststarter werden sowohl über Item.startQuest als auch Quest.startedBy[3]
erkannt, auch wenn sie keiner normalen Questitem-Klasse angehören.
Für sie gilt zusätzlich: Alle durch das Item gestarteten bekannten Quests müssen
abgegeben und nicht wiederholbar sein, bevor das Item in die Liste gelangt.
Eine andere abgegebene Quest, die das Item lediglich benötigt, reicht nicht aus.
Wiederholbare, tägliche, wöchentliche und monatliche Starter bleiben außerhalb der
Löschliste. Fehlende Daten zur Start-Quest erlauben keine Löschung.
Die Nachfrage nennt die abgegebenen Quests und erklärt, dass das Item eine
bereits abgegebene, nicht wiederholbare Quest startet. Die Prüfung erfolgt
auch unmittelbar vor der Löschanforderung erneut. Verkaufsschutz und Hakenpflicht
gelten unverändert. Diese Regeln gelten auch für gespeicherte Bankeinträge.

LÖSCHEN ANGEHAKTER STAPEL
„Auswahl löschen“ startet einen Durchlauf für genau die zu diesem Zeitpunkt
angehakten Stapel. Nach jeder Antwort erscheint automatisch die nächste Nachfrage.
Später angehakte Items werden nicht in den laufenden Durchlauf aufgenommen.
Nicht angehakte Stapel bleiben erhalten, auch bei identischer Item-ID.

Jede Nachfrage zeigt das Item, die vollständige Stapelmenge, den Lagerort und die
Namen der zugehörigen, bereits abgegebenen Quests. Weitere nicht abgegebene Quests
und wiederholbare Verwendungen werden ebenfalls genannt.
- „Stapel löschen“ fordert die Löschung genau dieses Stapels an.
- „Überspringen“ behält ihn und führt zur nächsten Nachfrage.
- „Durchlauf stoppen“ beendet den Durchlauf. Auch Escape und Schließen der Liste
  stoppen ihn. Der Knopf im Übersichtsfenster kann den Durchlauf ebenfalls stoppen.
Es gibt keine Löschung ohne den eigenen Bestätigungsklick für den jeweiligen Stapel.

Direkt vor dem Anzeigen der Nachfrage und direkt vor der Löschung werden Haken,
eindeutige Stapelkennung, Item-ID, Menge, Lagerplatz, Sperrstatus, Queststatus und
Verkaufbarkeit erneut geprüft. Veränderte, verschobene oder für eine aktive Quest
benötigte Items bleiben erhalten. Entfernen des aktuellen Hakens oder Leeren der
Auswahl macht die ausstehende Bestätigung ungültig. Ein später wieder gesetzter
Haken reaktiviert keine alte Bestätigung. Entfernte zukünftige Haken werden im
Durchlauf übersprungen. Im Kampf wird der Durchlauf gestoppt.

Bankstapel erfordern eine geöffnete Bank; eine gespeicherte Ansicht genügt nicht.
Ohne eindeutige Stapelkennung wird der Stapel übersprungen. Abgelehnte Löschungen
werden nicht wiederholt. Die Abschlussmeldung zählt angeforderte Löschungen und
übersprungene Stapel; sie behauptet keinen vom Client unbestätigten Erfolg.

VERKAUFBARE ITEMS SCHÜTZEN
Items mit einem Händlerverkaufswert werden niemals von QIP gelöscht. Die Übersicht
zeigt „Beim Händler verkaufen“ und den Wert des gesamten Stapels. Der Durchlauf
überspringt sie und informiert im Chat sowie in der Abschlussmeldung darüber.
Das gilt auch, wenn der Preis erst nach dem Öffnen der Nachfrage bekannt wird.
QIP verkauft keine Items automatisch.

Verkaufspreise kommen aus dem WoW-Client (C_Item.GetItemInfo), nicht aus einem
Auktionshauspreis. Solange der Wert unbekannt ist und der Client nicht ausdrücklich
„kein Wert“ meldet, bleibt das Item erhalten. QIP fordert die Daten an und
aktualisiert die Anzeige bei deren Eingang. „Aktualisieren“ fragt fehlende Daten
erneut an. Nur ein bestätigter Nullwert oder ein aktueller „kein Wert“-Hinweis
bei fehlendem Preis erlaubt die weitere Prüfung zum Löschen.

ÜBERSICHT (KOMPAKT AB 1.6.0)
Flaches Fenster im Stil der Manager-Addons (dunkel, feine Rahmen, Gold), 620 px
breit. Einzeilige Einträge (24 px): Haken, Symbol, Name, Lagerort, abgegebene
Quest, Empfehlung, × zum Ignorieren. Die Höhe passt sich an (3 bis 12 sichtbare
Zeilen, danach Scrollen). Stapelzahl und Auswahl stehen in der Titelzeile, der
Händlerwert erscheint nur, wenn es Verkaufbares gibt. Details (vollständiger
Lagerort, Wert, Hinweise) zeigt der Tooltip der Zeile.

BANK UND TASCHEN
Die persönliche Bank einmal mit aktiviertem Addon öffnen, damit QIP ihren Inhalt
pro Charakter speichern kann. Die Checkliste zeigt anschließend auch bei
geschlossener Bank den zuletzt gespeicherten Inhalt, ausdrücklich als solchen
gekennzeichnet. Diese Einträge bleiben abhakbar; zum Löschen muss die Bank geöffnet
werden. Der Queststatus wird weiterhin aktuell geprüft; der Inventarstand wird
beim nächsten Bankbesuch erneuert.

Unterstützt werden Blizzard-Taschen, die Forever-Bank und Baganator, einschließlich
der gespeicherten Bankansicht des aktuellen Charakters. Ansichten anderer
Charaktere in Baganator werden nicht gegen das aktuelle Questlog geprüft.

TASCHEN-ADDONS (AB 1.6.0)
Alle anderen Taschen-Addons (z.B. Bagnon, AdiBags, BetterBags, ArkInventory,
ElvUI, EllesmereUI, LiteBag, Inventorian) werden ohne eigenen Code je Addon
unterstützt. QIP enthält keine Abhängigkeit und keine Anpassung an deren Interna.
Grundlage: Jedes Taschen-Addon muss Blizzards sicheren Container-Itembutton
verwenden, damit ein Klick ein Item benutzen kann. QIP sucht solche Buttons
(Symbol plus Taschen-/Platzangabe), liest Tasche und Platz wie Blizzard und
markiert einen Button nur, wenn der Platz im eigenen Inventar genau das gezeigte
Item enthält (gleiche Item-ID bzw. gleiches Symbol). Ansichten anderer Charaktere,
Offline-/Cache-Ansichten, Accountbank und Gildenbank bleiben unmarkiert.
Rand und Dreieck liegen auf dem Itemsymbol, damit sie zu jedem Skin passen.
Neue Buttons werden ohne Polling gefunden: Die Suche setzt beim zuletzt gesehenen
Frame fort und betrachtet nur neu erzeugte Frames, im Kampf wird nichts angehängt.
/qip hover zeigt für den Button unter dem Mauszeiger, wie QIP ihn gelesen hat.
Die Liste umfasst persönliche Taschen, Schlüsselbund und persönliche Bank.
Gildenbank, Accountbank und fremde Charaktere gehören nicht zur Liste.

BEFEHLE
/qip                Status und Befehle
/qip list           Checkliste öffnen/schließen
/qip on             Markierungen einschalten
/qip off            Markierungen ausschalten
/qip width 1–6      Randstärke setzen, z.B. /qip width 3
/qip refresh        QuestieDB-Zuordnungen neu einlesen
/qip item 12345     Questzuordnungen einer Item-ID anzeigen
/qip hover          Diagnose des Item-Buttons unter dem Mauszeiger
/qip ignore 12345   Item nie mehr markieren/listen (erneut: aufheben)
/qip ignore         Ignorierte Items anzeigen
/qip audit          Alle Items mit Questbezug samt Queststatus in den Chat
/qip perf           Laufzeit-Statistik (mit "reset" zurücksetzen), für Fehlerberichte
/qip tooltip        QIP-Zeilen in Tooltips aus-/einschalten
/questitempurge, /fqb und /questborder funktionieren als Alias.

PRÜFUNG
426 Verhaltenstests (1.6.0: 33 für Taschen-Addons, 45 für die neue Erkennung) mit Lua 5.1 und simulierten WoW-Frames/-Inventaren bestanden.
Geprüft wurden unter anderem Queststatuswechsel, Warnfarben, Tooltip-Aktualisierung,
Materialfilter, Checkliste, gespeicherte Bank und Minimap-Rechtsklick.
Regression 1.2.1: Ein Item bleibt nach einer Questabgabe in der Liste, auch wenn
andere zugehörige Quests noch offen sind; ihre Warnsymbole und Tooltips bleiben sichtbar.
Löschtests: alle Auswahlkombinationen mehrerer identischer Stapel, entfernte Haken,
veraltete und doppelte Bestätigungen, veränderte Stapel, Questwechsel, geschlossene
Bank, Kampf, fehlende Item-Kennungen und Ablehnung durch den Client.
Version 1.4.0: feste Auswahl für den Durchlauf, automatische nächste Nachfrage,
Überspringen/Stoppen, Questnamen im Dialog, Verkaufsschutz vor und nach Öffnen
der Nachfrage, unbekannte Preise und Anzeige des Händlerwerts.
Version 1.5.0: Queststarter in beiden Zuordnungsrichtungen, unvollständige und
mehrfache Start-Quests, wiederholbare Starter, späte Statusänderungen,
Verkaufsschutz für Starter und gespeicherte Bank. Zusätzlich 89 Übersetzungen
und Formatplatzhalter sowie jeweils 51 Klassifikations-/UI-Prüfungen in acht
unterstützten Client-Locales und einer nicht unterstützten Locale (Rückfall).
Das neue Fenster wurde zusätzlich anhand der aus Lua erzeugten Frame-Geometrie
als Offline-Vorschau geprüft; Schrift und Itemgrafiken der Vorschau sind Annäherungen.
Die lokalen QuestieDB-Metadaten wurden durch das originale Leseschema geprüft:
6.084 Quests und 4.024 Item-Zuordnungen mit aktiven und abgegebenen Questzuständen.
405 queststartende Items wurden mit beiden tatsächlichen DB-Zuordnungen geprüft.
Lokal vorhanden (1.5.0): QuestieDB 1.1.6 (Contract 4), Baganator 869.
Version 1.6.0 wurde nur simuliert geprüft; Praxistests mit Bag-Addons stehen aus.
Bei der Entwicklung wurden keine Gegenstände im Spiel gelöscht. Die Löschfunktion
wurde mit simulierten Inventaren geprüft; ein Praxistest im laufenden WoW-Client
steht noch aus. Client-Beschränkungen können eine Löschanforderung ablehnen.

DATEN UND SCHNITTSTELLEN
QuestieDB: Item.relatedQuests, Item.startQuest, Quest.sourceItemId,
Quest.requiredSourceItems, Quest.objectives[3], Quest.startedBy[3].
Queststatus: C_QuestLog.IsOnQuest und C_QuestLog.IsQuestFlaggedCompleted.
Wiederholbarkeit: Quest.specialFlags und Quest.questFlags.
Baganator: lokale Skins-Schnittstelle GetAllFrames/RegisterListener.
https://github.com/Questie/QuestieDB/blob/master/docs/api.md
https://github.com/Gethe/wow-ui-source/tree/forever
