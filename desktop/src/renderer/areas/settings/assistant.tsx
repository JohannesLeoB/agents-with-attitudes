// The settings of the assistant: the company's role and tone for it, the model, whether changes ask first, the Claude key, the GitHub token and the
// repositories, and the MCP servers whose tools it gets. Every credential is typed here, kept encrypted by the main process, never shown again, and has a
// button that makes one real call and says whether it works.
import { type ReactNode, useEffect, useState } from "react";
import { BlockHead, BlockNote, Buttons, Choice, FieldRow, Segmented, SecretField, TextButton, Toggle, ValueField, ValueText } from "../../chrome";
import { assistantApi } from "../../core/bridge";
import { fail } from "../../core/notices";
import { newId } from "../../core/store";
import { t } from "../../core/texts";
import type { Checked, KeyKind, McpServer } from "../../../shared/assistant_record";
import { data, reloadKeys, reloadModels } from "../assistant/model";
import { settings } from "./model";

/** A secret, its state, and the check of it. */
function Credential({ kind, label, check }: { kind: KeyKind; label: string; check: () => Promise<Checked> }) {
  const keys = data.use().keys;
  const [result, setResult] = useState<Checked | undefined>();
  const [busy, setBusy] = useState(false);
  const stored = kind === "claude" ? keys?.claude : kind === "github" ? keys?.github : keys?.mcp[kind.slice(4)] ? "app" : "none";
  const keep = async (value: string) => {
    const answer = await assistantApi().setKey(kind, value);
    if (answer.error) return void fail(t(answer.error.key, ...answer.error.args));
    setResult(undefined);
    await reloadKeys();
    if (kind === "claude") void reloadModels();
  };
  const run = async () => {
    setBusy(true);
    try {
      setResult(await check());
    } catch (error) {
      setResult({ ok: false, detail: String((error as Error)?.message ?? error), said: { key: "assistant.fail.other", args: [String((error as Error)?.message ?? error)] } });
    } finally {
      setBusy(false);
    }
  };
  return (
    <>
      <FieldRow label={label} sub={stored && stored !== "none" ? t(`assistant.keys.state.${stored}`) : t("assistant.keys.state.none")}>
        <SecretField stored={!!stored && stored !== "none"} prompt={t("assistant.keys.prompt")} label={label} onCommit={(value) => void keep(value)} />
      </FieldRow>
      <FieldRow label={t("assistant.check.label")} sub={result ? (result.ok ? t("assistant.check.ok", result.detail) : result.said ? t(result.said.key, ...result.said.args) : t("assistant.check.failed", result.detail)) : undefined}>
        <Buttons>
          <TextButton disabled={busy || !stored || stored === "none"} onClick={() => void run()}>{busy ? t("assistant.check.running") : t("assistant.check.button")}</TextButton>
          {!!stored && stored !== "none" && stored === "app" && <TextButton signal onClick={() => void keep("")}>{t("assistant.keys.forget")}</TextButton>}
        </Buttons>
      </FieldRow>
    </>
  );
}

const claudeCheck = () => assistantApi().check("claude");

/** The Claude key of the Claude connector and of the assistant's card. */
export const ClaudeCredential = () => <Credential kind="claude" label={t("settings.service.claude.field.key")} check={claudeCheck} />;

function field(label: string, value: string, prompt: string, change: (value: string) => void, wide = false): ReactNode {
  return (
    <FieldRow label={label}>
      <ValueField label={label} value={value} prompt={prompt} wide={wide} onChange={change} />
    </FieldRow>
  );
}

/** Settings > Assistent: what the company wants of it, the model, whether changes ask first, the key. */
export function AssistantCard() {
  const s = settings.use();
  const { models, modelError } = data.use();
  useEffect(() => void reloadModels(), []);
  const chosen = s.assistantModel || "claude-opus-5-5";
  const options: [string, string][] = models.some((model) => model.id === chosen) ? models.map((model) => [model.id, model.name]) : [...models.map((model): [string, string] => [model.id, model.name]), [chosen, chosen]];
  return (
    <>
      <BlockHead>{t("assistant.settings.behaviour")}</BlockHead>
      <FieldRow label={t("assistant.settings.ask")} sub={t("assistant.settings.ask.sub")}>
        <Toggle label={t("assistant.settings.ask")} on={s.assistantAsk} onChange={(on) => settings.set({ assistantAsk: on })} />
      </FieldRow>
      <FieldRow label={t("assistant.settings.face")} sub={t("assistant.settings.face.sub")}>
        <Segmented
          value={s.assistantFace}
          onChange={(v) => settings.set({ assistantFace: v })}
          options={[
            ["orb", t("assistant.settings.face.orb")],
            ["eyes", t("assistant.settings.face.eyes")],
          ]}
        />
      </FieldRow>
      {field(t("assistant.settings.role"), s.assistantRole, t("assistant.settings.role.prompt"), (value) => settings.set({ assistantRole: value }), true)}
      {field(t("assistant.settings.tone"), s.assistantTone, t("assistant.settings.tone.prompt"), (value) => settings.set({ assistantTone: value }), true)}
      <BlockNote>{t("assistant.settings.role.note")}</BlockNote>
      <BlockHead>{t("assistant.settings.model")}</BlockHead>
      <FieldRow label={t("assistant.settings.model")} sub={modelError ? t(`assistant.notice.${modelError}`) : undefined}>
        {options.length ? <Choice label={t("assistant.settings.model")} value={chosen} options={options} onChange={(id) => settings.set({ assistantModel: id })} /> : <ValueText>{t("assistant.settings.model.none")}</ValueText>}
      </FieldRow>
      <BlockHead>{t("settings.service.claude.name")}</BlockHead>
      <ClaudeCredential />
      <BlockHead>{t("settings.privacy.categories")}</BlockHead>
      {Object.keys(s.permissions).map((p) => (
        <FieldRow key={p} label={t(`settings.privacy.category.${p}`)}>
          <Toggle label={p} on={s.permissions[p]} onChange={(v) => settings.set({ permissions: { ...s.permissions, [p]: v } })} />
        </FieldRow>
      ))}
    </>
  );
}

