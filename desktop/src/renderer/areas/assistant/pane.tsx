import { type KeyboardEvent, useEffect, useRef, useState } from "react";
import {
  AnswerFrame,
  AskField,
  CodeBlock,
  ConfirmCard,
  Enter,
  EvidenceFoot,
  FileBlock,
  ImageBlock,
  type Icon,
  IssueCard,
  Lane,
  MentionMenu,
  Notice,
  Prose,
  ThreadColumn,
  FloatingLane,
  Placeholder,
  PullCard,
  RichRow,
  SearchResults,
  SectionHead,
  showMenu,
  Mark,
  Chip,
  Suggestions,
  SymbolButton,
  TextButton,
  TextField,
  Thinking,
  ToolStep,
  UserLine,
  useFollow,
  type MenuEntry,
} from "../../chrome";
import type { Area, LaneControl, Pane } from "../../core/area";
import { useSignalReady } from "../../core/bridge";
import { exportFile, pickFiles, showFile } from "../../core/files";
import { fold, matches } from "../../core/format";
import { go } from "../../core/store";
import { t } from "../../core/texts";
import { answerFiles, cardsOf, evidence, type Block, type Conversation, type Turn } from "../../../shared/assistant_record";
import { fieldName } from "../settings/form";
import { settings } from "../settings/model";
import * as m from "./model";

const KIND_ICON: Record<string, Icon> = { project: "folder", dataset: "box", item: "box", work: "plan", issue: "link", mail: "envelope", file: "doc" };
/** A project field as the project form names it (the user's own words), by its id. */
const projectField = (id: string) => {
  const found = settings.get().form.sections.flatMap((section) => section.fields).find((field) => field.id === id);
  return found ? fieldName(found) : id;
};
const isDisk = (path: string) => !path.startsWith("data:") && !path.startsWith("blob:");

async function save(name: string, path: string, ask: boolean) {
  const blob = await fetch(m.urlOf(path)).then((response) => response.blob());
  await exportFile(name, blob, ask);
}

/** One block of an answer as its part. */
function BlockView({ block, turn, last, thread }: { block: Block; turn: Turn; last: boolean; thread: Conversation }) {
  const live = turn.status === "running";
  switch (block.type) {
    case "text":
      return block.text || live ? <Prose text={block.text} live={live && last} sources={block.sources} /> : null;
    case "thinking":
      return <Thinking text={block.text} live={block.live} />;
    case "step":
      return <ToolStep step={block} onSource={m.openSource} />;
    case "search":
      return <SearchResults query={block.query} hits={block.hits} />;
    case "image":
      return <ImageBlock src={m.urlOf(block.path)} name={block.name} caption={block.alt} />;
    case "file":
      return (
        <FileBlock
          name={block.name}
          bytes={block.size}
          onOpen={isDisk(block.path) ? () => void showFile("open", block.path) : undefined}
          onPreview={isDisk(block.path) ? () => void showFile("preview", block.path) : undefined}
          onSave={() => void save(block.name, block.path, false)}
        />
      );
    case "code":
      return <CodeBlock code={block.text} language={block.language} title={block.title} />;
    case "card":
      return <ConfirmCard fieldName={projectField} card={block} onDecide={(accept) => void m.decide(block.id, accept)} onUndo={() => void m.undo(block.id)} onOpen={(url) => window.open(url, "_blank")} />;
    case "issue":
      return <IssueCard {...block} />;
    case "pull":
      return <PullCard {...block} />;
    case "suggestions":
      return thread.turns.at(-1) === turn && turn.status !== "running" ? <Suggestions items={block.items} onPick={(text) => void m.ask(text)} /> : null;
    case "notice":
      return <Notice kind={block.kind} text={block.text} />;
  }
}

