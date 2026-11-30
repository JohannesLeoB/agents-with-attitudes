// The plan sheet of a variant as a picture: the sheet code of the Draws area (planSheet) drawn as SVG markup, for pictures the assistant makes and for the area itself.
import { renderToStaticMarkup } from "react-dom/server";
import raw from "@resources/draws_setup.json";
import { SheetLayer } from "../../chrome";
import { language } from "../../core/texts";
import { catalogueTypes } from "./catalogue";
import type { SheetItem } from "./composer";
import { decodeVariant } from "./model";
import { packLibrary } from "./plan";
import { loadPacks } from "./setup";
import { defaultStyle, planSheet, sheetAt } from "./sheet";
import type { RawVariant } from "./edits";

export function SheetItems({ items }: { items: SheetItem[] }) {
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

const packs = loadPacks();
const library = packLibrary(packs.kitchen, catalogueTypes(language));
const style = defaultStyle(packs, (raw as { look: { azimuth: number; tilt: number } }).look);

/** The plan sheet of a variant (the layout and scale the area starts with) as an SVG document, sized in millimetres like the paper. */
export function planSvg(variant: RawVariant, format = ""): string {
  const sheet = sheetAt(packs, format);
  const drawn = planSheet(decodeVariant(variant), { ...packs, sheet }, library, { layout: packs.layouts[0].id, style, dimensions: true, date: new Date() });
  return renderToStaticMarkup(
    <svg xmlns="http://www.w3.org/2000/svg" viewBox={`0 0 ${sheet.width} ${sheet.height}`} width={`${sheet.width}mm`} height={`${sheet.height}mm`}>
      <SheetItems items={drawn.items} />
    </svg>,
  );
}
