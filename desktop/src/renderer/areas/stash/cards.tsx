import { choosePaper, pageSize } from "../../core/paper";
import { useEffect, useState } from "react";
import { Picture, PrintedList, showMenu, SymbolButton, TextButton } from "../../chrome";
import { AddRow, BlockHead, BlockNote, Buttons, Choice, FieldRow, ValueField, ValueText } from "../../chrome";
import { fileURL } from "../../core/bridge";
import { parseCsv, plainNumber, toCsv } from "../../core/csv";
import { exportFile, fileBlob, fileEntries, pickFiles, showFile } from "../../core/files";
import { longDate } from "../../core/format";
import { notify } from "../../core/notices";
import { pdf, pdfBlob } from "../../core/print";
import { addFiles, roleFolder } from "../projects/model";
import type { Piece } from "../../core/checkout";
import { newId, patch } from "../../core/store";
import * as m from "./model";
import { locale, statusLabel, t, tn } from "../../core/texts";

export function useFileUrl(id: string | undefined) {
  const [url, setUrl] = useState<string>();
  useEffect(() => {
    let made: string | undefined;
    setUrl(undefined);
    if (id)
      void fileBlob(id).then((blob) => {
        if (blob) setUrl((made = URL.createObjectURL(blob)));
      });
    return () => {
      if (made) URL.revokeObjectURL(made);
    };
  }, [id]);
  return url;
}

/** Saves a photo under its own file name. */
async function saveImage(url: string, path: string | undefined, ask: boolean) {
  const blob = await fetch(url).then((r) => r.blob());
  await exportFile(path?.split("/").pop() ?? "image", blob, ask);
}

/** The photo of an entry: a file kept in the area, or the file of the Swift app's Images folder. */
export function useItemImage(item: m.Item, thumb?: number) {
  const stored = useFileUrl(item.image?.id);
  return stored ?? (item.imagePath ? fileURL(item.imagePath, thumb) : undefined);
}

/** ItemStatus.allCases. */
/** What a new column from an import can be; text unless the user picks another. */
const TYPES: m.FieldType[] = ["text", "number", "price", "link"];

export function ItemCard({ dataset, item }: { dataset: m.Dataset; item: m.Item }) {
  const image = useItemImage(item);
  // A value that was not taken as typed (text in a number field) shows what the store holds again.
  const [again, setAgain] = useState(0);
  const amount = m.byRole(dataset, "quantity");
  const unit = m.text(dataset, item, "unit");
  const have = m.number(dataset, item, "quantity");
  const step = (by: number) => amount && m.setValue(dataset.id, item.id, amount, String(m.tidy((have ?? 0) + by)), by > 0 ? "incoming" : "outgoing");
  const takePhoto = async (files: File[]) => {
    const file = files.find((f) => f.type.startsWith("image/"));
    if (file) m.setImage(dataset.id, item.id, file);
  };
  return (
    <div
      onDragOver={(e) => e.preventDefault()}
      onDrop={(e) => {
        e.preventDefault();
        void takePhoto(Array.from(e.dataTransfer.files));
      }}
    >
      {image && (
        <Picture
          src={image}
          onClick={() => item.imagePath && void showFile("open", item.imagePath)}
          onContextMenu={(e) => showMenu(e, fileEntries(item.imagePath, (ask) => void saveImage(image, item.imagePath, ask)))}
        />
      )}
      {amount && (
        <FieldRow
          label={amount.name}
          sub={m.isLow(dataset, item) ? <span className="flag">{t("stash.filter.belowMinimum")}</span> : undefined}
        >
          <SymbolButton icon="minus" help={t("stash.item.less")} disabled={have === undefined} onClick={() => step(-1)} />
          <ValueText>{have === undefined ? t("stash.value.uncounted") : [m.full(have), unit].filter(Boolean).join(" ")}</ValueText>
          <SymbolButton icon="plus" help={t("stash.item.more")} onClick={() => step(1)} />
        </FieldRow>
      )}
      {amount && have !== undefined && (
        <AddRow prompt={t("stash.item.takeAmount")} action={t("stash.item.take")} add={(raw) => m.takeAmount(dataset, item, raw)} />
      )}
      {dataset.fields.map((field) => {
        const value = item.values[field.id];
        const raw = value === undefined ? "" : typeof value === "number" ? plainNumber(value, locale) : value;
        return (
          <FieldRow key={field.id} label={field.name}>
            <ValueField
              key={`${field.id}:${again}`}
              label={field.name}
              value={raw}
              prompt="leer"
              onChange={(v) => { m.setValue(dataset.id, item.id, field, v); setAgain((n) => n + 1); }}
            />
            {field.type === "link" && /^https?:\/\//.test(String(value)) && (
              <>
                {/* The main process hands a window.open link to the system browser. */}
                <SymbolButton icon="openLink" help={t("shell.action.open")} bare onClick={() => void window.open(String(value), "_blank")} />
                <SymbolButton
                  icon="copy"
                  help={t("stash.linkKopieren")}
                  bare
                  onClick={() => void navigator.clipboard.writeText(String(value)).then(() => notify(t("stash.linkKopiert")))}
                />
              </>
            )}
          </FieldRow>
        );
      })}
      <AddRow prompt={t("stash.item.newField")} add={(name) => m.addField(dataset.id, item.id, name)} />
      {item.status && (
        <FieldRow label={t("stash.item.status")}>
          <Choice
            label={t("stash.item.status")}
            value={item.status}
            options={m.STATUSES.map((status): [string, string] => [status, statusLabel("stash", status)])}
            onChange={(status) => m.setStatus(dataset.id, item.id, status)}
          />
        </FieldRow>
      )}
      <Buttons>
        <TextButton icon="attach" onClick={() => void pickFiles("image/*", false).then(takePhoto)}>
          {item.image || item.imagePath ? t("shell.photo.replace") : t("shell.photo.choose")}
        </TextButton>
        {(item.image || item.imagePath) && (
          <TextButton onClick={() => m.setImage(dataset.id, item.id, undefined)}>{t("shell.photo.remove")}</TextButton>
        )}
        <TextButton icon="trash" signal onClick={() => m.removeItems([item.id])}>
          {t("stash.item.delete")}
        </TextButton>
      </Buttons>
      {item.history.length > 0 && <BlockHead>{t("stash.history.title")}</BlockHead>}
      {item.history.map((entry, i) => (
        <FieldRow key={i} label={entry.text} sub={longDate(entry.at)} />
      ))}
    </div>
  );
}

