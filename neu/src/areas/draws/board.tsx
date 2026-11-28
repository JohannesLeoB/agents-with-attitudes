import { jsPDF } from "jspdf";
import { type PointerEvent, useEffect, useRef, useState } from "react";
import { cx, Mark, SymbolButton, TextButton } from "../../chrome/basics";
import { BlockHead, BlockNote, Buttons, FieldRow, Segmented } from "../../chrome/fields";
import { RichRow } from "../../chrome/lists";
import { exportFile, fileBlob, keepFile, pickFiles } from "../../core/files";
import { initials } from "../../core/format";
import { notify } from "../../core/notices";
import { newId, patch } from "../../core/store";
import setup from "../../packs/draws_setup.json";
import { useFileUrl } from "../stash/cards";
import { type BoardItem, type BoardPage, dataOf, draws, edit, type Moodboard, type Work } from "./model";

const PAGE = { w: setup.board.width, h: setup.board.height };

const onPage = (change: (page: BoardPage) => BoardPage, tag?: string) =>
  edit<Moodboard>((d) => ({ ...d, pages: d.pages.map((p, i) => (i === d.page ? change(p) : p)) }), tag);

const addItem = (item: Omit<BoardItem, "id">) => {
  const id = newId();
  onPage((page) => ({ ...page, items: [...page.items, { id, ...item }] }));
  draws.set({ selected: id });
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
  const d = dataOf<Moodboard>(draws.get().works.find((x) => x.id === draws.get().current)!);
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
    draws.set({ selected: item.id });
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
          aria-label="Text"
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

export function BoardCanvas({ work }: { work: Work }) {
  const board = dataOf<Moodboard>(work);
  const { selected } = draws.use();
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
    <div ref={box} className="board-canvas" onPointerDown={() => draws.set({ selected: null })}>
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
            <p>Bilder hierher ziehen oder links hinzufügen.</p>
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
  draws.set({ selected: null });
}

export function BoardLibrary({ work }: { work: Work }) {
  const board = dataOf<Moodboard>(work);
  const go = (page: number) => edit<Moodboard>((d) => ({ ...d, page }), "page");
  return (
    <>
      <BlockHead>Seiten</BlockHead>
      <div className="pages">
        {board.pages.map((page, i) => (
          <button
            key={page.id}
            className={cx(i === board.page && "on")}
            onClick={() => go(i)}
            aria-label={`Seite ${i + 1}`}
          >
            {i + 1}
          </button>
        ))}
        <SymbolButton
          icon="plus"
          help="Neue Seite"
          onClick={() =>
            edit<Moodboard>((d) => ({ ...d, pages: [...d.pages, { id: newId(), items: [] }], page: d.pages.length }))
          }
        />
        {board.pages.length > 1 && (
          <SymbolButton
            icon="trash"
            help="Seite entfernen"
            onClick={() =>
              edit<Moodboard>((d) => ({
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
          Bild
        </TextButton>
        <TextButton
          icon="symbol"
          onClick={() => addItem({ text: "Überschrift", x: 40, y: 40, w: 300, h: 40, size: 24 })}
        >
          Text
        </TextButton>
      </Buttons>
      <BlockHead>Sammelmappe</BlockHead>
      {!board.tray.length && (
        <BlockNote>Im Stash markieren und „Checkout“ wählen, dann liegt das Material hier.</BlockNote>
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
              help="Aus der Mappe"
              onClick={() => edit<Moodboard>((d) => ({ ...d, tray: d.tray.filter((_, at) => at !== i) }))}
            />
          }
          onClick={() => void addFromTray(i)}
        />
      ))}
    </>
  );
}

export function BoardInspector({ work }: { work: Work }) {
  const board = dataOf<Moodboard>(work);
  const { selected } = draws.use();
  const item = board.pages[board.page]?.items.find((i) => i.id === selected);
  const order = (front: boolean) =>
    onPage((page) => {
      const rest = page.items.filter((i) => i.id !== selected);
      return { ...page, items: front ? [...rest, item!] : [item!, ...rest] };
    });
  if (!item)
    return (
      <BlockNote>Ein Bild oder einen Text wählen. Doppelklick bearbeitet Text, die Ecke ändert die Größe.</BlockNote>
    );
  return (
    <>
      <FieldRow label="Lage">
        <span className="value-text">
          {Math.round(item.x)} · {Math.round(item.y)}
        </span>
      </FieldRow>
      <FieldRow label="Größe">
        <span className="value-text">
          {Math.round(item.w)} × {Math.round(item.h)}
        </span>
      </FieldRow>
      {item.text !== undefined && (
        <FieldRow label="Schrift">
          <Segmented
            value={String(item.size ?? 12)}
            onChange={(v) => onPage((page) => ({ ...page, items: patch(page.items, item.id, { size: Number(v) }) }))}
            options={[
              ["9", "Klein"],
              ["12", "Mittel"],
              ["24", "Groß"],
            ]}
          />
        </FieldRow>
      )}
      <Buttons>
        <TextButton onClick={() => order(true)}>Nach vorn</TextButton>
        <TextButton onClick={() => order(false)}>Nach hinten</TextButton>
        <TextButton icon="trash" signal onClick={() => removeBoardItem(item.id)}>
          Entfernen
        </TextButton>
      </Buttons>
    </>
  );
}

/** Pictures are scaled down to what print needs before they go into the file. */
async function jpeg(id: string, width: number) {
  const blob = await fileBlob(id);
  if (!blob) return;
  const bitmap = await createImageBitmap(blob);
  const w = Math.min(bitmap.width, Math.round((width / 72) * 200));
  const canvas = Object.assign(document.createElement("canvas"), {
    width: w,
    height: Math.round((w * bitmap.height) / bitmap.width),
  });
  const ctx = canvas.getContext("2d")!;
  ctx.fillStyle = "#ffffff";
  ctx.fillRect(0, 0, canvas.width, canvas.height);
  ctx.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
  bitmap.close();
  return canvas.toDataURL("image/jpeg", 0.85);
}

async function exportBoard(work: Work) {
  const board = dataOf<Moodboard>(work);
  const pdf = new jsPDF({ orientation: "landscape", unit: "pt", format: [PAGE.w, PAGE.h] });
  let missing = 0;
  for (const [i, page] of board.pages.entries()) {
    if (i) pdf.addPage([PAGE.w, PAGE.h], "landscape");
    for (const item of page.items) {
      if (item.file) {
        const data = await jpeg(item.file, item.w);
        if (data) pdf.addImage(data, "JPEG", item.x, item.y, item.w, item.h);
        else missing++;
      } else if (item.text) {
        pdf.setFontSize(item.size ?? 12);
        pdf.text(pdf.splitTextToSize(item.text, item.w) as string[], item.x, item.y, { baseline: "top" });
      }
    }
  }
  if (missing) notify(`${missing} Bilder fehlen in der Ausgabe`);
  await exportFile(`${work.title}.pdf`, pdf.output("blob"));
}

export const BoardFoot = ({ work }: { work: Work }) => (
  <>
    <span className="spacer" />
    <TextButton accent icon="export" onClick={() => void exportBoard(work)}>
      PDF
    </TextButton>
  </>
);
