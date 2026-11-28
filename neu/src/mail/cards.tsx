import { useEffect, useRef, useState } from "react";
import { Glyph, SymbolButton } from "../chrome/basics";
import { showMenu } from "../chrome/menu";
import { t } from "../design/text";
import { settings } from "../settings/model";
import { longDate, size } from "./format";
import { ACCOUNT, Draft, Message, editDraft, mail } from "./model";

export function MessageBody({ message }: { message: Message }) {
  return (
    <div className="message">
      <div className="head-line"><span>{t("mail.compose.to")}</span><button className="to" onClick={e => showMenu(e, [{ label: message.to, run: () => navigator.clipboard.writeText(message.to) }])}>{message.to.replace(/\s*<.*>/, "")}<Glyph icon="chevron" small /></button></div>
      <h3>{message.subject}</h3>
      <div className="sender"><b>{message.from}</b><span>{longDate(message.at)}</span></div>
      <div className="body">{message.body}</div>
      {message.attachments.map(a =>
        <div key={a.name} className="attachment"><span className="file"><Glyph icon="doc" /></span><b title={a.name}>{a.name}</b><span>{size(a.size)}</span><button className="more" title="Mehr" aria-label="Mehr" onClick={e => showMenu(e, [{ label: "Name kopieren", run: () => navigator.clipboard.writeText(a.name) }])}><Glyph icon="chevron" small /></button></div>)}
    </div>
  );
}

const known = () => [...new Map(mail.get().messages.filter(x => x.folder !== "Sent").map(x => [x.address, x])).values()];

export function DraftBody({ draft }: { draft: Draft }) {
  const editor = useRef<HTMLDivElement>(null);
  const [over, setOver] = useState(false);
  const profile = settings.use().profile;
  useEffect(() => { if (editor.current) editor.current.innerHTML = draft.html; }, [draft.id]);
  const add = (files: FileList | null) => files && editDraft(draft.id, { attachments: [...draft.attachments, ...Array.from(files, f => ({ name: f.name, size: f.size }))] });
  return (
    <div className={over ? "draft over" : "draft"} onDragOver={e => { e.preventDefault(); setOver(true); }} onDragLeave={() => setOver(false)}
         onDrop={e => { e.preventDefault(); setOver(false); add(e.dataTransfer.files); }}>
      <label className="form-row"><span>{t("mail.compose.from")}</span>
        <button className="from" onClick={e => showMenu(e, [{ label: `${profile.name} · ${ACCOUNT.account}`, checked: true }])}>{profile.name}<Glyph icon="chevron" small /></button></label>
      <label className="form-row"><span>{t("mail.compose.to")}</span>
        <input type="email" value={draft.to} placeholder={t("mail.compose.to.placeholder")} onChange={e => editDraft(draft.id, { to: e.target.value })} />
        <SymbolButton icon="people" help={t("mail.compose.add")} onClick={e => showMenu(e, known().map(x => ({
          label: `${x.from} · ${x.address}`, run: () => editDraft(draft.id, { to: [draft.to, x.address].filter(Boolean).join(", ") }) })))} /></label>
      {(["cc", "bcc"] as const).map(k => draft[k] !== undefined && <label key={k} className="form-row"><span>{t(`mail.compose.${k}`)}</span>
        <input type="email" value={draft[k]} placeholder={t(`mail.compose.${k}.placeholder`)} onChange={e => editDraft(draft.id, { [k]: e.target.value })} /></label>)}
      <label className="form-row"><span>{t("mail.compose.subject")}</span>
        <input className="subject" value={draft.subject} onChange={e => editDraft(draft.id, { subject: e.target.value })} /></label>
      <div ref={editor} className="editor" role="textbox" aria-label={t("mail.compose.body")} contentEditable suppressContentEditableWarning spellCheck
           onInput={e => editDraft(draft.id, { html: e.currentTarget.innerHTML })}
           onPaste={e => { e.preventDefault(); document.execCommand("insertText", false, e.clipboardData.getData("text/plain")); }} />
      {draft.attachments.map((a, i) =>
        <div key={i} className="attachment"><span className="file"><Glyph icon="doc" /></span><b>{a.name}</b><span>{size(a.size)}</span>
          <SymbolButton icon="close" help="Entfernen" onClick={() => editDraft(draft.id, { attachments: draft.attachments.filter((_, n) => n !== i) })} /></div>)}
    </div>
  );
}
