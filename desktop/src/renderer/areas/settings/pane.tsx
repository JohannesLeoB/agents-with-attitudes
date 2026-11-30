import { Mark, SymbolButton } from "../../chrome";
import { SectionHead } from "../../chrome";
import { Lane, StackLane } from "../../chrome";
import { FacetList, RichRow, Tiles } from "../../chrome";
import type { Area, Pane } from "../../core/area";
import { useSignalReady } from "../../core/bridge";
import { matches } from "../../core/format";
import { notify } from "../../core/notices";
import { onTop, without } from "../../core/store";
import { t } from "../../core/texts";
import { account as mailAccount } from "../mail/model";
import { addDataset, stash } from "../stash/model";
import { SettingsCard } from "./cards";
import { checkConnection, connections, statusText } from "../../core/connectors";
import { data as assistantData } from "../assistant/model";
import { CONNECTORS, Entry, GROUPS, groupName } from "./entries";
import { STARTS, fieldName, required, sectionName } from "./form";
import { openSettings, settings } from "./model";

type State = ReturnType<typeof settings.get>;

/** The state of the two connections that are a key of the assistant (Claude, GitHub), from what the main process says is kept. */
function keyMeta(id: string): string | undefined {
  const keys = assistantData.get().keys;
  if (id !== "claude" && id !== "github") return undefined;
  return keys && keys[id] !== "none" ? t("settings.link.connected") : t("settings.link.notConnected");
}

function entries(s: State, live = connections.get().list): Entry[] {
  const accountEntry: Entry = {
    id: "mailaccount",
    title: mailAccount().account,
    text: mailAccount().account,
    meta: t("settings.link.connected"),
    section: t("settings.mailboxes.head"),
  };
  const add: Entry = { id: "addaccount", title: t("settings.accounts.add"), text: "", add: true };
  switch (s.group) {
    case "me":
      return [
        { id: "profile", title: t("settings.section.profile"), text: t("settings.section.profile.detail"), meta: s.profile.name },
        {
          id: "appearance",
          title: t("settings.section.appearance"),
          text: t("settings.section.appearance.detail"),
          meta: t(`settings.appearance.${s.appearance}`),
        },
        {
          id: "lock",
          title: t("settings.section.lock"),
          text: t("settings.section.lock.detail"),
          meta: s.lock ? t("settings.lock.on") : t("settings.lock.off"),
        },
        {
          id: "paper",
          title: t("settings.section.paper"),
          text: t("settings.section.paper.detail"),
          meta: t(`settings.paper.${s.paper}`),
        },
        { id: "account", title: t("settings.section.account"), text: t("settings.section.account.detail"), meta: t("settings.integrationen") },
      ];
    case "company":
      return [{ id: "company", title: s.company.name || t("settings.group.company"), text: s.company.address }];
    case "connections":
      return [
        ...CONNECTORS.map((c) => ({ ...c, meta: keyMeta(c.id) ?? statusText(live.find((state) => state.id === c.id)) })),
        ...(mailAccount().id ? [{ ...accountEntry, section: t("settings.mailAccounts.head") }] : []),
        { ...add, section: t("settings.mailAccounts.head") },
        ...s.assistantMcp.map((server) => ({ id: `mcp:${server.id}`, title: server.name || t("assistant.mcp.unnamed"), text: server.transport === "http" ? server.url : server.command, meta: t("assistant.mcp.name.short"), section: t("assistant.mcp.head") })),
        { id: "addmcp", title: t("assistant.mcp.add"), text: "", add: true, section: t("assistant.mcp.head") },
      ];
    case "mail":
      return [
        { id: "mailboxes", title: t("settings.section.allMailboxes"), text: t("settings.section.allMailboxes.detail") },
        { id: "templates", title: t("settings.section.templates"), text: t("settings.section.templates.detail") },
        ...(mailAccount().id ? [accountEntry] : []),
        { ...add, section: t("settings.mailboxes.head") },
      ];
    case "projects": {
      const folders = t("settings.projects.folders");
      const section = t("projects.form.form");
      const note = t("settings.projects.form.detail");
      const on = (n: number, of: number) => t("settings.form.on", n, of);
      const named = required(s.form)
        .filter((x) => s.form.complete.includes(x.id))
        .map((x) => x.name);
      return [
        { id: "folder", title: t("settings.section.projectFolder"), text: t("settings.projectFolder.mac"), section: folders },
        { id: "scheme", title: t("settings.section.folderScheme"), text: t("settings.section.folderScheme.detail"), section: folders },
        {
          id: "form:starts",
          title: t("settings.section.formStarts"),
          text: s.form.starts.map((x) => STARTS[x]).join(", "),
          meta: on(s.form.starts.length, 3),
          section,
          note,
        },
        {
          id: "form:phases",
          title: t("projects.form.phases"),
          text: s.form.phases.join(", "),
          meta: String(s.form.phases.length),
          section,
          note,
        },
        {
          id: "form:kinds",
          title: t("projects.form.kinds"),
          text: s.form.kinds.join(", "),
          meta: String(s.form.kinds.length),
          section,
          note,
        },
        {
          id: "form:complete",
          title: t("settings.section.formComplete"),
          text: named.join(", "),
          meta: String(named.length),
          section,
          note,
        },
        ...s.form.sections.map((x) => ({
          id: `form:${x.id}`,
          title: sectionName(x.id),
          text: x.fields
            .filter((f) => f.on)
            .map(fieldName)
            .join(", "),
          meta: on(x.fields.filter((f) => f.on).length, x.fields.length),
          section,
          note,
        })),
      ];
    }
    case "areas":
      return stash
        .get()
        .datasets.map((d) => ({ id: `area:${d.id}`, title: d.name, text: t("settings.eintrage2", d.items.length) }));
    default:
      return [
        { id: "places", title: t("settings.section.places"), text: t("settings.places.earth") },
        { id: "flows", title: t("settings.section.dataFlows"), text: t("settings.section.dataFlows.detail") },
        { id: "assistant", title: t("settings.section.assistant"), text: t("settings.section.assistant.detail") },
        { id: "about", title: t("settings.section.about"), text: t("settings.versionBau") },
      ];
  }
}

