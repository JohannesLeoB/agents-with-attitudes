import { registerTarget } from "../../core/checkout";
import { go } from "../../core/navigate";
import { compose, escapeHtml } from "./model";
import { t } from "../../core/texts";

registerTarget({
  id: "mail",
  label: t("mail.neueMailMitListe"),
  run: (pieces) => {
    const lines = pieces.map((p) => `<li>${escapeHtml(`${p.amount} ${p.unit} · ${p.title}`)}</li>`).join("");
    compose({ subject: t("mail.materialList"), html: `<p><br></p><ul>${lines}</ul>` });
    go("mail");
  },
});
