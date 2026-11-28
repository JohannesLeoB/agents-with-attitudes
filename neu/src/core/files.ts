import { invoke, isTauri } from "@tauri-apps/api/core";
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
    if (isTauri()) {
      const bytes = Array.from(new Uint8Array(await blob.arrayBuffer()));
      const path = await invoke<string>("save_file", { name, bytes });
      notify(`Gesichert: ${path.split("/").pop()} in „Downloads“`);
    } else {
      const link = Object.assign(document.createElement("a"), { href: URL.createObjectURL(blob), download: name });
      link.click();
      window.setTimeout(() => URL.revokeObjectURL(link.href), 1000);
      notify(`Gesichert: ${name}`);
    }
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
  try {
    if (isTauri()) await invoke("print_page");
    else window.print();
  } catch (error) {
    notify(`Drucken ging nicht: ${error}`);
  }
}
