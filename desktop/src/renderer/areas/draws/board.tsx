import { type PointerEvent, useEffect, useRef, useState } from "react";
import { Mark, PageHandle, PageItem, PagePicture, PageSheet, PageStage, PageTabs, PageText, PageTextArea, PrintedPage, SymbolButton, TextButton } from "../../chrome";
import { BlockHead, BlockNote, Buttons, FieldRow, Slider } from "../../chrome";
import { RichRow, MenuChevron, showMenu } from "../../chrome";
import { fileBlob, keepFile, pickFiles, pictureOf } from "../../core/files";
import { initials } from "../../core/format";
import { notify } from "../../core/notices";
import { newId, patch } from "../../core/store";
import setup from "@resources/draws_setup.json";
import { useFileUrl } from "../stash/cards";
import { pdf } from "../../core/print";
import { pageSize, paperMenu, paperPoints } from "../../core/paper";
import { t, tn } from "../../core/texts";
import { type BoardItem, type BoardPage, type Moodboard, boardOf, drafts, editBoard, useBoard } from "./drafts";

const PAGE = { w: setup.board.width, h: setup.board.height };

const onPage = (change: (page: BoardPage) => BoardPage, tag?: string) =>
  editBoard((d) => ({ ...d, pages: d.pages.map((p, i) => (i === d.page ? change(p) : p)) }), tag);

const addItem = (item: Omit<BoardItem, "id">) => {
  const id = newId();
  onPage((page) => ({ ...page, items: [...page.items, { id, ...item }] }));
  drafts.set({ selected: id });
};

async function imageSize(blob: Blob) {
  const bitmap = await createImageBitmap(blob);
  const ratio = bitmap.height / bitmap.width;
  bitmap.close();
  return ratio;
}

async function addImages(files?: File[], at?: { x: number; y: number }) {
  const images = (await Promise.all((files ?? (await pickFiles("image/*,application/pdf"))).map(pictureOf))).filter((f): f is File => !!f);
  let offset = 0;
  for (const file of images) {
    const ratio = await imageSize(file);
    const w = PAGE.w * setup.board.pieceWidth;
    const stored = await keepFile(file);
    addItem({ file: stored.id, x: (at?.x ?? 40) + offset, y: (at?.y ?? 40) + offset, w, h: w * ratio });
    offset += 24;
  }
}

async function addFromTray(index: number, at?: { x: number; y: number }) {
  const w = PAGE.w * setup.board.pieceWidth;
  const d = boardOf();
  const piece = d.tray[index];
  if (!piece) return;
  const x = at?.x ?? 40;
  const y = at?.y ?? 40;
  const blob = piece.image ? await fileBlob(piece.image) : undefined;
  const h = blob ? w * (await imageSize(blob)) : 0;
  if (blob) addItem({ file: piece.image, x, y, w, h });
  addItem({
    text: (piece.lines ?? [piece.title, ...piece.values.slice(0, 2).map(([, value]) => value)]).join("\n"),
    x,
    y: y + h + 6,
    w,
    h: 40,
    size: 9,
  });
}

function Item({ item, scale, selected }: { item: BoardItem; scale: number; selected: boolean }) {
  const url = useFileUrl(item.file);
  const drag = useRef<{ x: number; y: number; item: BoardItem; resize: boolean } | null>(null);
  const [editing, setEditing] = useState(false);
  const down = (event: PointerEvent, resize: boolean) => {
    if (editing) return;
    event.stopPropagation();
    event.preventDefault();
    event.currentTarget.setPointerCapture(event.pointerId);
    drag.current = { x: event.clientX, y: event.clientY, item, resize };
    drafts.set({ selected: item.id });
  };
  const move = (event: PointerEvent) => {
    const start = drag.current;
    if (!start) return;
    const dx = (event.clientX - start.x) / scale;
    const dy = (event.clientY - start.y) / scale;
    const w = Math.max(30, start.item.w + dx);
    const next = start.resize
      ? { w, h: start.item.file ? (w * start.item.h) / start.item.w : Math.max(20, start.item.h + dy) }
      : { x: Math.round(start.item.x + dx), y: Math.round(start.item.y + dy) };
    onPage((page) => ({ ...page, items: patch(page.items, item.id, next) }), `move:${item.id}`);
  };
  return (
    <PageItem
      at={{ left: item.x * scale, top: item.y * scale, width: item.w * scale, height: item.h * scale }}
      selected={selected}
      picture={!!item.file}
      onPointerDown={(e) => down(e, false)}
      onPointerMove={move}
      onPointerUp={() => (drag.current = null)}
      onDoubleClick={() => !item.file && setEditing(true)}
    >
      {item.file ? (
        url && <PagePicture src={url} />
      ) : editing ? (
        <PageTextArea
          autoFocus
          defaultValue={item.text}
          aria-label={t("mail.compose.body")}
          fontSize={(item.size ?? 12) * scale}
          onKeyDown={(e) => {
            e.stopPropagation();
            if (e.key === "Escape") e.currentTarget.blur();
          }}
          onBlur={(e) => {
            setEditing(false);
            onPage((page) => ({ ...page, items: patch(page.items, item.id, { text: e.target.value }) }));
          }}
        />
      ) : (
        <PageText fontSize={(item.size ?? 12) * scale}>{item.text}</PageText>
      )}
      {selected && (
        <PageHandle
          onPointerDown={(e) => down(e, true)}
          onPointerMove={move}
          onPointerUp={() => (drag.current = null)}
        />
      )}
    </PageItem>
  );
}

