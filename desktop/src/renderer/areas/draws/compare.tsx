// Plan comparison: two variants (of this work or another) laid over each other, the differences as a work list, and an old plan as a PDF behind them.
import { type ReactNode, useEffect, useMemo, useState } from "react";
import { Buttons, CanvasWell, FieldRow, Fold, Hint, LaneRow, NumberField, SheetLayer, Surface, TextButton, Toggle, type Box } from "../../chrome";
import { readWork } from "../../core/bridge";
import { keepFile, pickFiles, pictureOf } from "../../core/files";
import { createStore } from "../../core/store";
import { t } from "../../core/texts";
import { useFileUrl } from "../stash/cards";
import { board, frontWorld, type SheetItem, type ViewSpec } from "./composer";
import { cabinetFor, cabinetTitle, parseSegments } from "./plan";
import { generate } from "./kitchen";
import { kitchenSpec, lookOf } from "./plan";
import { rowsOf, flawColor } from "./sheet";
import type { RawVariant } from "./edits";
import { decodeVariant, type LibraryCabinet, type Variant } from "./model";
import type { IsoStyle, Packs } from "./setup";
import * as w from "./work";

/** What the user chose to compare against, and which differences are cleared. Remembered across starts. */
export const compared = createStore("draws-compare", {
  work: "", letter: "", image: "", cleared: {} as Record<string, boolean>,
  /** Where the compared state lies over this one, in millimetres of the kitchen, and how far it is turned, in degrees. */
  dx: 0, dy: 0, turn: 0,
});

const scale = 20;

/** The variant to compare against: one of this work's, or the first variants of another work as read from its file. */
export function useOther(raws: RawVariant[]) {
  const { work, letter } = compared.use();
  const open = w.view.use().work;
  const [loaded, setLoaded] = useState<Variant[]>([]);
  useEffect(() => {
    let live = true;
    if (!work || work === open) return setLoaded([]);
    void readWork(work).then((found) => live && setLoaded(Array.isArray(found) ? (found as never[]).map(decodeVariant) : []));
    return () => void (live = false);
  }, [work, open]);
  const variants = !work || work === open ? raws.map(decodeVariant) : loaded;
  return { work: work || open, letter, variants, other: variants.find((v) => v.letter === letter) ?? variants[0] };
}

/** The plan as outlines in one colour, front view at 1:20: a row under the row before, the walls of an L-kitchen side by side. */
function outline(variant: Variant, packs: Packs, library: LibraryCabinet[], style: Style): { items: SheetItem[]; world: Box } {
  const items: SheetItem[] = [];
  let top = 0, width = 0;
  for (const row of rowsOf(variant)) {
    let left = 0, high = 0;
    for (const member of row) {
      try {
        const spec = kitchenSpec(variant.zones[member], library, packs.kitchen, "z" + member, variant.heights, lookOf(variant));
        if (!spec) continue;
        const made = generate(spec, packs.kitchen);
        if (!made.parts.length) continue;
        const { w: ww, h: hh } = frontWorld(made.parts, packs, scale);
        items.push(...board(made.parts, packs, [{ view: "front", x: left, y: top, w: ww, h: hh, scale, dims: false }], style.view, style.iso).items.slice(1));
        left += ww;
        high = Math.max(high, hh);
      } catch {
        /* a wall that cannot be drawn is simply not laid over */
      }
    }
    top += high;
    width = Math.max(width, left);
  }
  return { items, world: { x: 0, y: 0, w: Math.max(width, 1), h: Math.max(top, 1) } };
}

function Lines({ items, color, opacity }: { items: SheetItem[]; color: string; opacity: number }) {
  return (
    <g opacity={opacity} style={{ pointerEvents: "none" }}>
      {items.map((item, i) => {
        switch (item.t) {
          case "rect":
            return <rect key={i} x={item.x} y={item.y} width={item.w} height={item.h} fill="none" stroke={color} strokeWidth={item.width ?? 0.3} />;
          case "line":
            return <line key={i} x1={item.x1} y1={item.y1} x2={item.x2} y2={item.y2} stroke={color} strokeWidth={item.width} />;
          case "polygon":
            return <polygon key={i} points={item.points.map((p) => p.join(",")).join(" ")} fill="none" stroke={color} strokeWidth={item.width || 0.3} />;
          default:
            return null;
        }
      })}
    </g>
  );
}

