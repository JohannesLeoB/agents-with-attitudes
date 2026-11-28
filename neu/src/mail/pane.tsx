import { MouseEvent, useEffect, useRef, useState } from "react";
import { Glyph, Icon, Mark, Placeholder, SymbolButton, initials } from "../chrome/basics";
import { Lane } from "../chrome/lane";
import { CardStack, LaneRow, RichRow, StackCard, Tiles } from "../chrome/lists";
import { MenuEntry, showMenu } from "../chrome/menu";
import { t } from "../design/text";
import type { LaneControl, Pane } from "../shell/Frame";
import { notify, undoLast } from "../shell/store";
import { DraftBody, MessageBody } from "./cards";
import { listDate } from "./format";
import * as m from "./model";

type State = ReturnType<typeof m.mail.get>;
const FOLDERS: { id: string; name: string; icon: Icon; empty: string }[] = [
  { id: "INBOX", name: "Eingang", icon: "inbox", empty: "inbox" },
  { id: "Sent", name: "Gesendet", icon: "sent", empty: "sent" },
  { id: "Drafts", name: "Entwürfe", icon: "doc", empty: "drafts" },
  { id: "Archive", name: "Archiv", icon: "archive", empty: "archive" },
  { id: "Junk", name: "Spam", icon: "junk", empty: "spam" },
  { id: "Trash", name: "Papierkorb", icon: "trash", empty: "trash" },
  { id: "Rechnungen", name: "Rechnungen", icon: "tag", empty: "label" },
  { id: "Lieferanten", name: "Lieferanten", icon: "tag", empty: "label" },
];
const FILTERS: [m.Filter, string][] = [["all", "mail.filter.all"], ["unread", "mail.filter.unread"], ["flagged", "settings.card.flagged"], ["attachments", "mail.filter.attachments"]];

const filterName = (f: m.Filter, key: string) => f === "flagged" ? "Markiert" : t(key);
const pickFolder = (id: string) => m.mail.set({ folder: id });
const later = () => notify("Im neuen Bau noch nicht angeschlossen.");

function commands(message: m.Message): MenuEntry[] {
  return [
    { label: "Antworten", run: () => m.reply(message) },
    { label: t("mail.action.forward"), run: () => m.reply(message, true) },
    "separator",
    { label: message.unread ? t("mail.action.markRead") : t("mail.action.markUnread"), run: () => m.toggleUnread(message) },
    { label: message.flagged ? "Markierung entfernen" : "Markieren", run: () => m.toggleFlag(message) },
    "separator",
    { label: t("mail.action.archive"), run: () => m.move(message.id, "Archive") },
    ...(message.folder !== "INBOX" ? [{ label: "In den Eingang", run: () => m.move(message.id, "INBOX") }] : []),
    { label: "Spam", run: () => m.move(message.id, "Junk") },
    { label: "In den Papierkorb", signal: true, run: () => m.move(message.id, "Trash") },
  ];
}

function MessageList({ s }: { s: State }) {
  const drafts = s.folder === "Drafts";
  const list = m.visible(s);
  if (drafts) return s.drafts.length === 0 ? <Placeholder text={t("mail.empty.drafts")} /> : <>{s.drafts.map(d =>
    <RichRow key={d.id} mark={<Mark icon="compose" />} title={d.to || "Neue Nachricht"} lines={[d.subject || "Ohne Betreff"]}
             onClick={() => s.cards.includes(d.id) ? m.bring(d.id) : m.mail.set({ cards: [...s.cards, d.id] })} />)}</>;
  if (!list.length) return <Placeholder text={s.query || s.filter !== "all" ? "Keine Treffer." : t(`mail.empty.${FOLDERS.find(f => f.id === s.folder)!.empty}`)} />;
  if (s.tiles) return <Tiles entries={list.map(x => ({ id: x.id, mark: <Mark letters={initials(x.from)} />, title: x.from, meta: listDate(x.at), text: x.subject, current: x.id === s.selected, onClick: () => m.openMessage(x.id) }))} />;
  return <>{list.map(x =>
    <RichRow key={x.id} selected={x.id === s.selected} unread={x.unread}
             mark={<Mark letters={initials(x.from)} />}
             title={x.from}
             meta={<>{x.flagged && <Glyph icon="flag" small />}{listDate(x.at)}</>}
             lines={[<span className="subject">{x.subject}</span>, x.snippet,
               ...(x.attachments.length ? [<span className="chips">{x.attachments.map(a => <span key={a.name} className="chip"><Glyph icon="doc" small />{a.name}</span>)}</span>] : [])]}
             actions={<>
               <SymbolButton icon="archive" help={t("mail.action.archive")} onClick={() => m.move(x.id, "Archive")} />
               <SymbolButton icon="flag" help="Markieren" onClick={() => m.toggleFlag(x)} />
               <SymbolButton icon="trash" help="In den Papierkorb" signal onClick={() => m.move(x.id, "Trash")} />
             </>}
             onClick={() => m.openMessage(x.id)}
             onMenu={e => showMenu(e, commands(x))} />)}</>;
}