const find = (s: State, id: string) => GROUPS.flatMap(([group]) => entries({ ...s, group })).find((e) => e.id === id);

const open = (id: string) => settings.set((s) => ({ open: onTop(s.open, id) }));
const close = (id: string) => settings.set((s) => ({ open: without(s.open, id) }));
const pick = (group: string) => settings.set({ group });
const face = (e: Entry) => (
  <Mark icon={e.add ? "plus" : undefined} logo={e.logo} letters={e.title.slice(0, 1).toUpperCase()} />
);

function useSettingsPane(): Pane {
  useSignalReady();
  const s = settings.use();
  const live = connections.use().list;
  assistantData.use();
  stash.use();
  const list = entries(s, live);
  const tiles = s.tiles[s.group] ?? false;
  const sections = [...new Set(list.map((e) => e.section ?? ""))];
  const front = s.open[s.open.length - 1];
  const newArea = () => {
    addDataset("plain", t("stash.area.new"));
    open(`area:${stash.get().current}`);
  };
  const all: Entry[] =
    s.group === "areas" ? [...list, { id: "newarea", title: t("stash.area.new"), text: "", add: true }] : list;
  if (s.group === "areas") sections.splice(0, sections.length, "");
  const run = (e: Entry) => (e.id === "newarea" ? newArea() : open(e.id));

  return {
    names: { left: t("area.settings"), center: groupName(s.group), right: t("area.settings.lane.cards") },
    marks: {
      left: GROUPS.map(([id, icon]) => ({ id, icon, help: groupName(id), on: id === s.group, run: () => pick(id) })),
      center: [],
      right: [],
    },
    render: (side, control) => {
      if (side === "left")
        return (
          <Lane name={t("area.settings")} title={t("area.settings")} onFold={control.fold}>
            <FacetList groups={[{ id: "groups", facets: GROUPS.map(([id, icon]) => ({ id, icon, label: groupName(id), selected: id === s.group })) }]} onPick={pick} />
          </Lane>
        );
      if (side === "center")
        return (
          <Lane
            name={groupName(s.group)}
            onFold={control.fold}
            head={
              <>
                <h2>{groupName(s.group)}</h2>
                {s.group === "areas" && (
                  <SymbolButton
                    icon="save"
                    help={t("settings.ausKassette")}
                    onClick={() => notify(t("settings.imNeuenBauNoch"))}
                  />
                )}
              </>
            }
            tools={
              <>
                <SymbolButton
                  icon="grid"
                  help={t("projects.layout.tiles")}
                  on={tiles}
                  onClick={() => settings.set({ tiles: { ...s.tiles, [s.group]: !tiles } })}
                />
                <SymbolButton
                  icon={control.soloed ? "shrink" : "expand"}
                  help={t("chrome.lane.solo")}
                  onClick={control.solo}
                />
              </>
            }
          >
            {sections.map((section) => {
              const part = all.filter((e) => s.group === "areas" || (e.section ?? "") === section);
              return (
                <div key={section} className="group">
                  {section && <SectionHead note={part[0]?.note}>{section}</SectionHead>}
                  {tiles ? (
                    <Tiles
                      entries={part.map((e) => ({
                        id: e.id,
                        mark: face(e),
                        title: e.title,
                        meta: e.meta ?? (s.group === "areas" ? e.text : undefined),
                        text: s.group === "areas" ? undefined : e.text,
                        add: e.add,
                        current: e.id === front,
                        onClick: () => run(e),
                      }))}
                    />
                  ) : (
                    part.map((e) => (
                      <RichRow
                        key={e.id}
                        mark={face(e)}
                        title={e.title}
                        meta={e.meta}
                        lines={e.add || !e.text ? [] : [e.text]}
                        selected={e.id === front}
                        onClick={() => run(e)}
                      />
                    ))
                  )}
                </div>
              );
            })}
          </Lane>
        );
      const cards = s.open.flatMap((id) => {
        const e = find(s, id);
        const connect = CONNECTORS.some((c) => c.id === id) && id !== "github" && id !== "claude";
        return e
          ? [
              {
                id,
                mark: face(e),
                title: e.title,
                meta: e.meta,
                tools: connect && live.some((state) => state.id === id) && <SymbolButton icon="plug" help={t("settings.action.check")} onClick={() => void checkConnection(id)} />,
                body: <SettingsCard id={id} />,
              },
            ]
          : [];
      });
      return (
        <StackLane
          name={t("settings.karten")}
          cards={cards}
          empty={t("settings.detail.none")}
          bring={open}
          close={close}
          onFold={control.fold}
        />
      );
    },
  };
}

export const settingsArea: Area = {
  id: "settings",
  icon: "system",
  usePane: useSettingsPane,
  search: (needle) =>
    GROUPS.flatMap(([group]) =>
      entries({ ...settings.get(), group })
        .filter((e) => !e.add && matches(needle, e.title, e.text))
        .map((e) => ({
          id: `${group}:${e.id}`,
          title: e.title,
          detail: groupName(group),
          open: () => openSettings(group, e.id),
        })),
    ),
};
