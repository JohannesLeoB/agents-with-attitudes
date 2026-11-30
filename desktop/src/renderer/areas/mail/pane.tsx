import { type MouseEvent, useEffect, useRef } from "react";
import { Chip, ChipRow, Glyph, Mark, Placeholder, SymbolButton } from "../../chrome";
import { FootAction, Lane, LoadMore, PrintedLetter, type StackCard, StackLane } from "../../chrome";
import { FacetList, RichEmphasis, RichRow, Tiles } from "../../chrome";
import { type MenuEntry, MenuChevron, showMenu } from "../../chrome";
import type { Area, LaneControl, Pane } from "../../core/area";
import { useSignalReady } from "../../core/bridge";
import { pickFiles } from "../../core/files";
import { initials, listDate, longDate, matchesItem } from "../../core/format";
import { pageSize, paperMenu } from "../../core/paper";
import { print } from "../../core/print";
import { place } from "../../core/store";
import { t } from "../../core/texts";
import { projects } from "../projects/model";
import { DraftBody, MessageBody } from "./cards";
import * as m from "./model";

const FILTERS: [m.Filter, string][] = [
  ["all", t("mail.filter.all")],
  ["unread", t("mail.filter.unread")],
  ["flagged", t("mail.role.starred")],
  ["attachments", t("mail.filter.attachments")],
];

const printMessage = (message: m.Message, format?: string) => {
  print(
    <PrintedLetter title={message.subject} line={t("mail.print.line", message.from, longDate(message.at), message.to)} body={message.body} />,
    pageSize("portrait", format),
  );
};

/** Leads (no number yet) first, then the highest folder number down. */
const newestFirst = <T extends { number: string }>(projects: T[]) =>
  [...projects].sort((a, b) => (a.number && b.number ? b.number.localeCompare(a.number, undefined, { numeric: true }) : a.number ? 1 : b.number ? -1 : 0));

function commands(message: m.Message): MenuEntry[] {
  const { list } = projects.get();
  return [
    { label: t("mail.action.reply"), run: () => void m.reply(message) },
    { label: t("mail.action.replyAll"), run: () => void m.reply(message, "all") },
    { label: t("mail.action.forward"), run: () => void m.reply(message, "forward") },
    "separator",
    {
      label: message.unread ? t("mail.action.markRead") : t("mail.action.markUnread"),
      run: () => void m.setRead(message, message.unread),
    },
    {
      label: message.flagged ? t("mail.action.unstar") : t("mail.action.star"),
      run: () => void m.setFlagged(message, !message.flagged),
    },
    { label: t("mail.drucken"), run: () => printMessage(message), more: paperMenu((format) => printMessage(message, format)) },
    "separator",
    ...newestFirst(list).map((project) => ({
      find: true,
      label: t("mail.zu", project.name),
      checked: message.projectId === project.id,
      run: () => m.fileTo(message, message.projectId === project.id ? undefined : project.id),
    })),
    ...(list.length ? ["separator" as const] : []),
    { label: t("mail.action.archive"), run: () => m.moveToRole(message, "archive") },
    ...(!m.hasRole(message, "inbox") ? [{ label: t("mail.inDenEingang"), run: () => m.moveToRole(message, "inbox") }] : []),
    { label: t("mail.role.spam"), run: () => m.moveToRole(message, "spam") },
    { label: t("mail.action.trash"), signal: true, run: () => m.moveToRole(message, "trash") },
  ];
}

/** The drafts written here, listed in the drafts folder above the mail the Swift app has there. */
function DraftRows({ state }: { state: m.MailState }) {
  return (
    <>
      {state.drafts.map((draft) => (
        <RichRow
          key={draft.id}
          mark={<Mark icon="compose" />}
          title={draft.to || t("mail.row.newMessage")}
          lines={[draft.subject || t("mail.draft.noSubject"), m.plainText(draft.html).slice(0, 120)]}
          onClick={() =>
            state.cards.includes(draft.id) ? m.bring(draft.id) : m.mail.set({ cards: [...state.cards, draft.id] })
          }
        />
      ))}
    </>
  );
}