function Center({ s, control }: { s: State; control: LaneControl }) {
  const folder = FOLDERS.find(f => f.id === s.folder)!;
  const field = useRef<HTMLInputElement>(null);
  useEffect(() => { if (s.searching) field.current?.focus(); }, [s.searching]);
  const stop = () => m.mail.set({ searching: false, query: "" });
  return (
    <Lane name={folder.name} onFold={control.fold}
          head={s.searching
            ? <input ref={field} className="search" value={s.query} placeholder="Suchen" aria-label="Suchen"
                     onChange={e => m.mail.set({ query: e.target.value })} onKeyDown={e => e.key === "Escape" && stop()} />
            : <h2>{folder.name}{!!m.unread(s, s.folder) && <span className="counter">{m.unread(s, s.folder)}</span>}</h2>}
          tools={<>
            <SymbolButton icon={s.searching ? "close" : "search"} help={s.searching ? "Suche schließen" : "Suchen"} onClick={() => s.searching ? stop() : m.mail.set({ searching: true })} />
            <SymbolButton icon="filter" help={t("mail.filter")} filled={s.filter !== "all"}
                          onClick={e => showMenu(e as MouseEvent, FILTERS.map(([id, key]) => ({ label: filterName(id, key), checked: s.filter === id, run: () => m.mail.set({ filter: id }) })))} />
            <SymbolButton icon="grid" help="Kacheln" filled={s.tiles} onClick={() => m.mail.set({ tiles: !s.tiles })} />
            <SymbolButton icon={control.soloed ? "shrink" : "expand"} help="Nur diese Bahn" onClick={control.solo} />
          </>}>
      <MessageList s={s} />
    </Lane>
  );
}

function Right({ s, control }: { s: State; control: LaneControl }) {
  const [overview, setOverview] = useState(false);
  const front = s.cards[s.cards.length - 1];
  const message = s.messages.find(x => x.id === front);
  const draft = s.drafts.find(x => x.id === front);
  const cards: StackCard[] = s.cards.flatMap((id): StackCard[] => {
    const x = s.messages.find(y => y.id === id);
    const d = s.drafts.find(y => y.id === id);
    if (x) return [{ id, mark: <Mark letters={initials(x.from)} />, title: x.from, meta: id === front ? undefined : listDate(x.at),
      tools: <button className={s.pinned.includes(id) ? "card-close on" : "card-close"} title="Anheften" aria-label="Anheften" onClick={e => { e.stopPropagation(); m.togglePin(id); }}><Glyph icon="pin" /></button>,
      close: () => m.closeCard(id), bring: () => m.bring(id), body: <MessageBody message={x} /> }];
    if (d) return [{ id, mark: <Mark icon="compose" />, title: "Neue Nachricht", meta: d.subject, close: () => m.closeCard(id), bring: () => m.bring(id), body: <DraftBody key={id} draft={d} /> }];
    return [];
  });
  const format = (e: MouseEvent) => showMenu(e, ([["bold", "Fett"], ["italic", "Kursiv"], ["underline", "Unterstrichen"], ["insertUnorderedList", "Liste"], ["insertOrderedList", "Nummeriert"]] as const)
    .map(([command, label]) => ({ label, run: () => { document.querySelector<HTMLElement>(".card.front .editor")?.focus(); document.execCommand(command); } })));
  const attach = () => {
    const input = Object.assign(document.createElement("input"), { type: "file", multiple: true });
    input.onchange = () => draft && m.editDraft(draft.id, { attachments: [...draft.attachments, ...Array.from(input.files ?? [], f => ({ name: f.name, size: f.size }))] });
    input.click();
  };

  const head = draft ? <>
    <SymbolButton icon="export" help="Entwurf sichern" onClick={() => notify(t("mail.toast.draftSaved"))} />
    <SymbolButton icon="trash" help={t("mail.action.discardDraft")} signal onClick={() => m.discard(draft.id)} />
    <span className="spacer" />
  </> : message ? <>
    <SymbolButton icon="reply" help="Antworten" onClick={() => m.reply(message)} />
    <SymbolButton icon="forward" help={t("mail.action.forward")} onClick={() => m.reply(message, true)} />
    <i className="divider" />
    <SymbolButton icon="trash" help="In den Papierkorb" signal onClick={() => m.move(message.id, "Trash")} />
    <span className="spacer" />
    <SymbolButton icon="more" help="Mehr" onClick={e => showMenu(e as MouseEvent, commands(message))} />
    <i className="divider" />
  </> : null;

  const foot = draft ? <footer className="lane-foot">
    <SymbolButton icon="attach" help={t("mail.action.attachFile")} onClick={attach} />
    <SymbolButton icon="textSize" help="Format" onClick={e => format(e as MouseEvent)} />
    <span className="spacer" />
    <SymbolButton icon="more" help="Mehr" onClick={e => showMenu(e as MouseEvent, [{ label: t("mail.compose.copy"), checked: draft.cc !== undefined, run: () => m.editDraft(draft.id, draft.cc === undefined ? { cc: "", bcc: "" } : { cc: undefined, bcc: undefined }) }])} />
    <SymbolButton icon="send" help="Senden (⌘↩)" filled disabled={!draft.to.trim()} onClick={() => m.send(draft.id)} />
  </footer> : message ? <footer className="lane-foot">
    <SymbolButton icon="print" help="Drucken" onClick={() => window.print()} />
    <SymbolButton icon="export" help="Sichern" onClick={later} />
    <span className="spacer" />
    <SymbolButton icon="more" help="Mehr" onClick={e => showMenu(e as MouseEvent, commands(message))} />
  </footer> : undefined;

  return (
    <Lane name="Karten" head={<div className="card-tools">{head}</div>} onFold={control.fold} foot={cards.length && !overview ? foot : undefined}
          tools={<SymbolButton icon="grid" help="Übersicht der Karten" filled={overview} onClick={() => setOverview(!overview)} />}>
      {!cards.length ? <Placeholder text="Eine Nachricht wählen, dann öffnet sie sich hier." />
        : overview ? <Tiles entries={cards.map(c => ({ id: c.id, mark: c.mark, title: c.title, meta: c.meta, current: c.id === front, onClick: () => { c.bring(); setOverview(false); } }))} />
        : <CardStack cards={cards} />}
    </Lane>
  );
}