/** The question and its answer, block after block. */
function TurnView({ turn, thread }: { turn: Turn; thread: Conversation }) {
  return (
    <>
      <Enter>
        <UserLine
          attachments={
            !!turn.attachments.length || !!turn.mentions.length ? (
              <span className="chip-line">
                {turn.mentions.map((mention) => <Chip key={mention.kind + mention.key + (mention.sub ?? "")} icon={KIND_ICON[mention.kind]}>{mention.name}</Chip>)}
                {turn.attachments.map((file) => <Chip key={file.id} icon="doc">{file.name}</Chip>)}
              </span>
            ) : undefined
          }
        >
          {turn.text}
        </UserLine>
      </Enter>
      <AnswerFrame working={turn.status === "running"}>
        {turn.blocks.map((block, index) => (
          <Enter key={block.id}>
            <BlockView block={block} turn={turn} last={index === turn.blocks.length - 1} thread={thread} />
          </Enter>
        ))}
        {turn.status === "running" && !turn.blocks.length && (
          <Enter><ToolStep step={{ tool: "thinking", label: "", state: "running" }} /></Enter>
        )}
      </AnswerFrame>
    </>
  );
}

/** The question field with its mentions and files, shared by the area and the panel over the other areas. */
function Composing({ running }: { running: boolean }) {
  const { text, mentions, files } = m.composer.use();
  const field = useRef<HTMLTextAreaElement>(null);
  const [query, setQuery] = useState<string | undefined>();
  const [active, setActive] = useState(0);
  const found = query === undefined ? [] : m.candidates(query);
  useEffect(() => void (query !== undefined && m.loadIssues()), [query === undefined]);

  const change = (value: string) => {
    m.composer.set({ text: value });
    const caret = field.current?.selectionStart ?? value.length;
    const before = /(^|\s)@([^\s@]*)$/.exec(value.slice(0, caret));
    setQuery(before ? before[2] : undefined);
    setActive(0);
  };
  const pick = (index: number) => {
    const chosen = found[index];
    if (!chosen) return;
    const caret = field.current?.selectionStart ?? text.length;
    const before = text.slice(0, caret).replace(/@([^\s@]*)$/, `@${chosen.mention.name} `);
    m.composer.set({ text: before + text.slice(caret), mentions: [...mentions.filter((have) => have.kind + have.key + (have.sub ?? "") !== chosen.mention.kind + chosen.mention.key + (chosen.mention.sub ?? "")), chosen.mention] });
    setQuery(undefined);
    field.current?.focus();
  };
  const keys = (event: KeyboardEvent) => {
    if (query === undefined || !found.length) return false;
    if (event.key === "ArrowDown" || event.key === "ArrowUp") {
      event.preventDefault();
      setActive((now) => (now + (event.key === "ArrowDown" ? 1 : found.length - 1)) % found.length);
      return true;
    }
    if (event.key === "Enter" || event.key === "Tab") {
      event.preventDefault();
      pick(active);
      return true;
    }
    if (event.key === "Escape") {
      setQuery(undefined);
      return true;
    }
    return false;
  };
  return (
    <AskField
      value={text}
      onChange={change}
      onSend={() => void m.ask(text, mentions, files)}
      onStop={m.stopCurrent}
      running={running}
      placeholder={t("assistant.ask.placeholder")}
      chips={[
        ...mentions.map((mention) => ({ id: `m:${mention.kind}${mention.key}${mention.sub ?? ""}`, label: mention.name, icon: KIND_ICON[mention.kind] as Icon })),
        ...files.map((file, index) => ({ id: `f:${index}`, label: file.name, icon: "doc" as Icon })),
      ]}
      onRemoveChip={(id) => {
        if (id.startsWith("f:")) m.composer.set({ files: files.filter((_, index) => `f:${index}` !== id) });
        else m.composer.set({ mentions: mentions.filter((mention) => `m:${mention.kind}${mention.key}${mention.sub ?? ""}` !== id) });
      }}
      onAttach={(more) => m.composer.set({ files: [...files, ...more] })}
      onPickFiles={() => void pickFiles().then((more) => more.length && m.composer.set({ files: [...files, ...more] }))}
      onKey={keys}
      field={field}
      menu={query !== undefined && <MentionMenu items={found.map((entry) => ({ id: entry.id, icon: KIND_ICON[entry.kind] as Icon, label: entry.label, detail: entry.detail, kind: entry.kind }))} active={active} onPick={(item) => pick(found.findIndex((entry) => entry.id === item.id))} />}
    />
  );
}

