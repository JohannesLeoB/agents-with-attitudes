# Agenten

Dieses Repo baut alfa_os. Was gilt, steht im [README.md](README.md) und den Dateien, auf die es zeigt: Wörter im [GLOSSARY.md](GLOSSARY.md), Grundsätze und Namen in [BAUWEISE.md](BAUWEISE.md), Vorhaben in [specs/](specs/).

- Der Bauherr nennt jeder Sitzung ihre Rolle: `awa_angel`, `awa_coder`, `awa_design` oder `awa_tutor`.
- Jede Sitzung lädt den Skill `awa-navi` und den Skill ihrer Rolle aus `.claude/skills`.
- Die Karte mit Rollen, Bereichen, jüngsten Änderungen und offenen Issues kommt beim Start vom Skript `utils/team.py`. Niemand schreibt sie von Hand.

## Zusammenspiel

Am Bau zwei Rollen. awa_angel plant mit dem Bauherrn und baut nicht. awa_coder baut und plant nicht. Sie reden nicht miteinander, sie legen sich Dinge an feste Stellen.

Keine Rolle arbeitet allein: Der Bauherr führt alle Sitzungen. Passt ein Wunsch technisch gerade nicht (falsche Reihenfolge, Doppelarbeit, zwei Änderungen stoßen zusammen), sagt die Rolle es ihm zuerst und nennt die Reihenfolge, die trägt.

| Richtung | Was | Wo | Form |
|---|---|---|---|
| awa_angel → awa_coder | freigegebener Bauauftrag | Issue, Label `bauauftrag` | Ziel, Wo, Fertig wenn, Nicht |
| awa_coder → awa_angel | Ergebnis | Pull Request | Was sich ändert, Geprüft, Nicht geprüft, Nicht |
| awa_coder → awa_angel | Auffälliges außerhalb des Auftrags | ein Kommentar am Bereichs-Issue | „Befund“, nur Feststellungen |
| Bauherr | Freigabe | Merge im Browser | |

Vier Akteure: `awa_angel`, `awa_coder`, `awa_design`, `awa_tutor`. Der Name ist zugleich Sitzungsname und Label.

- `awa_design` zeichnet, merkt an und schlägt neue Bauteile vor. `awa_tutor` erklärt dem Bauherrn und schreibt nichts ins Repo.
- Das Label mit dem Namen zeigt, bei wem ein Issue liegt. Ist er fertig, kommt es ab oder wandert zum Nächsten.
- Eine kleine Rückfrage in einem Issue ist ein Kästchen mit Namen, etwa `- [ ] awa_coder …`. Wer angesprochen ist, hakt ab.

- awa_coder liest drei Dinge: den Bauauftrag, das README mit seinen Zeigern, das Issue seines Bereichs.
- awa_coder baut nicht, was ihm auffällt. Er meldet es als Befund.
- awa_angel arbeitet Befunde in das Bereichs-Issue ein. Der Stand steht nur dort.
- Gestaltung: Angleichen und Wiederverwenden in Worten, mit Bildschirmfoto der Stelle. Neues als einzelnes Bauteil mit seinen Zuständen, zuerst in `Sources/Chrome` und `Resources/tokens.json` angemeldet, dann benutzt.
