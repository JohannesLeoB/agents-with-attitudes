import { useEffect, useRef, useState } from "react";
import { Glyph, SymbolButton } from "../../chrome";
import { showMenu } from "../../chrome";
import { openFile } from "../../core/bridge";
import { fileEntries, saveStored, type StoredFile } from "../../core/files";
import { fileSize, longDate } from "../../core/format";
import { t } from "../../core/texts";
import { projects } from "../projects/model";
import { settings } from "../settings/model";
import { account, attach, type Draft, editDraft, hasRole, mail, type Message } from "./model";

export const Attachment = ({ file, remove }: { file: StoredFile; remove?: () => void }) => (
  <div className="attachment" onContextMenu={(e) => showMenu(e, fileEntries(file.path, (ask) => void saveStored(file, ask)))}>
    <span className="file">
      <Glyph icon="doc" />
    </span>
    <b title={file.name} onClick={() => file.path && void openFile(file.path)}>{file.name}</b>
    <span>{fileSize(file.size)}</span>
    {remove ? (
      <SymbolButton icon="close" help={t("draws.menu.remove")} bare onClick={remove} />
    ) : (
      <SymbolButton icon="export" help={t("shell.file.saveDownloads")} bare onClick={() => void saveStored(file)} />
    )}
  </div>
);

export function MessageBody({ message }: { message: Message }) {
  const project = projects.use().list.find((p) => p.id === message.projectId);
  return (
    <div className="message">
      <div className="head-line">
        <span>{t("mail.compose.to")}</span>
        <button
          className="from"
          onClick={(event) =>
            showMenu(event, [
              { label: t("mail.action.copyAddress"), hint: message.to, run: () => navigator.clipboard.writeText(message.to) },
            ])
          }
        >
          {message.to.replace(/\s*<.*>/, "")}
          <Glyph icon="chevron" small />
        </button>
      </div>
      {project && (
        <div className="head-line">
          <span>{t("assistant.mention.project")}</span>
          <b>{project.name}</b>
        </div>
      )}
      <h3>{message.subject}</h3>
      <div className="sender">
        <b>{message.from}</b>
        <span>{longDate(message.at)}</span>
      </div>
      <div className="body">{message.body}</div>
      {message.attachments.map((file) => (
        <Attachment key={file.id} file={file} />
      ))}
    </div>
  );
}

const knownSenders = () => [
  ...new Map(
    mail
      .get()
      .messages.filter((m) => !hasRole(m, "sent"))
      .map((m) => [m.address, m.from]),
  ),
];

function Recipients({ draft, field }: { draft: Draft; field: "to" | "cc" | "bcc" }) {
  const value = draft[field] ?? "";
  return (
    <label className="form-row">
      <span>{t(`mail.compose.${field}`)}</span>
      <input
        type="text"
        inputMode="email"
        data-field={field}
        value={value}
        placeholder={t(`mail.compose.${field}.placeholder`)}
        onChange={(event) => editDraft(draft.id, { [field]: event.target.value })}
      />
      <SymbolButton
        icon="people"
        help={t("mail.compose.add")}
        bare
        onClick={(event) =>
          showMenu(
            event,
            knownSenders().map(([address, name]) => ({
              label: name,
              hint: address,
              run: () => editDraft(draft.id, { [field]: [value, address].filter(Boolean).join(", ") }),
            })),
          )
        }
      />
    </label>
  );
}

export function DraftBody({ draft }: { draft: Draft }) {
  const editor = useRef<HTMLDivElement>(null);
  const [over, setOver] = useState(false);
  const profile = settings.use().profile;
  useEffect(() => {
    if (editor.current) editor.current.innerHTML = draft.html;
  }, [draft.id]);
  return (
    <div
      className={over ? "draft over" : "draft"}
      onDragOver={(event) => {
        event.preventDefault();
        setOver(true);
      }}
      onDragLeave={() => setOver(false)}
      onDrop={(event) => {
        event.preventDefault();
        setOver(false);
        void attach(draft.id, Array.from(event.dataTransfer.files));
      }}
    >
      <div className="form-row">
        <span>{t("mail.compose.from")}</span>
        <button
          className="from"
          onClick={(event) => showMenu(event, [{ label: profile.name, hint: account().account, checked: true }])}
        >
          {profile.name}
          <Glyph icon="chevron" small />
        </button>
      </div>
      <Recipients draft={draft} field="to" />
      {draft.cc !== undefined && <Recipients draft={draft} field="cc" />}
      {draft.bcc !== undefined && <Recipients draft={draft} field="bcc" />}
      <label className="form-row">
        <span>{t("mail.compose.subject")}</span>
        <input
          className="subject"
          value={draft.subject}
          onChange={(event) => editDraft(draft.id, { subject: event.target.value })}
        />
      </label>
      <div
        ref={editor}
        className="editor"
        role="textbox"
        aria-label={t("mail.compose.body")}
        contentEditable
        suppressContentEditableWarning
        spellCheck
        onInput={(event) => editDraft(draft.id, { html: event.currentTarget.innerHTML })}
        onPaste={(event) => {
          event.preventDefault();
          document.execCommand("insertText", false, event.clipboardData.getData("text/plain"));
        }}
      />
      {draft.attachments.map((file) => (
        <Attachment
          key={file.id}
          file={file}
          remove={() => editDraft(draft.id, { attachments: draft.attachments.filter((a) => a.id !== file.id) })}
        />
      ))}
    </div>
  );
}
