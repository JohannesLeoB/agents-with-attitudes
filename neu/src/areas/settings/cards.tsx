import { type ReactNode, useState } from "react";
import { SymbolButton, TextButton } from "../../chrome/basics";
import {
  AddRow,
  BlockHead,
  BlockNote,
  Buttons,
  Choice,
  FieldRow,
  Segmented,
  Toggle,
  ValueField,
  ValueText,
} from "../../chrome/fields";
import { exportFile } from "../../core/files";
import { go } from "../../core/navigate";
import { notify } from "../../core/notices";
import { t } from "../../design/text";
import { mail } from "../mail/model";
import { projects } from "../projects/model";
import { stash } from "../stash/model";
import { draws } from "../draws/model";
import { CONNECTORS } from "./entries";
import { ProjectForm, STARTS, fieldName, required } from "./form";
import { settings } from "./model";

const exportAll = () =>
  exportFile(
    `alfa-daten-${new Date().toISOString().slice(0, 10)}.json`,
    JSON.stringify(
      { settings: settings.get(), mail: mail.get(), projects: projects.get(), stash: stash.get(), draws: draws.get() },
      null,
      1,
    ),
  );

const later = () => notify("Im neuen Bau noch nicht angeschlossen.");

export function SettingsCard({ id }: { id: string }): ReactNode {
  const s = settings.use();
  const set = settings.set;
  const field = (scope: "profile" | "company", key: string, label: string, prompt?: string) => (
    <FieldRow label={label}>
      <ValueField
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
            options={[
              ["system", t("settings.appearance.system")],
              ["light", t("settings.appearance.light")],
              ["dark", t("settings.appearance.dark")],
            ]}
          />
        </FieldRow>
        <FieldRow label="Gangart">
          <Segmented
            value={s.motion}
            onChange={(v) => set({ motion: v })}
            options={[
              ["calm", "Bewegt"],
              ["still", "Still"],
            ]}
          />
        </FieldRow>
        <FieldRow label={t("settings.start.label")}>
          <Choice
            value={s.start}
            onChange={(v) => set({ start: v })}
            options={[
              ["last", t("settings.start.lastOpen")],
              ["today", "Heute"],
              ["mail", "Mail"],
              ["projects", "Projekte"],
              ["draws", "Draws"],
              ["stash", "Stash"],
              ["settings", "Einstellungen"],
            ]}
          />
        </FieldRow>
      </>
    );
  if (id === "lock")
    return (
      <>
        <FieldRow label={t("settings.lock.label")} sub="Im neuen Bau noch ohne Wirkung">
          <Toggle label={t("settings.lock.label")} on={s.lock} onChange={(v) => set({ lock: v })} />
        </FieldRow>
        {s.lock && (
          <FieldRow label={t("settings.lock.after")}>
            <Choice
              value={s.lockDelay}
              onChange={(v) => set({ lockDelay: v })}
              options={["immediately", "minute1", "minutes5", "minutes15"].map((k) => [
                k,
                t(`settings.lock.delay.${k}`),
              ])}
            />
          </FieldRow>
        )}
      </>
    );
  if (id === "account")
    return (
      <>
        <FieldRow label={t("settings.account.connected")}>
          <ValueText>2 Integrationen</ValueText>
        </FieldRow>
        <FieldRow label="Daten">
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
            options={[
              ["0", t("settings.mail.undoOff")],
              ...["5", "10", "20", "30"].map((n) => [n, t("settings.mail.undoSeconds", n)] as [string, string]),
            ]}
          />
        </FieldRow>
      </>
    );
  if (id === "templates") return <BlockNote>Noch keine Vorlage</BlockNote>;
  if (id === "mailaccount")
    return (
      <>
        <FieldRow label={t("settings.account.provider")}>
          <ValueText>IMAP</ValueText>
        </FieldRow>
        <FieldRow label={t("settings.account.email")}>
          <ValueText>erika@example.org</ValueText>
        </FieldRow>
        <BlockNote>Beispielpostfach. Echte Postfächer sind noch nicht angeschlossen.</BlockNote>
      </>
    );
  if (id === "addaccount") return <BlockNote>Das Anschließen eines Postfachs kommt mit dem Mail-Kern.</BlockNote>;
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
            <ValueField value={s.folder[key]} onChange={(v) => set({ folder: { ...s.folder, [key]: v } })} />
          </FieldRow>
        ))}
        <BlockHead>{t("projects.folder.tree")}</BlockHead>
        {s.folder.folders.map((f) => (
          <div key={f.name}>
            <FieldRow label={f.name} />
            {(f.children as { name: string }[]).map((c) => (
              <div key={c.name} className="indented">
                <FieldRow label={c.name} />
              </div>
            ))}
          </div>
        ))}
      </>
    );
  if (id.startsWith("area:")) return <AreaCard datasetId={id.slice(5)} />;
  if (id.startsWith("form:")) return <FormCard part={id.slice(5)} />;
  if (id === "folder")
    return (
      <>
        <FieldRow label={t("settings.projectFolder.mac")} sub={s.folder.root.join("/")}>
          <TextButton onClick={later}>{t("settings.projectFolder.choose")}</TextButton>
        </FieldRow>
      </>
    );
  if (id === "places")
    return (
      <>
        <BlockNote>{t("settings.places.note")}</BlockNote>
        <FieldRow label={t("settings.places.earth")}>
          <TextButton onClick={later}>{t("settings.projectFolder.choose")}</TextButton>
        </FieldRow>
      </>
    );
  if (id === "flows") return <BlockNote>{t("settings.flows.none")}</BlockNote>;
  if (id === "assistant")
    return (
      <>
        <BlockHead>{t("settings.privacy.categories")}</BlockHead>
        {Object.keys(s.permissions).map((p) => (
          <FieldRow key={p} label={t(`settings.privacy.category.${p}`)}>
            <Toggle
              label={p}
              on={s.permissions[p]}
              onChange={(v) => set({ permissions: { ...s.permissions, [p]: v } })}
            />
          </FieldRow>
        ))}
      </>
    );
  if (id === "about")
    return (
      <>
        <FieldRow label="Version">
          <ValueText>0.0.1</ValueText>
        </FieldRow>
        <FieldRow label="Bau">
          <ValueText>Tauri · React</ValueText>
        </FieldRow>
      </>
    );
  const connector = CONNECTORS.find((c) => c.id === id);
  if (!connector) return null;
  return (
    <>
      <FieldRow label="Zustand">
        <ValueText>Nicht verbunden</ValueText>
      </FieldRow>
      <FieldRow label={t("settings.row.hosts")} sub={connector.hosts} />
      <FieldRow label="Liefert">
        <ValueText>{connector.text}</ValueText>
      </FieldRow>
      <FieldRow label="Anmeldung">
        <TextButton accent onClick={later}>
          Verbinden
        </TextButton>
      </FieldRow>
    </>
  );
}

function FormCard({ part }: { part: string }) {
  const form = settings.use().form;
  const change = (next: Partial<ProjectForm>) => settings.set((s) => ({ form: { ...s.form, ...next } }));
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
                change({ [part]: before.filter((x) => x !== name) });
                notify(`„${name}“ entfernt`, () => change({ [part]: before }));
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
          onChange={(v) =>
            v.trim() &&
            stash.set((s) => ({ datasets: s.datasets.map((d) => (d.id === datasetId ? { ...d, name: v.trim() } : d)) }))
          }
        />
      </FieldRow>
      <FieldRow label="Einträge">
        <ValueText>{dataset.items.length}</ValueText>
      </FieldRow>
      <FieldRow label="Spalten" sub={dataset.fields.map((f) => f.name).join(", ")} />
      <Buttons>
        <TextButton
          onClick={() => {
            stash.set({ current: datasetId, group: "all", cards: [] });
            go("stash");
          }}
        >
          Öffnen
        </TextButton>
      </Buttons>
    </>
  );
}
