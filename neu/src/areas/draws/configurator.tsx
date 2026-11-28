import { useState } from "react";
import { cx, SymbolButton, TextButton } from "../../chrome/basics";
import { BlockHead, BlockNote, Buttons, Choice, FieldRow, Segmented, ValueField, ValueText } from "../../chrome/fields";
import { showMenu } from "../../chrome/menu";
import { checkoutTargets } from "../../core/checkout";
import { parseNumber } from "../../core/csv";
import { notify } from "../../core/notices";
import { projects } from "../projects/model";
import { settings } from "../settings/model";
import { Drawing } from "./drawing";
import { exportKitchen, sheetScale, type TitleValues } from "./export";
import { elevation, issues, quantities, topView } from "./kitchen";
import {
  type Cabinet,
  cabinet,
  dataOf,
  draws,
  edit,
  type Kitchen,
  MATERIALS,
  type Origin,
  ORIGINS,
  PACK,
  parseShort,
  typeOf,
  TYPES,
  WIDTHS,
  type Work,
} from "./model";

type Row = "floor" | "wall";
const rowOf = (type: string): Row => (typeOf(type).mount === "wall" ? "wall" : "floor");

const select = (id: string | null) => draws.set({ selected: id });

function add(type: string, width = 600) {
  const next = cabinet(type, width);
  edit<Kitchen>((k) => {
    const row = rowOf(type);
    const at = k[row].findIndex((c) => c.id === draws.get().selected);
    const list = [...k[row]];
    list.splice(at < 0 ? list.length : at + 1, 0, next);
    return { ...k, [row]: list };
  });
  select(next.id);
}

const change = (id: string, next: Partial<Cabinet>, tag?: string) =>
  edit<Kitchen>((k) => {
    const apply = (list: Cabinet[]) => list.map((c) => (c.id === id ? { ...c, ...next } : c));
    return { ...k, floor: apply(k.floor), wall: apply(k.wall) };
  }, tag);

export function removeCabinet(id: string) {
  edit<Kitchen>((k) => ({ ...k, floor: k.floor.filter((c) => c.id !== id), wall: k.wall.filter((c) => c.id !== id) }));
  select(null);
}

export function shiftCabinet(id: string, by: -1 | 1) {
  edit<Kitchen>((k) => {
    for (const row of ["floor", "wall"] as const) {
      const at = k[row].findIndex((c) => c.id === id);
      if (at < 0 || !k[row][at + by]) continue;
      const list = [...k[row]];
      [list[at], list[at + by]] = [list[at + by], list[at]];
      return { ...k, [row]: list };
    }
    return k;
  });
}

function Library() {
  return (
    <>
      {(
        [
          ["floor", "Unten"],
          ["tall", "Hoch"],
          ["wall", "Oben"],
        ] as const
      ).map(([mount, title]) => (
        <div key={mount} className="group">
          <BlockHead>{title}</BlockHead>
          <div className="library">
            {TYPES.filter((t) => t.mount === mount).map((type) => (
              <button
                key={type.id}
                className="library-item"
                draggable
                onDragStart={(e) => e.dataTransfer.setData("text/plain", type.id)}
                onClick={() => add(type.id)}
                title={`${type.name} anfügen · Kürzel ${type.code}`}
              >
                <b>{type.code.toUpperCase()}</b>
                <span>{type.name}</span>
              </button>
            ))}
          </div>
        </div>
      ))}
    </>
  );
}

export const KitchenLibrary = Library;

