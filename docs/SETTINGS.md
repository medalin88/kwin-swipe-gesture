# Einstellungen (Spezifikation v1)

Stand: umgesetzt in v1.0.0. Alle Einstellungen stehen in `~/.config/kwinrc`, Gruppe `[Script-appkarussell]`.
Das Shell-Skript enthält dafür **ein einziges Register** (siehe `ARCHITECTURE.md`).
Aus diesem Register entstehen Prüfung, `--help`, `help KEY`, die TUI und die Standardwerte.
Eine neue Einstellung bekommt also genau einen Registereintrag und eine Stelle im QML,
die sie liest.

## Konventionen

- **Einheiten für Menschen:** Prozent `0–100`, Pixel, Millisekunden, jeweils ganze Zahlen.
  Bruchzahlen gibt es nur bei Faktoren wie `Sensitivity`. Die Umrechnung macht das QML.
  Beispiel: `GlowStrength=60` wird im QML zu `0.6`.
- **Typen:** `bool` (`true`/`false`), `int` (mit min/max), `real` (mit min/max),
  `enum` (feste Auswahl), `color` (`highlight` oder `#RRGGBB`).
- Ein ungültiger Wert wird vom Skript **abgelehnt** (Exit-Code 2). Das QML fällt zusätzlich
  auf den Standard zurück, falls jemand `kwinrc` von Hand ändert.
- `0` bedeutet bei `IconSize` „automatisch“.
- Schlüssel einer Geste haben die Form `<gesten-id>.<Schlüssel>`, z. B. `windows.Fingers`.

## Globale Einstellungen

### Sprache
| Schlüssel | Typ | Standard | Bereich | Bedeutung |
|---|---|---|---|---|
| `Language` | enum | `auto` | `auto`, `de`, `en` | Sprache von CLI und TUI. `auto` nimmt `LC_ALL` → `LC_MESSAGES` → `LANG`. Alles, was nicht `de` ist, wird Englisch. Fehlt ein deutscher Text, wird der englische gezeigt. |

### Darstellung
| Schlüssel | Typ | Standard | Bereich | Bedeutung |
|---|---|---|---|---|
| `IconSize` | int | `0` | `0–256` px | Grundgröße der Icons. `0` = 6,5 % der Bildschirmhöhe, begrenzt auf 56–88 px (Verhalten von v0.5). Werte unter 16 gelten als 16. |
| `FocusScale` | int | `145` | `100–250` % | Vergrößerung des ausgewählten Elements |
| `Spacing` | int | `150` | `100–300` % der Icongröße | Abstand der Elemente im Karussell |
| `VisibleItems` | int | `9` | `3–15` | Bis zu dieser Anzahl erscheint jedes Fenster genau einmal. Darüber läuft das Band endlos. |
| `GlowEnabled` | bool | `true` | | Glow hinter dem ausgewählten Element |
| `GlowStrength` | int | `100` | `0–100` % | Deckkraft des Glows. `100` entspricht v0.5, `0` = unsichtbar. |
| `GlowSize` | int | `195` | `100–300` % der Icongröße | Durchmesser des Glows |
| `GlowColor` | color | `highlight` | `highlight` oder `#RRGGBB` | `highlight` = Akzentfarbe des Plasma-Farbschemas |
| `BackgroundOpacity` | int | `90` | `0–100` % | Deckkraft des Hintergrunds |
| `CornerRadius` | int | `26` | `0–64` px | Eckenrundung des Hintergrunds |
| `ShowCaption` | bool | `true` | | Titel des ausgewählten Fensters bzw. Name der Aktivität anzeigen |
| `FadeDuration` | int | `140` | `0–1000` ms | Ein- und Ausblenden |
| `Placement` | enum | `center` | `center`, `top`, `bottom` | Lage auf dem Bildschirm |
| `Screen` | enum | `active` | `active`, `primary` | Bildschirm, auf dem das Overlay erscheint |