export function useMailPane(): Pane {
  const s = m.mail.use();
  useEffect(() => {
    const key = (e: KeyboardEvent) => {
      const state = m.mail.get();
      const front = state.cards[state.cards.length - 1];
      if (e.metaKey && e.key === "n") { e.preventDefault(); return m.compose(); }
      if (e.metaKey && e.key === "Enter" && state.drafts.some(d => d.id === front)) return m.send(front);
      const typing = (e.target as HTMLElement).closest("input, [contenteditable=true]");
      if (typing) return;
      if (e.metaKey && e.key === "z") { e.preventDefault(); return undoLast(); }
      const list = m.visible(state);
      const at = list.findIndex(x => x.id === state.selected);
      if (e.key === "ArrowDown" || e.key === "ArrowUp") {
        e.preventDefault();
        const next = list[at + (e.key === "ArrowDown" ? 1 : -1)];
        if (next) m.openMessage(next.id);
      }
      if (e.key === "Backspace" && at >= 0) m.move(state.selected, "Trash");
    };
    addEventListener("keydown", key);
    return () => removeEventListener("keydown", key);
  }, []);
  const folder = FOLDERS.find(f => f.id === s.folder)!;
  return {
    names: { left: t("area.mail.lane.leading"), center: folder.name, right: "Karten" },
    marks: {
      left: FOLDERS.map(f => ({ id: f.id, icon: f.icon, help: f.name, on: f.id === s.folder, run: () => pickFolder(f.id) })),
      center: [{ id: "compose", icon: "compose", help: t("mail.action.compose"), run: () => m.compose() }],
      right: [],
    },
    render: (side, control) => {
      if (side === "left") return (
        <Lane name={t("area.mail.lane.leading")} title={m.ACCOUNT.title} onFold={control.fold}
              foot={<button className="compose-row" onClick={() => m.compose()}><Mark icon="compose" /><b>{t("mail.action.compose")}</b><span>{m.ACCOUNT.title}</span></button>}>
          {FOLDERS.map(f => <LaneRow key={f.id} icon={f.icon} label={f.name} selected={f.id === s.folder}
                                     count={f.id === "Drafts" ? s.drafts.length : m.unread(s, f.id)} onClick={() => pickFolder(f.id)} />)}
        </Lane>
      );
      return side === "center" ? <Center s={s} control={control} /> : <Right s={s} control={control} />;
    },
  };
}
