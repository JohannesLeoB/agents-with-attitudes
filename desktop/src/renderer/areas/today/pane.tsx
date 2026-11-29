import { cx, Mark, Placeholder, SymbolButton } from "../../chrome";
import { SectionHead } from "../../chrome";
import { Lane } from "../../chrome";
import { LaneRow, RichRow } from "../../chrome";
import type { Area, LaneControl, Listed, Pane } from "../../core/area";
import { useSignalReady } from "../../core/bridge";
import { initials } from "../../core/format";
import { go } from "../../core/navigate";
import { createStore } from "../../core/store";
import { drafts } from "../draws/drafts";
import { mail } from "../mail/model";
import { openProject, projects } from "../projects/model";
import { stash } from "../stash/model";
import "./today.css";
import { locale, t } from "../../core/texts";

/** Which areas report to the start page, and which the user switched off. */
export const board = createStore("today", { off: [] as string[] });
const sources: Listed[] = [];
export const reportToToday = (areas: Listed[]) => sources.push(...areas.filter((a) => a.today));

function useEverything() {
  mail.use();
  projects.use();
  stash.use();
  drafts.use();
}

function Center({ control }: { control: LaneControl }) {
  const { off } = board.use();
  useEverything();
  const shown = sources.filter((s) => !off.includes(s.id));
  return (
    <Lane
      name={t("assistant.area.group.today")}
      title={new Date().toLocaleDateString(locale, { weekday: "long", day: "numeric", month: "long" })}
      onFold={control.fold}
      tools={<SymbolButton icon={control.soloed ? "shrink" : "expand"} help={t("chrome.lane.solo")} onClick={control.solo} />}
    >
      {!shown.length && <Placeholder text={t("today.linksWahlenWasHier")} />}
      <div className="today">
        {shown.map((source) => {
          const entries = source.today!();
          return (
            <section key={source.id} className="today-card" aria-label={source.title}>
              <button className="today-head" onClick={() => go(source.id)}>
                <b>{source.title}</b>
                <span className="counter">{entries.length || ""}</span>
              </button>
              {!entries.length && <p className="muted today-empty">{t("today.nichtsOffen")}</p>}
              {entries.map((entry) => (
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
  useSignalReady()
  const { off } = board.use();
  useEverything();
  const toggle = (id: string) => board.set({ off: off.includes(id) ? off.filter((x) => x !== id) : [...off, id] });
  return {
    names: { left: t("today.karten"), center: t("area.today"), right: t("today.zuletzt") },
    marks: { left: [], center: [], right: [] },
    render: (side, control) => {
      if (side === "center") return <Center control={control} />;
      if (side === "left")
        return (
          <Lane name={t("today.karten")} title={t("assistant.area.group.today")} onFold={control.fold}>
            <SectionHead>{t("today.kartenAufDerStartseite")}</SectionHead>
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
        <Lane name={t("today.zuletzt")} title={t("settings.start.lastOpen")} onFold={control.fold}>
          {!recent.length && <Placeholder text={t("today.nochKeinProjektGeoffnet")} />}
          {recent.map((id) => {
            const project = projects.get().list.find((p) => p.id === id);
            return project ? (
              <LaneRow
                key={id}
                letters={initials(project.customer || project.title)}
                label={project.customer || project.title || project.name}
                onClick={() => {
                  go("projects");
                  openProject(id);
                }}
              />
            ) : null;
          })}
        </Lane>
      );
    },
  };
}

export const todayArea: Area = { id: "today", icon: "clock", usePane: useTodayPane };
