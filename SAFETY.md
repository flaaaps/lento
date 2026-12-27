# Sicherheit

lento. ist eine Wellbeing-App. Sie diagnostiziert nichts, behandelt nichts und ersetzt keine medizinische oder psychologische Hilfe.

## Grundsatz

Sicherheitsregeln sind **harte Grenzen**. Die Empfehlungslogik wendet sie zuerst an und bewertet nur, was übrig bleibt. Keine Punktzahl, kein Feedback und kein Link kann eine gesperrte Übung zurückholen.

## Grenzen

Quelle: [`Shared/content/safety-policy.json`](Shared/content/safety-policy.json), Richtlinie Version 1.

| Regel | Wert |
|---|---|
| Atemzüge pro Minute | 4,5 bis 12 |
| Einatmen | 2,5 bis 6 Sekunden |
| Ausatmen | höchstens 8 Sekunden |
| Atem anhalten | nicht erlaubt (0 Sekunden) |
| Ausatmen im Verhältnis zum Einatmen | höchstens 2 : 1 |
| Dauer einer Session | höchstens 20 Minuten |
| „Sanft halten“ | nur als sanft markierte Rhythmen, mindestens 6,5 Atemzüge pro Minute |
| Nach „unangenehm“ | 14 Tage nicht mehr empfohlen, manuell weiter startbar |

Diese Werte sind vorsichtige Produktentscheidungen auf Basis der untersuchten Bereiche. Sie sind **nicht ärztlich bestätigt**.

## Wo die Regeln greifen

1. **Beim Laden der Inhalte.** Eine Übung, die eine Grenze verletzt oder deren Quellen fehlen, verschwindet. Die übrigen bleiben nutzbar.
2. **In der Empfehlung**, vor jeder Bewertung.
3. **Bei jedem Link, Kurzbefehl und jeder Erinnerung.** Unerlaubtes wird auf eine erlaubte Session zurückgeführt.
4. **Unmittelbar vor dem Start.** Der Player prüft ein letztes Mal, egal woher der Aufruf kam.

## Verhalten in der App

- Der Sicherheitshinweis steht im Onboarding. Wer es überspringt, sieht ihn vor der ersten Session.
- Während jeder Session ist der Schließen-Knopf sichtbar. Der Hinweis „Schwindelig oder kurzatmig? Hör auf, atme normal.“ steht unter den Bedienelementen.
- Viele oder gut bewertete Sessions machen Übungen nie anspruchsvoller. Langsamer wird ein Rhythmus nur, wenn jemand ihn selbst wählt oder „Zu schnell“ antwortet.
- „Zu schnell“ führt höchstens eine Stufe weiter, nur zu freigegebenen Rhythmen und nur innerhalb der Grenzen oben. Nach „Unangenehm“ wird nichts verlangsamt.
- Bei „Sanft halten“ und hohem Stress kommen nur sanfte Rhythmen infrage, auch nach „Zu schnell“.
- Einsteiger:innen beginnen mit dem leichteren Rhythmus, bis sie etwas anderes sagen.
- „Angespannter“ und „Unangenehm“ sind normale Antworten ohne Wertung.
- Hinweise nennen: nicht beim Fahren, nicht im oder am Wasser, abbrechen bei Schwindel, Atemnot, Schmerz, Kribbeln oder wachsender Angst. Vorher ärztlich abklären bei Schwangerschaft, Herz-, Lungen- oder neurologischen Erkrankungen, Panikattacken oder Ohnmachten.
- Für akute Krisen verweist die App auf den örtlichen Notruf. Sie erkennt Krisen nicht und gibt das auch nicht vor.

## Freigabe

Inhalte durchlaufen `draft` → `sourceChecked` → `expertReviewed`. Entwürfe werden nie geladen. Für eine Veröffentlichung verlangt die Richtlinie `expertReviewed`:

```sh
LENTO_RELEASE_GATE=1 swift test --package-path LentoCore
```

Dieser Lauf **schlägt derzeit absichtlich fehl**, weil keine Fachperson die Inhalte freigegeben hat.

## Vor der Veröffentlichung erforderlich

- Prüfung aller Übungen, Grenzen und Warntexte durch Ärzt:in oder Atemtherapeut:in
- Prüfung der Texte zu Stress und Angst durch Psycholog:in
- Juristische Einordnung: Abgrenzung zum Medizinprodukt (MDR), Werberecht für Gesundheitsaussagen (HWG, Health Claims)
- Lokale Krisenangebote je Land festlegen
- Nutzungstest mit Menschen, die zu Panik neigen, nur unter fachlicher Begleitung
