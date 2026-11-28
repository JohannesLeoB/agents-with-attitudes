import { ReactNode, useState } from "react";
import { Icon, SymbolButton } from "./basics";

type LaneProps = { title?: ReactNode; count?: number; head?: ReactNode; tools?: ReactNode; foot?: ReactNode; children: ReactNode; onFold: () => void; name: string };

export function Lane({ title, count, head, tools, foot, children, onFold, name }: LaneProps) {
  const [scrolled, setScrolled] = useState(false);
  return (
    <section className="lane" aria-label={name}>
      <header className={scrolled ? "lane-head scrolled" : "lane-head"}>
        {head ?? (title !== undefined && <h2>{title}{!!count && <span className="counter">{count}</span>}</h2>)}
        <span className="spacer" />
        {tools}
        <SymbolButton icon="minus" help={`${name} einklappen`} onClick={onFold} />
      </header>
      <div className="lane-scroll" onScroll={e => setScrolled(e.currentTarget.scrollTop > 0)}>{children}</div>
      {foot}
    </section>
  );
}

export const Rail = ({ marks, name, onOpen }: { marks: { id: string; icon: Icon; help: string; on?: boolean; run: () => void }[]; name: string; onOpen: () => void }) =>
  <section className="lane rail" aria-label={name}>
    <SymbolButton icon="chevron" help={`${name} ausklappen`} onClick={onOpen} />
    {marks.map(m => <SymbolButton key={m.id} icon={m.icon} help={m.help} on={m.on} onClick={m.run} />)}
  </section>;
