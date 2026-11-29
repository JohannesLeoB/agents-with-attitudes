// What the main process and the browser's sample world hand the Stash area, and the one number helper both processes use for quantities.

/** A file the app keeps, or, with `path`, a file the Swift app stored on disk. */
export type StoredFile = { id: string; name: string; size: number; type: string; path?: string }

/** A sum or difference without the noise of binary fractions: 2.5 - 0.1 is 2.4. */
export const tidy = (value: number) => Number(value.toPrecision(15))

export interface StashField { id: string; name: string; type: 'text' | 'number' | 'price' | 'link'; role?: string; fixed?: boolean }
export interface StashStock { at: string; who: string; text: string; delta: number; after: number; reason: string }
export interface StashItem {
  id: string; values: Record<string, string | number>; origin: string; status: string; imagePath?: string; stock: StashStock[]
  /** A photo kept by the browser's sample world; the app has imagePath instead. */
  image?: StoredFile
}
export interface StashDataset { id: string; name: string; pack: string; packs: string[]; folder: boolean }
export interface StashPack { id: string; title: string; fields: { column: string; role: string }[] }
/** An entry as an import hands it over; an id of '' is a new one. */
export interface StashRow { id: string; values: Record<string, string | number>; origin: string }
export interface StashContent {
  fields: StashField[]; items: StashItem[]; unmapped: string[]
  /** Deleted entries that can come back, each with the aside file that stashRestoreItem takes. */
  bin?: { aside: string; item: StashItem }[]
}
