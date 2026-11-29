// Draws: kitchen works from the work files, five editors in the deck at the left lane's foot.
// Configurator and plan draw the kitchen like the Swift app; draw and board edit the sketch and moodboard of the variant.
import { Fragment, type MouseEvent, useEffect, useMemo, useState } from "react";
import raw from "@resources/draws_setup.json";
import {
  Buttons,
  CanvasWell,
  CardDeck,
  Choice,
  type DeckEntry,
  FieldRow,
  Fold,
  Hint,
  Lane,
  LaneRow,
  type MenuEntry,
  Segmented,
  SheetLayer,
  showMenu,
  SketchLayer,
  Surface,
  SymbolButton,
  TextButton,
  TextField,
  Toggle,
  type Box,
} from "../../chrome";
import type { Area, LaneControl, Pane, Side } from "../../core/area";
import { fileURL, signalReady } from "../../core/bridge";
import { checkoutMenu, type Piece } from "../../core/checkout";
import { matches } from "../../core/format";
import { fail, notify } from "../../core/notices";
import { pdf } from "../../core/print";
import { language, locale, named, t, tn } from "../../core/texts";
import { BoardCanvas, BoardFoot, BoardInspector, BoardLibrary } from "./board";
import type { SheetItem } from "./composer";
import { CompareCanvas, CompareList, CompareDifferences, useOther } from "./compare";
import { CarcassCanvas, CarcassFoot, CarcassList, CarcassPanel } from "./carcass";
import { ConfiguratorCanvas, SegmentPanel, type Editing } from "./configure";
import { drafts, redoDraft, showDraft, undoDraft } from "./drafts";
import * as edit from "./edits";
import { insertCabinet, type RawVariant, setStage } from "./edits";
import { cabinetGroups, decodeVariant, standardStart, type LibraryCabinet, type Sketch, type Variant } from "./model";
import { packLibrary, parseSegments } from "./plan";
import { type Flaw } from "./problems";
import { hintsOf } from "./rules";
import { templates, templateZone } from "./archetypes";
import { catalogueTypes, ownTypes } from "./catalogue";
import { loadPacks } from "./setup";
import { defaultStyle, inventory, planSheet, sheetAt } from "./sheet";
import { escapeSketch, SketchCanvas, SketchFoot, SketchInspector, sketchKeys } from "./sketch";
import * as w from "./work";

const packs = loadPacks();
const catalogue = catalogueTypes(language);
const zoneTemplates = templates(language);
/** The library: the pack's kinds and devices, the catalogue and the types the user defined. It is rebuilt when a type is added. */
let library = packLibrary(packs.kitchen, catalogue);
const number = new Intl.NumberFormat(locale);
const dateFormat = new Intl.DateTimeFormat(locale, { dateStyle: "medium", timeStyle: "short" });
const style = defaultStyle(packs, (raw as { look: { azimuth: number; tilt: number } }).look);
const layouts = packs.layouts.map((layout) => layout.id);
const widths: number[] = ((raw as { widths?: number[] }).widths ?? []).filter((width) => width > 0);
const stages = ["planning", "proof", "final"];
/** The sizes of the pack's kinds and the usual widths, for dragged corners to snap to. */
const snaps = {
  width: [...new Set([...widths, ...Object.values(packs.kitchen.kinds).map((k) => Math.round(k.width))])],
  height: [...new Set(Object.values(packs.kitchen.kinds).map((k) => Math.round(k.height)))],
  depth: [...new Set(Object.values(packs.kitchen.kinds).map((k) => Math.round(k.depth)))],
};

const sheetBox = (format: string): Box => {
  const at = sheetAt(packs, format);
  return { x: 0, y: 0, w: at.width, h: at.height };
};

const editors: { id: w.Editor; icon: DeckEntry["icon"] }[] = [
  { id: "configurator", icon: "configurator" },
  { id: "plan", icon: "plan" },
  { id: "draw", icon: "sketch" },
  { id: "board", icon: "board" },
  { id: "carcass", icon: "box" },
  { id: "compare", icon: "compare" },
  { id: "files", icon: "folder" },
];
/** A stored editor id this build does not know falls back to the configurator. */
const known = (id: string): w.Editor => (editors.some((e) => e.id === id) ? (id as w.Editor) : "configurator");
const deckEntry = (id: w.Editor): DeckEntry => {
  const editor = known(id);
  return { id: editor, icon: editors.find((e) => e.id === editor)!.icon, name: t("draws.editor." + editor), help: t("draws.editor.sub." + editor) };
};

