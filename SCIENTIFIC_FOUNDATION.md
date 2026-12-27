# Wissenschaftliche Grundlage

Stand der Recherche: 27. Dezember 2026. Alle Quellen liegen maschinenlesbar in [`Shared/content/evidence.json`](Shared/content/evidence.json) und sind in der App unter **Entdecken → Wissen → Alle Quellen** sowie bei jeder Übung einsehbar.

## Was geprüft wurde und was nicht

Jede Quelle wurde auf PubMed oder der Website des NHS aufgerufen und mit den Aussagen in der App abgeglichen. Grundlage war in der Regel die **veröffentlichte Zusammenfassung**, nicht der vollständige Artikel.

Eine Prüfung durch Fachleute aus Medizin, Psychologie oder Atemtherapie hat **nicht stattgefunden**. Alle Inhalte tragen deshalb den Status `sourceChecked`, nicht `expertReviewed`. Die App zeigt das offen an, und die Freigabeprüfung (siehe [SAFETY.md](SAFETY.md#freigabe)) schlägt fehl, solange die fachliche Freigabe fehlt.

## Kurzfassung der Evidenz

1. **Atemübungen insgesamt gehen im Mittel mit etwas weniger selbst berichtetem Stress einher.** Zwei Metaanalysen finden kleine bis mittlere Effekte (g = −0,35 bei 785 und g = 0,43 bei 1.521 Teilnehmenden, mit unterschiedlicher Vorzeichenkonvention).
2. **Welche Technik, welches Tempo und welche Dauer am besten sind, ist offen.** Die große placebokontrollierte Studie fand keinen Vorteil von 5,5 gegenüber 12 Atemzügen pro Minute.
3. **Langes Ausatmen ist populärer als belegt.** Zwei Studien fanden keinen klaren Vorteil gegenüber gleich langem Ein- und Ausatmen.
4. **Sehr kurze Übungen sind kaum untersucht.** Ein Review sieht wirksame Programme eher bei Sessions ab fünf Minuten.
5. **Körperliche Messwerte sind nicht dasselbe wie Wohlbefinden.** Eine veränderte Herzfrequenzvariabilität bedeutet nicht automatisch, dass sich jemand besser fühlt.

Gegenläufige Ergebnisse stehen in der App genauso sichtbar wie unterstützende.

## Zwei getrennte Bewertungen

Für jede Übung zeigt die App getrennt, wie gut **die Technik allgemein** und wie gut **genau dieser Rhythmus und diese Dauer** untersucht sind. Die Stufen sind redaktionelle Einschätzungen, kein formales GRADE-Verfahren.

| Übung | Rhythmus (Sekunden) | Technik | Rhythmus und Dauer | Quellen |
|---|---|---|---|---|
| Kleine Pause | 3–3 / 3–4 | begrenzt | begrenzt | Riedl 2026, Bentley 2023 |
| Gleichmäßiger Atem | 4–4 / 5–5 | gut untersucht | vielversprechend | Fincham 2023 (Meta), Gröhn 2026, Laborde 2022, Laborde 2019, Fincham 2023 (Placebo) |
| Langes Ausatmen | 3–4,5 / 4–6 | vielversprechend | begrenzt | Laborde 2019 (Schlaf), Birdee 2023, Meehan 2024, Zaccaro 2018 |
| Bauchatmung | 3–4 / 4–5 | vielversprechend | begrenzt | Hopper 2019, NHS |
| Nur beobachten | ohne Vorgabe | begrenzt | begrenzt | Schumer 2018, Balban 2023 |
| Resonanz | 5–5 / 5,5–5,5 | vielversprechend | begrenzt | Lehrer 2020, Fincham 2023 (Placebo), Laborde 2022 |
| Sanftes Seufzen | 2,5–1–5 / 3–1–6 | vielversprechend | begrenzt | Balban 2023, Riedl 2026, Wang 2026 |

„Gut untersucht“ heißt: Es gibt viele Studien. Es heißt nicht: Die Wirkung ist sicher.

### Abweichungen von den Studien

- **Resonanz:** Studien zu HRV-Biofeedback nutzen Sensoren und ein individuell bestimmtes Tempo. lento. bietet nur ein festes langsames Tempo. Die Ergebnisse sind nicht direkt übertragbar.
- **Sanftes Seufzen:** Ist milder als das in der Studie geprüfte zyklische Seufzen.
- **Bauchatmung:** Die Studien stammen aus sehr verschiedenen Programmen, der Rhythmus ist eine eigene Wahl.
- **Kleine Pause:** Die zitierte Pilotstudie hat andere Atemmuster geprüft.

## Bewusst weggelassen

Schnelles Atmen, forcierte Hyperventilation, langes Luftanhalten und Atmung unter 4,5 Zügen pro Minute. Der Nutzen ist für den Alltag nicht ausreichend belegt, das Risiko für Schwindel und Unwohlsein ist höher. Box Breathing und 4-7-8 fehlen, weil beide auf Atemhalten beruhen.

## Quellen

| Kurzname | Quelle | Art | N | Kernaussage | Wichtigste Einschränkung |
|---|---|---|---|---|---|
| `fincham-2023-meta` | [Fincham GW et al. (2023): Effect of breathwork on stress and mental health: A meta-analysis of randomised-controlled trials](https://pubmed.ncbi.nlm.nih.gov/36624160/). *Scientific Reports*, [doi:10.1038/s41598-022-27247-y](https://doi.org/10.1038/s41598-022-27247-y) | Metaanalyse | 785 | Atemübungen gingen mit weniger selbst berichtetem Stress einher als Kontrollbedingungen, mit kleinem bis mittlerem Effekt (g = −0,35). | Die meisten Studien hatten ein moderates Verzerrungsrisiko. Die Autoren warnen vor einer Lücke zwischen Hype und Evidenz. |
| `groehn-2026` | [Gröhn E et al. (2026): Reducing perceived stress and fostering mental health through breathing exercise interventions in healthy adults: A systematic review and multilevel meta-analysis](https://pubmed.ncbi.nlm.nih.gov/43216945/). *Journal of Health Psychology*, [doi:10.1177/13591053261514660](https://doi.org/10.1177/13591053261514660) | Metaanalyse | 1.521 | Moderater Gesamteffekt auf die psychische Gesundheit (g = 0,45) und auf Stress (g = 0,43). Mehr Minuten pro Woche waren mit größeren Effekten verbunden. | Deutliche Unterschiede zwischen den Studien (I² = 66 %). Die Autorinnen und Autoren fordern größere Studien mit längerer Nachbeobachtung. |
| `fincham-2023-placebo` | [Fincham GW et al. (2023): Effect of coherent breathing on mental health and wellbeing: a randomised placebo-controlled trial](https://pubmed.ncbi.nlm.nih.gov/38092805/). *Scientific Reports*, [doi:10.1038/s41598-023-49279-8](https://doi.org/10.1038/s41598-023-49279-8) | Randomisierte Studie | 400 | Rund zehn Minuten täglich mit 5,5 Atemzügen pro Minute über vier Wochen waren nicht besser als angeleitetes Atmen mit 12 Atemzügen. Beide Gruppen verbesserten sich im Zeitverlauf. | Es gab keine Gruppe ganz ohne Übung, eine natürliche Verbesserung lässt sich also nicht ausschließen. Geübt wurde zu Hause. |
| `balban-2023` | [Balban MY et al. (2023): Brief structured respiration practices enhance mood and reduce physiological arousal](https://pubmed.ncbi.nlm.nih.gov/36630953/). *Cell Reports Medicine*, [doi:10.1016/j.xcrm.2022.100895](https://doi.org/10.1016/j.xcrm.2022.100895) | Randomisierte Studie | 108 | Fünf Minuten täglich über einen Monat. Atemübungen, vor allem zyklisches Seufzen, verbesserten die Stimmung und senkten die Atemfrequenz stärker als Achtsamkeitsmeditation. | Fernstudie mit kleinen, ungleich großen Gruppen und wenig Kontrolle darüber, wie geübt wurde. |
| `zaccaro-2018` | [Zaccaro A et al. (2018): How Breath-Control Can Change Your Life: A Systematic Review on Psycho-Physiological Correlates of Slow Breathing](https://pubmed.ncbi.nlm.nih.gov/30245619/). *Frontiers in Human Neuroscience*, [doi:10.3389/fnhum.2018.00353](https://doi.org/10.3389/fnhum.2018.00353) | Systematisches Review | – | Atmen mit weniger als zehn Atemzügen pro Minute war mit höherer Herzfrequenzvariabilität und mit Wohlgefühl und Entspannung verbunden. | Wenige und unterschiedliche Studien. Die vorgeschlagenen Mechanismen sind Hypothesen. |
| `laborde-2022` | [Laborde S et al. (2022): Effects of voluntary slow breathing on heart rate and heart rate variability: A systematic review and a meta-analysis](https://pubmed.ncbi.nlm.nih.gov/35623448/). *Neuroscience & Biobehavioral Reviews*, [doi:10.1016/j.neubiorev.2022.104711](https://doi.org/10.1016/j.neubiorev.2022.104711) | Metaanalyse | – | Die vagal vermittelte Herzfrequenzvariabilität stieg während des langsamen Atmens, direkt nach einer Session und nach mehreren Sessions. | Nur 16 Studien betrachteten die Zeit direkt nach einer Session. Eine veränderte Herzfrequenzvariabilität bedeutet nicht, dass es jemandem besser geht. |
| `bentley-2023` | [Bentley TGK et al. (2023): Breathing Practices for Stress and Anxiety Reduction: Conceptual Framework of Implementation Guidelines Based on a Systematic Review of the Published Literature](https://pubmed.ncbi.nlm.nih.gov/38137060/). *Brain Sciences*, [doi:10.3390/brainsci13121612](https://doi.org/10.3390/brainsci13121612) | Systematisches Review | – | Wirksame Programme verzichteten auf ausschließlich schnelles Atmen und auf Sessions unter fünf Minuten. Sie umfassten Anleitung, mehrere Sessions und langfristiges Üben. | Das Modell wurde nachträglich aus sehr verschiedenen Studien abgeleitet. Es belegt nicht, welcher Bestandteil entscheidend ist. |
| `birdee-2023` | [Birdee G et al. (2023): Slow breathing for reducing stress: The effect of extending exhale](https://pubmed.ncbi.nlm.nih.gov/36871835/). *Complementary Therapies in Medicine*, [doi:10.1016/j.ctim.2023.102937](https://doi.org/10.1016/j.ctim.2023.102937) | Randomisierte Studie | 100 | Zwölf Wochen langsames Atmen senkten den selbst berichteten Stress. Ein längeres Ausatmen war nicht signifikant besser als ein gleich langes. | Es gab keine Gruppe ohne langsames Atmen. Die Herzfrequenzvariabilität veränderte sich nicht. |
| `meehan-2024` | [Meehan ZM (2024): Do Longer Exhalations Increase HRV During Slow-Paced Breathing?](https://pubmed.ncbi.nlm.nih.gov/38507210/). *Applied Psychophysiology and Biofeedback*, [doi:10.1007/s10484-024-09637-2](https://doi.org/10.1007/s10484-024-09637-2) | Laborexperiment | 42 | Bei sechs Atemzügen pro Minute veränderte ein Verhältnis von 1:2 zwischen Ein- und Ausatmen die Herzfrequenzvariabilität gegenüber 1:1 nicht. | Sehr kleine Stichproben. Frühere Studien widersprechen sich. |
| `hopper-2019` | [Hopper SI et al. (2019): Effectiveness of diaphragmatic breathing for reducing physiological and psychological stress in adults: a quantitative systematic review](https://pubmed.ncbi.nlm.nih.gov/31436595/). *JBI Database of Systematic Reviews and Implementation Reports*, [doi:10.11124/JBISRIR-2017-003848](https://doi.org/10.11124/JBISRIR-2017-003848) | Systematisches Review | – | Alle drei Studien berichteten weniger Stress bei mindestens einem körperlichen oder selbst berichteten Messwert. | Nur eine randomisierte Studie, kleine Stichproben, sehr unterschiedliche Programme. Die Ergebnisse ließen sich nicht zusammenfassen. |
| `lehrer-2020` | [Lehrer P et al. (2020): Heart Rate Variability Biofeedback Improves Emotional and Physical Health and Performance: A Systematic Review and Meta Analysis](https://pubmed.ncbi.nlm.nih.gov/32385728/). *Applied Psychophysiology and Biofeedback*, [doi:10.1007/s10484-020-09466-z](https://doi.org/10.1007/s10484-020-09466-z) | Metaanalyse | – | Kleiner bis moderater Effekt zugunsten des Biofeedbacks über viele Endpunkte hinweg. | Gegenüber aktiven Vergleichsgruppen waren die Effekte kleiner. Die Studien nutzten Sensoren und individuelle Rückmeldung. |
| `laborde-2019-sleep` | [Laborde S et al. (2019): Influence of a 30-Day Slow-Paced Breathing Intervention Compared to Social Media Use on Subjective Sleep Quality and Cardiac Vagal Activity](https://pubmed.ncbi.nlm.nih.gov/30736268/). *Journal of Clinical Medicine*, [doi:10.3390/jcm8020193](https://doi.org/10.3390/jcm8020193) | Randomisierte Studie | 64 | Fünfzehn Minuten langsames Atmen am Abend verbesserten die selbst eingeschätzte Schlafqualität im Vergleich zur Nutzung sozialer Medien. | Soziale Medien könnten selbst den Schlaf stören, der Vergleich könnte den Nutzen also überschätzen. Kleine, junge Stichprobe. |
| `laborde-2019-inhibition` | [Laborde S et al. (2019): Influence of Slow-Paced Breathing on Inhibition After Physical Exertion](https://pubmed.ncbi.nlm.nih.gov/31507488/). *Frontiers in Psychology*, [doi:10.3389/fpsyg.2019.01923](https://doi.org/10.3389/fpsyg.2019.01923) | Laborexperiment | 120 | Weniger Fehler in einer Aufmerksamkeitsaufgabe nach langsamem Atmen als nach Fernsehen. | Kein Unterschied beim empfundenen Stress. Getestet im Umfeld intensiver Belastung, nicht am Schreibtisch. |
| `schumer-2018` | [Schumer MC et al. (2018): Brief mindfulness training for negative affectivity: A systematic review and meta-analysis](https://pubmed.ncbi.nlm.nih.gov/29939051/). *Journal of Consulting and Clinical Psychology*, [doi:10.1037/ccp0000324](https://doi.org/10.1037/ccp0000324) | Metaanalyse | 5.489 | Kleiner Rückgang negativer Stimmung (g = 0,21). | Nach Berücksichtigung von Publikationsverzerrung schrumpfte der Effekt auf g = 0,04. |
| `riedl-2026` | [Riedl EM et al. (2026): Simply breathing anxiety away? A pilot, just-in-time ecological momentary intervention study of one-minute cyclic sighing versus box breathing as tools for acute anxiety reduction and attention promotion in real life](https://pubmed.ncbi.nlm.nih.gov/42002307/). *Anxiety, Stress, & Coping*, [doi:10.1080/10615806.2026.2659809](https://doi.org/10.1080/10615806.2026.2659809) | Pilotstudie | 47 | Eine Minute mit einer der beiden Übungen ging mit einem stärkeren Rückgang momentaner Ängstlichkeit einher als eine passive Kontrolle. | Pilotstudie mit passiver Kontrolle. Die Reaktionszeiten waren nach den Übungen länger. |
| `wang-2026` | [Wang P et al. (2026): Learning proximal cyclic sighing buffers anxiety across learning moments and boredom across days](https://pubmed.ncbi.nlm.nih.gov/43020829/). *npj Science of Learning*, [doi:10.1038/s41539-026-00446-2](https://doi.org/10.1038/s41539-026-00446-2) | Randomisierte Studie | 84 | Die Ängstlichkeit war in zeitlicher Nähe zu den Sessions geringer, am Ende des Tages jedoch nicht. | Die Kontrollgruppe machte weiter wie gewohnt, Erwartungen könnten also eine Rolle spielen. Keine klare Veränderung bei der Freude am Lernen. |
| `shaffer-2017` | [Shaffer F (2017): An Overview of Heart Rate Variability Metrics and Norms](https://pubmed.ncbi.nlm.nih.gov/29034226/). *Frontiers in Public Health*, [doi:10.3389/fpubh.2017.00258](https://doi.org/10.3389/fpubh.2017.00258) | Übersichtsartikel | – | Die Herzfrequenzvariabilität hängt von Messdauer, Alter, Geschlecht und Kontext ab. Werte aus unterschiedlich langen Messungen sind nicht austauschbar. | Erzählende Übersicht, kein systematisches Review. |
| `ley-1988` | [Ley R (1988): Panic attacks during relaxation and relaxation-induced anxiety: a hyperventilation interpretation](https://pubmed.ncbi.nlm.nih.gov/3148637/). *Journal of Behavior Therapy and Experimental Psychiatry*, [doi:10.1016/0005-7916(88)90054-7](https://doi.org/10.1016/0005-7916%2888%2990054-7) | Übersichtsartikel | – | Entspannung kann manche Menschen ängstlicher machen. Mehr zu atmen, als der Körper in Ruhe braucht, ist eine mögliche Erklärung. | Ältere, theoretische Arbeit. Sie erklärt eine Möglichkeit und sagt nichts über die Häufigkeit. |
| `nhs-breathing` | [National Health Service (NHS) (2026): Breathing exercises for stress](https://www.nhs.uk/mental-health/self-help/guides-tools-and-activities/breathing-exercises-for-stress/). *nhs.uk* | Öffentliche Empfehlung | – | Beschreibt sanftes Atmen in den Bauch ohne Zwang, wenn hilfreich mit Zählen bis fünf, mindestens fünf Minuten und als Teil der täglichen Routine. | Praktische Anleitung, keine Studie. |

## Was die Empfehlungen angeht

Die Atemtechniken sind untersucht, die **Auswahl durch lento. ist es nicht**. Gewichte und Zeitfenster in `recommendation-rules.json` sind Produktentscheidungen. Die App sagt das im Fenster „Warum das?“ und unter „Über lento.“.

## Regeln für neue Inhalte

1. Zuerst Metaanalysen und systematische Reviews suchen, dann randomisierte Studien, dann offizielle Empfehlungen.
2. Aktiv nach Gegenbelegen suchen und sie mit aufnehmen (`stance: critical` oder `mixed`).
3. Immer Population, Ergebnis und Einschränkung angeben. „Ging einher mit“ statt „bewirkt“, wenn die Studie keine Ursache zeigt.
4. Keine Heilversprechen, keine Diagnosen, keine Vergleiche mit Therapie oder Medikamenten.
5. `lastReviewed` setzen und `Scripts/validate.py` sowie `Scripts/test.sh core` ausführen. Eine Übung ohne auflösbare Quelle wird nicht geladen.

## Offene fachliche Punkte

- Volltexte lesen, besonders bei den beiden Metaanalysen und den Studien aus 2026.
- Der Artikel „Wie schnell ist langsam?“ nennt 12 bis 20 Atemzüge pro Minute als üblichen Ruhewert. Das ist Lehrbuchwissen, hat in der App aber noch **keine eigene Quelle**.
- Sicherheitsgrenzen und Warnhinweise ärztlich prüfen lassen.
- Einstufung „gut untersucht / vielversprechend / begrenzt“ fachlich bestätigen.
- Deutsche und englische Formulierungen auf unbeabsichtigte Gesundheitsversprechen prüfen lassen.