export function FieldsCard({ dataset }: { dataset: m.Dataset }) {
  const set = (fields: m.Field[]) => m.changeDataset(dataset.id, { fields });
  const setRole = (id: string, role: m.Role | "") =>
    set(
      dataset.fields.map((f) =>
        f.id === id ? { ...f, role: role || undefined } : role && f.role === role ? { ...f, role: undefined } : f,
      ),
    );
  return (
    <>
      <FieldRow label={t("stash.area.name")}>
        <ValueField
          single
          label={t("stash.area.name")}
          value={dataset.name}
          onChange={(v) => v.trim() && m.changeDataset(dataset.id, { name: v.trim() })}
        />
      </FieldRow>
      <FieldRow label={t("stash.area.pack")} sub={t("stash.area.pack.note")}>
        <Choice
          label={t("stash.area.pack")}
          value={dataset.pack}
          options={[["", t("stash.area.pack.none")], ...m.PACKS.map((pack): [string, string] => [pack.id, pack.name])]}
          onChange={(pack) => m.setPack(dataset.id, pack)}
        />
      </FieldRow>
      <BlockNote>{t("stash.jedeSpalteIstEin")}</BlockNote>
      {dataset.fields.map((field) => (
        <FieldRow
          key={field.id}
          label={
            field.fixed ? (
              field.name
            ) : (
              <ValueField
                wide
                label={t("stash.column.name")}
                value={field.name}
                onChange={(v) => v.trim() && set(patch(dataset.fields, field.id, { name: v.trim() }))}
              />
            )
          }
        >
          {!field.fixed && !field.id.startsWith("extra:") && (
            <Choice
              label={t("settings.identity.role")}
              value={field.role ?? ""}
              options={m.ROLES}
              onChange={(role) => setRole(field.id, role)}
            />
          )}
          {!field.fixed && <SymbolButton
            icon="trash"
            help={t("stash.spalteEntfernen")}
            bare
            onClick={() => {
              void set(dataset.fields.filter((f) => f.id !== field.id)).then(
                (first) => {
                  let aside = first;
                  if (aside)
                    notify(t("stash.spalteEntfernt", field.name), () => m.restoreDataset(aside!), {
                      redo: async () => void (aside = await set(dataset.fields.filter((f) => f.id !== field.id))),
                    });
                },
              );
            }}
          />}
        </FieldRow>
      ))}
      <AddRow prompt={t("stash.neueSpalte")} add={(name) => set([...dataset.fields, { id: newId(), name, type: "text" }])} />
      <Buttons>
        <TextButton icon="trash" signal onClick={() => m.removeDataset(dataset.id)}>
          {t("stash.area.remove")}
        </TextButton>
      </Buttons>
    </>
  );
}

export type Pending = { file: string; headers: string[]; rows: string[][]; mapping: m.Mapping[] };

export async function readImport(dataset: Pick<m.Dataset, "fields">): Promise<Pending | undefined> {
  const [file] = await pickFiles(".csv,.tsv,.txt", false);
  if (!file) return;
  const bytes = await file.arrayBuffer();
  let content = new TextDecoder("utf-8").decode(bytes);
  // Spreadsheet exports from Windows are often not UTF-8.
  if (content.includes("�")) content = new TextDecoder("windows-1252").decode(bytes);
  const [headers, ...rows] = parseCsv(content);
  if (!headers || !rows.length) return void notify(t("stash.inDerDateiStehen"));
  return { file: file.name, headers, rows, mapping: m.guessMapping(headers, dataset.fields) };
}

