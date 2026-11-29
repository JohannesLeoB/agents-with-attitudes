// The knowledge sets in a plain browser: the same read as desktop/src/main/knowledge.ts, on the copy of the knowledge branch
// in acceptance/world/knowledge. Only the bridge imports this.
import { assembleKnowledge, type KnowledgeSet } from "../../../shared/knowledge_record";

const files = import.meta.glob("@world/knowledge/**/*.jsonl", { eager: true, query: "?raw", import: "default" }) as Record<string, string>;
const marker = "/world/knowledge/";

export async function read(): Promise<KnowledgeSet[]> {
  const inside = Object.fromEntries(Object.entries(files).map(([path, content]) => [path.slice(path.lastIndexOf(marker) + marker.length), content]));
  const set = assembleKnowledge("kitchen-knowledge", inside);
  return set ? [set] : [];
}