function MessageList({ state, needle }: { state: m.MailState; needle: string }) {
  const folder = m.currentFolder(state);
  const drafts = folder.role === "drafts" && state.drafts.length > 0;
  const list = m.visible(state, needle);
  if (!list.length && !drafts)
    return <Placeholder text={needle || state.filter !== "all" ? t("mail.empty.noMatches") : t(`mail.empty.${folder.empty}`)} />;
  return (
    <>
      {drafts && <DraftRows state={state} />}
      <Messages state={state} list={list} />
      {state.more && (
        <LoadMore label={t("mail.app.older")} onClick={() => void m.loadMore()} />
      )}
    </>
  );
}

function Messages({ state, list }: { state: m.MailState; list: m.Message[] }) {
  if (state.tiles)
    return (
      <Tiles
        entries={list.map((x) => ({
          id: x.id,
          mark: <Mark letters={initials(x.from)} />,
          title: x.from,
          meta: listDate(x.at, m.NOW),
          text: x.subject,
          current: x.id === state.selected,
          onClick: () => m.openMessage(x.id),
          onMenu: (event) => showMenu(event, commands(x)),
        }))}
      />
    );
  return (
    <>
      {list.map((x) => (
        <RichRow
          key={x.id}
          drag={x.id}
          selected={x.id === state.selected}
          mark={<Mark letters={initials(x.from)} />}
          title={x.from}
          meta={
            <>
              {x.flagged && <Glyph icon="flag" small />}
              {listDate(x.at, m.NOW)}
            </>
          }
          lines={[
            <RichEmphasis strong={x.unread}>{x.subject}</RichEmphasis>,
            x.snippet,
            x.attachments.length > 0 && (
              <ChipRow>
                {x.attachments.map((a) => (
                  <Chip key={a.id} icon="doc">
                    {a.name}
                  </Chip>
                ))}
              </ChipRow>
            ),
          ].filter((line) => line !== false)}
          actions={
            <>
              <SymbolButton icon="archive" help={t("mail.action.archive")} onClick={() => m.moveToRole(x, "archive")} />
              <SymbolButton icon="flag" help={t("mail.action.star")} onClick={() => void m.setFlagged(x, !x.flagged)} />
              <SymbolButton icon="trash" help={t("mail.action.trash")} signal onClick={() => m.moveToRole(x, "trash")} />
            </>
          }
          onClick={() => m.openMessage(x.id)}
          onMenu={(event) => showMenu(event, commands(x))}
        />
      ))}
    </>
  );
}

function Center({ control }: { control: LaneControl }) {
  const state = m.mail.use();
  const { open, needle } = m.search.use();
  const folder = m.currentFolder(state);
  const field = useRef<HTMLInputElement>(null);
  useEffect(() => {
    if (open) field.current?.focus();
  }, [open]);
  const stop = () => m.search.set({ open: false, needle: "" });
  const unread = folder.unseen;
  return (
    <Lane
      name={folder.name}
      onFold={control.fold}
      head={
        open ? (
          <input
            ref={field}
            className="search"
            value={needle}
            placeholder={t("projects.search")}
            aria-label={t("projects.search")}
            onChange={(event) => m.search.set({ needle: event.target.value })}
            onKeyDown={(event) => event.key === "Escape" && stop()}
          />
        ) : (
          <h2>
            <span>{folder.name}</span>
            {unread > 0 && <span className="counter">{unread}</span>}
          </h2>
        )
      }
      tools={
        <>
          <SymbolButton
            icon={open ? "close" : "search"}
            help={open ? t("chrome.search.close") : t("mail.action.search")}
            onClick={() => (open ? stop() : m.search.set({ open: true }))}
          />
          <SymbolButton
            icon="filter"
            help={t("mail.filter")}
            on={state.filter !== "all"}
            onClick={(event) =>
              showMenu(
                event,
                FILTERS.map(([id, label]) => ({
                  label,
                  checked: state.filter === id,
                  run: () => m.mail.set({ filter: id }),
                })),
              )
            }
          />
          <SymbolButton
            icon="grid"
            help={t("projects.layout.tiles")}
            on={state.tiles}
            onClick={() => m.mail.set({ tiles: !state.tiles })}
          />
          <SymbolButton icon={control.soloed ? "shrink" : "expand"} help={t("chrome.lane.solo")} onClick={control.solo} />
        </>
      }
    >
      <MessageList state={state} needle={needle} />
    </Lane>
  );
}

