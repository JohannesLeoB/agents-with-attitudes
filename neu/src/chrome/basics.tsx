import { MouseEvent, ReactNode } from "react";
import { ICONS, Icon } from "../design/icons";

export type { Icon };

export const Glyph = ({ icon, small }: { icon: Icon; small?: boolean }) =>
  <svg className={small ? "glyph small" : "glyph"} viewBox="0 0 16 16"><path d={ICONS[icon]} /></svg>;

const SKIP = new Set(["ii", "iii", "iv", "jr", "sr", "de", "la", "del", "y", "von", "van", "der", "den", "da", "di", "du",
  "prof", "dr", "dr.-ing", "dipl.-ing", "dipl", "ing", "mag", "med", "herr", "frau", "mr", "mrs", "ms",
  "gmbh", "mbh", "ag", "kg", "co", "ohg", "gbr", "ug", "e.k", "e.v", "se", "ltd", "inc", "llc", "plc", "sa"]);

export const initials = (name: string) => {
  const words = name.replace(/\([^)]*\)?|\[[^\]]*\]?|["'“”„«»]/g, " ").split(/\s+/)
    .filter(w => /\p{L}/u.test(w) && !SKIP.has(w.toLowerCase().replace(/[.,]+$/, "")));
  if (!words.length) return "";
  const face = (w: string) => /\p{L}/u.exec(w)![0].toUpperCase();
  return words.length > 1 ? face(words[0]) + face(words[words.length - 1]) : face(words[0]);
};

export type Logo = { src: string; kind: "mark" | "wide" | "full"; ground?: string };

export const Mark = ({ icon, letters, logo, filled }: { icon?: Icon; letters?: string; logo?: Logo; filled?: boolean }) =>
  <span className={filled ? "mark filled" : "mark"} style={logo?.ground ? { background: logo.ground } : undefined}>{logo ? <img className={logo.kind} src={logo.src} alt="" /> : icon ? <Glyph icon={icon} /> : letters}</span>;

type SymbolProps = { icon: Icon; help: string; onClick?: (e: MouseEvent) => void; on?: boolean; signal?: boolean; filled?: boolean; disabled?: boolean };

export const SymbolButton = ({ icon, help, onClick, on, signal, filled, disabled }: SymbolProps) =>
  <button className={["symbol", on && "on", signal && "signal", filled && "filled"].filter(Boolean).join(" ")} title={help} aria-label={help} disabled={disabled}
          onClick={e => { e.stopPropagation(); onClick?.(e); }}><Glyph icon={icon} /></button>;

export const TextButton = ({ children, onClick, accent, signal, disabled }: { children: ReactNode; onClick?: () => void; accent?: boolean; signal?: boolean; disabled?: boolean }) =>
  <button className={["text-button", accent && "accent", signal && "signal"].filter(Boolean).join(" ")} disabled={disabled} onClick={onClick}>{children}</button>;

export const Placeholder = ({ text }: { text: string }) => <p className="placeholder">{text}</p>;
