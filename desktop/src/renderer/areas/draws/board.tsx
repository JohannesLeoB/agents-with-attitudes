import { type PointerEvent, useEffect, useRef, useState } from "react";
import { cx, Mark, SymbolButton, TextButton } from "../../chrome";
import { BlockHead, BlockNote, Buttons, FieldRow, Segmented } from "../../chrome";
import { RichRow } from "../../chrome";
import { fileBlob, keepFile, pickFiles } from "../../core/files";
import { initials } from "../../core/format";
import { notify } from "../../core/notices";
import { newId, patch } from "../../core/store";
import setup from "@resources/draws_setup.json";
import { useFileUrl } from "../stash/cards";
import { pdf } from "../../core/print";
import { t } from "../../core/texts";
import { type BoardItem, type BoardPage, boardOf, drafts, editBoard, useBoard } from "./drafts";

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

export async function addImages(files?: File[], at?: { x: number; y: number }) {
  const images = (files ?? (await pickFiles("image/*"))).filter((f) => f.type.startsWith("image/"));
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
    text: [piece.title, ...piece.values.slice(0, 2).map(([, value]) => value)].join("\n"),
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
    <div
      className={cx("board-item", selected && "selected", !!item.file && "picture")}
      style={{ left: item.x * scale, top: item.y * scale, width: item.w * scale, height: item.h * scale }}
      onPointerDown={(e) => down(e, false)}
      onPointerMove={move}
      onPointerUp={() => (drag.current = null)}
      onDoubleClick={() => !item.file && setEditing(true)}
    >
      {item.file ? (
        url && <img src={url} alt="" draggable={false} />
      ) : editing ? (
        <textarea
          autoFocus
          defaultValue={item.text}
          aria-label={t("mail.compose.body")}
          style={{ fontSize: (item.size ?? 12) * scale }}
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
        <div className="board-text" style={{ fontSize: (item.size ?? 12) * scale }}>
          {item.text}
        </div>
      )}
      {selected && (
        <i
          className="corner"
          onPointerDown={(e) => down(e, true)}
          onPointerMove={move}
          onPointerUp={() => (drag.current = null)}
        />
      )}
    </div>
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
    <div ref={box} className="board-canvas" onPointerDown={() => drafts.set({ selected: null })}>
      <div
        className="board-page"
        style={{ width: PAGE.w * scale, height: PAGE.h * scale }}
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
      </div>
    </div>
  );
}

export function removeBoardItem(id: string) {
  onPage((page) => ({ ...page, items: page.items.filter((i) => i.id !== id) }));
  drafts.set({ selected: null });
}

export function BoardLibrary() {
  const board = useBoard();
  const go = (page: number) => editBoard((d) => ({ ...d, page }), "page");
  return (
    <>
      <BlockHead>{t("draws.lane.board")}</BlockHead>
      <div className="pages">
        {board.pages.map((page, i) => (
          <button
            key={page.id}
            className={cx(i === board.page && "on")}
            onClick={() => go(i)}
            aria-label={t("draws.board.page", i + 1)}
          >
            {i + 1}
          </button>
        ))}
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
      </div>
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
          lines={[piece.values.map(([, value]) => value).join(" · ")]}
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
      <BlockNote>{t("draws.einBildOderEinen")}</BlockNote>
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
        <FieldRow label={t("draws.board.master.role")}>
          <Segmented
            value={String(item.size ?? 12)}
            onChange={(v) => onPage((page) => ({ ...page, items: patch(page.items, item.id, { size: Number(v) }) }))}
            options={[
              ["9", t("draws.size.small")],
              ["12", t("draws.size.medium")],
              ["24", t("draws.size.large")],
            ]}
          />
        </FieldRow>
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
function BoardPaper({ pages, urls }: { pages: BoardPage[]; urls: Map<string, string> }) {
  return (
    <>
      {pages.map((page) => (
        <section key={page.id} className="board-paper" style={{ width: `${PAGE.w}pt`, height: `${PAGE.h}pt` }}>
          {page.items.map((item) => {
            const at = { left: `${item.x}pt`, top: `${item.y}pt`, width: `${item.w}pt`, height: `${item.h}pt` };
            if (item.file) return urls.has(item.file) ? <img key={item.id} src={urls.get(item.file)} alt="" style={at} /> : null;
            return (
              <p key={item.id} style={{ ...at, fontSize: `${item.size ?? 12}pt` }}>
                {item.text}
              </p>
            );
          })}
        </section>
      ))}
    </>
  );
}

async function exportBoard() {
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
  const saved = await pdf(title, <BoardPaper pages={board.pages} urls={urls} />, `${PAGE.w}pt ${PAGE.h}pt`);
  urls.forEach((url) => URL.revokeObjectURL(url));
  if (saved) notify(t("shell.file.saved", saved.split("/").pop() ?? saved));
}

export const BoardFoot = () => (
  <>
    <span className="spacer" />
    <TextButton accent icon="export" onClick={() => void exportBoard()}>
      {t("draws.compile.offer.pdf")}
    </TextButton>
  </>
);
