# SchurkenRota

Ein kleines World-of-Warcraft-Addon für **Schurken (Kampf-Skillung)** in **WoW Classic / WoW Forever**.
Es zeigt dir im Kampf an, welche Fähigkeit du als Nächstes drücken solltest, und wie viele
Combopunkte du hast.

```
  [ICON]  Finsterer Stoß
          ● ● ○ ▪ ▪
```

Das Addon **drückt nichts für dich**. Es zeigt nur an, was als Nächstes dran ist. Drücken musst
du die Tasten selbst, so wie es die Regeln von Blizzard verlangen.

## Was es anzeigt

| Anzeige | Bedeutung |
|---|---|
| **Großes Icon** | Die Fähigkeit, die du jetzt drücken solltest |
| **Icon grau** | Dir fehlt noch Energie, kurz warten |
| **Name rot** | Dein Ziel zaubert, jetzt **Tritt** |
| **Punkte gelb** | Gesammelte Combopunkte |
| **Punkte grün** | Genug Combopunkte, jetzt **Ausweiden** |
| **Punkte hellgrau** | Diese Punkte fehlen noch bis Ausweiden |
| **Punkte dunkelgrau** | Zusätzliche Punkte, die du auf deinem Level nicht brauchst |

## Die Rota

Von oben nach unten, die erste passende Regel gewinnt:

1. **Tritt**, wenn das Ziel zaubert und Tritt bereit ist
2. **Ausweiden**, wenn das Ziel fast tot ist (unter 20 % Leben, ab 2 Combopunkten, nicht bei Elite-Gegnern oder Bossen)
3. **Zerhäckseln**, wenn es fehlt oder in weniger als 2 Sekunden ausläuft
4. **Zerhäckseln** bei vollen Combopunkten, wenn es in weniger als 3 Sekunden ausläuft
5. **Ausweiden** bei genug Combopunkten
6. **Gegenstoß** nach einer Parade (Talent)
7. **Finsterer Stoß**, um Combopunkte aufzubauen

### Ans Level angepasst

Beim Leveln sterben Mobs schnell, deshalb wartet das Addon nicht immer auf 5 Combopunkte:

| Dein Level | Ausweiden ab |
|---|---|
| 1–19 | 3 Combopunkten |
| 20–39 | 4 Combopunkten |
| 40+ und bei Elite-Gegnern/Bossen | 5 Combopunkten |

Fähigkeiten, die du noch nicht gelernt hast, werden übersprungen. Die Energiekosten liest das
Addon direkt aus dem Spiel, Talente werden also automatisch berücksichtigt.

## Installation

1. Lade dieses Repository herunter (grüner Knopf **Code → Download ZIP**) und entpacke es.
2. Kopiere den Ordner **`SchurkenRota`** nach:
   - WoW Forever: `World of Warcraft/_forever_/Interface/AddOns/`
   - Classic Era: `World of Warcraft/_classic_era_/Interface/AddOns/`
3. Der Ordner muss genau `SchurkenRota` heißen und die Dateien `SchurkenRota.toc` und `SchurkenRota.lua` enthalten.
4. Starte WoW und prüfe in der Addon-Liste beim Charakter-Bildschirm, ob **SchurkenRota** angehakt ist.

## Befehle

| Befehl | Wirkung |
|---|---|
| `/rr unlock` | Fenster mit der linken Maustaste verschieben |
| `/rr lock` | Fenster festsetzen, es erscheint dann nur mit feindlichem Ziel |
| `/rr combo` | Kompakte Ansicht: Icon, Name und Combopunkte (Standard) |
| `/rr voll` | Zusätzlich Energie, Restzeit von Zerhäckseln und Abklingzeiten |
| `/rr test` | Zeigt im Chat, was das Addon gerade sieht (für die Fehlersuche) |
| `/rr reset` | Position zurücksetzen |

## Anpassen

Alle Zahlen stehen ganz oben in `SchurkenRota.lua` in der Tabelle `CFG`, zum Beispiel die
Level-Stufen (`finisherByLevel`) oder ab wann Zerhäckseln erneuert wird (`sndRefresh`).
Nach einer Änderung im Spiel `/reload` eingeben.

## Technische Hinweise

- **WoW Forever** basiert auf dem neuen WoW-Client. Der versteckt im Kampf manche Werte vor
  Addons, zum Beispiel das Leben des Ziels oder Abklingzeiten („geheime Werte“). Das Addon fängt
  das ab: Die Abklingzeit von Tritt zählt es selbst mit, und die Regel „Ziel fast tot“ entfällt
  dann im Kampf.
- Das Addon läuft auch auf dem **alten 1.12-Client** (Lua 5.0). Es erkennt den Client beim Start selbst.
- Unterstützt wird die Kampf-Skillung gegen ein einzelnes Ziel.

## Status

Ein Hobbyprojekt. Die Logik ist in einer Simulation getestet. Im Spiel läuft sie bisher auf WoW Forever.

## Lizenz

[MIT](LICENSE): Du darfst das Addon frei benutzen, verändern und weitergeben, solange der
Lizenzhinweis erhalten bleibt.