/** What is shown while nothing is asked, and why an answer cannot come. */
function Start() {
  const { keys, modelError } = m.data.use();
  const blocked = keys?.claude === "none" || modelError === "no_key" || modelError === "auth";
  return (
    <Placeholder text={blocked ? t("assistant.area.nokey") : t("assistant.area.start")}>
      {blocked && <TextButton onClick={() => { settings.set({ group: "system", open: ["assistant"] }); go("settings"); }}>{t("assistant.area.nokey.open")}</TextButton>}
    </Placeholder>
  );
}

function modelMenu(event: React.MouseEvent) {
  const { models } = m.data.get();
  const chosen = settings.get().assistantModel;
  const entries: MenuEntry[] = models.map((model) => ({ label: model.name, checked: (chosen || "claude-opus-5-5") === model.id, run: () => settings.set({ assistantModel: model.id }) }));
  if (entries.length) showMenu(event, entries);
}

function Left({ control }: { control: LaneControl }) {
  const { list } = m.data.use();
  const { current } = m.view.use();
  const [needle, setNeedle] = useState<string | null>(null);
  const [renaming, setRenaming] = useState("");
  const shown = list.filter((entry) => needle === null || matches(needle, entry.title, entry.preview));
  const day = (time: number) => {
    const ago = Math.floor((Date.now() - time) / 86_400_000);
    return ago < 1 ? "today" : ago < 2 ? "yesterday" : "earlier";
  };
  const groups: [string, typeof shown][] = [
    ["pinned", shown.filter((entry) => entry.pinned)],
    ...(["today", "yesterday", "earlier"] as const).map((key): [string, typeof shown] => [key, shown.filter((entry) => !entry.pinned && day(entry.updated) === key)]),
  ];
  return (
    <Lane
      name={t("area.assistant.lane.leading")}
      onFold={control.fold}
      head={
        needle !== null ? (
          <input autoFocus className="search" value={needle} placeholder={t("assistant.area.search.placeholder")} aria-label={t("assistant.area.search")} onChange={(event) => setNeedle(event.target.value)} onKeyDown={(event) => event.key === "Escape" && setNeedle(null)} />
        ) : (
          <h2><span>{t("area.assistant.lane.leading")}</span></h2>
        )
      }
      tools={
        <>
          <SymbolButton icon={needle === null ? "search" : "close"} help={t("assistant.area.search")} onClick={() => setNeedle(needle === null ? "" : null)} />
          <SymbolButton icon="compose" help={t("assistant.area.new")} onClick={m.newConversation} />
        </>
      }
    >
      {!list.length && <Placeholder text={t("assistant.area.empty")} />}
      {!!list.length && !shown.length && <Placeholder text={t("assistant.area.noResults")} />}
      {groups.map(([key, entries]) =>
        entries.length ? (
          <div key={key}>
            <SectionHead>{t(`assistant.area.group.${key}`)}</SectionHead>
            {entries.map((entry) => (
              <RichRow
                key={entry.id}
                mark={<Mark icon={entry.pinned ? "pin" : "docText"} />}
                title={renaming === entry.id ? <TextField value={entry.title} label={t("assistant.area.rename.field")} onCommit={(value) => { setRenaming(""); if (value.trim()) m.rename(entry.id, value); }} /> : entry.title}
                meta={entry.running ? t("assistant.area.running") : undefined}
                lines={[entry.preview]}
                selected={entry.id === current}
                onClick={() => void m.openConversation(entry.id)}
                onMenu={(event) =>
                  showMenu(event, [
                    { label: entry.pinned ? t("assistant.area.unpin") : t("assistant.area.pin"), run: () => m.pin(entry.id, !entry.pinned) },
                    { label: t("assistant.area.rename"), run: () => setRenaming(entry.id) },
                    "separator",
                    { label: t("assistant.area.delete"), signal: true, run: () => void m.remove(entry.id) },
                  ])
                }
              />
            ))}
          </div>
        ) : null,
      )}
    </Lane>
  );
}

