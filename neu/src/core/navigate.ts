import { createStore } from "./store";

export const place = createStore("place", { area: "mail" });
export const go = (area: string) => place.set({ area });
