import { type MouseEvent, useEffect } from "react";
import { cx, Mark, SymbolButton, TextButton } from "../../chrome/basics";
import { BlockHead, Choice, FieldRow, ValueField } from "../../chrome/fields";
import { Lane } from "../../chrome/lane";
import { LaneRow } from "../../chrome/lists";
import { showMenu } from "../../chrome/menu";
import type { Area, LaneControl, Pane } from "../../core/area";
import { matches } from "../../core/format";
import { place } from "../../core/navigate";
import { projects } from "../projects/model";
import { BoardCanvas, BoardFoot, BoardInspector, BoardLibrary, removeBoardItem } from "./board";
import {
  KitchenCanvas,
  KitchenFoot,
  KitchenInspector,
  KitchenLibrary,
  removeCabinet,
  shiftCabinet,
} from "./configurator";
import * as m from "./model";
import { SketchCanvas, SketchFoot, SketchInspector, sketchKeys } from "./sketch";
import "./draws.css";

const newMenu = (event: MouseEvent) =>
  showMenu(
    event,
    (Object.keys(m.KINDS) as m.WorkKind[]).map((kind) => ({
      label: `Neue ${kind === "board" ? "Moodboard-Mappe" : m.KINDS[kind].name}`,
      run: () => m.addWork(kind),
    })),
  );

const workMenu = (event: MouseEvent, work: m.Work) =>
  showMenu(event, [{ label: "Entfernen", signal: true, run: () => m.removeWork(work.id) }]);

function Left({ control }: { control: LaneControl }) {
  const state = m.draws.use();
  const work = m.currentWork(state);
  return (
    <Lane
      name="Dateien"
      title="Draws"
      onFold={control.fold}
      tools={<SymbolButton icon="plus" help="Neue Datei" onClick={newMenu} />}
    >
      {state.works.map((w) => (
        <LaneRow
          key={w.id}
          icon={m.KINDS[w.kind].icon}
          label={w.title}
          selected={w.id === work?.id}
          onClick={() => m.openWork(w.id)}
          onMenu={(event) => workMenu(event, w)}
        />
      ))}
      {work && (
        <>
          <BlockHead>Varianten</BlockHead>
          <div className="pages">
            {work.variants.map((v) => (
              <button
                key={v.id}
                className={cx(v.id === work.variant && "on")}
                onClick={() => {
                  m.changeWork(work.id, { variant: v.id });
                  m.draws.set({ selected: null });
                }}
                onContextMenu={(event) =>
                  showMenu(event, [
                    {
                      label: "Variante entfernen",
                      signal: true,
                      disabled: work.variants.length < 2,
                      run: () => m.removeVariant(v.id),
                    },
                  ])
                }
              >
                {v.name}
              </button>
            ))}
            <SymbolButton icon="plus" help="Variante aus dieser kopieren" onClick={m.addVariant} />
          </div>
          {work.kind === "kitchen" && <KitchenLibrary />}
          {work.kind === "board" && <BoardLibrary work={work} />}
        </>
      )}
    </Lane>
  );
}

function Center({ control }: { control: LaneControl }) {
  const state = m.draws.use();
  const work = m.currentWork(state);
  return (
    <Lane
      name={work?.title ?? "Draws"}
      title={work?.title ?? "Draws"}
      onFold={control.fold}
      tools={<SymbolButton icon={control.soloed ? "shrink" : "expand"} help="Nur diese Bahn" onClick={control.solo} />}
    >
      {!work ? (
        <div className="placeholder">
          <p>Noch keine Datei.</p>
          <TextButton onClick={newMenu}>Neue Datei</TextButton>
        </div>
      ) : work.kind === "kitchen" ? (
        <KitchenCanvas key={work.id} work={work} />
      ) : work.kind === "sketch" ? (
        <SketchCanvas key={`${work.id}/${work.variant}`} work={work} />
      ) : (
        <BoardCanvas key={work.id} work={work} />
      )}
    </Lane>
  );
}