function Thread({ thread }: { thread: Conversation | undefined }) {
  const follow = useFollow(thread);
  if (!thread) return <Start />;
  return (
    <ThreadColumn follow={follow}>
      {thread.turns.map((turn) => <TurnView key={turn.id} turn={turn} thread={thread} />)}
      <EvidenceFoot evidence={evidence(thread.turns)} onSource={m.openSource} />
    </ThreadColumn>
  );
}

function Center({ control }: { control: LaneControl }) {
  const state = m.data.use();
  const { current } = m.view.use();
  const thread = state.threads[current];
  const active = m.running(thread);
  return (
    <Lane
      name={t("area.assistant")}
      title={thread?.title ?? t("assistant.area.new")}
      onFold={control.fold}
      tools={
        <>
          <SymbolButton icon="cpu" help={t("assistant.area.model")} onClick={modelMenu} />
          <SymbolButton icon={control.soloed ? "shrink" : "expand"} help={t("chrome.lane.solo")} onClick={control.solo} />
        </>
      }
      foot={<Composing running={active} />}
    >
      <Thread thread={thread} />
    </Lane>
  );
}

function Right({ control }: { control: LaneControl }) {
  const state = m.data.use();
  const thread = state.threads[m.view.use().current];
  const cards = thread ? cardsOf(thread.turns) : [];
  const files = thread ? answerFiles(thread.turns) : [];
  return (
    <Lane name={t("area.assistant.lane.trailing")} title={t("area.assistant.lane.trailing")} onFold={control.fold}>
      {!cards.length && !files.length && <Placeholder text={t("assistant.area.rightEmpty")} />}
      {!!cards.length && (
        <ThreadColumn side>
          <SectionHead note={cards.length}>{t("assistant.area.cards")}</SectionHead>
          {cards.map((card) => <ConfirmCard key={card.id} fieldName={projectField} card={card} onDecide={(accept) => void m.decide(card.id, accept)} onUndo={() => void m.undo(card.id)} onOpen={(url) => window.open(url, "_blank")} />)}
        </ThreadColumn>
      )}
      {!!files.length && (
        <ThreadColumn side>
          <SectionHead note={files.length}>{t("assistant.area.files")}</SectionHead>
          {files.map((file) =>
            file.type === "image" ? (
              <ImageBlock key={file.id} src={m.urlOf(file.path)} name={file.name} caption={file.alt} />
            ) : (
              <FileBlock key={file.id} name={file.name} bytes={file.size} onOpen={isDisk(file.path) ? () => void showFile("open", file.path) : undefined} onPreview={isDisk(file.path) ? () => void showFile("preview", file.path) : undefined} onSave={() => void save(file.name, file.path, false)} />
            ),
          )}
        </ThreadColumn>
      )}
    </Lane>
  );
}

function useAssistantPane(): Pane {
  const { loaded } = m.data.use();
  useSignalReady(loaded);
  return {
    names: { left: t("area.assistant.lane.leading"), center: t("area.assistant"), right: t("area.assistant.lane.trailing") },
    marks: { left: [], center: [], right: [] },
    render: (side, control) => (side === "left" ? <Left control={control} /> : side === "center" ? <Center control={control} /> : <Right control={control} />),
  };
}

/** The assistant over the left lane of any area: the conversation on screen and the question field, and a way into the area itself. */
export function ThreadOver({ close }: { close: () => void }) {
  const state = m.data.use();
  const thread = state.threads[m.view.use().current];
  return (
    <FloatingLane
      name={t("area.assistant")}
      title={thread?.title ?? t("assistant.area.new")}
      tools={
        <>
          <TextButton onClick={() => { close(); go("assistant"); }}>{t("assistant.panel.open")}</TextButton>
          <SymbolButton icon="close" help={t("chrome.close")} onClick={close} />
        </>
      }
      foot={<Composing running={m.running(thread)} />}
    >
      <Thread thread={thread} />
    </FloatingLane>
  );
}

export const assistantArea: Area = {
  id: "assistant",
  icon: "bolt",
  usePane: useAssistantPane,
  search: (needle) =>
    m.data.get().list.filter((entry) => fold(entry.title + " " + entry.preview).includes(fold(needle))).map((entry) => ({
      id: entry.id,
      title: entry.title,
      detail: entry.preview,
      open: () => void m.openConversation(entry.id),
    })),
};