const format = (event: MouseEvent) =>
  showMenu(
    event,
    (
      [
        ["bold", t("mail.format.bold")],
        ["italic", t("mail.format.italic")],
        ["underline", t("mail.format.underline")],
        ["insertUnorderedList", t("mail.format.plainList")],
        ["insertOrderedList", t("mail.format.orderedList")],
      ] as const
    ).map(([command, label]) => ({
      label,
      run: () => {
        document.querySelector<HTMLElement>(".stack-body .editor")?.focus();
        document.execCommand(command);
      },
    })),
  );

function card(state: m.MailState, id: string): StackCard[] {
  const message = state.messages.find((x) => x.id === id);
  if (message) {
    const pinned = state.pinned.includes(id);
    return [
      {
        id,
        mark: <Mark letters={initials(message.from)} />,
        title: message.from,
        meta: listDate(message.at, m.NOW),
        menu: [{ label: t("assistant.area.pin"), checked: pinned, run: () => m.togglePin(id) }, "separator", ...commands(message)],
        body: <MessageBody message={message} />,
        foot: (
          <>
            <SymbolButton icon="reply" help={t("mail.action.reply")} onClick={() => void m.reply(message)} />
            <SymbolButton icon="replyAll" help={t("mail.action.replyAll")} onClick={() => void m.reply(message, "all")} />
            <SymbolButton icon="forward" help={t("mail.action.forward")} onClick={() => void m.reply(message, "forward")} />
            <SymbolButton icon="pin" help={t("assistant.area.pin")} on={pinned} onClick={() => m.togglePin(id)} />
            <span className="spacer" />
            <SymbolButton
              icon="print"
              help={t("mail.action.print")}
              onClick={() => printMessage(message)}
              onContextMenu={(event) => showMenu(event, paperMenu((format) => printMessage(message, format)))}
            />
            <MenuChevron help={t("chrome.paper")} entries={paperMenu((format) => printMessage(message, format))} />
            <SymbolButton icon="trash" help={t("mail.action.trash")} signal onClick={() => m.moveToRole(message, "trash")} />
          </>
        ),
      },
    ];
  }
  const draft = state.drafts.find((x) => x.id === id);
  if (!draft) return [];
  const copies = draft.cc !== undefined;
  return [
    {
      id,
      mark: <Mark icon="compose" />,
      title: t("mail.row.newMessage"),
      meta: draft.subject || undefined,
      menu: [
        {
          label: t("mail.compose.copy"),
          checked: copies,
          run: () => m.editDraft(id, copies ? { cc: undefined, bcc: undefined } : { cc: "", bcc: "" }),
        },
        { label: t("mail.action.discardDraft"), signal: true, run: () => m.discard(id) },
      ],
      body: <DraftBody draft={draft} />,
      foot: (
        <>
          <SymbolButton
            icon="attach"
            help={t("mail.action.attachFile")}
            onClick={() => void pickFiles().then((files) => m.attach(id, files))}
          />
          <SymbolButton icon="textSize" help={t("mail.action.format")} onClick={format} />
          <SymbolButton icon="trash" help={t("mail.action.discardDraft")} signal onClick={() => m.discard(id)} />
          <span className="spacer" />
          <SymbolButton
            icon="send"
            help={t("mail.senden")}
            on={m.hasRecipient(draft)}
            disabled={!m.hasRecipient(draft)}
            onClick={() => void m.send(id)}
          />
        </>
      ),
    },
  ];
}

