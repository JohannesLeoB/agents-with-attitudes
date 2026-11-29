import { fileURL, openFile, previewFile, revealFile, saveDownload } from "./bridge";
import type { MenuEntry } from "../chrome";
import { del, get, set } from "idb-keyval";
import { fail, notify } from "./notices";
import { newId } from "./store";
import { t } from "./texts";

/** A file the app keeps, or, with `path`, a file the Swift app stored on disk. */
export type StoredFile = { id: string; name: string; size: number; type: string; path?: string };

/** Keeps the file's bytes in the app, so an attachment survives a restart and the original may move. */
export async function keepFile(file: File): Promise<StoredFile> {
  const id = newId();
  await set(`file:${id}`, file);
  return { id, name: file.name, size: file.size, type: file.type };
}

export const fileBlob = (id: string) => get<Blob>(`file:${id}`);
export const dropFile = (id: string) => del(`file:${id}`);

export function pickFiles(accept = "", multiple = true): Promise<File[]> {
  return new Promise((resolve) => {
    const input = Object.assign(document.createElement("input"), { type: "file", accept, multiple });
    input.onchange = () => resolve(Array.from(input.files ?? []));
    input.oncancel = () => resolve([]);
    input.click();
  });
}

/** Writes into Downloads without a question; with `ask` the save dialog opens. */
export async function exportFile(name: string, content: Blob | string, ask = false) {
  const blob = typeof content === "string" ? new Blob([content], { type: "text/plain;charset=utf-8" }) : content;
  try {
    const path = await saveDownload(name, blob, ask);
    if (!path) return;
    notify(t("shell.file.saved", path.split("/").pop() ?? path));
  } catch (error) {
    fail(t("shell.sichernGingNicht", String(error)));
  }
}

/** Opens, previews or reveals a file; a refusal of the system shows as a notice that stays. */
export async function showFile(how: "open" | "preview" | "reveal", path: string) {
  try {
    await { open: openFile, preview: previewFile, reveal: revealFile }[how](path);
  } catch (error) {
    fail(t("shell.file.openFailed", path.split("/").pop() ?? path, String((error as Error)?.message ?? error).replace(/^Error invoking remote method '[^']*': (Error: )?/, "")));
  }
}

/** The entries every file offers: open in its program, preview, show in Finder, save as. `save` is the file's own save. A file without a place on disk offers only saving. */
export function fileEntries(path: string | undefined, save: (ask: boolean) => void): MenuEntry[] {
  const saves: MenuEntry[] = [
    { label: t("shell.file.saveDownloads"), run: () => save(false) },
    { label: t("shell.file.saveAs"), run: () => save(true) },
  ];
  if (!path) return saves;
  return [
    { label: t("shell.action.open"), run: () => void showFile("open", path) },
    { label: t("projects.file.preview"), run: () => void showFile("preview", path) },
    { label: t("projects.file.finder"), run: () => void showFile("reveal", path) },
    "separator",
    ...saves,
  ];
}

export async function saveStored(file: StoredFile, ask = false) {
  const blob = file.path ? await fetch(fileURL(file.path)).then((r) => (r.ok ? r.blob() : undefined)) : await fileBlob(file.id);
  if (!blob) return fail(t("shell.liegtNichtMehrIn", file.name));
  await exportFile(file.name, blob, ask);
}