type Style = { view: ViewSpec; iso: IsoStyle };

export function CompareCanvas({ variant, other, packs, library, style }: { variant?: Variant; other?: Variant; packs: Packs; library: LibraryCabinet[]; style: Style }): ReactNode {
  const { image, dx, dy, turn } = compared.use();
  const url = useFileUrl(image || undefined);
  const mine = useMemo(() => (variant ? outline(variant, packs, library, style) : undefined), [variant, packs, library, style]);
  const theirs = useMemo(() => (other ? outline(other, packs, library, style) : undefined), [other, packs, library, style]);
  if (!mine) return null;
  const world: Box = {
    x: 0, y: 0, w: Math.max(mine.world.w, theirs?.world.w ?? 0), h: Math.max(mine.world.h, theirs?.world.h ?? 0),
  };
  return (
    <CanvasWell>
      <Surface world={world} fitKey={`compare-${variant?.id}-${other?.id}-${world.w}-${world.h}`} poseKey={`compare-${variant?.id}-${other?.id}`}>
        <SheetLayer>
          {url && <image href={url} x={0} y={0} width={world.w} height={world.h} opacity={0.35} />}
          <Lines items={mine.items} color="var(--color-sheetInk)" opacity={1} />
          {theirs && other !== variant && (
            <g
              transform={`translate(${dx / scale} ${dy / scale}) rotate(${turn} ${theirs.world.w / 2} ${theirs.world.h / 2})`}
              style={{ cursor: "grab" }}
              onPointerDown={(event) => {
                event.stopPropagation();
                const target = event.currentTarget;
                target.setPointerCapture(event.pointerId);
                const zoom = target.ownerSVGElement!.getScreenCTM()!.a;
                const from = { x: event.clientX, y: event.clientY, dx, dy };
                const move = (e: PointerEvent) => compared.set({ dx: from.dx + ((e.clientX - from.x) / zoom) * scale, dy: from.dy + ((e.clientY - from.y) / zoom) * scale });
                const up = () => {
                  removeEventListener("pointermove", move);
                  removeEventListener("pointerup", up);
                };
                addEventListener("pointermove", move);
                addEventListener("pointerup", up);
              }}
            >
              <rect x={0} y={0} width={theirs.world.w} height={theirs.world.h} fill="transparent" />
              <Lines items={theirs.items} color={flawColor} opacity={0.8} />
            </g>
          )}
        </SheetLayer>
      </Surface>
    </CanvasWell>
  );
}

/** What differs between two variants, cabinet by cabinet, as sentences. */
export function differences(a: Variant, b: Variant, packs: Packs, library: LibraryCabinet[]): string[] {
  const found: string[] = [];
  const zones = Math.max(a.zones.length, b.zones.length);
  for (let z = 0; z < zones; z++) {
    const za = a.zones[z], zb = b.zones[z];
    const row = (za ?? zb).name || t("draws.zone.default", z + 1);
    const sa = za ? parseSegments(za.segments) : [], sb = zb ? parseSegments(zb.segments) : [];
    for (let i = 0; i < Math.max(sa.length, sb.length); i++) {
      const name = (zone: typeof za, at: number) => cabinetTitle(cabinetFor(zone, at, library, packs.kitchen), packs.kitchen);
      if (!sa[i]) found.push(t("draws.compare.added", row, i + 1, name(zb, i), sb[i].width));
      else if (!sb[i]) found.push(t("draws.compare.removed", row, i + 1, name(za, i), sa[i].width));
      else {
        if (sa[i].width !== sb[i].width) found.push(t("draws.compare.width", row, i + 1, name(za, i), sa[i].width, sb[i].width));
        const ca = JSON.stringify([cabinetFor(za, i, library, packs.kitchen).kind, za.overrides[i]?.split, za.overrides[i]?.hinge, za.overrides[i]?.height, za.overrides[i]?.depth, sa[i].code]);
        const cb = JSON.stringify([cabinetFor(zb, i, library, packs.kitchen).kind, zb.overrides[i]?.split, zb.overrides[i]?.hinge, zb.overrides[i]?.height, zb.overrides[i]?.depth, sb[i].code]);
        if (ca !== cb) found.push(t("draws.compare.changed", row, i + 1, name(za, i), name(zb, i)));
      }
    }
  }
  return found;
}

