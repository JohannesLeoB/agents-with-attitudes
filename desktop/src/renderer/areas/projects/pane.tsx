import { type MouseEvent, useState } from "react";
import { cx, Glyph, Mark, Placeholder, SymbolButton } from "../../chrome";
import { Board } from "../../chrome";
import { SectionHead } from "../../chrome";
import { Lane, type StackCard, StackLane } from "../../chrome";
import { FacetList, RichRow, Tiles } from "../../chrome";
import { type MenuEntry, showMenu } from "../../chrome";
import type { Area, LaneControl, Pane } from "../../core/area";
import { useSignalReady } from "../../core/bridge";
import { daysBetween, initials, matches, shortDate } from "../../core/format";
import { go } from "../../core/store";
import { settings } from "../settings/model";
import { STARTS } from "../settings/form";
import { ProjectCard } from "./card";
import * as m from "./model";
import "./projects.css";
import { locale, t, tn } from "../../core/texts";

const isLate = (date?: string) => !!date && daysBetween(new Date(date), new Date()) > 0;

/** A addendum belongs to a project: the menu lists them, the one in front first, and the choice makes the addendum. */
const supplementMenu = (event: MouseEvent, button: HTMLElement) => {
  const front = m.projects.get().cards.at(-1);
  const list = m.projects.get().list.filter((p) => !p.archived);
  const ordered = [...list.filter((p) => p.id === front), ...list.filter((p) => p.id !== front)];
  showMenu({ ...event, type: "click", currentTarget: button, preventDefault() {}, stopPropagation() {} } as unknown as MouseEvent, ordered.map((p) => ({
    label: t("projects.supplementTo", [p.number, m.label(p)].filter(Boolean).join(" · ")),
    find: true,
    run: () => m.create("supplement", p),
  })));
};

const createMenu = (event: MouseEvent) => {
  const button = event.currentTarget as HTMLElement;
  showMenu(
    event,
    settings.get().form.starts.map((start) => ({
      label: STARTS[start],
      run: () => (start === "supplement" ? setTimeout(() => supplementMenu(event, button)) : m.create(start as "project" | "lead")),
    })),
  );
};

const commands = (project: m.Project): MenuEntry[] => [
  { label: t("settings.connector.usedBy.go"), run: () => m.openProject(project.id) },
  "separator",
  ...settings.get().form.phases.map((phase) => ({
    label: t("projects.phaseOf", phase),
    checked: project.phase === phase,
    run: () => m.setPhase(project.id, phase),
  })),
  "separator",
  { label: t("projects.action.supplement"), run: () => m.create("supplement", project) },
  { label: project.archived ? t("projects.archive.restore") : t("projects.action.archive"), run: () => m.archive(project.id) },
];

const nextDue = (p: m.Project) =>
  p.tasks.filter((t) => t.status !== "done" && t.due).sort((a, b) => a.due!.localeCompare(b.due!))[0];

const summary = (p: m.Project) => {
  const open = p.tasks.filter((t) => t.status !== "done").length;
  return [p.kind, p.number, open ? tn("projects.tasksOpenCount", open) : ""].filter(Boolean).join(" · ");
};

const face = (p: m.Project) => <Mark letters={initials(p.customer || p.title || "N")} />;

function ProjectList({ list, state }: { list: m.Project[]; state: m.ProjectsState }) {
  const phases = settings.get().form.phases;
  const front = state.cards.at(-1);
  if (!list.length) return <Placeholder text={t("projects.hierLiegtKeinProjekt")} />;
  if (state.view === "board") {
    const columns = [...phases, ...(list.some((p) => !phases.includes(p.phase)) ? [""] : [])];
    return (
      <Board
        current={front}
        move={(id, phase) => m.setPhase(id, phase)}
        columns={columns.map((phase) => ({
          id: phase,
          title: phase || t("projects.group.without", t("projects.group.phase")),
          cards: list
            .filter((p) => (phase ? p.phase === phase : !phases.includes(p.phase)))
            .map((p) => ({
              id: p.id,
              open: () => m.openProject(p.id),
              body: (
                <>
                  <b>{p.customer || t("projects.group.without", t("projects.group.customer"))}</b>
                  <span>{p.title}</span>
                  <small className={cx(isLate(nextDue(p)?.due) && "signal")}>{summary(p)}</small>
                </>
              ),
            })),
        }))}
      />
    );
  }
  if (state.view === "tiles")
    return (
      <Tiles
        entries={list.map((p) => ({
          id: p.id,
          mark: face(p),
          title: p.customer || t("projects.group.without", t("projects.group.customer")),
          meta: p.phase || t("projects.group.without", t("projects.group.phase")),
          text: p.title,
          current: p.id === front,
          onClick: () => m.openProject(p.id),
          onMenu: (event) => showMenu(event, commands(p)),
        }))}
      />
    );
  return (
    <>
      {list.map((p) => (
        <RichRow
          key={p.id}
          mark={face(p)}
          title={m.label(p)}
          meta={
            <>
              {p.favorite && <Glyph icon="pin" small />}
              {m.missing(p).length > 0 && <span className="flag">{t("projects.category.incomplete")}</span>}
              {p.phase}
            </>
          }
          lines={[summary(p), nextDue(p) && t("projects.nextUp", nextDue(p)!.title, shortDate(nextDue(p)!.due!))]}
          selected={p.id === front}
          onClick={() => m.openProject(p.id)}
          onMenu={(event) => showMenu(event, commands(p))}
        />
      ))}
    </>
  );
}