/** Everything the lanes need about the open work, worked out once per render. */
function useOpen() {
  const mine = ownTypes.use();
  library = useMemo(() => packLibrary(packs.kitchen, catalogue, mine.types), [mine.types]);
  const open = w.useWork();
  const stored = w.view.use();
  const view = useMemo(() => ({ ...stored, editor: known(stored.editor) }), [stored]);
  const variants = useMemo(() => open.raws.map(decodeVariant), [open.raws]);
  const index = Math.max(0, variants.findIndex((v) => v.letter === view.letter));
  const variant: Variant | undefined = variants[index];
  const layout = layouts.includes(view.layout) ? view.layout : layouts[0];
  const drawn = useMemo(
    () => (variant ? planSheet(variant, { ...packs, sheet: sheetAt(packs, view.format) }, library, { layout, scale: view.scale, style, dimensions: true, date: new Date() }) : { items: [] as SheetItem[], problems: [] as string[], flaws: [] as Flaw[], scale: undefined }),
    [variant, layout, view.scale, view.format, library],
  );
  const editing: Editing = { raws: open.raws, index, apply: w.apply };
  const hints = useMemo(() => (variant ? hintsOf(variant, packs, library, language) : []), [variant, library]);
  return { open, view, variants, index, variant, layout, drawn, editing, hints };
}

function SheetItems({ items }: { items: SheetItem[] }) {
  return (
    <SheetLayer>
      {items.map((item, i) => {
        switch (item.t) {
          case "rect":
            return <rect key={i} x={item.x} y={item.y} width={item.w} height={item.h} fill={item.fill ?? "none"} stroke={item.stroke} strokeWidth={item.width} />;
          case "line":
            return <line key={i} x1={item.x1} y1={item.y1} x2={item.x2} y2={item.y2} stroke={item.color} strokeWidth={item.width} strokeLinecap="square" />;
          case "polygon":
            return (
              <polygon
                key={i}
                points={item.points.map((p) => p.join(",")).join(" ")}
                fill={item.fill ?? "none"}
                stroke={item.stroke}
                strokeWidth={item.stroke ? item.width : undefined}
                strokeLinejoin="round"
              />
            );
          case "text":
            return (
              <text
                key={i}
                x={item.x}
                y={item.y}
                fontSize={item.size}
                textAnchor={item.anchor}
                fontWeight={item.weight}
                fill={item.color}
                letterSpacing={item.tracking}
                dominantBaseline={item.baseline === "top" ? "text-before-edge" : undefined}
                transform={item.rotation ? `rotate(${item.rotation} ${item.x} ${item.y})` : undefined}
              >
                {item.text}
              </text>
            );
        }
      })}
    </SheetLayer>
  );
}

function useImageSize(url: string | undefined) {
  const [size, setSize] = useState<{ w: number; h: number } | null>(null);
  useEffect(() => {
    setSize(null);
    if (!url) return;
    const image = new Image();
    image.onload = () => setSize({ w: image.naturalWidth, h: image.naturalHeight });
    image.onerror = () => setSize({ w: 0, h: 0 });
    image.src = url;
  }, [url]);
  return size;
}

