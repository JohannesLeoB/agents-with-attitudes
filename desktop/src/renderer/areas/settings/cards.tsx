import { type ReactNode, useEffect, useState } from "react";
import { showMenu, SymbolButton, TextButton } from "../../chrome";
import {
  AddRow,
  BlockHead,
  BlockNote,
  Buttons,
  Choice,
  FieldRow,
  Segmented,
  SecretField,
  Toggle,
  ValueField,
  ValueText,
} from "../../chrome";
import { lockSetPasscode, projectsChooseFolder, projectsRoot } from "../../core/bridge";
import * as locking from "../../core/lock";
import { exportFile } from "../../core/files";
import { PAPERS, TURNS } from "../../core/paper";
import { listedAreas } from "../../core/area";
import { go } from "../../core/store";
import { fail, notify } from "../../core/notices";
import { readNumber, today } from "../../../shared/basics";
import { t } from "../../core/texts";
import { mail } from "../mail/model";
import { loadProjects, projects } from "../projects/model";
import { changeDataset, stash } from "../stash/model";
import { drafts } from "../draws/drafts";
import { account } from "../mail/model";
import { AddMcpCard, AssistantCard, ClaudeCredential, GithubCard, McpCard } from "./assistant";
import { CONNECTORS } from "./entries";
import { ConnectorCard } from "./connection";
import { ProjectForm, STARTS, fieldName, required } from "./form";
import pkg from "../../../../package.json";
import { GAITS, LOCK_DELAYS, UNDO_SENDS, loadSettings, settings, undoSeconds } from "./model";
import {
  addFolder,
  assignRole,
  dangling,
  indentFolder,
  lines,
  outdentFolder,
  paths,
  removeFolder,
  renameFolder,
  ROLES,
  removeRole,
  renameRole,
  shownRoles,
} from "./scheme";

/** The options, plus the stored value when it is none of them: what is stored is shown as it is. */
const shown = (options: [string, string][], value: string): [string, string][] =>
  options.some(([id]) => id === value) ? options : [...options, [value, value]];

const exportAll = () =>
  exportFile(
    `alfa-daten-${today()}.json`,
    JSON.stringify(
      { settings: settings.get(), mail: mail.get(), projects: projects.get(), stash: stash.get(), draws: drafts.get() },
      null,
      1,
    ),
  );

/** The lock: the switch, the delay, the passcode for where Touch ID is not there, and locking at once. */
function LockCard() {
  const s = settings.use();
  const means = locking.lock.use();
  const [old, setOld] = useState("");
  // A passcode that is set is changed or removed only with the old one.
  const setPasscode = async (code: string) => {
    const result = await lockSetPasscode(code, old);
    if (result.error) fail(t(result.error.key, ...result.error.args));
    else setOld("");
    await locking.refresh();
  };
  const unlockable = means.touchID || means.passcode;
  return (
    <>
      <FieldRow label={t("settings.lock.label")} sub={s.lock && !unlockable ? t("shell.lock.passcode.needed") : t("shell.lock.sub")}>
        <Toggle label={t("settings.lock.label")} on={s.lock} onChange={(v) => settings.set({ lock: v })} />
      </FieldRow>
      {s.lock && (
        <FieldRow label={t("settings.lock.after")}>
          <Choice
            value={s.lockDelay}
            onChange={(v) => settings.set({ lockDelay: v })}
            options={shown(
              LOCK_DELAYS.map((k) => [k, t(`settings.lock.delay.${k}`)]),
              s.lockDelay,
            )}
          />
        </FieldRow>
      )}
      {means.passcode && (
        <FieldRow label={t("shell.lock.passcode.old")}>
          <ValueField single type="password" label={t("shell.lock.passcode.old")} value={old} onChange={setOld} />
        </FieldRow>
      )}
      <FieldRow label={t("shell.lock.passcode.label")} sub={t("shell.lock.passcode.sub")}>
        <SecretField stored={means.passcode} prompt={t("shell.lock.passcode.prompt")} label={t("shell.lock.passcode.label")} onCommit={(code) => void setPasscode(code)} />
        {means.passcode && <TextButton onClick={() => void setPasscode("")}>{t("shell.lock.passcode.remove")}</TextButton>}
      </FieldRow>
      <FieldRow label={t("shell.lock.now")}>
        <TextButton disabled={!unlockable} onClick={locking.lockNow}>
          {t("shell.lock.now")}
        </TextButton>
      </FieldRow>
    </>
  );
}