export function KitchenCanvas({ work }: { work: Work }) {
  const kitchen = dataOf<Kitchen>(work);
  const { selected } = draws.use();
  const [short, setShort] = useState("");
  const read = () => {
    const { cabinets, unknown } = parseShort(short);
    if (cabinets.length)
      edit<Kitchen>((k) => ({
        ...k,
        floor: [...k.floor, ...cabinets.filter((c) => rowOf(c.type) === "floor")],
        wall: [...k.wall, ...cabinets.filter((c) => rowOf(c.type) === "wall")],
      }));
    if (unknown.length) notify(`Nicht verstanden: ${unknown.join(" ")}`);
    setShort(unknown.join(" "));
  };
  const empty = !kitchen.floor.length && !kitchen.wall.length;
  return (
    <div
      className="canvas-column"
      onDragOver={(e) => e.preventDefault()}
      onDrop={(e) => {
        const type = e.dataTransfer.getData("text/plain");
        if (TYPES.some((t) => t.id === type)) add(type);
      }}
      onClick={() => select(null)}
    >
      {empty ? (
        <div className="placeholder">
          <p>
            Links einen Schrank wählen oder unten die Kurzschrift tippen, zum Beispiel „600h 600ks 900sp 600gs 600s
            600w“.
          </p>
        </div>
      ) : (
        <>
          <div className="view front">
            <Drawing shapes={elevation(kitchen)} selected={selected} pick={select} label="Ansicht" />
          </div>
          <div className="view top">
            <Drawing shapes={topView(kitchen)} selected={selected} pick={select} label="Draufsicht" />
          </div>
        </>
      )}
      <div className="short" onClick={(e) => e.stopPropagation()}>
        <input
          value={short}
          placeholder="Kurzschrift: 600s 900sp 600gs 600w"
          aria-label="Kurzschrift"
          spellCheck={false}
          onChange={(e) => setShort(e.target.value)}
          onKeyDown={(e) => {
            e.stopPropagation();
            if (e.key === "Enter") read();
          }}
        />
        <TextButton disabled={!short.trim()} onClick={read}>
          Anfügen
        </TextButton>
      </div>
    </div>
  );
}

const materialOptions = MATERIALS.map((m) => [m.id, m.name] as [string, string]);

export function titleValues(work: Work): TitleValues {
  const project = projects.get().list.find((p) => p.id === work.projectId);
  const kitchen = dataOf<Kitchen>(work);
  return {
    titel: project?.title || work.title,
    nummer: project?.number ?? "",
    kunde: project?.customer ?? "",
    datum: new Date().toLocaleDateString("de-DE"),
    variante: work.variants.find((v) => v.id === work.variant)?.name ?? "",
    stufe: kitchen.stage,
    revision: "",
    zeichner: settings.get().profile.code,
  };
}

const originDot = (origin: Origin, onClick: () => void) => (
  <button
    className={cx("origin", origin)}
    title={`${ORIGINS.find(([id]) => id === origin)![1]} – klicken zum Ändern`}
    aria-label={`Herkunft: ${ORIGINS.find(([id]) => id === origin)![1]}`}
    onClick={onClick}
  />
);
const nextOrigin = (origin: Origin): Origin =>
  ORIGINS[(ORIGINS.findIndex(([id]) => id === origin) + 1) % ORIGINS.length][0];