/** The sketch the Swift app stored in the variant, shown as it is. */
function StoredSketch({ sketch }: { sketch: Sketch }) {
  const url = sketch.underlay?.path ? fileURL(sketch.underlay.path) : undefined;
  const image = useImageSize(url);
  const scale = sketch.underlay?.scale;
  const points = [...sketch.strokes.flatMap((s) => [s.from, s.to]), ...sketch.marks.map((m) => m.at), ...sketch.inks.flatMap((ink) => ink.points)];
  const key = JSON.stringify(points);
  const bounds: Box = useMemo(() => {
    const xs = points.map((p) => p.x);
    const ys = points.map((p) => p.y);
    if (image && image.w > 0 && scale) {
      xs.push(0, image.w * scale);
      ys.push(0, image.h * scale);
    }
    if (!xs.length) return { x: 0, y: 0, w: 1000, h: 1000 };
    const x = Math.min(...xs);
    const y = Math.min(...ys);
    return { x, y, w: Math.max(Math.max(...xs) - x, 1), h: Math.max(Math.max(...ys) - y, 1) };
  }, [key, image?.w, scale]);
  const line = Math.max(bounds.w, bounds.h) / 600;
  // A photo the work names but the folder does not hold is said, not left empty.
  useEffect(() => {
    if (url && image && image.w === 0) fail(t("draws.photo.search", sketch.underlay?.path ?? ""));
  }, [url, image?.w]);
  return (
    <Surface world={bounds} fitKey={JSON.stringify(bounds)}>
      <SketchLayer
        underlay={image && image.w > 0 && scale && url ? { href: url, width: image.w * scale, height: image.h * scale } : undefined}
        strokes={sketch.strokes.map((s) => ({ id: s.id, from: s.from, to: s.to, dashed: false }))}
        inks={sketch.inks.map((ink) => ink.points)}
        marks={sketch.marks.map((m) => ({ id: m.id, at: m.at, symbol: m.symbol }))}
        line={line}
      />
    </Surface>
  );
}

const hasStoredSketch = (variant?: Variant) => !!variant && (variant.sketch.strokes.length > 0 || variant.sketch.marks.length > 0 || variant.sketch.inks.length > 0);

/** Places a cabinet from the library behind the picked one, or at the start of an empty zone. */
function place(cabinet: LibraryCabinet, variant: Variant | undefined, raws: RawVariant[], index: number) {
  if (!variant) return;
  const { selection } = w.view.get();
  const zone = variant.zones[selection.zone] ? selection.zone : 0;
  const count = parseSegments(variant.zones[zone]?.segments ?? "").length;
  const at = count ? Math.min(selection.segment + 1, count) : 0;
  const stock = cabinet.id.startsWith("pack/") && !cabinet.appliance;
  const result = insertCabinet(raws, index, zone, at, cabinet.width ?? widths[0] ?? 600, stock ? undefined : cabinet, stock && cabinet.kind !== "base" ? cabinet.kind : undefined);
  w.apply(result.variants, { zone, segment: result.selected ?? at });
}

function Library({ variant, raws, index }: { variant?: Variant; raws: RawVariant[]; index: number }) {
  const [open, setOpen] = useState<Record<string, boolean>>({ base: true });
  const groups = cabinetGroups.map((kind) => ({ kind, items: library.filter((cabinet) => cabinet.group === kind) })).filter((g) => g.items.length);
  return (
    <>
      <Fold label={t("draws.group.templates")} note={zoneTemplates.length} open={!!open.templates} onToggle={() => setOpen({ ...open, templates: !open.templates })}>
        {zoneTemplates.map((template) => (
          <LaneRow
            key={template.id}
            letters={String(template.count)}
            label={template.title}
            onClick={() => variant && w.apply(edit.addZoneFrom(raws, index, templateZone(template, library)), { zone: variant.zones.length, segment: 0 })}
          />
        ))}
      </Fold>
      {groups.map(({ kind, items }) => (
        <Fold key={kind} label={t("draws.group." + kind)} note={items.length} open={!!open[kind]} onToggle={() => setOpen({ ...open, [kind]: !open[kind] })}>
          {items.map((cabinet) => (
            <LaneRow
              key={cabinet.id}
              letters={cabinet.code.slice(0, 2).toUpperCase()}
              label={cabinet.name}
              trailing={cabinet.width ? t("draws.width.mm", number.format(cabinet.width)) : undefined}
              onClick={() => place(cabinet, variant, raws, index)}
            />
          ))}
        </Fold>
      ))}
    </>
  );
}

function Files() {
  const { works } = w.useWork();
  const { work } = w.view.use();
  return (
    <>
      {works.map((entry) => (
        <LaneRow
          key={entry.name}
          icon="doc"
          label={entry.name}
          selected={entry.name === work}
          onClick={() => void w.openWork(entry.name)}
          onMenu={(event) =>
            showMenu(event, [
              { label: t("draws.files.open"), run: () => void w.openWork(entry.name) },
              { label: t("draws.files.copy"), run: () => void w.copyWork(entry.name) },
            ])
          }
        />
      ))}
    </>
  );
}

const deck = (editor: w.Editor) => (
  <CardDeck
    current={deckEntry(editor)}
    entries={editors.map((e) => deckEntry(e.id))}
    onPick={(id) => w.view.set({ editor: id as w.Editor })}
    help={(open) => t(open ? "draws.deck.hide" : "draws.deck.show")}
  />
);

