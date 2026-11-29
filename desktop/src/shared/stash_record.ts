// What the main process and the browser's sample world hand the Stash area.

/** A file the app keeps, or, with `path`, a file the Swift app stored on disk. */
export type StoredFile = { id: string; name: string; size: number; type: string; path?: string }

export interface StashField { id: string; name: string; type: 'text' | 'number' | 'price' | 'link'; role?: string; fixed?: boolean }
export interface StashStock { at: string; who: string; text: string; delta: number; after: number; reason: string }
/** Where one value of an entry came from: the source, since when, and whether it was changed here after. */
export interface ValueOrigin { source: string; since?: string; changed: boolean }
export interface StashItem {
  id: string; values: Record<string, string | number>; origin: string; status: string; imagePath?: string; stock: StashStock[]
  /** The origin of the values that came from a source, by field id. */
  origins?: Record<string, ValueOrigin>
  /** A photo kept by the browser's sample world; the app has imagePath instead. */
  image?: StoredFile
}
export interface StashDataset { id: string; name: string; pack: string; packs: string[]; folder: boolean }
/** A filter a pack gives the left lane: the entries whose `role` column holds a value, or one of `values` (compared in lower case), or begins with one of `begins`. */
export interface PackFilter { id: string; title: string; icon: string; role: string; values?: string[]; begins?: string[] }
export interface StashPack {
  id: string; title: string; fields: { column: string; role: string }[]
  /** The filters the pack adds to the left lane of an area that holds its role. */
  filters: PackFilter[]
  /** The icon of a group by its name. */
  symbols: Record<string, string>
}
/** An entry as an import hands it over; an id of '' is a new one. */
export interface StashRow { id: string; values: Record<string, string | number>; origin: string }
export interface StashContent {
  fields: StashField[]; items: StashItem[]; unmapped: string[]
  /** Deleted entries that can come back, each with the aside file that stashRestoreItem takes. */
  bin?: { aside: string; item: StashItem }[]
}
