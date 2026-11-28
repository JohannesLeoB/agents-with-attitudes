import { ReactNode } from "react";
import { Glyph } from "./basics";
import { showMenu } from "./menu";

export const FieldRow = ({ label, sub, children }: { label: string; sub?: string; children?: ReactNode }) =>
  <div className="field-row"><div className="field-label">{label}{sub && <small>{sub}</small>}</div><div className="field-value">{children}</div></div>;

export const ValueField = ({ value, prompt, onChange }: { value: string; prompt?: string; onChange: (v: string) => void }) =>
  <input className="value-field" defaultValue={value} placeholder={prompt} spellCheck={false}
         onKeyDown={e => { if (e.key === "Enter") e.currentTarget.blur(); if (e.key === "Escape") { e.currentTarget.value = value; e.currentTarget.blur(); } }}
         onBlur={e => e.target.value !== value && onChange(e.target.value)} />;

export const ValueText = ({ children }: { children: ReactNode }) => <span className="value-text">{children}</span>;

export const Toggle = ({ on, label, onChange }: { on: boolean; label: string; onChange: (v: boolean) => void }) =>
  <button role="switch" aria-checked={on} aria-label={label} className={on ? "toggle on" : "toggle"} onClick={() => onChange(!on)}><i /></button>;

export function Segmented<T extends string>({ options, value, onChange }: { options: [T, string][]; value: T; onChange: (v: T) => void }) {
  return <div className="segmented">{options.map(([id, label]) => <button key={id} className={id === value ? "on" : ""} onClick={() => onChange(id)}>{label}</button>)}</div>;
}

export function Choice<T extends string>({ options, value, onChange }: { options: [T, string][]; value: T; onChange: (v: T) => void }) {
  const label = options.find(([id]) => id === value)?.[1] ?? value;
  return (
    <button className="choice" onClick={e => showMenu(e, options.map(([id, name]) => ({ label: name, checked: id === value, run: () => onChange(id) })))}>
      {label}<Glyph icon="chevron" small />
    </button>
  );
}

export const BlockHead = ({ children }: { children: ReactNode }) => <h4 className="block-head">{children}</h4>;
export const BlockNote = ({ children }: { children: ReactNode }) => <p className="block-note">{children}</p>;
export const SectionHead = ({ children, note }: { children: ReactNode; note?: string }) => <div className="section-head">{children}{note && <span>{note}</span>}</div>;