function Left({ control }: { control: LaneControl }) {
  const { view, variant, open, index } = useOpen();
  const editor = view.editor;
  const files = editor === "files" || editor === "draw";
  const body = files ? (
    <Files />
  ) : editor === "board" ? (
    <BoardLibrary />
  ) : editor === "compare" ? (
    <CompareList raws={open.raws} />
  ) : editor === "carcass" ? (
    <CarcassList variant={variant} packs={packs} library={library} selection={view.selection} onSelect={(selection) => w.view.set({ selection })} />
  ) : (
    <Library variant={variant} raws={open.raws} index={index} />
  );
  const title = t("draws.lane." + (files ? "files" : editor));
  return (
    <Lane
      name={title}
      title={title}
      onFold={control.fold}
      tools={files ? <SymbolButton icon="plus" help={t("draws.files.new")} onClick={() => void w.newWork(t("draws.files.new"))} /> : undefined}
      foot={deck(editor)}
    >
      {body}
    </Lane>
  );
}

function Center({ control }: { control: LaneControl }) {
  const { view, variant, drawn, open, editing } = useOpen();
  const { other } = useOther(open.raws);
  const [stored, setStored] = useState(false);
  const editor = view.editor === "files" ? "plan" : view.editor;
  useEffect(() => {
    if (drawn.items.length) setTimeout(signalReady, 0);
  }, [drawn]);
  const body =
    editor === "draw" ? (
      stored && hasStoredSketch(variant) ? (
        <CanvasWell>
          <StoredSketch sketch={variant!.sketch} />
        </CanvasWell>
      ) : (
        <SketchCanvas />
      )
    ) : editor === "board" ? (
      <BoardCanvas />
    ) : editor === "compare" ? (
      <CompareCanvas variant={variant} other={other} packs={packs} library={library} style={style} />
    ) : editor === "carcass" ? (
      <CanvasWell>
        <CarcassCanvas variant={variant} packs={packs} library={library} style={style} selection={view.selection} mode={view.carcassView} render={(items) => <SheetItems items={items} />} editing={editing} snaps={snaps} />
      </CanvasWell>
    ) : editor === "configurator" ? (
      <CanvasWell>
        {variant && (
          <ConfiguratorCanvas
            variant={variant}
            packs={packs}
            library={library}
            style={style}
            selection={view.selection}
            onSelect={(selection) => w.view.set({ selection })}
            render={(items) => <SheetItems items={items} />}
          />
        )}
      </CanvasWell>
    ) : (
      <CanvasWell>
        <Surface world={sheetBox(view.format)} fitKey={`${view.work}-${view.letter}-plan-${view.format}`} poseKey={`plan-${view.work}-${view.letter}`}>
          <SheetItems items={drawn.items} />
          <rect x={0} y={0} width={sheetBox(view.format).w} height={sheetBox(view.format).h} className="paper-edge" />
        </Surface>
      </CanvasWell>
    );
  return (
    <Lane
      name={t("draws.editor." + editor)}
      title={t("draws.editor." + editor)}
      detail={t("draws.editor.sub." + editor)}
      onFold={control.fold}
      foot={editor === "carcass" ? <CarcassFoot variant={variant} packs={packs} library={library} selection={view.selection} /> : undefined}
      tools={
        <>
          {editor === "carcass" && (
            <Segmented
              plate
              value={view.carcassView}
              options={[["iso", t("draws.carcass.view.iso")], ["front", t("draws.carcass.view.front")]]}
              onChange={(carcassView) => w.view.set({ carcassView })}
            />
          )}
          {editor === "draw" && hasStoredSketch(variant) && (
            <Toggle on={stored} label={t("draws.sketch.stored")} onChange={setStored} />
          )}
          <SymbolButton icon={control.soloed ? "shrink" : "expand"} help={control.soloed ? t("chrome.lane.shrink") : t("chrome.lane.grow.named", t("area.draws"))} onClick={control.solo} />
        </>
      }
    >
      {body}
    </Lane>
  );
}