/** Left lane: the works to compare against, then their variants. */
export function CompareList({ raws }: { raws: RawVariant[] }) {
  const { works } = w.useWork();
  const { work } = compared.use();
  const open = w.view.use().work;
  const { variants } = useOther(raws);
  const current = work || open;
  return (
    <>
      {works.map((entry) => (
        <LaneRow key={entry.name} icon="doc" label={entry.name} selected={entry.name === current} onClick={() => compared.set({ work: entry.name, letter: "" })} />
      ))}
      <Fold label={t("draws.variants")} note={variants.length}>
        {variants.map((v) => (
          <LaneRow key={v.id} letters={v.letter} label={t("draws.variant.name", v.letter)} selected={v.letter === (compared.get().letter || variants[0]?.letter)} onClick={() => compared.set({ letter: v.letter })} />
        ))}
      </Fold>
    </>
  );
}

/** Right lane: the differences as a work list, and the old plan as a picture behind. */
export function CompareDifferences({ variant, other, packs, library }: { variant?: Variant; other?: Variant; packs: Packs; library: LibraryCabinet[] }) {
  const { cleared, image, ...place } = compared.use();
  const list = useMemo(() => (variant && other && other !== variant ? differences(variant, other, packs, library) : []), [variant, other, packs, library]);
  const key = (text: string) => `${variant?.id}|${other?.id}|${text}`;
  const addPlan = async () => {
    const [file] = await pickFiles("image/*,application/pdf", false);
    const picture = file && (await pictureOf(file));
    if (!picture) return;
    const kept = await keepFile(picture);
    compared.set({ image: kept.id });
  };
  return (
    <>
      <Fold label={t("draws.compare.differences")} note={list.filter((text) => !cleared[key(text)]).length || undefined}>
        {!list.length && <Hint>{t(other && other !== variant ? "draws.compare.same" : "draws.compare.pick")}</Hint>}
        {list.map((text) => (
          <FieldRow key={text} label={text}>
            <Toggle on={!!cleared[key(text)]} label={t("draws.compare.clear")} onChange={(on) => compared.set((s) => ({ cleared: { ...s.cleared, [key(text)]: on } }))} />
          </FieldRow>
        ))}
      </Fold>
      <Fold label={t("draws.compare.place")}>
        <FieldRow label={t("draws.compare.dx")}>
          <NumberField label={t("draws.compare.dx")} value={Math.round(place.dx)} unit="mm" onCommit={(value) => compared.set({ dx: value ?? 0 })} />
        </FieldRow>
        <FieldRow label={t("draws.compare.dy")}>
          <NumberField label={t("draws.compare.dy")} value={Math.round(place.dy)} unit="mm" onCommit={(value) => compared.set({ dy: value ?? 0 })} />
        </FieldRow>
        <FieldRow label={t("draws.compare.turn")}>
          <NumberField label={t("draws.compare.turn")} value={place.turn} unit="°" onCommit={(value) => compared.set({ turn: value ?? 0 })} />
        </FieldRow>
        <Buttons>
          <TextButton icon="retry" onClick={() => compared.set({ dx: 0, dy: 0, turn: 0 })}>{t("draws.compare.reset")}</TextButton>
        </Buttons>
      </Fold>
      <Fold label={t("draws.compare.plan")}>
        <Buttons>
          <TextButton icon="attach" onClick={() => void addPlan()}>{t("draws.compare.addPlan")}</TextButton>
          {image && <TextButton onClick={() => compared.set({ image: "" })}>{t("draws.compare.removePlan")}</TextButton>}
        </Buttons>
      </Fold>
    </>
  );
}
