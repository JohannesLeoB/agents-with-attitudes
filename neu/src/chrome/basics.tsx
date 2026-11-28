import type { ComponentProps, MouseEvent, ReactNode } from "react";
import { ICONS, type Icon } from "../design/icons";
import "./basics.css";

export type { Icon };
export type Logo = { src: string; kind: "mark" | "wide" | "full"; ground?: string };

export const cx = (...names: (string | false | undefined)[]) => names.filter(Boolean).join(" ");

export const Glyph = ({ icon, small }: { icon: Icon; small?: boolean }) => (
  <svg className={cx("glyph", small && "small")} viewBox="0 0 16 16" aria-hidden="true">
    <path d={ICONS[icon]} />
  </svg>
);

type MarkProps = { icon?: Icon; letters?: string; logo?: Logo; filled?: boolean; signal?: boolean; color?: string };

export const Mark = ({ icon, letters, logo, filled, signal, color }: MarkProps) => (
  <span className={cx("mark", filled && "filled", signal && "signal")} style={{ background: logo?.ground ?? color }}>
    {logo ? <img className={logo.kind} src={logo.src} alt="" /> : icon ? <Glyph icon={icon} /> : letters}
  </span>
);

type SymbolProps = Omit<ComponentProps<"button">, "onClick"> & {
  icon: Icon;
  help: string;
  onClick?: (event: MouseEvent) => void;
  on?: boolean;
  signal?: boolean;
  bare?: boolean;
};

export const SymbolButton = ({ icon, help, onClick, on, signal, bare, ...rest }: SymbolProps) => (
  <button
    {...rest}
    className={cx("symbol", on && "on", signal && "signal", bare && "bare")}
    title={help}
    aria-label={help}
    aria-pressed={on}
    onClick={(event) => {
      event.stopPropagation();
      onClick?.(event);
    }}
  >
    <Glyph icon={icon} />
  </button>
);

type TextProps = {
  children: ReactNode;
  onClick?: (event: MouseEvent) => void;
  accent?: boolean;
  signal?: boolean;
  disabled?: boolean;
  icon?: Icon;
};

export const TextButton = ({ children, onClick, accent, signal, disabled, icon }: TextProps) => (
  <button className={cx("text-button", accent && "accent", signal && "signal")} disabled={disabled} onClick={onClick}>
    {icon && <Glyph icon={icon} small />}
    {children}
  </button>
);

export const Chip = ({
  children,
  icon,
  onClick,
  on,
}: {
  children: ReactNode;
  icon?: Icon;
  onClick?: (e: MouseEvent) => void;
  on?: boolean;
}) => (
  <span
    className={cx("chip", on && "on", !!onClick && "clickable")}
    role={onClick ? "button" : undefined}
    tabIndex={onClick ? 0 : undefined}
    onClick={
      onClick &&
      ((event) => {
        event.stopPropagation();
        onClick(event);
      })
    }
  >
    {icon && <Glyph icon={icon} small />}
    {children}
  </span>
);

export const Placeholder = ({ text, children }: { text: string; children?: ReactNode }) => (
  <div className="placeholder">
    <p>{text}</p>
    {children}
  </div>
);