/** The folder the app resolved: from the Swift app's bookmark, else the folder chosen here; the folder dialog changes it. */
function useFolder() {
  const [root, setRoot] = useState<Awaited<ReturnType<typeof projectsRoot>>>();
  const read = () => void projectsRoot().then(setRoot).catch(() => setRoot({ source: "none" }));
  useEffect(read, []);
  const choose = async () => {
    const result = await projectsChooseFolder();
    if (result.error) return void fail(t(result.error.key, ...result.error.args));
    if (!result.path) return;
    await loadSettings(false);
    await loadProjects();
    read();
  };
  return { root, choose };
}

/** Where alfa_earth lives: the folder everything the user touches is kept in. */
function EarthPlace() {
  const { root, choose } = useFolder();
  if (!root) return null;
  return (
    <FieldRow label={t("settings.places.earth")}>
      <ValueText>{root.path ?? t("projects.app.noRoot")}</ValueText>
      <TextButton onClick={() => void choose()}>{t("settings.projectFolder.choose")}</TextButton>
    </FieldRow>
  );
}

/** The project folder: the same folder. It can be chosen here with the folder dialog. */
function ProjectFolder() {
  const { root, choose } = useFolder();
  const days = settings.use().todayDays;
  if (!root) return null;
  return (
    <>
      <FieldRow label={t("settings.projectFolder.mac")}>
        <ValueText>{root.path ?? t("projects.app.noRoot")}</ValueText>
        <TextButton onClick={() => void choose()}>{t("settings.projectFolder.choose")}</TextButton>
      </FieldRow>
      {root.source !== "none" && <BlockNote>{t(`settings.projectFolder.from.${root.source}`)}</BlockNote>}
      <FieldRow label={t("settings.today.days")} sub={t("settings.today.days.sub")}>
        <ValueField
          label={t("settings.today.days")}
          value={days === undefined ? "" : String(days)}
          onChange={(v) => {
            // Empty means none; any number is taken, decimals included.
            const days = v.trim() ? readNumber(v, { kind: "guess" }) : undefined;
            if (!v.trim() || days !== undefined) settings.set({ todayDays: days });
          }}
        />
      </FieldRow>
    </>
  );
}