/** The GitHub token and the repositories the assistant may work in (one per line, owner/name). */
export function GithubCard() {
  const s = settings.use();
  return (
    <>
      <Credential kind="github" label={t("assistant.github.token")} check={() => assistantApi().check("github")} />
      <FieldRow label={t("assistant.github.repositories")} sub={t("assistant.github.repositories.sub")}>
        <ValueField label={t("assistant.github.repositories")} value={s.assistantRepositories.join("\n")} wide onChange={(value) => settings.set({ assistantRepositories: value.split(/[\n,]+/).map((entry) => entry.trim()).filter(Boolean) })} />
      </FieldRow>
      <BlockNote>{t("assistant.github.note")}</BlockNote>
    </>
  );
}

/** One MCP server: how it is reached, its token, and the check that connects and lists its tools. */
export function McpCard({ id }: { id: string }) {
  const s = settings.use();
  const server = s.assistantMcp.find((entry) => entry.id === id);
  if (!server) return null;
  const change = (next: Partial<McpServer>) => settings.set({ assistantMcp: s.assistantMcp.map((entry) => (entry.id === id ? { ...entry, ...next } : entry)) });
  return (
    <>
      {field(t("assistant.mcp.name"), server.name, t("assistant.mcp.name.prompt"), (value) => change({ name: value }))}
      <FieldRow label={t("assistant.mcp.transport")}>
        <Segmented value={server.transport} options={[["http", t("assistant.mcp.transport.http")], ["stdio", t("assistant.mcp.transport.stdio")]]} onChange={(transport) => change({ transport })} />
      </FieldRow>
      {server.transport === "http"
        ? field(t("assistant.mcp.url"), server.url, t("assistant.mcp.url.prompt"), (value) => change({ url: value.trim() }))
        : (
          <>
            {field(t("assistant.mcp.command"), server.command, t("assistant.mcp.command.prompt"), (value) => change({ command: value.trim() }))}
            {field(t("assistant.mcp.args"), server.args.join("\n"), t("assistant.mcp.args.prompt"), (value) => change({ args: value.split("\n").map((entry) => entry.trim()).filter(Boolean) }), true)}
          </>
        )}
      <FieldRow label={t("assistant.mcp.readOnly")} sub={t("assistant.mcp.readOnly.sub")}>
        <Toggle label={t("assistant.mcp.readOnly")} on={!!server.readOnly} onChange={(on) => change({ readOnly: on })} />
      </FieldRow>
      <Credential kind={`mcp:${id}`} label={t("assistant.mcp.token")} check={() => assistantApi().check("mcp", server)} />
      <BlockNote>{server.transport === "stdio" ? t("assistant.mcp.token.stdio") : t("assistant.mcp.token.http")}</BlockNote>
      <FieldRow label="">
        <TextButton signal onClick={() => { void assistantApi().setKey(`mcp:${id}`, ""); settings.set({ assistantMcp: s.assistantMcp.filter((entry) => entry.id !== id), open: s.open.filter((card) => card !== `mcp:${id}`) }); }}>{t("assistant.mcp.remove")}</TextButton>
      </FieldRow>
    </>
  );
}

/** Adds an MCP server to the list and opens its card. */
export function AddMcpCard() {
  const s = settings.use();
  const add = (transport: McpServer["transport"]) => {
    const id = newId();
    settings.set({ assistantMcp: [...s.assistantMcp, { id, name: "", transport, url: "", command: "", args: [] }], open: [...s.open.filter((card) => card !== "addmcp"), `mcp:${id}`] });
  };
  return (
    <>
      <BlockNote>{t("assistant.mcp.add.note")}</BlockNote>
      <Buttons>
        <TextButton onClick={() => add("http")}>{t("assistant.mcp.add.http")}</TextButton>
        <TextButton onClick={() => add("stdio")}>{t("assistant.mcp.add.stdio")}</TextButton>
      </Buttons>
    </>
  );
}
