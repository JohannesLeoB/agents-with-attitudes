import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STATE = os.path.join(ROOT, ".build", "kontext.json")
WAKE = 50
BAND = 10

PREPARE = """Kryo-Vorbereitung: Das Kontextfenster ist zu {percent} % voll. Bevor du antwortest:
1. Längere Gedankengänge des Bauherrn aus dem Gespräch verdichten und an ihren Platz bringen: Arbeitsweise nach AGENTS.md oder in den Skill awa-coder, Wörter ins GLOSSARY.md, was gelten soll in specs/, festgestellte Tatsachen nach .build/festgestellt.md, Offenes und was jetzt nicht gebaut wird als Bauauftrag (Ziel, Wo, Fertig wenn, Nicht), nie als Zeile unter „Offen“ in specs/, Themen, die außerhalb einer Sitzung weiterleben müssen, als Issue, Material für Design oder GitHub-Pflege an die zuständige Stelle. Dann hochladen.
2. Was verworfen, erledigt oder abgegeben ist, als vergessen behandeln.
3. Dem Bauherrn am Ende der Antwort eine einzige Zeile /compact mit Fokus anbieten: nur Lieferungen, die noch unterwegs sind, und was er erwartet, das noch keinen Platz hat."""

FOCUS = """Ergänzung zur Zusammenfassung: Was dauerhaft gilt, steht im Repo (AGENTS.md, Skill awa-coder, GLOSSARY.md, specs/, .build/festgestellt.md, Git-Verlauf) und wird danach neu gelesen; dafür genügt ein Verweis. Unbedingt erhalten: Lieferungen von Agenten oder Werkzeugen, die noch unterwegs sind, und was der Bauherr erwartet oder gefragt hat und noch nicht erledigt ist, samt dem, was zuletzt gebaut und von ihm noch nicht gesehen wurde."""


def read_state():
    try:
        with open(STATE, encoding="utf-8") as handle:
            return json.load(handle)
    except (OSError, ValueError):
        return {}


def write_state(state):
    os.makedirs(os.path.dirname(STATE), exist_ok=True)
    with open(STATE, "w", encoding="utf-8") as handle:
        json.dump(state, handle)


def status():
    try:
        data = json.load(sys.stdin)
    except ValueError:
        data = {}
    window = data.get("context_window") or {}
    percent = window.get("used_percentage")
    model = (data.get("model") or {}).get("display_name") or ""
    state = read_state()
    if isinstance(percent, (int, float)):
        if percent < state.get("percent", 0) - BAND:
            state["nudged"] = 0
        state["percent"] = round(percent)
        write_state(state)
        shown = "Kontext %d %%" % round(percent)
    else:
        shown = "Kontext –"
    print(" · ".join(part for part in (model, shown) if part))


def prompt():
    state = read_state()
    percent = state.get("percent", 0)
    band = percent // BAND * BAND
    if percent < WAKE or band <= state.get("nudged", 0):
        return
    state["nudged"] = band
    write_state(state)
    print(PREPARE.format(percent=percent))


def compact():
    state = read_state()
    state["nudged"] = 0
    state["percent"] = 0
    write_state(state)
    print(FOCUS)


USAGE = """usage: python3 -I utils/kontext.py --status | --prompt | --compact
Skript für die Kontextfüllung, liest das Ereignis als JSON von stdin.
  --status   Statuszeile: Modell und Füllstand; merkt den Stand in .build/kontext.json
  --prompt   gibt ab %d %% Füllung die Kryo-Vorbereitung als Text aus
  --compact  setzt den Stand zurück und gibt den Fokus für die Zusammenfassung aus
Ohne Argument geschieht nichts. Ausgang immer 0.""" % WAKE


def main(arguments):
    if "--help" in arguments or "-h" in arguments:
        print(USAGE)
        return 0
    if "--status" in arguments:
        status()
    elif "--prompt" in arguments:
        prompt()
    elif "--compact" in arguments:
        compact()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