export function SettingsCard({ id }: { id: string }): ReactNode {
  const s = settings.use();
  const set = settings.set;
  const field = (scope: "profile" | "company", key: string, label: string, prompt?: string) => (
    <FieldRow label={label}>
      <ValueField
        label={label}
        value={String((s[scope] as Record<string, unknown>)[key] ?? "")}
        prompt={prompt}
        onChange={(v) => set({ [scope]: { ...s[scope], [key]: v } })}
      />
    </FieldRow>
  );

  if (id === "profile")
    return (
      <>
        {(["name", "role", "code", "phone"] as const).map((k) => (
          <div key={k}>{field("profile", k, t(`settings.identity.${k}`))}</div>
        ))}
        <FieldRow label={t("settings.identity.birthdays")}>
          <Toggle
            label={t("settings.identity.birthdays")}
            on={s.profile.birthdays}
            onChange={(v) => set({ profile: { ...s.profile, birthdays: v } })}
          />
        </FieldRow>
      </>
    );
  if (id === "company")
    return (
      <>
        {(["name", "address", "phone", "web", "mail"] as const).map((k) => (
          <div key={k}>
            {field("company", k, t(`settings.company.row.${k}`), t(`settings.company.row.${k}.prompt`))}
          </div>
        ))}
      </>
    );
  if (id === "appearance")
    return (
      <>
        <FieldRow label={t("settings.appearance.label")}>
          <Segmented
            value={s.appearance}
            onChange={(v) => set({ appearance: v })}
            options={shown(
              [
                ["system", t("settings.appearance.system")],
                ["light", t("settings.appearance.light")],
                ["dark", t("settings.appearance.dark")],
              ],
              s.appearance,
            )}
          />
        </FieldRow>
        <FieldRow label={t("settings.gait.label")}>
          <Segmented
            value={s.motion}
            onChange={(v) => set({ motion: v })}
            options={shown(
              GAITS.map((k) => [k, t(`settings.gait.${k}`)]),
              s.motion,
            )}
          />
        </FieldRow>
        <FieldRow label={t("settings.start.label")}>
          <Choice
            value={s.start}
            onChange={(v) => set({ start: v })}
            options={shown(
              [["lastOpen", t("settings.start.lastOpen")], ...listedAreas().map((a): [string, string] => [a.id, a.title])],
              s.start,
            )}
          />
        </FieldRow>
      </>
    );
  if (id === "lock") return <LockCard />;
  if (id === "paper")
    return (
      <>
        <FieldRow label={t("settings.paper.format")}>
          <Choice
            value={s.paper}
            onChange={(v) => set({ paper: v })}
            options={shown(
              PAPERS.map((paper) => [paper.id, t(`settings.paper.${paper.id}`)]),
              s.paper,
            )}
          />
        </FieldRow>
        <FieldRow label={t("settings.paper.turn")}>
          <Segmented
            value={s.paperTurn}
            onChange={(v) => set({ paperTurn: v })}
            options={shown(
              TURNS.map((turn) => [turn, t(`settings.paper.turn.${turn}`)]),
              s.paperTurn,
            )}
          />
        </FieldRow>
      </>
    );
  if (id === "account")
    return (
      <>
        <FieldRow label={t("settings.account.connected")}>
          <ValueText>{t("settings.integrationen")}</ValueText>
        </FieldRow>
        <FieldRow label={t("settings.daten")}>
          <TextButton onClick={() => void exportAll()}>{t("settings.account.export")}</TextButton>
        </FieldRow>
      </>
    );
  if (id === "mailboxes")
    return (
      <>
        <BlockHead>{t("settings.mail.read")}</BlockHead>
        <FieldRow
          label={t("settings.privacy.images")}
          sub={t(s.images ? "settings.privacy.images.on" : "settings.privacy.images.off")}
        >
          <Toggle label={t("settings.privacy.images")} on={s.images} onChange={(v) => set({ images: v })} />
        </FieldRow>
        <BlockHead>{t("settings.mail.compose")}</BlockHead>
        <FieldRow label={t("settings.mail.undoSend")}>
          <Choice
            value={s.undoSend}
            onChange={(v) => set({ undoSend: v })}
            options={shown(
              UNDO_SENDS.map((k) => [k, k === "off" ? t("settings.mail.undoOff") : t("settings.mail.undoSeconds", undoSeconds(k))]),
              s.undoSend,
            )}
          />
        </FieldRow>
      </>
    );
  if (id === "templates") return <BlockNote>{t("settings.section.templates.detail")}</BlockNote>;
  if (id === "mailaccount")
    return (
      <>
        <FieldRow label={t("settings.account.provider")}>
          <ValueText>{t("settings.protocol.imap")}</ValueText>
        </FieldRow>
        <FieldRow label={t("settings.account.email")}>
          <ValueText>{account().account}</ValueText>
        </FieldRow>
        <ConnectorCard id={account().provider === "imap" ? `mail:${account().id}` : account().provider} hosts="" supplies="" />
      </>
    );
  if (id === "addaccount") return <BlockNote>{t("settings.dasAnschlieenEinesPostfachs")}</BlockNote>;
  if (id === "scheme")
    return (
      <>
        <BlockNote>{t("projects.folder.scheme.note")}</BlockNote>
        {(
          [
            ["rootPattern", "pattern"],
            ["factsFile", "facts"],
            ["leadFolder", "leads"],
          ] as const
        ).map(([key, name]) => (
          <FieldRow key={key} label={t(`projects.folder.${name}`)} sub={t(`projects.folder.${name}.sub`)}>
            <ValueField single value={s.folder[key]} onChange={(v) => set({ folder: { ...s.folder, [key]: v } })} />
          </FieldRow>
        ))}
        <SchemeTree />
      </>
    );
  if (id.startsWith("area:")) return <AreaCard datasetId={id.slice(5)} />;
  if (id.startsWith("form:")) return <FormCard part={id.slice(5)} />;
  if (id === "folder") return <ProjectFolder />;
  if (id === "places")
    return (
      <>
        <BlockNote>{t("settings.places.note")}</BlockNote>
        <EarthPlace />
      </>
    );
  if (id === "flows") return <BlockNote>{t("settings.flows.none")}</BlockNote>;
  if (id === "assistant") return <AssistantCard />;
  if (id === "github") return <GithubCard />;
  if (id === "claude") return <ClaudeCredential />;
  if (id === "addmcp") return <AddMcpCard />;
  if (id.startsWith("mcp:")) return <McpCard id={id.slice(4)} />;
  if (id === "about")
    return (
      <>
        <FieldRow label={t("settings.label.version")}>
          <ValueText>{pkg.version}</ValueText>
        </FieldRow>
        <FieldRow label={t("settings.bau")}>
          <ValueText>{t("settings.build.stack")}</ValueText>
        </FieldRow>
      </>
    );
  const connector = CONNECTORS.find((c) => c.id === id);
  if (!connector) return null;
  return <ConnectorCard id={id} hosts={connector.hosts} supplies={connector.text} />;
}

