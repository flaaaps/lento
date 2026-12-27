# Architektur

## Überblick

```
┌──────────────────────────── App (SwiftUI, iOS 26) ────────────────────────────┐
│ Features   Today · CheckIn · SessionPlayer · Library · Routine · Insights …    │
│ AppModel   einziger Ort, der Zustand verändert        Router   Ziele und Links │
│ Services   Kalender · Health · Erinnerungen · Ton · Haptik · Zeit  (Protokolle)│
│ Core       Designsystem · Texte (Copy) · SwiftDataStore                        │
└───────────────┬───────────────────────────────────────────────────────────────┘
                │ kennt
┌───────────────▼──────────── LentoCore (nur Foundation) ───────────────────────┐
│ Content · Safety · Session · Recommendation · Scheduling · Insights · Storage  │
└───────────────┬───────────────────────────────────────────────────────────────┘
                │ liest
┌───────────────▼──────────── Shared (JSON, plattformneutral) ──────────────────┐
│ content/  Übungen, Quellen, Artikel, Sicherheit, Regeln                        │
│ schemas/  JSON-Schemas      fixtures/  Beispiele, an denen jede Plattform misst│
└───────────────────────────────────────────────────────────────────────────────┘
```

Abhängigkeiten zeigen nur nach unten. `LentoCore` importiert weder SwiftUI noch HealthKit, EventKit oder SwiftData und läuft auf dem Mac in Millisekunden durch alle Tests.

## Entscheidungen

| Thema | Entscheidung | Warum |
|---|---|---|
| Zielversion | iOS 26 | Liquid Glass, aktuelle SwiftUI- und Swift-Charts-Funktionen ohne Fallunterscheidungen |
| Nebenläufigkeit | Swift 6, App standardmäßig auf dem Main Actor | Datenrennen fallen beim Kompilieren auf. Teure Arbeit (Klangsynthese) läuft ausdrücklich im Hintergrund |
| Zustand | ein `@Observable` `AppModel` | Views lesen und senden Aktionen. Keine View Models pro Screen, außer für die laufende Session |
| Speicher | SwiftData mit **einer** Tabelle (`kind`, `date`, `version`, JSON) | Das JSON ist derselbe Vertrag wie Export und Android. Schemaänderungen passieren an einer Stelle |
| Inhalte | JSON statt Code | Fachleute können sie prüfen, Android nutzt dieselben Dateien |
| Orb | SwiftUI `Canvas` | Kein Metal-Shader nötig, ruhig bei 60 Bildern pro Sekunde |
| Klang | im Code berechnet, Stimme vom System | keine Lizenzen, keine Audiodateien |
| Drittanbieter | keine | weniger Angriffsfläche, keine Datenabflüsse |

## Datenfluss

```
Tipp → View → AppModel.checkIn(…) → LentoStore.save → refresh()
                                                     ├─ RecommendationEngine.recommend(Kontext)
                                                     └─ SchedulingEngine.plan(Routine, Kalender)
                                        → Observation aktualisiert nur betroffene Views
```

`refresh()` ist synchron und rechnet alles neu, was sich aus bekannten Daten ableitet. `synchronise()` liest zusätzlich Kalender und Health und plant Erinnerungen neu. Das passiert beim Öffnen, bei Kalenderänderungen und wenn iOS Hintergrundzeit gibt.

## Session Engine

```
idle → preparing (4 s) → running ⇄ paused
                            │   ⇄ interrupted(leftApp | audio)
                            ├──→ completed
                            └──→ cancelled   (aus jedem aktiven Zustand)
```

- `SessionTimeline` berechnet aus Rhythmus und Dauer die ganze Session vorab. Sie endet immer mit einem vollständigen Atemzug.
- `SessionEngine` ist ein reiner Werttyp ohne Timer. Sie bekommt eine monotone Zeit und antwortet mit Ereignissen. Verpasste Ticks holt sie auf, eine umgestellte Uhr ändert nichts.
- Nach einer Pause beginnt der abgeschnittene Atemzug von vorn, mit 2,5 Sekunden Vorlauf.
- Der Orb liest pro Bild direkt aus der Zeitleiste. Texte ändern sich nur bei Phasenwechseln.
- Ohne Ton hält die Session an, sobald jemand die App verlässt. Mit Ton läuft sie im Hintergrund weiter.

## Recommendation Engine

Regelbasiert und deterministisch: gleicher Kontext, gleiches Ergebnis. Kein maschinelles Lernen, keine Texte aus einem Sprachmodell.

1. **Situation** bestimmen: Check-in (höchstens 2 Stunden alt), nächster Termin (45 Minuten Vorschau), Feierabend, Abend, Morgen, voller Tag (ab 5 Stunden), kurze Nacht (unter 6 Stunden).
2. **Sicherheit und Eignung** filtern: Grenzen, „Sanft halten“, 14 Tage Pause nach „unangenehm“, Erfahrung.
3. **Zeit** anpassen: Die Dauer muss in die freie Zeit passen. Volle Tage und hoher Stress begrenzen sie zusätzlich.
4. **Bedürfnisse** gewichten: Ziele, Situation und Stimmung ergeben Gewichte für sieben Bedürfnisse. Jede Übung hat je Bedürfnis eine Eignung.
5. **Feedback** einrechnen: 60 Tage, Neueres zählt mehr, begrenzt auf −0,5 bis +0,25. Antworten zum Rhythmus wirken getrennt davon, siehe unten.
6. **Tageszeit** leicht berücksichtigen, wenn jemand die Übung dann schon gern gemacht hat.
7. **Wiederholung** abwerten: zweimal dieselbe Übung in 48 Stunden.
8. **Auswählen und begründen.** Gründe sind typisierte Werte, keine Texte. Bei Gleichstand entscheidet die ID.

