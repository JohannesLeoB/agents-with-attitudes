import { saveDownload } from "./bridge";
import { del, get, set } from "idb-keyval";
import { notify } from "./notices";
import { newId } from "./store";

export type StoredFile = { id: string; name: string; size: number; type: string };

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

/** Writes into the Downloads folder in the app, or downloads in a browser. */
export async function exportFile(name: string, content: Blob | string) {
  const blob = typeof content === "string" ? new Blob([content], { type: "text/plain;charset=utf-8" }) : content;
  try {
    const path = await saveDownload(name, blob);
    notify(`Gesichert: ${path.split("/").pop()}`);
  } catch (error) {
    notify(`Sichern ging nicht: ${error}`);
  }
}

export async function saveStored(file: StoredFile) {
  const blob = await fileBlob(file.id);
  if (!blob) return notify(`„${file.name}“ liegt nicht mehr in der App`);
  await exportFile(file.name, blob);
}

export async function printPage() {
  window.print();
}
