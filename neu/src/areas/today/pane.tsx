import { cx, Mark, Placeholder, SymbolButton } from "../../chrome/basics";
import { SectionHead } from "../../chrome/fields";
import { Lane } from "../../chrome/lane";
import { LaneRow, RichRow } from "../../chrome/lists";
import type { Area, LaneControl, Pane } from "../../core/area";
import { initials } from "../../core/format";
import { go } from "../../core/navigate";
import { createStore } from "../../core/store";
import { draws } from "../draws/model";
import { mail } from "../mail/model";
import { projects } from "../projects/model";
import { stash } from "../stash/model";
import "./today.css";

/** Which areas report to the start page, and which the user switched off. */
export const board = createStore("today", { off: [] as string[] });
const sources: Area[] = [];
export const reportToToday = (areas: Area[]) => sources.push(...areas.filter((a) => a.today));

const MAX = 6;

function useEverything() {
  mail.use();
  projects.use();
  stash.use();
  draws.use();
}

function Center({ control }: { control: LaneControl }) {
  const { off } = board.use();
  useEverything();
  const shown = sources.filter((s) => !off.includes(s.id));
  return (
    <Lane
      name="Heute"
      title={new Date().toLocaleDateString("de-DE", { weekday: "long", day: "numeric", month: "long" })}
      onFold={control.fold}
      tools={<SymbolButton icon={control.soloed ? "shrink" : "expand"} help="Nur diese Bahn" onClick={control.solo} />}
    >
      {!shown.length && <Placeholder text="Links wählen, was hier stehen soll." />}
      <div className="today">
        {shown.map((source) => {
          const entries = source.today!();
          return (
            <section key={source.id} className="today-card" aria-label={source.title}>
              <button className="today-head" onClick={() => go(source.id)}>
                <b>{source.title}</b>
                <span className="counter">{entries.length || ""}</span>
              </button>
              {!entries.length && <p className="muted today-empty">Nichts offen.</p>}
              {entries.slice(0, MAX).map((entry) => (
                <RichRow
                  key={entry.id}
                  mark={<Mark letters={initials(entry.detail || entry.title)} signal={entry.signal} />}
                  title={entry.title}
                  meta={<span className={cx(entry.signal && "flag")}>{entry.meta}</span>}
                  lines={[entry.detail]}
                  onClick={() => {
                    go(source.id);
                    entry.open();
                  }}
                />
              ))}
            </section>
          );
        })}
      </div>
    </Lane>
  );
}

function useTodayPane(): Pane {
  const { off } = board.use();
  useEverything();
  const toggle = (id: string) => board.set({ off: off.includes(id) ? off.filter((x) => x !== id) : [...off, id] });
  return {
    names: { left: "Karten", center: "Heute", right: "Zuletzt" },
    marks: { left: [], center: [], right: [] },
    render: (side, control) => {
      if (side === "center") return <Center control={control} />;
      if (side === "left")
        return (
          <Lane name="Karten" title="Heute" onFold={control.fold}>
            <SectionHead>Karten auf der Startseite</SectionHead>
            {sources.map((source) => (
              <LaneRow
                key={source.id}
                icon={off.includes(source.id) ? "eyeOff" : "eye"}
                label={source.title}
                count={source.today!().length}
                onClick={() => toggle(source.id)}
              />
            ))}
          </Lane>
        );
      const recent = projects.get().cards.slice().reverse();
      return (
        <Lane name="Zuletzt" title="Zuletzt offen" onFold={control.fold}>
          {!recent.length && <Placeholder text="Noch kein Projekt geöffnet." />}
          {recent.map((id) => {
            const project = projects.get().list.find((p) => p.id === id);
            return project ? (
              <LaneRow
                key={id}
                letters={initials(project.customer || project.title)}
                label={project.customer || project.title || project.name}
                onClick={() => go("projects")}
              />
            ) : null;
          })}
        </Lane>
      );
    },
  };
}

export const todayArea: Area = { id: "today", title: "Heute", group: "start", usePane: useTodayPane };