### Verhalten
| Schlüssel | Typ | Standard | Bereich | Bedeutung |
|---|---|---|---|---|
| `Detent` | int | `55` | `0–90` % | Stärke des Einrastens an jedem Element. `0` = gleichmäßige Bewegung. Über 90 würde die Bewegung stocken. |
| `EdgeScroll` | bool | `true` | | Am Ende der Wischstrecke automatisch weiterlaufen, solange die Finger liegen |
| `EdgeDelay` | int | `250` | `0–2000` ms | Wartezeit am Rand, bevor die Liste weiterläuft |
| `EdgeSpeedMin` | int | `25` | `5–200` (Zehntel Elemente/s) | Anfangstempo, `25` = 2,5 Elemente/s |
| `EdgeSpeedMax` | int | `50` | `5–200` (Zehntel Elemente/s) | Endtempo, mindestens `EdgeSpeedMin` |
| `EdgeRamp` | int | `1200` | `0–5000` ms | Zeit von Anfangs- bis Endtempo |
| `Timeout` | int | `15` | `5–120` s | Sicherheitsabbruch, wenn KWin kein Gestenende meldet. Die Zeit läuft nur, solange keine Ereignisse kommen. |
| `StartThreshold` | int | `6` | `1–50` px | Mindestweg, bevor das Overlay erscheint |

## Gesten

`Gestures` (Liste, kommagetrennt) bestimmt, welche Gesten es gibt. Standard:
`windows,activities`. Eine Geste wird geladen, wenn sie in der Liste steht **und**
`<id>.Enabled=true` ist.

| Schlüssel | Typ | Standard `windows` | Standard `activities` | Bereich | Bedeutung |
|---|---|---|---|---|---|
| `<id>.Enabled` | bool | `true` | `true` | | Geste aktiv |
| `<id>.Fingers` | int | `3` | `4` | `3–5` | Fingerzahl |
| `<id>.Axis` | enum | `horizontal` | `horizontal` | `horizontal`, `vertical` | Wischrichtung. Eine Geste belegt immer beide Richtungen der Achse. |
| `<id>.Device` | enum | `touchpad` | `touchpad` | `touchpad`, `touchscreen` | Eingabegerät |
| `<id>.Source` | enum | `windows` | `activities` | `windows`, `activities` (später `desktops`) | Was durchgeblättert wird |
| `<id>.View` | enum | `iconcarousel` | `iconcarousel` | siehe `REQUIREMENTS.md` Abschnitt Darstellungen | Darstellung |
| `<id>.Sensitivity` | real | `1.0` | `1.0` | `0.2–5.0` | Tempo-Faktor: `1.5` = schneller, `0.7` = langsamer |
| `<id>.AutoSensitivity` | bool | `true` | `true` | | Tempo passt sich der Anzahl an, sodass jedes Element innerhalb einer Wischstrecke erreichbar ist |
| `<id>.Invert` | bool | `false` | `false` | | Richtung umkehren |
| `<id>.Wrap` | bool | `true` | `true` | | Am Listenende wieder von vorn beginnen |
| `<id>.Scope` | enum | `desktop` | – | `desktop`, `all` | Nur bei `Source=windows`: Fenster der aktuellen Arbeitsfläche oder aller Flächen. Immer nur die aktuelle Aktivität. |

Für eine Kombination aus Fingerzahl, Achse und Gerät darf es nur **eine** aktive Geste
geben. Das Skript lehnt Dubletten ab. Zum Konflikt mit KWins eingebauten Gesten siehe
`ANALYSIS-v0.5.md` F1.

## Interne Schlüssel (nicht in der Hilfe)

| Schlüssel | Bedeutung |
|---|---|
| `BuildId` | Verzeichnis des aktuellen QML-Builds (siehe F2) |
| `ConfigVersion` | Schema-Version für spätere Migrationen, Start bei `1` |

## Übernahme aus v0.5

| v0.5 | v1 |
|---|---|
| `Sensitivity` | `windows.Sensitivity` |
| `AutoSensitivity` | `windows.AutoSensitivity` |
| `Invert` | `windows.Invert` |

Die Übernahme läuft einmal bei `install`/`update`, wenn `ConfigVersion` fehlt. Danach werden
die alten Schlüssel gelöscht. Ungültige alte Werte werden verworfen (Standard gilt).

## Hilfetext je Einstellung

Jeder Registereintrag hat einen Kurztext (eine Zeile, für Listen und die TUI-Fußzeile) und
einen Langtext (für `help KEY` und `?` in der TUI), beide auf Deutsch und Englisch. Der
Langtext nennt Wirkung, Einheit, Bereich, Standard und ein Beispiel. Beispiel:

```text
GlowStrength  (int, 0–100 %, Standard 100)
  Deckkraft des Leuchtens hinter dem ausgewählten Element.
  0 = kein Glow, 100 = wie in Version 0.5. Werte über 100 gibt es nicht;
  für einen größeren Glow GlowSize erhöhen.
  Beispiel: kwin-swipe-gesture.sh set GlowStrength 60
```