export function KitchenInspector({ work }: { work: Work }) {
  const kitchen = dataOf<Kitchen>(work);
  const { selected } = draws.use();
  const chosen = [...kitchen.floor, ...kitchen.wall].find((c) => c.id === selected);
  const found = issues(kitchen);
  const lines = quantities(kitchen);
  return (
    <>
      <FieldRow label="Stufe">
        <Segmented
          value={kitchen.stage}
          onChange={(stage) => edit<Kitchen>((k) => ({ ...k, stage }))}
          options={[
            ["Vorplanung", "Vorplanung"],
            ["Vorabzug", "Vorabzug"],
            ["Final", "Final"],
          ]}
        />
      </FieldRow>
      {chosen && (
        <>
          <BlockHead>{typeOf(chosen.type).name}</BlockHead>
          <FieldRow label="Typ">
            <Choice
              value={chosen.type}
              options={TYPES.filter((t) => rowOf(t.id) === rowOf(chosen.type)).map((t) => [t.id, t.name])}
              onChange={(type) => change(chosen.id, { type, count: typeOf(type).count })}
            />
          </FieldRow>
          <FieldRow label="Breite">
            {originDot(chosen.origin, () => change(chosen.id, { origin: nextOrigin(chosen.origin) }))}
            <ValueField
              label="Breite in mm"
              value={String(chosen.width)}
              onChange={(v) => {
                const width = parseNumber(v);
                if (width && width > 0) change(chosen.id, { width, origin: "adopted" });
              }}
            />
          </FieldRow>
          <div className="widths">
            {WIDTHS.map((width) => (
              <button
                key={width}
                className={cx(chosen.width === width && "on")}
                onClick={() => change(chosen.id, { width, origin: "adopted" })}
              >
                {width}
              </button>
            ))}
          </div>
          {typeOf(chosen.type).fronts === "drawers" && (
            <FieldRow label="Schubkästen">
              <SymbolButton
                icon="minus"
                help="Einer weniger"
                onClick={() => change(chosen.id, { count: Math.max(1, (chosen.count ?? 3) - 1) })}
              />
              <ValueText>{chosen.count ?? typeOf(chosen.type).count}</ValueText>
              <SymbolButton
                icon="plus"
                help="Einer mehr"
                onClick={() => change(chosen.id, { count: Math.min(6, (chosen.count ?? 3) + 1) })}
              />
            </FieldRow>
          )}
          <Buttons>
            <SymbolButton icon="previous" help="Nach links" onClick={() => shiftCabinet(chosen.id, -1)} />
            <SymbolButton icon="next" help="Nach rechts" onClick={() => shiftCabinet(chosen.id, 1)} />
            <SymbolButton icon="copy" help="Verdoppeln" onClick={() => add(chosen.type, chosen.width)} />
            <SymbolButton icon="trash" help="Entfernen" signal onClick={() => removeCabinet(chosen.id)} />
          </Buttons>
        </>
      )}
      <BlockHead>Raum</BlockHead>
      <FieldRow label="Wandlänge">
        {kitchen.wallLength &&
          originDot(kitchen.wallLength.origin, () =>
            edit<Kitchen>((k) => ({
              ...k,
              wallLength: { ...k.wallLength!, origin: nextOrigin(k.wallLength!.origin) },
            })),
          )}
        <ValueField
          label="Wandlänge in mm"
          prompt="leer"
          value={kitchen.wallLength ? String(kitchen.wallLength.value) : ""}
          onChange={(v) => {
            const value = parseNumber(v);
            edit<Kitchen>((k) => ({ ...k, wallLength: value ? { value, origin: "adopted" } : null }));
          }}
        />
      </FieldRow>
      <FieldRow label="Oben beginnt bei">
        <ValueField
          label="Obere Zeile beginnt bei mm"
          value={String(kitchen.wallStart)}
          onChange={(v) => edit<Kitchen>((k) => ({ ...k, wallStart: Math.max(0, parseNumber(v) ?? 0) }))}
        />
      </FieldRow>
      <BlockHead>Material</BlockHead>
      {(
        [
          ["front", "Fronten"],
          ["carcass", "Korpus"],
          ["worktop", "Arbeitsplatte"],
        ] as const
      ).map(([part, label]) => (
        <FieldRow key={part} label={label}>
          <Choice
            value={kitchen.materials[part]}
            options={materialOptions}
            onChange={(id) => edit<Kitchen>((k) => ({ ...k, materials: { ...k.materials, [part]: id } }))}
          />
        </FieldRow>
      ))}
      <BlockHead>Vor dem Ausgeben · {found.length || "alles stimmig"}</BlockHead>
      {found.map((issue, i) => (
        <button key={i} className="issue" onClick={() => issue.cabinet && select(issue.cabinet)}>
          {issue.text}
        </button>
      ))}
      <BlockHead>Mengen</BlockHead>
      {lines.map((line) => (
        <FieldRow key={line.id} label={line.title}>
          <ValueText>
            {line.amount.toLocaleString("de-DE")} {line.unit}
          </ValueText>
        </FieldRow>
      ))}
      <BlockNote>{PACK.note}</BlockNote>
    </>
  );
}

export function KitchenFoot({ work }: { work: Work }) {
  const kitchen = dataOf<Kitchen>(work);
  return (
    <>
      <span className="scale">1:{sheetScale(kitchen)} auf A3</span>
      <span className="spacer" />
      <TextButton
        icon="cart"
        onClick={(event) => {
          const lines = quantities(kitchen);
          showMenu(
            event,
            checkoutTargets()
              .filter((t) => t.id !== "take")
              .flatMap((target) =>
                target.choices
                  ? target
                      .choices()
                      .map((c) => ({ label: `${target.label}: ${c.label}`, run: () => target.run(lines, c.id) }))
                  : [{ label: target.label, run: () => target.run(lines) }],
              ),
          );
        }}
      >
        Mengen
      </TextButton>
      <TextButton accent icon="export" onClick={() => void exportKitchen(work, kitchen, titleValues(work))}>
        PDF
      </TextButton>
    </>
  );
}
