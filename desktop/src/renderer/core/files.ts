import { fileURL, openFile, previewFile, revealFile, saveDownload } from "./bridge";
import type { MenuEntry } from "../chrome";
import { del, get, set } from "idb-keyval";
import { notify } from "./notices";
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

/** Opens the save dialog in the app, or downloads in a browser. */
export async function exportFile(name: string, content: Blob | string) {
  const blob = typeof content === "string" ? new Blob([content], { type: "text/plain;charset=utf-8" }) : content;
  try {
    const path = await saveDownload(name, blob);
    if (!path) return;
    notify(t("shell.file.saved", path.split("/").pop() ?? path));
  } catch (error) {
    notify(t("shell.sichernGingNicht", String(error)));
  }
}

/** The entries every file offers: open in its program, preview, show in Finder, save as. `save` is the file's own save. A file without a place on disk offers only saving. */
export function fileEntries(path: string | undefined, save: () => void): MenuEntry[] {
  const save_ = { label: t("shell.file.saveAs"), run: save };
  if (!path) return [save_];
  return [
    { label: t("shell.action.open"), run: () => void openFile(path) },
    { label: t("projects.file.preview"), run: () => void previewFile(path) },
    { label: t("projects.file.finder"), run: () => void revealFile(path) },
    "separator",
    save_,
  ];
}

export async function saveStored(file: StoredFile) {
  const blob = file.path ? await fetch(fileURL(file.path)).then((r) => (r.ok ? r.blob() : undefined)) : await fileBlob(file.id);
  if (!blob) return notify(t("shell.liegtNichtMehrIn", file.name));
  await exportFile(file.name, blob);
}