export function BoardCanvas() {
  const board = useBoard();
  const { selected } = drafts.use();
  const box = useRef<HTMLDivElement>(null);
  const [scale, setScale] = useState(1);
  useEffect(() => {
    const observer = new ResizeObserver(([entry]) =>
      setScale(Math.max(0.1, Math.min(entry.contentRect.width / PAGE.w, entry.contentRect.height / PAGE.h) * 0.96)),
    );
    observer.observe(box.current!);
    return () => observer.disconnect();
  }, []);
  const page = board.pages[board.page] ?? board.pages[0];
  return (
    <PageStage ref={box} onPointerDown={() => drafts.set({ selected: null })}>
      <PageSheet
        width={PAGE.w * scale}
        height={PAGE.h * scale}
        onDragOver={(e) => e.preventDefault()}
        onDrop={(e) => {
          e.preventDefault();
          const rect = e.currentTarget.getBoundingClientRect();
          const at = { x: (e.clientX - rect.left) / scale, y: (e.clientY - rect.top) / scale };
          const tray = e.dataTransfer.getData("text/plain");
          if (tray.startsWith("tray:")) void addFromTray(Number(tray.slice(5)), at);
          else void addImages(Array.from(e.dataTransfer.files), at);
        }}
      >
        {!page.items.length && (
          <div className="placeholder">
            <p>{t("draws.bilderHierherZiehenOder")}</p>
          </div>
        )}
        {page.items.map((item) => (
          <Item key={item.id} item={item} scale={scale} selected={item.id === selected} />
        ))}
      </PageSheet>
    </PageStage>
  );
}

function removeBoardItem(id: string) {
  onPage((page) => ({ ...page, items: page.items.filter((i) => i.id !== id) }));
  drafts.set({ selected: null });
}

export function BoardLibrary() {
  const board = useBoard();
  const go = (page: number) => editBoard((d) => ({ ...d, page }), "page");
  return (
    <>
      <BlockHead>{t("draws.lane.board")}</BlockHead>
      <PageTabs count={board.pages.length} current={board.page} label={(n) => t("draws.board.page", n)} onPick={go}>
        <SymbolButton
          icon="plus"
          help={t("draws.neueSeite")}
          onClick={() =>
            editBoard((d) => ({ ...d, pages: [...d.pages, { id: newId(), items: [] }], page: d.pages.length }))
          }
        />
        {board.pages.length > 1 && (
          <SymbolButton
            icon="trash"
            help={t("draws.board.page.remove")}
            onClick={() =>
              editBoard((d) => ({
                ...d,
                pages: d.pages.filter((_, i) => i !== d.page),
                page: Math.max(0, d.page - 1),
              }))
            }
          />
        )}
      </PageTabs>
      <Buttons>
        <TextButton icon="attach" onClick={() => void addImages()}>
          {t("draws.board.picture")}
        </TextButton>
        <TextButton
          icon="symbol"
          onClick={() => addItem({ text: t("draws.uberschrift"), x: 40, y: 40, w: 300, h: 40, size: 24 })}
        >
          {t("mail.compose.body")}
        </TextButton>
      </Buttons>
      <BlockHead>{t("draws.board.collection")}</BlockHead>
      {!board.tray.length && (
        <BlockNote>{t("draws.imStashMarkierenUnd")}</BlockNote>
      )}
      {board.tray.map((piece, i) => (
        <RichRow
          key={`${piece.id}:${i}`}
          drag={`tray:${i}`}
          mark={<Mark letters={initials(piece.title)} />}
          title={piece.title}
          lines={[(piece.lines ?? piece.values.map(([, value]) => value)).join(" · ")]}
          actions={
            <SymbolButton
              icon="close"
              help={t("draws.ausDerMappe")}
              onClick={() => editBoard((d) => ({ ...d, tray: d.tray.filter((_, at) => at !== i) }))}
            />
          }
          onClick={() => void addFromTray(i)}
        />
      ))}
    </>
  );
}