function FormCard({ part }: { part: string }) {
  const form = settings.use().form;
  const change = (next: Partial<ProjectForm>) => settings.set((s) => ({ form: { ...s.form, ...next } }));
  // A removal with its own notice files its own step; the notice's undo and redo change without filing another.
  const apply = (next: Partial<ProjectForm>) => settings.apply((s) => ({ form: { ...s.form, ...next } }));
  const flip = (list: string[], id: string, on: boolean) => (on ? [...list, id] : list.filter((x) => x !== id));
  const note = <BlockNote>{t("projects.form.note")}</BlockNote>;
  const toggles = (items: { id: string; name: string }[], key: "starts" | "complete") => (
    <>
      {note}
      {items.map((x) => (
        <FieldRow key={x.id} label={x.name}>
          <Toggle
            label={x.name}
            on={form[key].includes(x.id)}
            onChange={(on) => change({ [key]: flip(form[key], x.id, on) })}
          />
        </FieldRow>
      ))}
    </>
  );

  if (part === "starts")
    return toggles(
      Object.entries(STARTS).map(([id, name]) => ({ id, name })),
      "starts",
    );
  if (part === "complete") return toggles(required(form), "complete");
  if (part === "phases" || part === "kinds")
    return (
      <>
        {note}
        {form[part].map((name) => (
          <FieldRow key={name} label={name}>
            <SymbolButton
              icon="trash"
              help={t("shell.action.remove")}
              onClick={() => {
                const before = form[part];
                apply({ [part]: before.filter((x) => x !== name) });
                notify(t("shell.removed", name), () => apply({ [part]: before }), {
                  redo: () => apply({ [part]: before.filter((x) => x !== name) }),
                });
              }}
            />
          </FieldRow>
        ))}
        <AddRow
          prompt={t(part === "phases" ? "projects.form.newPhase" : "projects.form.newKind")}
          add={(name) => !form[part].includes(name) && change({ [part]: [...form[part], name] })}
        />
      </>
    );
  const section = form.sections.find((x) => x.id === part);
  if (!section) return null;
  const fields = (next: ProjectForm["sections"][number]["fields"]) =>
    change({ sections: form.sections.map((x) => (x.id === part ? { ...x, fields: next } : x)) });
  return (
    <>
      {note}
      {section.fields.map((f) => (
        <FieldRow key={f.id} label={fieldName(f)}>
          <Toggle
            label={fieldName(f)}
            on={f.on}
            onChange={(on) => fields(section.fields.map((x) => (x.id === f.id ? { ...x, on } : x)))}
          />
          {f.name && (
            <SymbolButton
              icon="trash"
              help={t("shell.action.remove")}
              onClick={() => fields(section.fields.filter((x) => x.id !== f.id))}
            />
          )}
        </FieldRow>
      ))}
      <AddRow
        prompt={t("projects.form.newField")}
        add={(name) => fields([...section.fields, { id: `own${Date.now()}`, name, on: true }])}
      />
    </>
  );
}

function AreaCard({ datasetId }: { datasetId: string }) {
  const dataset = stash.use().datasets.find((d) => d.id === datasetId);
  if (!dataset) return null;
  return (
    <>
      <FieldRow label={t("stash.area.name")}>
        <ValueField
          label={t("stash.area.name")}
          value={dataset.name}
          onChange={(v) => {
            const name = v.trim();
            if (!name) return;
            stash.set((s) => ({ datasets: s.datasets.map((d) => (d.id === datasetId ? { ...d, name } : d)) }));
            void changeDataset(datasetId, { name });
          }}
        />
      </FieldRow>
      <FieldRow label={t("settings.eintrage")}>
        <ValueText>{dataset.items.length}</ValueText>
      </FieldRow>
      <FieldRow label={t("draws.board.columns")} sub={dataset.fields.map((f) => f.name).join(", ")} />
      <Buttons>
        <TextButton
          onClick={() => {
            stash.set({ current: datasetId, group: "all", cards: [] });
            go("stash");
          }}
        >
          {t("settings.connector.usedBy.go")}
        </TextButton>
      </Buttons>
    </>
  );
}

