# Roadmap

## Version 1.0: umgesetzt

- Onboarding, Startbildschirm mit begründeter Empfehlung, Check-in
- 7 Übungen, Player mit Pause, Unterbrechung, Ton, Stimme, Haptik
- Feedback, Routine, Kalender, Erinnerungen, Apple Health, Rückblick, Wissen mit 19 Quellen
- Kurzbefehle und Siri (App Intents), Links, Export, Import, vollständiges Löschen
- Deutsch und Englisch, hell und dunkel, Bedienungshilfen

## Vor der Veröffentlichung

Ohne diese Punkte sollte lento. nicht in den App Store.

| Prüfung | Wer |
|---|---|
| Übungen, Grenzen, Warnhinweise freigeben, danach `expertReviewed` setzen | Ärzt:in oder Atemtherapeut:in |
| Texte zu Stress und Angst | Psycholog:in |
| Medizinprodukterecht, Werberecht, Datenschutzerklärung, Nutzungsbedingungen | Jurist:in |
| Marke „lento.“ und Domain recherchieren | Markenrecht |
| Distribution-Zertifikat und App-Eintrag in App Store Connect für `app.studypilot.lento` | Entwicklung |
| Test auf echten Geräten: Haptik, Ton bei gesperrtem Bildschirm, Anrufe, Kopfhörer, Kalender, Health, Akku | Entwicklung |
| VoiceOver und große Schrift mit Menschen, die sie täglich nutzen | Nutzungstest |
| Muttersprachliches Lektorat beider Sprachen | Redaktion |

## Danach

**1.1: Näher am Alltag.** Widgets (nächste Session, „Eine Minute“), Live Activity während der Session, Fokus-Filter.

**1.2: Apple Watch.** Eigenständige Sessions mit Haptik am Handgelenk. `SessionEngine` ist dafür vorbereitet.

**2.0: Android.** Kotlin und Jetpack Compose auf Basis von `Shared/`. Die Fixtures legen fest, dass beide Apps dieselben Empfehlungen geben.

**Offen, nur bei klarem Nutzen:**

- Abgleich zwischen Geräten, Ende-zu-Ende-verschlüsselt und freiwillig
- Direkte Anmeldung bei Google Kalender, für alle, die ihren Account nicht in iOS einrichten können. Braucht Netzwerkcode, gespeicherte Zugangsdaten, neue Datenschutztexte, ein Google-Cloud-Projekt und für die Veröffentlichung meist eine Prüfung durch Google. Bis dahin erklärt die Kalenderseite den Weg über iOS
- KI-Coach, der ausschließlich aus freigegebenen Übungen auswählt und erklärt, nie eigene erfindet
- Bezahlmodell. Sicherheitshinweise, Quellen, Export und die Grundübungen bleiben immer kostenlos

## Bewusst nicht geplant

Serien, Abzeichen, Ranglisten, Stress-Scores aus Herzdaten, Werbung, Weitergabe von Daten, Übungen mit Luftanhalten oder schnellem Atmen.