function Right({ control }: { control: LaneControl }) {
  const state = m.mail.use();
  projects.use();
  return (
    <StackLane
      name={t("area.mail.lane.trailing")}
      cards={state.cards.flatMap((id) => card(state, id))}
      empty={t("mail.eineNachrichtWahlenDann")}
      bring={m.bring}
      close={m.closeCard}
      onFold={control.fold}
    />
  );
}

function keys(event: KeyboardEvent) {
  if (place.get().area !== "mail") return;
  const state = m.mail.get();
  const front = state.cards[state.cards.length - 1];
  if (event.metaKey && event.key === "n") {
    event.preventDefault();
    return void m.compose();
  }
  if (event.metaKey && event.key === "Enter" && state.drafts.some((d) => d.id === front)) return void m.send(front);
  if ((event.target as HTMLElement).closest("input, textarea, [contenteditable=true]")) return;
  const list = m.visible(state, m.search.get().needle);
  const at = list.findIndex((x) => x.id === state.selected);
  if (event.key === "ArrowDown" || event.key === "ArrowUp") {
    event.preventDefault();
    const next = list[at + (event.key === "ArrowDown" ? 1 : -1)];
    if (next) m.openMessage(next.id);
  }
  if (event.key === "Backspace" && at >= 0) m.moveToRole(list[at], "trash");
}

function useMailPane(): Pane {
  useSignalReady();
  const state = m.mail.use();
  useEffect(() => {
    addEventListener("keydown", keys);
    return () => removeEventListener("keydown", keys);
  }, []);
  const folder = m.currentFolder(state);
  const marks = m.folderViews(state.inlet).map((f) => ({
    id: f.id,
    icon: f.icon,
    help: f.name,
    on: f.id === state.folder,
    run: () => m.openFolder(f.inlet, f.id),
  }));
  const account = m.account();
  const several = state.accounts.length > 1;
  return {
    names: { left: t("area.mail.lane.leading"), center: folder.name, right: t("area.mail.lane.trailing") },
    marks: {
      left: marks,
      center: [{ id: "compose", icon: "compose", help: t("mail.action.compose"), run: () => void m.compose() }],
      right: [],
    },
    render: (side, control) => {
      if (side === "center") return <Center control={control} />;
      if (side === "right") return <Right control={control} />;
      return (
        <Lane
          name={t("mail.lane.title")}
          title={several ? t("mail.lane.title") : account.title}
          onFold={control.fold}
          foot={
            <FootAction icon="compose" label={t("mail.action.compose")} note={account.title} onClick={() => m.compose()} />
          }
        >
          <FacetList
            groups={state.accounts.map((a) => ({
              id: a.id,
              heading: several ? a.title : undefined,
              facets: m.folderViews(a.id).map((f) => ({
                id: f.id,
                icon: f.icon,
                label: f.name,
                selected: a.id === state.inlet && f.id === state.folder,
                count: f.role === "drafts" ? state.drafts.length + f.unseen : f.unseen,
                onDrop: m.movable(a.id).some((target) => target.id === f.id) ? (event) => void m.moveTo(event.dataTransfer.getData("text/plain"), f.id) : undefined,
              })),
            }))}
            onPick={(folder, inlet) => m.openFolder(inlet, folder)}
          />
        </Lane>
      );
    },
  };
}

export const mailArea: Area = {
  id: "mail",
  icon: "envelope",
  usePane: useMailPane,
  search: (needle) =>
    m.mail
      .get()
      .messages.filter((x) => matchesItem(needle, x, x.from, x.subject, x.body))
      .map((x) => ({
        id: x.id,
        title: x.subject,
        detail: `${x.from} · ${listDate(x.at, m.NOW)}`,
        open: () => m.showMessage(x.id),
      })),
  today: () =>
    m.mail
      .get()
      .messages.filter((x) => m.hasRole(x, "inbox") && x.unread)
      .map((x) => ({
        id: x.id,
        title: x.subject,
        detail: x.from,
        meta: listDate(x.at, m.NOW),
        open: () => m.showMessage(x.id),
      })),
};