function TaskBoard() {
  const list = m.projects.use().list.filter((p) => !p.archived);
  return (
    <Board
      move={(key, status) => {
        const split = key.lastIndexOf("/");
        const [project, task] = [key.slice(0, split), key.slice(split + 1)];
        m.moveTask(project, task, status as m.Status);
      }}
      columns={m.STATUS.map(([status, title]) => ({
        id: status,
        title,
        cards: list
          .flatMap((p) => p.tasks.filter((t) => t.status === status).map((t) => ({ p, t })))
          .sort((a, b) => (a.t.due ?? "9999").localeCompare(b.t.due ?? "9999"))
          .map(({ p, t }) => ({
            id: `${p.id}/${t.id}`,
            open: () => m.openProject(p.id),
            body: (
              <>
                <span>{t.title}</span>
                <small className={cx(status !== "done" && isLate(t.due) && "signal")}>
                  {[p.customer, t.due && shortDate(t.due)].filter(Boolean).join(" · ")}
                </small>
              </>
            ),
          })),
      }))}
    />
  );
}

function Dates() {
  const dates = m.dated();
  if (!dates.length) return <Placeholder text={t("projects.keineTermine")} />;
  const months = [...new Set(dates.map((d) => d.date.slice(0, 7)))];
  return (
    <>
      {months.map((month) => (
        <div key={month} className="group">
          <SectionHead>
            {new Date(`${month}-01`).toLocaleDateString(locale, { month: "long", year: "numeric" })}
          </SectionHead>
          {dates
            .filter((d) => d.date.startsWith(month))
            .map((d) => (
              <RichRow
                key={d.id}
                mark={<Mark letters={String(Number(d.date.slice(8)))} signal={isLate(d.date)} />}
                title={d.title}
                meta={d.kind}
                lines={[m.label(d.project)]}
                onClick={() => m.openProject(d.project.id)}
              />
            ))}
        </div>
      ))}
    </>
  );
}

const SCOPE_TITLES: Record<string, string> = {
  all: t("area.projects"),
  incomplete: t("projects.category.incomplete"),
  tasks: t("projects.section.tasks"),
  dates: t("projects.field.dates"),
  archive: t("projects.scope.archive"),
};
const title = (scope: m.Scope) => (scope.startsWith("phase:") ? scope.slice(6) : SCOPE_TITLES[scope]);

function Center({ control }: { control: LaneControl }) {
  const state = m.projects.use();
  settings.use();
  const [needle, setNeedle] = useState<string | null>(null);
  const list = state.list.filter(
    (p) => m.inScope(p, state.scope) && (!needle || matches(needle, p.name, p.title, p.customer, p.kind, p.phase)),
  );
  const projectsShown = state.scope !== "tasks" && state.scope !== "dates";
  return (
    <Lane
      name={title(state.scope)}
      onFold={control.fold}
      head={
        needle !== null ? (
          <input
            autoFocus
            className="search"
            value={needle}
            placeholder={t("projects.search")}
            aria-label={t("projects.projekteSuchen")}
            onChange={(e) => setNeedle(e.target.value)}
            onKeyDown={(e) => e.key === "Escape" && setNeedle(null)}
          />
        ) : (
          <h2>
            <span>{title(state.scope)}</span>
            {projectsShown && <span className="counter">{list.length || ""}</span>}
          </h2>
        )
      }
      tools={
        <>
          {projectsShown && (
            <>
              <SymbolButton
                icon={needle === null ? "search" : "close"}
                help={t("projects.search")}
                onClick={() => setNeedle(needle === null ? "" : null)}
              />
              <SymbolButton
                icon={state.view === "board" ? "board" : state.view === "tiles" ? "grid" : "list"}
                help={t("projects.layout")}
                onClick={(event) =>
                  showMenu(
                    event,
                    (
                      [
                        ["list", t("projects.layout.list")],
                        ["tiles", t("projects.layout.tiles")],
                        ["board", t("projects.layout.board")],
                      ] as const
                    ).map(([id, label]) => ({
                      label,
                      checked: state.view === id,
                      run: () => m.projects.set({ view: id }),
                    })),
                  )
                }
              />
            </>
          )}
          <SymbolButton icon="plus" help={t("draws.layer.draw.new")} onClick={createMenu} />
          <SymbolButton icon={control.soloed ? "shrink" : "expand"} help={t("chrome.lane.solo")} onClick={control.solo} />
        </>
      }
    >
      {state.scope === "tasks" ? (
        <TaskBoard />
      ) : state.scope === "dates" ? (
        <Dates />
      ) : (
        <ProjectList list={list} state={state} />
      )}
    </Lane>
  );
}

