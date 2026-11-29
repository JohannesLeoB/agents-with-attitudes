import { useEffect, useRef } from "react";
import { Composer, FileCard, Letter, LetterBody, LetterInput, LetterLine, LetterPick, LetterSender, LetterTitle, RichText, showMenu, SymbolButton } from "../../chrome";
import { fileEntries, saveStored, type StoredFile, showFile } from "../../core/files";
import { fileSize, longDate } from "../../core/format";
import { exportFile } from "../../core/files";
import { t } from "../../core/texts";
import { projects } from "../projects/model";
import { settings } from "../settings/model";
import { MailFrame } from "./frame";
import { attach, type Draft, editDraft, hasRole, mail, type Message, senderName } from "./model";

/** An inline image the HTML does not show carries its bytes as a data URL instead of a file on disk. */
type Carried = StoredFile & { dataUrl?: string };

const saveCarried = async (file: Carried, ask: boolean) =>
  file.dataUrl ? exportFile(file.name, await fetch(file.dataUrl).then((r) => r.blob()), ask) : saveStored(file, ask);

export const Attachment = ({ file, remove }: { file: Carried; remove?: () => void }) => (
  <FileCard
    name={file.name}
    size={fileSize(file.size)}
    onOpen={() => file.path && void showFile("open", file.path)}
    onMenu={(e) => showMenu(e, fileEntries(file.path, (ask) => void saveCarried(file, ask)))}
    action={
      remove ? (
        <SymbolButton icon="close" help={t("draws.menu.remove")} bare onClick={remove} />
      ) : (
        <SymbolButton icon="export" help={t("shell.file.saveDownloads")} bare onClick={() => void saveCarried(file, false)} />
      )
    }
  />
);

export function MessageBody({ message }: { message: Message }) {
  const project = projects.use().list.find((p) => p.id === message.projectId);
  const remote = settings.use().images;
  return (
    <Letter>
      <LetterLine label={t("mail.compose.to")}>
        <LetterPick
          onClick={(event) =>
            showMenu(event, [
              { label: t("mail.action.copyAddress"), hint: message.to, run: () => navigator.clipboard.writeText(message.to) },
            ])
          }
        >
          {message.to.replace(/\s*<.*>/, "")}
        </LetterPick>
      </LetterLine>
      {project && (
        <LetterLine label={t("assistant.mention.project")}>
          <b>{project.name}</b>
        </LetterLine>
      )}
      <LetterTitle>{message.subject}</LetterTitle>
      <LetterSender name={message.from} date={longDate(message.at)} />
      {message.html ? <MailFrame message={message} remote={remote} /> : <LetterBody>{message.body}</LetterBody>}
      {message.attachments.map((file) => (
        <Attachment key={file.id} file={file} />
      ))}
    </Letter>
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
    <LetterLine label={t(`mail.compose.${field}`)} kind="type">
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
    </LetterLine>
  );
}

export function DraftBody({ draft }: { draft: Draft }) {
  const editor = useRef<HTMLDivElement>(null);
  const { accounts } = mail.use();
  const current = accounts.find((a) => a.id === draft.inlet) ?? accounts[0];
  useEffect(() => {
    if (editor.current) editor.current.innerHTML = draft.html;
  }, [draft.id]);
  return (
    <Composer onFiles={(files) => void attach(draft.id, files)}>
      <LetterLine label={t("mail.compose.from")} kind="pick">
        <LetterPick
          onClick={(event) =>
            showMenu(
              event,
              accounts.map((a) => ({
                label: senderName(a.id),
                hint: a.account,
                checked: a.id === current?.id,
                run: () => editDraft(draft.id, { inlet: a.id }),
              })),
            )
          }
        >
          {senderName(current?.id ?? "")}
        </LetterPick>
      </LetterLine>
      <Recipients draft={draft} field="to" />
      {draft.cc !== undefined && <Recipients draft={draft} field="cc" />}
      {draft.bcc !== undefined && <Recipients draft={draft} field="bcc" />}
      <LetterLine label={t("mail.compose.subject")} kind="type">
        <LetterInput strong value={draft.subject} onChange={(event) => editDraft(draft.id, { subject: event.target.value })} />
      </LetterLine>
      <RichText
        ref={editor}
        aria-label={t("mail.compose.body")}
        onInput={(event) => editDraft(draft.id, { html: event.currentTarget.innerHTML })}
        onPaste={(event) => {
          event.preventDefault();
          // Pasted images and files become attachments; pasted text stays text.
          const files = Array.from(event.clipboardData.files);
          if (files.length) return void attach(draft.id, files);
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
    </Composer>
  );
}