Beispiel, warum das Limit bei Feedback wichtig ist: Auch wer „Langes Ausatmen“ sehr mag, bekommt fünf Minuten vor einem Termin eine Übung, die in die Zeit passt.

### Kalender

`CalendarTreatment` entscheidet an einer einzigen Stelle, ob ein Eintrag Zeit belegt. Ganztägige, abgelehnte, abgesagte, als frei markierte Einträge und solche ohne Dauer zählen nicht. Die Planung (`busyIntervals`) und die Seite „Ansehen, was lento. sieht“ (`entries`) nutzen dieselbe Entscheidung.

Ausgeschaltete Kalender stehen als `excludedCalendars` in den Einstellungen und werden gar nicht abgefragt. Gespeichert sind die Ausnahmen, damit neue Kalender zunächst zählen. Sind alle aus, gibt es keine Verfügbarkeit: Nichts zu wissen ist etwas anderes als frei zu sein. iOS kann einem Kalender nach einer vollständigen Synchronisierung eine neue Kennung geben, dann ist er wieder an.

| Wofür | Wirkung |
|---|---|
| Routine | 5 Minuten Abstand zu Terminen. Ohne Platz verschiebt sich die Session innerhalb ihres Spielraums oder entfällt an dem Tag |
| Vorschlag für jetzt | Dauer passt bis 2 Minuten vor den nächsten Termin, mindestens 1 Minute. Ab 45 Minuten vorher eher eine Übung für kurze Pausen |
| Voller Tag | ab 5 Stunden belegt höchstens 3 Minuten, bis zum Abend |
| Erinnerung vor Terminen | nur wenn eingeschaltet, höchstens eine am Tag |
| Lücke auf „Heute“ | nächste freie Zeit zwischen zwei Terminen |

### Welcher Rhythmus

[`PaceSelector`](LentoCore/Sources/LentoCore/Recommendation/PaceSelector.swift) wählt den Rhythmus für Empfehlung, Übungsseite, Routine, Links und Kurzbefehle:

- **Ohne Antwort:** Standard. Leichter bei wenig Erfahrung, hohem Stress, „Sanft halten“ oder nach „Angespannter“.
- **„Zu schnell“:** der nächstlangsamere erlaubte Rhythmus. Gibt es keinen, bekommt die Übung einen Abzug (`nothingSlower`), damit langsamere eher drankommen.
- **„Zu langsam“:** der nächstkürzere.
- **„Angenehm“:** dieser Rhythmus bleibt für die Übung.
- Es zählt die letzte Antwort zur selben Übung. Fehlt sie, zählt die letzte Antwort überhaupt.

Die App sagt das direkt nach der Antwort und in der Begründung der nächsten Empfehlung. `Shared/fixtures/paces.json` hält die Fälle für andere Plattformen fest.

Alle Zahlen stehen in [`recommendation-rules.json`](Shared/content/recommendation-rules.json) und tragen eine Versionsnummer. `Shared/fixtures/recommendations.json` hält erwartete Ergebnisse für andere Plattformen fest.

## Scheduling und Erinnerungen

- `SchedulingEngine` legt Routine-Sessions in den Tag, weicht Terminen innerhalb des erlaubten Spielraums aus und lässt eine Session weg, wenn nichts passt. Das Ergebnis hängt nicht von der aktuellen Uhrzeit ab, darum verdoppelt sich beim Neuplanen nichts.
- `ReminderPlanner` wählt daraus Erinnerungen: Höchstzahl pro Tag, Ruhezeiten, Pausen, Mindestabstand von 60 Minuten und die iOS-Grenze von 64 geplanten Mitteilungen.
- Zeiten sind Uhrzeiten, keine Zeitstempel. Zeitumstellung und Reisen verschieben die Routine nicht.

## Speicher und Migration

- Neue Felder: JSON wird über die Standardwerte gelegt. Alte Daten brauchen keine Migration.
- Umbenannte oder umgedeutete Felder: `LentoCoding.documentVersion` erhöhen und in `LentoCoding.document(from:version:)` umwandeln.
- Beschädigte Einträge werden gezählt, gemeldet und **nicht gelöscht**.
- Daten aus einer neueren App-Version werden nie überschrieben. Die App läuft dann ohne Speichern weiter und sagt das.

## Erweiterungspunkte

| Erweiterung | Anknüpfung |
|---|---|
| Widgets, Live Activity | `LentoCore` einbinden, Speicher in eine App Group legen, `SessionLink` als Ziel |
| Apple Watch | `SessionEngine` und `SessionTimeline` direkt nutzbar, eigene `GuidanceOutput` für Haptik |
| Android | `Shared/` übernehmen, Engines gegen `fixtures/` nachbauen |
| KI-Coach | Dürfte nur aus freigegebenen `protocolID`s wählen und müsste danach durch `SafetyPolicy` |
| StoreKit | Bewusst kein Code. Sicherheit, Quellen und Export dürfen nie kostenpflichtig sein |
