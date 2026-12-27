# Datenschutz

**Alles, was jemand eingibt, bleibt auf dem Gerät.** Es gibt kein Konto, keinen Server, keine Analyse-Werkzeuge und keine Software von Dritten. Die App enthält keinen Netzwerkcode. Nur wer eine Quelle oder die Google-Anleitung auf der Kalenderseite antippt, öffnet eine Website im Browser.

## Welche Daten es gibt

| Daten | Zweck | Speicherort | Export | Löschen |
|---|---|---|---|---|
| Name (optional), Ziele, Tagesablauf, Einstellungen | Ansprache, Empfehlungen, Planung | lokale Datenbank | ja | ja |
| Check-ins (Stress, Energie, Stimmung, Zeit, Situation) | Empfehlung für jetzt, Rückblick | lokale Datenbank | ja | ja |
| Sessions und Feedback | Empfehlungen, Rückblick | lokale Datenbank | ja | ja, auch einzeln |
| Abgelehnte Vorschläge | 14 Tage weniger vom Gleichen | lokale Datenbank | nein | ja |
| Kalender | freie Zeiten finden | **nur im Arbeitsspeicher** | nein | entfällt |
| Schlaf, Ruhepuls, HRV aus Apple Health | Anzeige im Rückblick, Schlafdauer als leichter Hinweis | **nur im Arbeitsspeicher** | nein | entfällt |

## Berechtigungen

Keine Berechtigung ist nötig, und jede wird erst angefragt, wenn jemand die Funktion einschaltet.

- **Kalender:** iOS kennt zum Lesen nur den vollen Zugriff. Gelesen werden heute und die nächsten sechs Tage.
  - Die Planung bekommt nur Beginn und Ende belegter Zeiten. Der Datentyp dafür hat keine Felder für mehr.
  - Unter **Routine → Kalender → Ansehen, was lento. sieht** steht jeder Eintrag, den die App liest, mit Titel und Kalendername. Ignorierte Einträge stehen mit Grund dabei. Titel werden nur geladen, solange diese Seite offen ist, und nie gespeichert, exportiert oder protokolliert.
  - Auf derselben Seite lassen sich einzelne Kalender ausschalten. Ausgeschaltete liest die App nicht. Gespeichert wird dafür nur die Kennung, die iOS dem Kalender gibt, kein Name. Sie ist nicht im Export.
  - Kalender von Google, Outlook und anderen kommen über die in iOS eingerichteten Accounts. lento. meldet sich nirgends selbst an.
  - Orte und Notizen liest die App nicht. Bei Einladungen prüft sie nur, ob man selbst abgelehnt hat.
- **Mitteilungen:** ohne Ton. Texte auf dem Sperrbildschirm erwähnen weder Stress noch Gesundheit. Ein Test stellt das sicher.
- **Apple Health schreiben:** nur Achtsamkeitsminuten, nur wenn eingeschaltet.
- **Apple Health lesen:** getrennt einschaltbar. iOS verrät nicht, ob Lesen abgelehnt wurde. Die App sagt das auch so.

## Schutz

- Die Datenbank ist mit der iOS-Dateiverschlüsselung geschützt (`completeUntilFirstUserAuthentication`). Strenger geht es nicht, weil Sessions mit Ton bei gesperrtem Bildschirm enden und gespeichert werden.
- Die App schreibt keine Gesundheits- oder Kalenderdaten in Protokolle.
- Der Export ist eine **lesbare, unverschlüsselte** JSON-Datei. Die App weist darauf hin.
- Geräte-Backups (iCloud oder Computer) enthalten die Daten. Auch das steht in der App.
- iCloud-Abgleich ist ausgeschaltet (`cloudKitDatabase: .none`).

## Löschen

**Einstellungen → Datenschutz und deine Daten → Alle Daten löschen** entfernt Datenbankinhalte und alle geplanten und zugestellten Erinnerungen. Achtsamkeitsminuten in Apple Health bleiben, weil sie dort der Person gehören. Die App sagt, wo man sie löscht.

## Noch offen

- Datenschutzerklärung und App-Store-Datenschutzangaben juristisch prüfen lassen. Vorbereitet ist „Es werden keine Daten erfasst“ ([`PrivacyInfo.xcprivacy`](App/Resources/PrivacyInfo.xcprivacy)).
- Bewertung nach DSGVO Art. 9 (Gesundheitsdaten), auch bei rein lokaler Verarbeitung.
- Bei künftigem Abgleich oder KI-Funktionen: neue Einwilligung, Ende-zu-Ende-Verschlüsselung und Datenschutz-Folgenabschätzung.