/** Rough amounts from the plan's own inventory, for the price talk and for Stash or a project. */
function pieces(variant: Variant): Piece[] {
  const inv = inventory(variant, packs, library);
  const origin = t("draws.piece.origin", variant.letter);
  const own = (id: string, title: string, amount: number): Piece => ({ id, title, amount, unit: t("draws.piece.unit"), values: [], origin });
  return [
    own("cabinets", t("draws.piece.cabinets"), inv.cabinets),
    ...Object.entries(inv.devices).map(([key, amount]) => own(key, packs.kitchen.appliance[key]?.name ?? key, amount)),
    own("drawers", t("draws.piece.drawers"), inv.drawers),
    own("open", t("draws.piece.open"), inv.open),
    own("shelves", t("draws.piece.shelves"), inv.shelves),
  ].filter((piece) => piece.amount > 0);
}

const tints = Object.keys(packs.ci.tints);
const start = packs.kitchen.start ?? standardStart;
const materialParts = ["front", "carcass", "worktop", "plinth"] as const;

/** How the whole kitchen looks: materials of its parts, grip, front style, plinth and edge. What is not chosen stays the pack's. */
function Look({ variant, editing }: { variant: Variant; editing: Editing }) {
  const { raws, index: v, apply } = editing;
  const features = variant.features;
  const set = (key: "grip" | "style" | "plinth", value: string) => apply(edit.setFeature(raws, v, key, value));
  return (
    <Fold label={t("draws.look")}>
      {materialParts.map((part) => (
        <FieldRow key={part} label={t("draws.look.material." + part)}>
          <Choice
            value={variant.materials[part] ?? ""}
            onChange={(id) => apply(edit.setMaterial(raws, v, part, id || undefined))}
            options={[["", t("draws.look.pack")], ...tints.map((key) => [key, named("draws.material." + key, key)] as [string, string])]}
          />
        </FieldRow>
      ))}
      <FieldRow label={t("draws.look.grip")}>
        <Segmented value={features.grip ?? start.grip} options={(["handle", "channel", "push"] as const).map((id) => [id, t("draws.look.grip." + id)] as [string, string])} onChange={(id) => set("grip", id)} />
      </FieldRow>
      <FieldRow label={t("draws.look.style")}>
        <Segmented value={features.style ?? start.style} options={(["flat", "frame", "glass"] as const).map((id) => [id, t("draws.look.style." + id)] as [string, string])} onChange={(id) => set("style", id)} />
      </FieldRow>
      <FieldRow label={t("draws.look.plinth")}>
        <Segmented value={features.plinth ?? start.plinth} options={(["panel", "legs"] as const).map((id) => [id, t("draws.look.plinth." + id)] as [string, string])} onChange={(id) => set("plinth", id)} />
      </FieldRow>
      <FieldRow label={t("draws.look.edge")}>
        <Toggle on={features.edge ?? start.edge} label={t("draws.look.edge")} onChange={(on) => apply(edit.setFeature(raws, v, "edge", on))} />
      </FieldRow>
    </Fold>
  );
}

