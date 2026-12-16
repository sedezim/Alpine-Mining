# DESIGN – Alpine Mining

Godot 4.7.2, GDScript, Compatibility-Renderer, Android und PC. Baut auf Ahnen Insel auf (Shop, Erfolge, Tagesaufträge, Tagesbelohnung, Offline-Fortschritt, Einführung, Geschenkcodes, Werte in data/*.json). Prestige wird nicht übernommen (Punkt 7).

Status: Freigegeben am 16.12.2026. Meilenstein 1 (grauer Prototyp) ist gebaut und bereit für den ersten 10-Minuten-Test.

## 1. Name, Setting und Stimmung – entschieden (16.12.2026)

- Setting: Bergmannli in den Alpen. Gemütliche Fantasy mit Zwergen aus der Alpensage.
- Mit einer Portion Realismus: Abgebaut wird alles Mögliche, beginnend bei Erde.
- Erde lässt sich trennen (z. B. Kies, Sand, Humus, Lehm). Zuerst werden natürliche Rohstoffe gewonnen.
- Später Schmelzverfahren mit ausbaubaren Schmelzöfen; daraus werden weitere Stoffe extrahiert und verkauft.
- Name: Alpine Mining (entschieden 16.12.2026). Projektordner: E:\Neuer Ordner\Godot\AlpineMining (neben AhnenInsel).

## 2. Kernschleife und Ansicht – entschieden (16.12.2026)

- Ansicht: Querschnitt der Mine, senkrecht scrollen (Hochformat auf dem Handy, auf dem PC im Fenster gleich).
- Oben die Oberfläche mit Trennanlage, Schmelzöfen und Verkauf, darunter die Ebenen.
- Kernschleife: Bergmannli bauen auf jeder Ebene ab -> Loren bringen das Material zum Aufzug -> Aufzug hebt es an die Oberfläche -> Trennen/Schmelzen -> Verkaufen -> Geld in Arbeiter, Ausbau und neue Ebenen stecken.
- Aufzug und Loren sind sichtbar und können zum Engpass werden (Ausbau lohnt sich).
## 3. Rohstoffe, Veredelung und Währungen – entschieden (16.12.2026)

- Voller Rezeptbaum: Abbau -> Trennen -> Schmelzen -> Legierungen und weitere Produkte aus mehreren Stoffen.
- Rohstoffe (Vorschlag, Liste in data/*.json pflegbar): Erde (-> Humus, Sand, Kies, Lehm), Gestein (-> Kalk, Granit), Erze Eisen, Kupfer, Zinn, Silber, Gold, später Kristalle und Edelsteine. Kein Ahnenerz (von Raphael gestrichen).
- Anlagen: Trennanlage, Schmelzofen (liefert Barren und Schlacke), weitere Werkstätten für Rezepte. Jede Anlage ist ausbaubar.
- Beispielrezepte: Kupfer + Zinn = Bronze; Eisen + Kohle = Stahl; Sand + Kalk = Glas; Lehm -> Ziegel. Endgültige Liste in der Balancing-Tabelle.
- Jedes Zwischenprodukt kann verkauft werden; Veredeln erhöht den Wert.
- Franken ist die einfache Hauptwährung: Alles wird verkauft, um Franken zu erhalten. Mit Franken bezahlt man Arbeiter, Aufwertungen aller Anlagen (Schmelzofen, Schmiede, Trennanlage usw.) und das Dorf-Level.
- Währungen (Vorschlag): Franken (Verkauf), Bergkristalle (seltene Shop-Währung wie bei Ahnen Insel). Keine Prestige-Währung (siehe Punkt 7).
- Fundstücke: Beim Abbau findet man selten Artefakte, z. B. Dinosaurierknochen, Fossilien, uralte Hämmer, Reliquien. Sie lassen sich sammeln und ausstellen oder verkaufen. (Wie das Ausstellen wirkt, z. B. Sammlung/Museum mit kleinem Bonus, klären wir bei Punkt 4/8.)
- Empfehlung für den Prototyp: zuerst Abbau, Trennen, Schmelzen; Rezepte mit mehreren Zutaten folgen im Meilenstein Inhalt.
## 4. Tiefe und Ebenen – entschieden (16.12.2026)

- Jede neue Ebene bringt einen neuen Rohstoff (Reihenfolge ungefähr: Erde, Kies, Sand, Lehm, Kalk, Granit, Kohle, Eisen, Kupfer, Zinn, Silber, Gold, Kristalle, Edelsteine; genaue Liste in der Balancing-Tabelle).
- Vorkommen pro Ebene sind endlich. Wenn sie erschöpft sind, muss man tiefer graben.
- Vorschlag gegen Eintönigkeit: Ältere Rohstoffe kommen in tieferen Ebenen in kleinem Anteil weiter vor, damit Rezepte nicht abbrechen; jede Ebene hat eine kleine Chance auf Fundstücke (tiefer = seltener und wertvoller).
- Die Seltenheit wächst mit der Tiefe: weniger Menge pro Ebene, höherer Preis.
## 5. Arbeiter, Berufe und Logistik – entschieden (16.12.2026)

- Feste Berufe pro Station: Hauer (Abbau auf der Ebene), Lorenfahrer (Ebene -> Aufzug), Aufzugsführer (Aufzug -> Oberfläche), Sortierer (Trennanlage), Schmelzer (Ofen), später weitere Werkstatt-Berufe für Rezepte.
- Jede Station wird einzeln ausgebaut (mehr Arbeiter, schneller, mehr Ladung). Alle Aufwertungen kosten Franken.
- Arbeiter kosten Franken beim Anheuern und danach laufend Lohn.
- Reichen die Franken nicht für die Löhne, entstehen keine Schulden: Die Arbeiter arbeiten langsamer, bis wieder Geld da ist (entschieden 16.12.2026).
- Der langsamste Teil der Kette bestimmt den Durchsatz; das sichtbar zu machen ist Teil des Spiels.
- Option für später: Meister-Bergmannli mit Namen und Bonus.
- Damit sind die Punkte 1 bis 5 für den grauen Prototyp entschieden (Bau erst nach Freigabe).
## 6. Ereignisse und Gefahren – entschieden (16.12.2026)

- Nur positive Ereignisse, keine Gefahren. Wassereinbruch und Einsturz entfallen als Strafe.
- Beispiele: reiche Ader (mehr Ertrag auf einer Ebene für eine Weile), Fundstück freigelegt, Händler mit gutem Preis für einen Rohstoff, Glückssträhne (schnellere Hauer).
- Kein Ausbau für Sicherheit nötig. Ereignisse erscheinen zufällig, man tippt sie an, um sie zu nutzen; offline werden sie nicht verpasst bestraft.
## 7. Prestige – entschieden (16.12.2026)

- Kein Neustart und kein Prestige. Das Prestige-System aus Ahnen Insel wird nicht übernommen.
- Man soll beinahe unendlich weitergraben können.
- Folge für das Design: Nach der festen Rohstoffliste werden weitere Ebenen nach Regeln erzeugt (Rohstoffe wiederholen sich mit steigenden Mengen und Preisen, Werte aus data/*.json).
- Langfristiger Fortschritt kommt über Ausbauten, Rezepte, Fundstücke und das Langzeitziel (Punkt 8), nicht über Zurücksetzen.
- Damit entfällt auch die Prestige-Währung; Währungen sind Franken und Bergkristalle.
## 8. Langzeitziel – entschieden (16.12.2026)

- Bergdorf mit Museum an der Oberfläche, das Gegenstück zum Weltenbaum.
- Das Dorf wächst sichtbar: Werkstätten, Bahnhof, Wohnhäuser, Museum und weitere Gebäude.
- Gebäude kosten Franken und geben dauerhafte Boni. Sie ersetzen den Fortschritt, den sonst Prestige liefern würde.
- Das Museum füllt sich mit Fundstücken. Vollständige Sammlungen (z. B. ein ganzes Dinosaurierskelett) geben zusätzliche Boni.
- Weil das Spiel beinahe endlos ist, können Gebäude weiter ausgebaut werden (Stufen).
- Zusätzlich hat das Dorf selbst ein Dorf-Level, um immer höher zu steigen. Es kostet nur Franken (Entscheid 16.12.2026, ersetzt Gold plus Franken).
- Das Dorf-Level lässt sich nur erhöhen, wenn die Anlagen (Schmelzofen, Schmiede, Trennanlage usw.) schon ein bestimmtes Level erreicht haben. Die Schwellen stehen in der Balancing-Tabelle.
- Alle Ausbaustufen (Dorf-Level, Gebäude, Stationen) gehen jeweils bis Level 1000.
- Die Kosten steigen stetig und relativ gleichmässig, ohne steile Sprünge. Die Kurve legen wir in der Balancing-Tabelle fest (z. B. sanft polynomial statt stark exponentiell).
## 9. Grafikstil und Herkunft der Bilder – offen (vorerst zurückgestellt, 16.12.2026)

- Raphael ist noch unsicher; wird später entschieden. Für den grauen Prototyp nicht nötig.
- Kandidat (16.12.2026): KI-Sprite-Sheet im Cartoon-Stil mit dunklen Umrissen, assets/sheets/sheet_01_kern.png (6×4, 256 px, Magenta-Hintergrund). Noch nicht entschieden.
- Vorschläge: A) flacher Vektorstil als selbst erstellte SVG (Skizze: stilbeispiel/querschnitt_vektor.png), B) Pixel-Art mit CC0-Paketen plus eigene Figuren, C) KI-Bilder im Bilderbuchstil.
## 10. Monetarisierung – entschieden (16.12.2026)

- Nur ein Ingame-Shop. Keine Werbung, kein Einmalkauf.
- Angebot: zusätzliche Skins (z. B. für Bergmannli, Loren, Aufzug, Dorf) und Verbesserungspakete wie +10 % Abbaurate.
- Bezahlung (entschieden 16.12.2026): Skins nur mit Echtgeld. Boosts mit Echtgeld oder mit Bergkristallen. Bergkristalle kann man mit Echtgeld kaufen.
- Bergkristalle gibt es selten und in kleinen Mengen auch im Spiel: über Belohnungen wie das Teilen des Spiels, wöchentliche Aufgaben, tägliche Quests usw. (entschieden 16.12.2026). Wöchentliche Aufgaben kommen damit als neues System zu den Tagesaufträgen dazu.
- Hinweis Store-Regeln: Belohnungen für Bewertungen sind nicht erlaubt; fürs Teilen ist eine Belohnung möglich, das Spiel kann aber nicht prüfen, ob wirklich geteilt wurde (darum nur einmalig oder selten).
## 11. Meilensteine – entschieden (16.12.2026)

1. Prototyp (grau, ohne Grafik): Querschnitt mit Abbau, Loren, Aufzug, Trennen, Schmelzen, etwa 15 Ebenen, Speichern und Offline-Fortschritt. Dazu gleich die Systeme aus Ahnen Insel: Shop, Erfolge, Tagesaufträge, Tagesbelohnung, Einführung, Geschenkcodes, Werte in data/*.json.
2. Inhalt: voller Rezeptbaum, Bergdorf mit Dorf-Level und Museum, Fundstücke, positive Ereignisse, regelbasierte Ebenen bis weit in die Tiefe, Grafik (sobald Punkt 9 entschieden ist).
3. Store: Shop mit Skins und Verbesserungspaketen fertig, Android-Build, Tests auf Handy und PC, Store-Eintrag.

## Offene Fragen

- Punkt 9: Grafikstil.

## Zusammenarbeit (Vorschläge von Raphael)

- Prototyp zuerst, Grafik erst, wenn sich das Spiel gut anfühlt.
- Eine Aufgabe pro Thread.
- Balancing über eine Tabelle, die Claude pflegt.
- Kurze Spieltests: nach jeder Runde 10 Minuten spielen, drei Stichworte zurückmelden.
- Git-Repo von Anfang an (lokal angelegt am 16.12.2026, GitHub folgt).


## Übernahme aus Ahnen Insel (gelesen am 16.12.2026)

Ahnen Insel liegt unter E:\Neuer Ordner\Godot\AhnenInsel. Diese Teile passen fast unverändert:

| System | In Ahnen Insel | Für Alpine Mining |
|---|---|---|
| Datenstruktur | Autoload `Data` lädt data/*.json (balance, resources, upgrades, buildings, achievements, meta, boosts, cosmetics, intro …) | Gleich übernehmen; neue Dateien z. B. levels.json, recipes.json, finds.json, workers.json |
| Speichern | `SaveManager`: user://save.json plus Backup, Autosave | Unverändert |
| Offline-Fortschritt | `GameState.simulate_offline` mit Stundenobergrenze und Effizienz aus balance.json | Gleiches Prinzip; Löhne laufen offline mit (ohne Schulden) |
| Erfolge | achievements.json mit Statistik, Ziel, Kristall-Belohnung, Steam-ID | Unverändert, neue Statistiken (Tiefe, Fundstücke, Dorf-Level) |
| Tagesaufträge, Wochenaufgaben, Tagesbelohnung | meta.json: daily, weekly, 7-Tage-Login mit Schonfrist und Uhr-Schutz | Unverändert; Wochenaufgaben gibt es also schon |
| Boosts | boosts.json/boost.gd: zeitlich begrenzt gegen Kristalle, laufen auch offline | Passt zu den Verbesserungspaketen (+10 % Abbaurate usw.); zusätzlich Kauf mit Echtgeld |
| Shop und Store | shop.gd/store.gd mit Google Play Billing: Themen (Kosmetik, je 1 CHF), Kristall-Pakete S bis XL, Supporter-Pack | Themen werden zu Skins; Kristall-Pakete bleiben; neue Produkt-IDs |
| Geschenkcodes | gift_code.gd: offline prüfbare Codes, die Themen freischalten | Unverändert, neue Inhalte |
| Einführung | intro.json/intro.gd: Questreihe mit Prüfungen und Belohnungen | Gleiche Technik, neue Schritte |
| Zahlenformat, Übersetzung | num.gd (K, M, B …), i18n.gd mit i18n_en.json | Unverändert; wichtig für Level 1000 |

Nicht übernommen: Prestige (prestige.json, Aufbruch, Ahnensteine), Skills mit Prestige-Bezug, negative Ereignisse (Räuber, Dürre), Sechseck-Karte, Altar und Ahnenstätte/Weltenbaum (ersetzt durch Bergdorf mit Museum).

Hinweis: Ahnen Insel hat auch eine Steam-Anbindung (steam_bridge.gd). Für die PC-Version von Alpine Mining wäre das wiederverwendbar.


## Stand Meilenstein 1 (16.12.2026)

- Kette: Hauer -> Haufen der Ebene -> Loren -> Schachtfuss -> Aufzug -> Lager -> Trennanlage/Schmelzofen -> Händler -> Franken. Alles in Einheiten; der Engpass wird oben im Reiter Mine genannt und im Querschnitt orange markiert.
- 14 feste Ebenen (Erde bis Rohedelstein), danach regelbasiert (levels.json "generated").
- Kosten sanft polynomial: Ausbau = Basis x Stufe^1.7, Anheuern = Basis x Arbeiter^2.0; Ebenen-Stationen werden pro Ebene x2.3 teurer. Stufen bis 1000.
- Löhne laufen pro Sekunde, auch offline; ohne Geld arbeiten alle langsamer (mindestens 30 %), keine Schulden.
- Offline: höchstens 8 Stunden, 75 % Leistung.
- Übernommen aus Ahnen Insel: Speichern mit Backup, Tagesaufträge, Tagesbelohnung, Wochenaufgabe, Erfolge, Schübe (statt Segen), Skins (statt Themen), Echtgeld-Shop im Testmodus, Geschenkcodes (eigener Schlüssel, Werkzeug tests/code_tool), Einführung mit 14 Schritten und Teilen-Zusatzquest.
- Noch nicht drin (Meilenstein 2): Fundstücke, Ereignisse, Rezepte mit mehreren Zutaten, Bergdorf und Museum, Englisch, Grafik, Google-Play-Plugin.
- Tests: tests/smoke (Logik, Speichern, Codes, Menüs), tests/sim (Balancing-Bot über 2 Stunden).
