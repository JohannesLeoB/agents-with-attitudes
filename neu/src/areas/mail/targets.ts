import { registerTarget } from "../../core/checkout";
import { go } from "../../core/navigate";
import { compose, escapeHtml } from "./model";

registerTarget({
  id: "mail",
  label: "Neue Mail mit Liste",
  run: (pieces) => {
    const lines = pieces.map((p) => `<li>${escapeHtml(`${p.amount} ${p.unit} · ${p.title}`)}</li>`).join("");
    compose({ subject: "Materialliste", html: `<p><br></p><ul>${lines}</ul>` });
    go("mail");
  },
});