function VariantPanel() {
  const { open, view, variants, index, variant, layout, drawn, editing, hints } = useOpen();
  const listed = [...drawn.flaws, ...hints];
  const [folds, setFolds] = useState({ variants: true, sheet: true, checkout: true });
  const fold = (key: keyof typeof folds) => () => setFolds({ ...folds, [key]: !folds[key] });
  const variantMenu = (event: MouseEvent) =>
    showMenu(event, [
      { label: t("draws.variant.new"), run: w.addVariant },
      ...(variants.length > 1
        ? (["separator", ...variants.map((v) => ({ label: t("draws.variant.remove", v.letter), signal: true, run: () => w.removeVariant(v.letter) }))] as MenuEntry[])
        : []),
    ]);
  const savePdf = async () => {
    w.flushWork();
    const saved = await pdf(
      `${view.work || t("draws.editor.plan")} ${view.letter}`.trim(),
      <svg viewBox={`0 0 ${sheetBox(view.format).w} ${sheetBox(view.format).h}`} width={`${sheetBox(view.format).w}mm`} height={`${sheetBox(view.format).h}mm`}>
        <SheetItems items={drawn.items} />
      </svg>,
      `${sheetBox(view.format).w}mm ${sheetBox(view.format).h}mm`,
    );
    if (saved) notify(t("shell.file.saved", saved.split("/").pop() ?? saved));
  };
  const modified = open.works.find((entry) => entry.name === view.work)?.modified;
  return (
    <>
      {open.note && <Hint>{open.note}</Hint>}
      {listed.length > 0 && view.editor !== "carcass" && (
        <Fold label={t("draws.problems")} note={listed.length}>
          {listed.map((flaw, k) => (
            <Fragment key={k}>
              <LaneRow icon={flaw.hint ? "lightbulb" : "alert"} attention={!flaw.hint} label={flaw.title} onClick={() => w.view.set({ selection: { zone: flaw.zone, segment: flaw.segment } })} />
              <Hint>{flaw.text}</Hint>
            </Fragment>
          ))}
        </Fold>
      )}
      <Fold label={t("draws.variants")} note={variants.length} open={folds.variants} onToggle={fold("variants")}>
        <FieldRow label={t("draws.variants")}>
          {variants.length > 1 && (
            <Segmented
              value={view.letter}
              options={variants.map((v) => [v.letter, v.letter] as [string, string])}
              onChange={(letter) => w.view.set({ letter, selection: { zone: 0, segment: 0 } })}
            />
          )}
          <SymbolButton icon="more" help={t("chrome.lane.more")} onClick={variantMenu} />
        </FieldRow>
      </Fold>
      {variant && view.editor === "carcass" && <CarcassPanel variant={variant} packs={packs} library={library} selection={view.selection} editing={editing} />}
      {variant && (view.editor === "configurator" || view.editor === "plan") && (
        <SegmentPanel
          variant={variant}
          packs={packs}
          library={library}
          selection={view.selection}
          onSelect={(selection) => w.view.set({ selection })}
          editing={editing}
          widths={widths}
          snaps={snaps}
        />
      )}
      {variant && (view.editor === "configurator" || view.editor === "plan") && <Look variant={variant} editing={editing} />}
      {view.editor === "plan" && (
        <Fold label={t("draws.view")} open={folds.sheet} onToggle={fold("sheet")}>
          <FieldRow label={t("draws.layout.choose")}>
            <Choice value={layout} onChange={(id) => w.view.set({ layout: id })} options={layouts.map((id) => [id, t("draws.layout." + id)] as [string, string])} />
          </FieldRow>
          <FieldRow label={t("draws.plan.format")}>
            <Choice
              value={view.format || packs.sheet.defaultFormat || ""}
              onChange={(id) => w.view.set({ format: id })}
              options={(packs.sheet.formats ?? []).map((f) => [f.id, f.name] as [string, string])}
            />
          </FieldRow>
          {variant && (
            <>
              <FieldRow label={t("draws.plan.revision")}>
                <TextField label={t("draws.plan.revision")} value={variant.plan.revision} onCommit={(text) => w.apply(edit.setPlanFact(open.raws, index, "revision", text.trim()))} />
              </FieldRow>
              <FieldRow label={t("draws.plan.drafter")}>
                <TextField label={t("draws.plan.drafter")} value={variant.plan.drafter} onCommit={(text) => w.apply(edit.setPlanFact(open.raws, index, "drafter", text.trim()))} />
              </FieldRow>
            </>
          )}
          <FieldRow label={t("draws.plan.scaleLabel")}>
            <Choice
              value={String(view.scale)}
              onChange={(id) => w.view.set({ scale: Number(id) })}
              options={[["0", drawn.scale && !view.scale ? `${t("draws.look.auto")} 1:${drawn.scale}` : t("draws.look.auto")], ...packs.template.scales.map((n) => [String(n), `1:${n}`] as [string, string])]}
            />
          </FieldRow>
        </Fold>
      )}
      {view.editor !== "carcass" && (
      <Fold label={t("draws.compile")} open={folds.checkout} onToggle={fold("checkout")}>
        {variant && (
          <FieldRow label={t("draws.stage")}>
            <Segmented value={variant.stage} options={stages.map((id) => [id, t("draws.stage." + id)] as [string, string])} onChange={(stage) => w.apply(setStage(open.raws, index, stage))} />
          </FieldRow>
        )}
        <Buttons>
          <TextButton icon="cart" disabled={!variant} onClick={(event) => variant && showMenu(event, checkoutMenu(pieces(variant)))}>
            {t("draws.compile.quantities")}
          </TextButton>
          <TextButton accent icon="export" disabled={!drawn.items.length} onClick={() => void savePdf()}>
            {t("draws.compile.pdf")}
          </TextButton>
        </Buttons>
      </Fold>
      )}
      {view.work && !!modified && <Hint>{`${view.work} · ${dateFormat.format(modified)}`}</Hint>}
    </>
  );
}

