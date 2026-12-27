# lento. Markenrichtlinien

**lento.** kommt aus der Musik und bedeutet langsam. Die Marke ist ruhig, erwachsen und klar. Kein Esoterik-Vokabular, keine verspielte Gamification, keine überladenen Gesundheitsanzeigen.

Tagline: **Find your rhythm.** Sie bleibt in jeder Sprache englisch.

## Logo

Fünf Ringe um einen Punkt. Der Punkt ist der Moment, in dem man ankommt, die Ringe sind der Atem, der sich ausbreitet und leiser wird.

| Variante | Datei | Einsatz |
|---|---|---|
| Zeichen auf dunkel | [`mark-on-dark.svg`](Brand/mark-on-dark.svg) | Standard |
| Zeichen auf hell | [`mark-on-light.svg`](Brand/mark-on-light.svg) | helle Flächen, Druck |
| Zeichen einfarbig | [`mark-one-colour.svg`](Brand/mark-one-colour.svg) | Stempel, Gravur, sehr kleine Flächen |
| Logo quer | [`lockup-horizontal.svg`](Brand/lockup-horizontal.svg) | Website, Briefkopf |
| Logo gestapelt | [`lockup-stacked.svg`](Brand/lockup-stacked.svg) | Startbildschirm, Plakat |

- **Aufbau:** Punkt 9,5 % des Außenradius. Ringe gleichmäßig von 24,5 % bis 99 %. Deckkraft fällt von 95 % auf 33 %.
- **Schutzraum:** mindestens der Radius des innersten Rings.
- **Mindestgröße:** 24 pt mit fünf Ringen. Darunter drei Ringe.
- **Wortmarke:** immer klein, immer mit Punkt. Am Satzende folgt kein zweiter Punkt.
- **Nicht:** drehen, verzerren, umfärben, mit Schatten versehen, Ringe ungleichmäßig verteilen, Punkt weglassen.

### App-Icon

Das Zeichen mit fünf Ringen auf Forest, ohne Schrift. Der äußere Ring hält Abstand zum Rand, damit er in der runden Maske nicht abgeschnitten wirkt. Es gibt eine helle, eine dunkle und eine getönte Fassung. Alle entstehen mit `swift Scripts/render-brand.swift` aus denselben Maßen.

## Farben

| Name | Hex | Rolle |
|---|---|---|
| Forest | `#192923` | Bühne, Text auf hell, Hauptaktion auf hell |
| Sage | `#B6D7BC` | Ringe, Akzent auf dunkel |
| Lime | `#DCEBCE` | Punkt, Hauptaktion auf dunkel |
| Ivory | `#F5F4EE` | heller Hintergrund |
| Slate | `#738681` | nur für Grafik und Illustration |
| Sand | `#E2C7AA` | Abend, Vorsicht auf dunkel |

Slate und Sage sind auf Ivory zu hell für Text. In der App gibt es deshalb **Rollen** (`Token` in [`Palette.swift`](App/Core/DesignSystem/Palette.swift)) mit dunkleren Verwandten. Views verwenden nur Rollen, nie Markenfarben direkt, außer auf der Bühne.

| Rolle | Hell | Dunkel |
|---|---|---|
| `background` | `#F5F4EE` | `#192923` |
| `surface` | `#FAFAF7` | `#23372F` |
| `text` | `#192923` | `#FAFAF7` |
| `textSecondary` | `#51635D` | `#A9BBB3` |
| `accent` | `#4A7558` | `#B6D7BC` |
| `action` / `onAction` | `#192923` / `#FAFAF7` | `#DCEBCE` / `#192923` |
| `border` | `#D9DCD3` | `#384C44` |
| `caution` | `#7A4E23` | `#E2C7AA` |

Jede Textkombination erreicht mindestens 4,5 : 1. Ein Test prüft das für beide Erscheinungsbilder.

## Typografie

Nur Systemschriften, damit Dynamic Type vollständig funktioniert.

| Stil | Schrift | Einsatz |
|---|---|---|
| `lentoVoice` | SF Pro Rounded, Title | Sätze, mit denen lento. direkt spricht |
| `lentoVoiceSmall` | SF Pro Rounded, Title 2 | dasselbe, eine Ebene tiefer |
| `lentoPhase` | SF Pro Rounded Light, Large Title | „Einatmen“, „Ausatmen“ |
| `lentoTitle` | SF Pro Semibold, Title 3 | Abschnitte |
| Body, Subheadline, Footnote | SF Pro | alles andere |

Rounded ist die Stimme der App. Wo sie überall steht, verliert sie ihre Wirkung.

## Form und Fläche

- Struktur entsteht durch Weißraum und feine Linien, nicht durch Karten.
- Der untere Rand der Bühne ist ein flacher Bogen, Teil eines sehr großen Rings.
- Eine Hauptaktion pro Screen, als Kapsel.
- Liquid Glass nur für Bedienelemente, die über Inhalt schweben: Tab-Leiste und Player.
- Auswahl von 1 bis 5 wird als ein bis fünf Ringe gezeichnet.

## Bewegung

- **Atem führt.** Alles, was sich groß bewegt, folgt der Atemkurve. Äußere Ringe folgen dem inneren um je 0,13 Sekunden verzögert.
- **Übergänge** dauern 0,25 bis 0,8 Sekunden, ohne Federn und ohne Überschwingen.
- **Ruhebewegung** des Zeichens: ein Zyklus in 11 Sekunden. Sie soll nie wie ein Ladeindikator wirken.
- **Bewegung reduzieren:** Nichts wächst oder wandert. Ringe leuchten nacheinander auf, der Text trägt dieselbe Information.

## Klang und Haptik

Weiche Sinustöne mit langsamem Einsatz (C4 bis A4), kein Gong, keine Klangschale. Hintergrund: „Luft“ und „Ufer“, beides gefiltertes Rauschen. Haptik schwillt beim Einatmen an und verklingt beim Ausatmen.

## Sprache

lento. spricht wie jemand, der ruhig neben einem sitzt: freundlich, knapp, ohne Druck.

| So | Nicht so |
|---|---|
| „Dein Tag ist voll. Eine kurze Pause kann trotzdem dir gehören.“ | „Du bist gestresst! Atme jetzt!“ |
| „Hier ist noch nichts, und das ist in Ordnung.“ | „Du hast deine Serie verloren.“ |
| „Danke, dass du das sagst. Wir schlagen diese Übung eine Weile nicht mehr vor.“ | „Das ist normal, mach weiter.“ |
| „ging mit weniger Stress einher“ | „reduziert nachweislich Stress“ |

- Im Deutschen „du“, kleingeschrieben.
- Keine Ausrufezeichen, keine Emojis, keine Superlative.
- „Session“ und „Check-in“ bleiben, „Breathwork“ kommt in der App nicht vor.
- Nie: heilen, Detox, Energiefluss, Schwingung, optimieren, Streak.

## Anwendungen

- **Startbildschirm der App:** gestapeltes Logo auf Forest, viel Luft, eine Aktion.
- **App-Store-Bild:** ein Satz in SF Pro Rounded über einem einzelnen Screen auf Forest. Keine Auszeichnungen, keine Wirkversprechen.
- **Social Post:** Zeichen angeschnitten in einer Ecke, ein Satz aus der App. Beispiel: „Eine Minute reicht für eine Pause.“
- **Mitteilung:** Titel „lento.“, ein Satz, kein Ton.
