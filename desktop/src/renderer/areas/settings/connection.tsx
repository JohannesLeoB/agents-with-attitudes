// The card of a service connection in Settings: its state, the fields of its credentials, and what can be done (check, sign in, take over the Swift app's key, disconnect).
import { BlockNote, Buttons, FieldRow, TextButton, ValueField, ValueText } from "../../chrome";
import { checkConnection, connections, disconnectConnection, saveConnection, signInConnection, statusText, takeOverConnection } from "../../core/connectors";
import { t } from "../../core/texts";

/** The label of a field: `settings.service.<service>.field.<field>`, and for a mail account the field texts of the IMAP form. */
const fieldLabel = (id: string, field: string) => (id.startsWith("mail:") ? t(`field.imap.${field}`) : t(`settings.service.${id}.field.${field}`));

export function ConnectorCard({ id, hosts, supplies }: { id: string; hosts: string; supplies: string }) {
  const { list, busy } = connections.use();
  const state = list.find((entry) => entry.id === id);
  if (!state)
    return (
      <>
        <FieldRow label={t("settings.row.state")}>
          <ValueText>{t("settings.link.notConnected")}</ValueText>
        </FieldRow>
        {hosts && <FieldRow label={t("settings.row.hosts")} sub={hosts} />}
        {supplies && (
          <FieldRow label={t("settings.socket.head")}>
            <ValueText>{supplies}</ValueText>
          </FieldRow>
        )}
      </>
    );
  const working = busy.includes(id);
  return (
    <>
      <FieldRow label={t("settings.row.state")}>
        <ValueText>{working ? t("settings.link.checking") : statusText(state)}</ValueText>
      </FieldRow>
      {state.account && (
        <FieldRow label={t("settings.row.account")}>
          <ValueText>{state.account}</ValueText>
        </FieldRow>
      )}
      {state.status === "failed" && state.failure && <BlockNote>{t(state.failure.key, ...state.failure.args)}</BlockNote>}
      {state.fields.map((field) => (
        <FieldRow key={field.id} label={fieldLabel(id, field.id)}>
          <ValueField
            single
            type={field.secret ? "password" : "text"}
            label={fieldLabel(id, field.id)}
            value={field.secret ? "" : (state.values[field.id] ?? "")}
            prompt={field.secret && state.filled.includes(field.id) ? t("connector.secret.kept") : undefined}
            onChange={(value) => void saveConnection(id, { [field.id]: value })}
          />
        </FieldRow>
      ))}
      {hosts && <FieldRow label={t("settings.row.hosts")} sub={hosts} />}
      {supplies && (
        <FieldRow label={t("settings.socket.head")}>
          <ValueText>{supplies}</ValueText>
        </FieldRow>
      )}
      <Buttons>
        {state.browser && (
          <TextButton accent disabled={working} onClick={() => void signInConnection(id)}>
            {t("settings.account.signIn")}
          </TextButton>
        )}
        {state.keychain && (
          <TextButton accent disabled={working} onClick={() => void takeOverConnection(id)}>
            {t("connector.takeOver")}
          </TextButton>
        )}
        {state.status !== "notSet" && (
          <TextButton disabled={working} onClick={() => void checkConnection(id)}>
            {t("settings.action.check")}
          </TextButton>
        )}
        {(state.status !== "notSet" || state.filled.length > 0 || Object.keys(state.values).length > 0) && (
          <TextButton disabled={working} onClick={() => void disconnectConnection(id)}>
            {t("settings.action.disconnect")}
          </TextButton>
        )}
      </Buttons>
    </>
  );
}