function Right({ control }: { control: LaneControl }) {
  const { view, variant, open } = useOpen();
  const { other } = useOther(open.raws);
  const segments = variant ? variant.zones.flatMap((zone) => parseSegments(zone.segments)) : [];
  const total = segments.reduce((sum, s) => sum + s.width, 0);
  const rows = variant ? variant.zones.length : 0;
  const meta = variant ? tn("draws.variant.meta", segments.length, number.format(total)) + (rows > 1 ? " · " + tn("draws.variant.rows", rows) : "") : undefined;
  const editor = view.editor;
  const title = variant ? t("draws.variant.name", variant.letter) : t("area.draws.lane.trailing");
  return (
    <Lane
      name={title}
      title={title}
      detail={editor === "draw" || editor === "board" ? view.work : meta}
      onFold={control.fold}
      foot={editor === "draw" ? <SketchFoot /> : editor === "board" ? <BoardFoot /> : undefined}
    >
      {editor === "draw" ? <SketchInspector /> : editor === "board" ? <BoardInspector /> : editor === "compare" ? <CompareDifferences variant={variant} other={other} packs={packs} library={library} /> : <VariantPanel />}
      {!open.raws.length && <Hint>{t("draws.files.none")}</Hint>}
    </Lane>
  );
}

/** Escape: the picked moodboard piece, a calibration in progress, the picked cabinet's row stay as they are in other areas: let go of the pick. */
function escapeDraws() {
  const editor = known(w.view.get().editor);
  if (editor === "board") drafts.set({ selected: null });
  if (editor === "draw") escapeSketch();
}

function useDrawsPane(): Pane {
  const { works } = w.useWork();
  const stored = w.view.use();
  const view = { ...stored, editor: known(stored.editor) };
  useEffect(() => {
    void w.loadWorks();
  }, []);
  useEffect(() => {
    if (view.work && view.letter) showDraft(`${view.work}/${view.letter}`, `${view.work} ${view.letter}`);
  }, [view.work, view.letter]);
  useEffect(() => {
    const keys = (event: KeyboardEvent) => {
      if ((event.target as HTMLElement)?.closest("input, textarea")) return;
      // Escape lets go of what is picked, as it does in the other areas.
      if (event.key === "Escape") return escapeDraws();
      if (!event.metaKey && w.view.get().editor === "draw") sketchKeys(event);
    };
    addEventListener("keydown", keys);
    return () => removeEventListener("keydown", keys);
  }, []);
  const names: Record<Side, string> = {
    left: t("draws.lane." + (view.editor === "files" || view.editor === "draw" ? "files" : view.editor)),
    center: t("draws.editor." + (view.editor === "files" ? "plan" : view.editor)),
    right: view.letter ? t("draws.variant.name", view.letter) : t("area.draws.lane.trailing"),
  };
  return {
    names,
    marks: {
      left: works.map((entry) => ({ id: entry.name, icon: "doc", help: entry.name, on: entry.name === view.work, run: () => void w.openWork(entry.name) })),
      center: [],
      right: [],
    },
    render: (side, control) => (side === "left" ? <Left control={control} /> : side === "center" ? <Center control={control} /> : <Right control={control} />),
  };
}

// The work list is read at start, so search finds works before Draws was opened.
void w.loadWorks();

/** ⌘Z takes back the last change of the editor on screen: sketch and moodboard first, then the work file. */
const undo = () => {
  const editor = known(w.view.get().editor);
  if ((editor === "draw" || editor === "board") && drafts.get().current) return undoDraft();
  return w.undoWork();
};

const redo = () => {
  const editor = known(w.view.get().editor);
  if ((editor === "draw" || editor === "board") && drafts.get().current) return redoDraft();
  return w.redoWork();
};

export const drawsArea: Area = {
  id: "draws",
  icon: "sketch",
  usePane: useDrawsPane,
  undo,
  redo,
  search: (needle) =>
    w
      .workState()
      .works.filter((entry) => matches(needle, entry.name))
      .map((entry) => ({ id: entry.name, title: entry.name, detail: t("area.draws"), open: () => void w.openWork(entry.name) })),
};
