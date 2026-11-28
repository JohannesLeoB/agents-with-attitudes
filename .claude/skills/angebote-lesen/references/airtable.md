# Airtable: was dort zu eingehenden Angeboten liegt

Nur lesen. Frühere Sitzungen haben hier Angebote erfasst und daraus abgeleitet. Rohtext und Kopfdaten sind Material, Ableitungen sind Entwürfe und kein Beleg.

## Analytics `appFCBekMWII3BSOI`
- Tabelle Dokumente `tblECIXECqOHudBMi`. Das Hash-Feld `fldBBLnSdXp83OYqU` enthält den vollen sha256 der Datei.
- Abgleich: `list_records_for_table` mit `filters` `{"operator": "or", "operands": [{"operator": "=", "operands": ["fldBBLnSdXp83OYqU", "<sha256>"]}, …]}`. Höchstens 50 Operanden je Abfrage, also die Hash-Liste in Fünfzigerblöcken abfragen.
- Stand 2026-11: Von 265 gezogenen Dokumenten (Seeds 11, 22, 33) gibt es 199 Treffer. Bei 102 davon fehlen Aussteller und Netto, der Kopf ist leer. Die Tabelle nimmt dem Leser also kaum Arbeit ab.

## Angebote IN `appI7Q1jTajUSK4K6`
| Tabelle | ID | Was drin ist |
|---|---|---|
| Angebote | `tbl3mAuEC7aofkVfg` | Kopf je Angebot; Abgleich über Projektordner und Dateiname, nicht über den Hash |
| Positionen | `tblZ2a7LEN0OVEkjT` | Positionen früher gelesener Angebote |
| Korpen | `tbl3eESCoQs2zXNsO` | Korpus-Einträge je Position |
| Raten | `tblAihzpAExb5hVHd` | abgeleitete Preise je Einheit (z. B. €/m² Stein, €/Stück) |
| Kalibrier-Set | `tblxSbjttqFGswRgK` | abgeleitet, Korpuszahlen teils geschätzt |

Raten und Kalibrier-Set sind Ableitungen. Nimm einen Wert daraus nur mit seinem Quelldokument und seinem n. Werte mit n = 1 zählen nicht als Rate.

## V4 `appkPzoEiI5eSMkNK`
- Dokumente `tblhB4DTXUI6GWCSo`, Hash-Feld `fldNGtJievcaueLmY`.

## Abfragen
- Bei Fehler 429 (Rate limit) kurz warten und denselben Aufruf wiederholen.
- Das Ergebnis je Dokument steht als Flag neben dem Pfad: `analytics`, `analytics_aussteller`, `analytics_netto`, `analytics_typ`, `v4`, `angebote_in`.