function Right({ control }: { control: LaneControl }) {
  const state = m.draws.use();
  const list = projects.use().list;
  const work = m.currentWork(state);
  if (!work)
    return (
      <Lane name="Werkzeuge" onFold={control.fold}>
        <div />
      </Lane>
    );
  const Foot = work.kind === "kitchen" ? KitchenFoot : work.kind === "sketch" ? SketchFoot : BoardFoot;
  const Inspector =
    work.kind === "kitchen" ? KitchenInspector : work.kind === "sketch" ? SketchInspector : BoardInspector;
  const variant = work.variants.find((v) => v.id === work.variant)?.name;
  return (
    <Lane
      name="Werkzeuge"
      onFold={control.fold}
      head={
        <div className="stack-title">
          <Mark icon={m.KINDS[work.kind].icon} />
          <div>
            <b>{m.KINDS[work.kind].name}</b>
            <small>Variante {variant}</small>
          </div>
        </div>
      }
      foot={<Foot work={work} />}
    >
      <FieldRow label="Name">
        <ValueField
          label="Name der Datei"
          value={work.title}
          onChange={(v) => v.trim() && m.changeWork(work.id, { title: v.trim() })}
        />
      </FieldRow>
      <FieldRow label="Projekt">
        <Choice
          value={work.projectId ?? ""}
          options={[
            ["", "Ohne"],
            ...list
              .filter((p) => !p.archived || p.id === work.projectId)
              .map((p) => [p.id, p.customer || p.title || p.name] as [string, string]),
          ]}
          onChange={(projectId) => m.changeWork(work.id, { projectId: projectId || undefined })}
        />
      </FieldRow>
      <Inspector work={work} />
    </Lane>
  );
}

function keys(event: KeyboardEvent) {
  if (place.get().area !== "draws" || event.metaKey) return;
  if ((event.target as HTMLElement).closest("input, textarea, [contenteditable=true]")) return;
  const state = m.draws.get();
  const work = m.currentWork(state);
  if (!work) return;
  if (work.kind === "sketch") return sketchKeys(event);
  const selected = state.selected;
  if (!selected) return;
  if (event.key === "Escape") m.draws.set({ selected: null });
  if (event.key === "Backspace" || event.key === "Delete")
    (work.kind === "kitchen" ? removeCabinet : removeBoardItem)(selected);
  if (work.kind === "kitchen" && event.key === "ArrowLeft") shiftCabinet(selected, -1);
  if (work.kind === "kitchen" && event.key === "ArrowRight") shiftCabinet(selected, 1);
}

function useDrawsPane(): Pane {
  const state = m.draws.use();
  const work = m.currentWork(state);
  useEffect(() => {
    addEventListener("keydown", keys);
    return () => removeEventListener("keydown", keys);
  }, []);
  return {
    names: { left: "Dateien", center: work?.title ?? "Draws", right: "Werkzeuge" },
    marks: {
      left: state.works.map((w) => ({
        id: w.id,
        icon: m.KINDS[w.kind].icon,
        help: w.title,
        on: w.id === work?.id,
        run: () => m.openWork(w.id),
      })),
      center: [],
      right: [],
    },
    render: (side, control) =>
      side === "left" ? (
        <Left control={control} />
      ) : side === "center" ? (
        <Center control={control} />
      ) : (
        <Right control={control} />
      ),
  };
}

export const drawsArea: Area = {
  id: "draws",
  title: "Draws",
  group: "work",
  usePane: useDrawsPane,
  undo: m.undoDraw,
  search: (needle) =>
    m.draws
      .get()
      .works.filter((w) => matches(needle, w.title, m.KINDS[w.kind].name))
      .map((w) => ({ id: w.id, title: w.title, detail: m.KINDS[w.kind].name, open: () => m.openWork(w.id) })),
};
