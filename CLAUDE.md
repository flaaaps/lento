# CLAUDE.md

Hinweise für alle, die mit KI-Unterstützung oder ohne an lento. arbeiten.

## Worum es geht

Native iOS-App für kurze Atem-Sessions, die zum Tag passen. Lokal, ohne Konto, ohne Drittanbieter. Lies zuerst [README.md](README.md) und [ARCHITECTURE.md](ARCHITECTURE.md).

## Befehle

```sh
Scripts/test.sh core                    # Engines, Regeln, Inhalte. Sekunden, kein Simulator
Scripts/validate.py                     # Inhalte gegen JSON-Schemas
DEVICE="iPhone 17" Scripts/build.sh build-for-testing
DEVICE="iPhone 17" Scripts/test.sh app  # Tests innerhalb der App
DEVICE="iPhone 17" Scripts/test.sh ui   # Abläufe und Bedienungshilfen, einige Minuten
Scripts/strings.py                      # fehlende, ungenutzte und unübersetzte Texte (nach einem Build)
Scripts/tour.sh <ordner> de             # Screenshot von jedem Screen
```

## Regeln, die nicht verhandelbar sind

1. **Sicherheit vor Empfehlung.** `SafetyPolicy` wird zuerst angewendet und noch einmal direkt vor dem Start. Nie umgehen, nie durch Bewertung ausgleichen.
2. **Keine erfundene Wissenschaft.** Keine Studie, Zahl oder Aussage ohne geprüfte Quelle in `evidence.json`. Gegenbelege gehören dazu.
3. **`expertReviewed` setzt nur eine Fachperson.** Wer Texte mit Quellen abgleicht, vergibt höchstens `sourceChecked`.
4. **Keine Inhalte zur Laufzeit erzeugen.** Übungen und Aussagen kommen aus `Shared/content`.
5. **Nichts verlässt das Gerät.** Kein Netzwerkcode, keine Analyse. Keine Gesundheits- oder Kalenderdaten in Protokollen.
6. **Sperrbildschirm bleibt neutral.** Kein Wort zu Stress, Schlaf oder Gesundheit in Mitteilungen.
7. **Kein Druck.** Keine Serien, Punkte, Ranglisten oder Schuldgefühle.
8. **Keine erfundenen Testergebnisse.** Was nicht lief, steht so in der Doku.

## Code

- `LentoCore` importiert nur Foundation. Regeln gehören dorthin, mit Test.
- `AppModel` ist der einzige Ort, der Zustand ändert. Views rufen Methoden auf.
- Zeit kommt immer aus `TimeSource`, nie direkt aus `Date.now`, wenn Logik daran hängt.
- Farben über `Token`, Texte über `Copy` oder `LocalizedStringKey`. Markenfarben nur auf der Bühne.
- Neue Texte brauchen Deutsch **und** Englisch. Zahlen brauchen Pluralformen.
- Bedienelemente mindestens 44 × 44 pt und mit Beschriftung. Mit „Bewegung reduzieren“ darf keine Information verloren gehen.

### Falle: Main Actor

Die App ist standardmäßig an den Main Actor gebunden. SwiftUI ruft manche Dinge aber in **Hintergrund-Threads** auf: dynamische Farben, `Shape`, `Layout`, `FileDocument`. Diese Typen müssen `nonisolated` sein, Closures für Apple-Frameworks `@Sendable`. Sonst kompiliert alles und stürzt sporadisch ab. Genau das ist bei den Farben passiert.

## Inhalte ändern

1. JSON in `Shared/content` ändern, `version` der Übung oder `rulesVersion` erhöhen.
2. `Scripts/validate.py` und `Scripts/test.sh core`.
3. Ändern sich erwartete Empfehlungen oder Rhythmen, `Shared/fixtures/recommendations.json` oder `paces.json` bewusst anpassen und begründen.
4. Tabelle in [SCIENTIFIC_FOUNDATION.md](SCIENTIFIC_FOUNDATION.md) nachziehen.

## Datenformat ändern

Neue Felder brauchen nur einen Standardwert. Alles andere: `LentoCoding.documentVersion` erhöhen, Umwandlung schreiben, `export.schema.json` und `fixtures/export.json` anpassen, Migrationstest ergänzen.