export function ImportCard({
  dataset,
  pending,
  change,
  done,
}: {
  dataset: m.Dataset;
  pending: Pending;
  change: (p: Pending) => void;
  done: () => void;
}) {
  const plan = m.planImport(dataset, pending.rows, pending.mapping, pending.file);
  const options: [string, string][] = [
    ["new", t("stash.neueSpalte")],
    ["skip", t("stash.import.skip")],
    ...dataset.fields.map((f) => [f.id, f.name] as [string, string]),
  ];
  const apply = () => {
    void m.applyImport(dataset.id, plan).then((made) => {
      if (!made.length) return;
      let asides: string[] = [];
      notify(tn("stash.import.added", made.length), async () => void (asides = await m.takeBackImport(dataset.id, made)), {
        redo: () => m.restore(dataset.id, asides),
      });
    });
    done();
  };
  return (
    <>
      <FieldRow label={pending.file} sub={tn("stash.import.rows", pending.rows.length)} />
      <FieldRow label={t("stash.neueEintrage")}>
        <ValueText>{plan.added}</ValueText>
      </FieldRow>
      <FieldRow label={t("stash.neueSpalten")}>
        <ValueText>{plan.columns}</ValueText>
      </FieldRow>
      {plan.unreadable > 0 && (
        <FieldRow label={t("stash.import.noNumberCells")} sub={t("stash.import.noNumberKept")}>
          <ValueText>{plan.unreadable}</ValueText>
        </FieldRow>
      )}
      <BlockHead>{t("stash.spaltenZuordnen")}</BlockHead>
      {pending.headers.map((header, i) => (
        <FieldRow key={i} label={header || t("stash.import.unnamed")} sub={pending.rows.find((r) => r[i]?.trim())?.[i]}>
          <Choice
            label={t("stash.zielFur", header)}
            value={pending.mapping[i].field}
            options={options}
            onChange={(field) =>
              change({ ...pending, mapping: pending.mapping.map((x, at) => (at === i ? { ...x, field } : x)) })
            }
          />
          {pending.mapping[i].field === "new" && (
            <Choice
              label={t("stash.import.columnType")}
              value={pending.mapping[i].type ?? "text"}
              options={TYPES.map((type): [m.FieldType, string] => [type, t("stash.import.type." + type)])}
              onChange={(type) =>
                change({ ...pending, mapping: pending.mapping.map((x, at) => (at === i ? { ...x, type } : x)) })
              }
            />
          )}
        </FieldRow>
      ))}
      <Buttons>
        <TextButton accent disabled={!plan.added} onClick={apply}>
          {t("stash.syncSheet.apply")}
        </TextButton>
        <TextButton onClick={done}>{t("shell.assistantCard.cancel")}</TextButton>
      </Buttons>
    </>
  );
}

/** Checkout to a sample list: the pieces as a PDF, each with its picture, its values and its amount. */
export async function exportPiecesPdf(pieces: Piece[]) {
  const format = await choosePaper();
  if (!format) return;
  const urls = new Map<string, string>();
  for (const piece of pieces) {
    const blob = piece.image ? await fileBlob(piece.image) : undefined;
    if (blob) urls.set(piece.id, URL.createObjectURL(blob));
  }
  const rows = pieces.map((piece) => ({
    id: piece.id,
    picture: urls.get(piece.id),
    heading: piece.title,
    lines: [t("stash.sampleList.line", piece.amount, piece.unit).trim(), piece.values.map(([, value]) => value).join(" · ")].filter(Boolean),
  }));
  const saved = await pdf(t("stash.sampleList.title"), <PrintedList title={t("stash.sampleList.title")} rows={rows} />, pageSize("portrait", format));
  urls.forEach((url) => URL.revokeObjectURL(url));
  if (saved) notify(t("shell.file.saved", saved.split("/").pop() ?? saved));
}

/** Checkout to an appliance list for the joiner: position, maker number, title, maker, group and amount, as a PDF and a CSV in the project's folder for the trades (the project folder when the scheme names none). */
export async function placeApplianceList(pieces: Piece[], projectId?: string) {
  if (!projectId) return;
  const format = await choosePaper();
  if (!format) return;
  const head = [t("projects.appliances.position"), t("stash.role.makerNumber"), t("stash.role.title"), t("stash.role.maker"), t("stash.role.group"), t("projects.appliances.quantity")];
  const rows = pieces.map((piece, index) => [String(index + 1), piece.roles?.makerNumber ?? "", piece.title, piece.roles?.maker ?? "", piece.roles?.group ?? "", String(piece.amount)]);
  const title = t("projects.appliances.title");
  const pdf = await pdfBlob(
    <PrintedList
      title={title}
      rows={rows.map((row) => ({ id: row[0], heading: `${row[0]} · ${row[2]}`, lines: [[row[1], row[3], row[4]].filter(Boolean).join(" · "), `${head[5]}: ${row[5]}`].filter(Boolean) }))}
    />,
    pageSize("portrait", format),
  );
  const files = [new File([toCsv([head, ...rows])], `${title}.csv`, { type: "text/csv" })];
  if (pdf) files.unshift(new File([pdf], `${title}.pdf`, { type: "application/pdf" }));
  await addFiles(projectId, files, roleFolder("trades"));
}