function useProjectsPane(): Pane {
  useSignalReady();
  const state = m.projects.use();
  const { form } = settings.use();
  const count = (scope: m.Scope) => state.list.filter((p) => m.inScope(p, scope)).length;
  const scopes: { id: m.Scope; icon: "folder" | "alert" | "checkCircle" | "clock" | "archive" }[] = [
    { id: "all", icon: "folder" },
    { id: "tasks", icon: "checkCircle" },
    { id: "dates", icon: "clock" },
    { id: "incomplete", icon: "alert" },
    { id: "archive", icon: "archive" },
  ];
  const pick = (scope: m.Scope) => m.projects.set({ scope });
  return {
    names: { left: t("area.projects.lane.leading"), center: title(state.scope), right: t("area.projects.lane.trailing") },
    marks: {
      left: scopes.map((s) => ({
        id: s.id,
        icon: s.icon,
        help: title(s.id),
        on: state.scope === s.id,
        run: () => pick(s.id),
      })),
      center: [],
      right: [],
    },
    render: (side, control) => {
      if (side === "center") return <Center control={control} />;
      if (side === "left")
        return (
          <Lane name={t("draws.files.projects")} title={t("draws.files.projects")} onFold={control.fold}>
            <FacetList
              groups={[
                {
                  id: "scope",
                  facets: scopes.map((s) => ({
                    id: s.id,
                    icon: s.icon,
                    label: s.id === "all" ? t("settings.flows.connector.all") : title(s.id),
                    selected: state.scope === s.id,
                    count: s.id === "tasks" ? m.openTasks().length : s.id === "dates" ? m.dated().length : count(s.id),
                  })),
                },
                {
                  id: "phase",
                  heading: t("projects.form.phases"),
                  facets: form.phases.map((phase) => ({
                    id: `phase:${phase}`,
                    letters: phase.slice(0, 1),
                    label: phase,
                    selected: state.scope === `phase:${phase}`,
                    count: count(`phase:${phase}`),
                    onDrop: (event) => m.setPhase(event.dataTransfer.getData("text/plain"), phase),
                  })),
                },
              ]}
              onPick={(id) => pick(id as m.Scope)}
            />
          </Lane>
        );
      const cards: StackCard[] = state.cards.flatMap((id) => {
        const p = state.list.find((x) => x.id === id);
        if (!p) return [];
        return [
          {
            id,
            mark: face(p),
            title: p.customer || t("projects.group.without", t("projects.group.customer")),
            meta: p.title || p.number,
            menu: commands(p).slice(2),
            body: <ProjectCard project={p} />,
          },
        ];
      });
      return (
        <StackLane
          name={t("assistant.mention.project")}
          cards={cards}
          empty={t("projects.einProjektWahlenDann")}
          bring={m.openProject}
          close={m.closeProject}
          onFold={control.fold}
        />
      );
    },
  };
}

export const projectsArea: Area = {
  id: "projects",
  icon: "folder",
  usePane: useProjectsPane,
  search: (needle) =>
    m.projects
      .get()
      .list.filter((p) => matches(needle, p.name, p.title, p.customer, p.number, p.kind))
      .map((p) => ({
        id: p.id,
        title: m.label(p),
        detail: [p.phase, p.number].filter(Boolean).join(" · "),
        open: () => m.openProject(p.id),
      })),
  today: () =>
    m
      .openTasks()
      .filter(({ task }) => {
        const days = settings.get().todayDays;
        return task.due && (days === undefined || daysBetween(new Date(), new Date(task.due)) <= days);
      })
      .map(({ project, task }) => ({
        id: task.id,
        title: task.title,
        detail: m.label(project),
        meta: shortDate(task.due!),
        signal: isLate(task.due),
        open: () => {
          go("projects");
          m.openProject(project.id);
        },
      })),
};
