# lento.

**Find your rhythm.** Kurze Atem-Sessions, die zu dem Tag passen, den man wirklich hat.

lento. ist eine native iOS-App in Swift und SwiftUI. Sie schlägt eine passende Übung vor, begleitet durch sie hindurch und lernt aus freiwilligem Feedback. Alles bleibt auf dem Gerät: kein Konto, kein Server, keine Software von Dritten.

> **Noch nicht für die Veröffentlichung freigegeben.** Übungen und Texte sind mit veröffentlichten Quellen abgeglichen, aber nicht von Fachleuten geprüft. Siehe [Vor der Veröffentlichung](#vor-der-veröffentlichung).

![Heute, Session, Übung, Routine, Rückblick und Feedback](Docs/screens.png)

## Starten

Voraussetzungen: macOS mit Xcode 27 und ein iOS-Simulator ab Version 26.

```sh
open Lento.xcodeproj        # Schema „Lento“, Simulator wählen, ⌘R
```

Oder im Terminal:

```sh
DEVICE="iPhone 17" Scripts/build.sh
```

Die Bundle-ID ist `app.studypilot.lento`, das Team ist im Projekt eingetragen. Mit *Automatically manage signing* schaltet Xcode HealthKit für die ID selbst frei. Wer mit einem anderen Apple-Team baut, trägt unter *Signing & Capabilities* das eigene Team und eine eigene ID ein.

### Mit Beispieldaten ansehen

Debug-Builds verstehen Startargumente (Schema → Run → Arguments):

| Argument | Wirkung |
|---|---|
| `-lentoTesting` | leere Datenbank im Arbeitsspeicher, simulierter Kalender, Health und Erinnerungen |
| `-lentoTesting -onboarded` | wie nach dem Onboarding |
| `-lentoTesting -history` | dazu 26 erfundene Sessions |
| `-lentoTesting -speed 20` | Sessions laufen 20-mal so schnell |

## Testen

```sh
Scripts/test.sh core                                     # 78 Tests, ohne Simulator
Scripts/validate.py                                      # Inhalte gegen JSON-Schemas
DEVICE="iPhone 17" Scripts/build.sh build-for-testing
DEVICE="iPhone 17" Scripts/test.sh app                   # Tests in der App
DEVICE="iPhone 17" Scripts/test.sh ui                    # Abläufe und Bedienungshilfen
Scripts/strings.py                                       # Übersetzungen vollständig?
```

Ein App-Test liest den echten iOS-Kalender und wird ohne Freigabe übersprungen. Erlauben mit `xcrun simctl privacy "iPhone 17" grant calendar app.studypilot.lento`.

Letzte Ergebnisse stehen in [Teststand](#teststand).

## Aufbau

```
App/            SwiftUI-App: Features, Services, Designsystem, Texte
LentoCore/      Swift Package: Regeln und Engines, nur Foundation
Shared/         JSON-Inhalte, Schemas und Fixtures, auch für Android
AppTests/       Tests in der App (Speicher, Session, Links, Farben, Klang)
UITests/        Abläufe, Bedienungshilfen, Screenshot-Tour
Brand/          Logo-Varianten als SVG, nicht unter MIT
Docs/           Bilder für die Dokumentation
Scripts/        Bauen, Testen, Prüfen, Marke rendern
```

## Dokumentation

| Datei | Inhalt |
|---|---|
| [ARCHITECTURE.md](ARCHITECTURE.md) | Aufbau, Entscheidungen, Engines, Erweiterungspunkte |
| [BRAND_GUIDELINES.md](BRAND_GUIDELINES.md) | Logo, Farben, Schrift, Bewegung, Sprache |
| [SCIENTIFIC_FOUNDATION.md](SCIENTIFIC_FOUNDATION.md) | Quellen, Evidenz und ihre Grenzen |
| [SAFETY.md](SAFETY.md) | harte Grenzen, Freigabeprozess |
| [PRIVACY.md](PRIVACY.md) | welche Daten es gibt und wo sie liegen |
| [ROADMAP.md](ROADMAP.md) | was fehlt und was kommt |
| [CLAUDE.md](CLAUDE.md) | Regeln für die Weiterentwicklung |

## Teststand

Letzter vollständiger Lauf: 27. Dezember 2026, Xcode 27.3, Simulator iPhone 17 mit iOS 26.5.

| Prüfung | Ergebnis |
|---|---|
| Core-Tests (Engines, Sicherheit, Inhalte, Formate) | 78 von 78 bestanden |
| App-Tests (Speicher, Session, Links, Farben, Klang, Erinnerungen) | 38 von 38 bestanden |
| UI-Tests: 9 geforderte Abläufe, Export und Kalenderansicht | 11 von 11 bestanden |
| UI-Tests: Apple-Audit für Bedienungshilfen, 9 Screens | 2 von 2 bestanden, mit Ausnahmen (siehe unten) |
| JSON-Inhalte gegen Schemas | 6 von 6 gültig |
| Übersetzungen | 463 Texte, alle auf Deutsch und Englisch |
| Debug- und Release-Build | ohne Fehler, keine Warnungen im eigenen Code |
| Freigabeprüfung für die Veröffentlichung | **schlägt absichtlich fehl**, fachliche Freigabe fehlt |

Als Screenshots durchgesehen: die Ansichten aus `Scripts/tour.sh`, auf Deutsch hell, auf Englisch dunkel mit sehr großer Schrift und auf Englisch mit reduzierter Bewegung. Nicht in der Tour enthalten sind einige Unterseiten der Einstellungen (Erinnerungen, Apple Health, Über lento.), der Verlauf und das iPad.

Das Audit überspringt bekannte Fehlalarme. Sie sind in [`AccessibilityTests.swift`](UITests/AccessibilityTests.swift) einzeln begründet. Kontraste auf dem dunklen Verlauf rechnet stattdessen ein eigener Test nach.

Nicht gemessen: Startzeit, Energieverbrauch und Speicherbedarf auf echten Geräten.

## Bekannte Einschränkungen

- **Nur im Simulator getestet** (iPhone 17, iOS 26.5). Haptik, Ton bei gesperrtem Bildschirm, Anrufe und Kopfhörer, echte Kalender-Konten und Health-Daten, Siri und Energieverbrauch brauchen einen Test auf Geräten.
- **Haptik nur bei eingeschaltetem Bildschirm.** iOS erlaubt sie im Hintergrund nicht. Mit gesperrtem Bildschirm führt nur Ton.
- **Ohne Ton pausiert die Session**, wenn man die App verlässt, weil iOS sie dann anhält.
- **Erinnerungen planen eine Woche voraus.** Ändert sich der Kalender, während die App geschlossen ist, passt sich der Plan erst beim nächsten Öffnen an oder wenn iOS Hintergrundzeit gibt.
- **Die gesprochene Anleitung** nutzt die Systemstimme. Ihre Qualität hängt von den installierten Stimmen ab.
- **iPad** funktioniert mit begrenzter Textbreite, hat aber kein eigenes Layout.
- Widgets, Live Activity, Apple Watch und Android sind vorbereitet, aber nicht gebaut.

## Vor der Veröffentlichung

1. Fachliche Freigabe der Übungen, Sicherheitsgrenzen und Texte. Bis dahin schlägt `LENTO_RELEASE_GATE=1 swift test --package-path LentoCore` absichtlich fehl.
2. Juristische Prüfung: Medizinprodukterecht, Werberecht, Datenschutzerklärung, Markenname.
3. Gerätetests und Nutzungstests, besonders mit VoiceOver.

Die vollständige Liste steht in der [Roadmap](ROADMAP.md#vor-der-veröffentlichung).

## Rechte

Der Code und die Inhalte stehen unter der [MIT-Lizenz](LICENSE).

**Davon ausgenommen** sind das Logo und das App-Icon, also der Ordner `Brand/` und `App/Resources/Assets.xcassets/AppIcon.appiconset/`. Dafür gilt [Brand/LICENSE](Brand/LICENSE): alle Rechte vorbehalten. Wer eine eigene Version veröffentlicht, ersetzt Name, Logo und Icon.

Klänge werden im Code berechnet, Logo und Grafiken sind für dieses Projekt entstanden, Symbole stammen aus SF Symbols und sind an Apple-Plattformen gebunden.