/** The folder tree of the scheme as lines with the moves of Swift's SchemeFolderEditor, and the roles the folders are connected as. */
function SchemeTree() {
  const scheme = settings.use().folder;
  const set = (next: typeof scheme) => settings.set({ folder: next });
  const all = lines(scheme.folders);
  const known = paths(scheme.folders);
  const missing = dangling(scheme);
  return (
    <>
      <BlockHead>{t("projects.folder.tree")}</BlockHead>
      {all.length === 0 && <BlockNote>{t("projects.folder.tree.empty")}</BlockNote>}
      {all.map(({ folder, level }) => (
        <div key={folder.id} style={{ paddingLeft: `calc(var(--size-16) * ${level})` }}>
          <FieldRow
            label={
              <ValueField
                wide
                label={t("projects.folder.name")}
                value={folder.name}
                onChange={(v) => v.trim() && set(renameFolder(scheme, folder.id, v.trim()))}
              />
            }
          >
            <SymbolButton
              icon="plus"
              help={t("projects.folder.child")}
              onClick={() => set(addFolder(scheme, folder.id, t("projects.folder.newName")))}
            />
            <SymbolButton icon="reply" help={t("projects.folder.outdent")} onClick={() => set(outdentFolder(scheme, folder.id))} />
            <SymbolButton icon="forward" help={t("projects.folder.indent")} onClick={() => set(indentFolder(scheme, folder.id))} />
            <SymbolButton
              icon="trash"
              help={t("shell.action.remove")}
              onClick={() => {
                settings.apply({ folder: removeFolder(scheme, folder.id) });
                notify(t("shell.removed", folder.name), () => settings.apply({ folder: scheme }), {
                  redo: () => settings.apply({ folder: removeFolder(scheme, folder.id) }),
                });
              }}
            />
          </FieldRow>
        </div>
      ))}
      <AddRow
        prompt={t("projects.folder.newName")}
        action={t("projects.folder.addTop")}
        add={(name) => set(addFolder(scheme, undefined, name))}
      />
      <BlockHead>{t("projects.roles")}</BlockHead>
      <BlockNote>{t("projects.folder.roles.note")}</BlockNote>
      {shownRoles(scheme).map((role) => {
        const current = scheme.roles[role];
        const built = ROLES.includes(role);
        const name = built ? t(`projects.role.${role}`) : role;
        const options: [string, string][] = [["", t("projects.role.none")], ...known.map((path): [string, string] => [path, path])];
        return (
          <FieldRow
            key={role}
            label={
              built ? name : <ValueField wide label={t("projects.role.name")} value={role} onChange={(v) => set(renameRole(scheme, role, v.trim()))} />
            }
          >
            {missing.includes(role) && <ValueText>{t("projects.folder.role.missing", current)}</ValueText>}
            <Choice
              value={current ?? ""}
              label={name}
              text={current && !known.includes(current) ? t("projects.folder.role.missing", current) : undefined}
              options={options}
              onChange={(path) => set(assignRole(scheme, role, path || undefined))}
            />
            {!built && (
              <SymbolButton
                icon="trash"
                help={t("shell.action.remove")}
                bare
                onClick={() => {
                  settings.apply({ folder: removeRole(scheme, role) });
                  notify(t("shell.removed", role), () => settings.apply({ folder: scheme }), { redo: () => settings.apply({ folder: removeRole(scheme, role) }) });
                }}
              />
            )}
          </FieldRow>
        );
      })}
      <AddRow
        prompt={t("projects.role.new")}
        add={(name) => set(assignRole(scheme, name.trim(), known[0]))}
      />
      {ROLES.some((role) => !shownRoles(scheme).includes(role)) && (
        <Buttons>
          <TextButton
            onClick={(event) =>
              showMenu(
                event,
                ROLES.filter((role) => !shownRoles(scheme).includes(role)).map((role) => ({
                  label: t(`projects.role.${role}`),
                  run: () => set(assignRole(scheme, role, known[0])),
                })),
              )
            }
          >
            {t("projects.role.suggested")}
          </TextButton>
        </Buttons>
      )}
    </>
  );
}
