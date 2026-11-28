import { bounds, type Shape } from "./shapes";

const DOT = 16;

function Dot({ x, y, origin }: { x: number; y: number; origin: string }) {
  if (origin === "measured") return <circle cx={x} cy={y} r={DOT} className="dot full" />;
  if (origin === "estimated") return <circle cx={x} cy={y} r={DOT} className="dot" />;
  return (
    <>
      <circle cx={x} cy={y} r={DOT} className="dot" />
      <path className="dot full" d={`M${x},${y - DOT} a${DOT},${DOT} 0 0,0 0,${2 * DOT} z`} />
    </>
  );
}

function Piece({ shape, selected, pick }: { shape: Shape; selected: string | null; pick?: (id: string) => void }) {
  switch (shape.kind) {
    case "rect":
      return (
        <rect
          x={shape.x}
          y={-shape.y - shape.h}
          width={shape.w}
          height={shape.h}
          className={[
            shape.thick && "thick",
            shape.dash && "dash",
            shape.id && shape.id === selected && "selected",
            shape.id && pick && "pick",
          ]
            .filter(Boolean)
            .join(" ")}
          style={shape.fill ? { fill: shape.fill } : undefined}
          onClick={
            shape.id && pick
              ? (event) => {
                  event.stopPropagation();
                  pick(shape.id!);
                }
              : undefined
          }
        />
      );
    case "line":
      return (
        <line
          x1={shape.x1}
          y1={-shape.y1}
          x2={shape.x2}
          y2={-shape.y2}
          className={[shape.thick && "thick", shape.dash && "dash"].filter(Boolean).join(" ")}
        />
      );
    case "text":
      return (
        <text x={shape.x} y={-shape.y} className={shape.size === "title" ? "title" : ""}>
          {shape.text}
        </text>
      );
    case "dimension": {
      const { from, to, at, vertical, value, origin } = shape;
      const mid = (from + to) / 2;
      const [x1, y1, x2, y2] = vertical ? [at, -from, at, -to] : [from, -at, to, -at];
      const tick = (x: number, y: number) => <line x1={x - 28} y1={y + 28} x2={x + 28} y2={y - 28} />;
      return (
        <g className="dimension">
          <line x1={x1} y1={y1} x2={x2} y2={y2} />
          {tick(x1, y1)}
          {tick(x2, y2)}
          <text transform={vertical ? `translate(${at - 40} ${-mid}) rotate(-90)` : `translate(${mid} ${-at - 35})`}>
            {value}
          </text>
          <Dot x={vertical ? at + 55 : mid} y={vertical ? -mid : -at + 55} origin={origin} />
        </g>
      );
    }
  }
}

export function Drawing({
  shapes,
  selected = null,
  pick,
  label,
}: {
  shapes: Shape[];
  selected?: string | null;
  pick?: (id: string) => void;
  label: string;
}) {
  const b = bounds(shapes);
  const pad = 160;
  return (
    <svg
      className="drawing"
      role="img"
      aria-label={label}
      viewBox={`${b.x - pad} ${-(b.y + b.h) - pad} ${b.w + 2 * pad} ${b.h + 2 * pad}`}
    >
      {shapes.map((shape, index) => (
        <Piece key={index} shape={shape} selected={selected} pick={pick} />
      ))}
    </svg>
  );
}
