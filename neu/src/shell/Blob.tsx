import { showMenu } from "../chrome/menu";
import { t } from "../design/text";

export type Area = "mail" | "settings";
const LATER = ["assistant", "projects", "draws", "stash"];

export function Blob({ area, go }: { area: Area; go: (a: Area) => void }) {
  return (
    <button className="blob" title="Bereiche" aria-label="Bereiche" onClick={e => showMenu(e, [
      { label: t("area.mail"), checked: area === "mail", run: () => go("mail") },
      "separator",
      ...LATER.map(id => ({ label: t(`area.${id}`), disabled: true })),
      "separator",
      { label: t("area.settings"), checked: area === "settings", run: () => go("settings") },
    ])}><span><i /><i /></span></button>
  );
}

export const Avatar = ({ code, onClick }: { code: string; onClick: () => void }) =>
  <button className="avatar" title={t("area.settings")} aria-label={t("area.settings")} onClick={onClick}><span>{code}</span></button>;