/** Before the output: which pictures of the moodboard are gone from the app's file store. */
function BoardCheck({ board }: { board: Moodboard }) {
  const [missing, setMissing] = useState<string[]>([]);
  const files = board.pages.flatMap((page) => page.items.flatMap((item) => (item.file ? [item.file] : []))).join(",");
  useEffect(() => {
    let live = true;
    void Promise.all(files.split(",").filter(Boolean).map(async (id) => ((await fileBlob(id)) ? undefined : id))).then((gone) => live && setMissing(gone.filter((id): id is string => !!id)));
    return () => void (live = false);
  }, [files]);
  return (
    <>
      <BlockHead>{t("draws.board.check")}</BlockHead>
      {missing.length ? <BlockNote>{tn("draws.board.check.missing", missing.length)}</BlockNote> : <BlockNote>{t("draws.board.check.ok")}</BlockNote>}
    </>
  );
}

export function BoardInspector() {
  const board = useBoard();
  const { selected } = drafts.use();
  const item = board.pages[board.page]?.items.find((i) => i.id === selected);
  const order = (front: boolean) =>
    onPage((page) => {
      const rest = page.items.filter((i) => i.id !== selected);
      return { ...page, items: front ? [...rest, item!] : [item!, ...rest] };
    });
  if (!item)
    return (
      <>
        <BlockNote>{t("draws.einBildOderEinen")}</BlockNote>
        <BoardCheck board={board} />
      </>
    );
  return (
    <>
      <FieldRow label={t("draws.lage")}>
        <span className="value-text">
          {Math.round(item.x)} · {Math.round(item.y)}
        </span>
      </FieldRow>
      <FieldRow label={t("draws.view.size")}>
        <span className="value-text">
          {Math.round(item.w)} × {Math.round(item.h)}
        </span>
      </FieldRow>
      {item.text !== undefined && (
        <Slider
          label={t("draws.board.master.role")}
          min={6}
          max={48}
          value={item.size ?? 12}
          unit="pt"
          onChange={(size) => onPage((page) => ({ ...page, items: patch(page.items, item.id, { size }) }))}
        />
      )}
      <Buttons>
        <TextButton onClick={() => order(true)}>{t("draws.menu.front")}</TextButton>
        <TextButton onClick={() => order(false)}>{t("draws.nachHinten")}</TextButton>
        <TextButton icon="trash" signal onClick={() => removeBoardItem(item.id)}>
          {t("draws.menu.remove")}
        </TextButton>
      </Buttons>
    </>
  );
}

/** Every page of the moodboard on its own sheet, items where they sit; pictures come from the app's file store. */
function BoardPaper({ pages, urls, format }: { pages: BoardPage[]; urls: Map<string, string>; format?: string }) {
  const paper = paperPoints("landscape", format);
  return (
    <>
      {pages.map((page) => (
        <PrintedPage key={page.id} width={PAGE.w} height={PAGE.h} paper={paper}>
          {page.items.map((item) => {
            const at = { left: `${item.x}pt`, top: `${item.y}pt`, width: `${item.w}pt`, height: `${item.h}pt` };
            if (item.file) return urls.has(item.file) ? <img key={item.id} src={urls.get(item.file)} alt="" style={at} /> : <p key={item.id} style={at}>{t("draws.board.missingPicture")}</p>;
            return (
              <p key={item.id} style={{ ...at, fontSize: `${item.size ?? 12}pt` }}>
                {item.text}
              </p>
            );
          })}
        </PrintedPage>
      ))}
    </>
  );
}

async function exportBoard(format?: string) {
  const board = boardOf();
  const title = drafts.get().title;
  const urls = new Map<string, string>();
  let missing = 0;
  for (const item of board.pages.flatMap((page) => page.items))
    if (item.file && !urls.has(item.file)) {
      const blob = await fileBlob(item.file);
      if (blob) urls.set(item.file, URL.createObjectURL(blob));
      else missing++;
    }
  if (missing) notify(t("draws.board.missingCount", missing));
  const saved = await pdf(title, <BoardPaper pages={board.pages} urls={urls} format={format} />, pageSize("landscape", format));
  urls.forEach((url) => URL.revokeObjectURL(url));
  if (saved) notify(t("shell.file.saved", saved.split("/").pop() ?? saved));
}

export const BoardFoot = () => (
  <>
    <span className="spacer" />
    <TextButton accent icon="export" onClick={() => void exportBoard()} onContextMenu={(event) => showMenu(event, paperMenu((format) => void exportBoard(format)))}>
      {t("draws.compile.offer.pdf")}
    </TextButton>
    <MenuChevron help={t("chrome.paper")} entries={paperMenu((format) => void exportBoard(format))} />
  </>
);
