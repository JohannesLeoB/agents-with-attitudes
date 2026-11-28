import { type MouseEvent } from "react";
import { Mark, Placeholder, SymbolButton, TextButton } from "../../chrome";
import { SectionHead } from "../../chrome";
import { Lane, type StackCard, StackLane } from "../../chrome";
import { LaneRow, RichRow, Tiles } from "../../chrome";
import { showMenu } from "../../chrome";
import { Table } from "../../chrome";
import type { Area, LaneControl, Pane } from "../../core/area";
import { checkoutMenu, checkoutTargets } from "../../core/checkout";
import { exportFile } from "../../core/files";
import { count, initials, matches } from "../../core/format";
import { go } from "../../core/navigate";
import { createStore } from "../../core/store";
import { FieldsCard, ImportCard, ItemCard, type Pending, readImport, useFileUrl } from "./cards";
import * as m from "./model";
import { fileURL } from "../../core/bridge";
import "./stash.css";
import { t } from "../../core/texts";

/** What is only on screen: the search text and a file waiting to be imported. */
const view = createStore("stash-view", { needle: null as string | null });
const pendingImport = createStore("stash-import", { pending: null as Pending | null });

const FIELDS = "fields";
const IMPORT = "import";

const marked = () => {
  const state = m.stash.get();
  const d = m.dataset(state);
  return d.items.filter((i) => state.marked.includes(i.id)).map((i) => m.piece(d, i));
};

function inGroup(d: m.Dataset, item: m.Item, group: string) {
  if (group === "all") return true;
  if (group === "low") return m.isLow(d, item);
  if (group === "uncounted") return m.number(d, item, "amount") === undefined;
  return m.text(d, item, "group") === group.slice(2);
}

function visible(state: m.StashState, needle: string) {
  const d = m.dataset(state);
  const list = d.items.filter(
    (item) => inGroup(d, item, state.group) && (!needle || matches(needle, ...Object.values(item.values).map(String))),
  );
  const { field, down } = state.sort;
  if (field)
    list.sort((a, b) => {
      const x = a.values[field] ?? "";
      const y = b.values[field] ?? "";
      const order =
        typeof x === "number" && typeof y === "number"
          ? x - y
          : String(x).localeCompare(String(y), "de", { numeric: true });
      return down ? -order : order;
    });
  return list;
}

const itemMenu = (event: MouseEvent, item: m.Item) => {
  const state = m.stash.get();
  const ids = state.marked.includes(item.id) ? state.marked : [item.id];
  const d = m.dataset(state);
  const pieces = d.items.filter((i) => ids.includes(i.id)).map((i) => m.piece(d, i));
  showMenu(event, [
    { label: t("settings.connector.usedBy.go"), run: () => m.openItem(item.id) },
    { label: state.marked.includes(item.id) ? "Nicht mehr markieren" : "Markieren", run: () => m.toggleMark(item.id) },
    "separator",
    ...checkoutTargets()
      .filter((t) => !t.choices)
      .map((t) => ({ label: t.label, run: () => t.run(pieces) })),
    "separator",
    {
      label: ids.length > 1 ? `${ids.length} Einträge löschen` : "Löschen",
      signal: true,
      run: () => m.removeItems(ids),
    },
  ]);
};

function Photo({ id, path, fallback }: { id?: string; path?: string; fallback: string }) {
  const stored = useFileUrl(id);
  const url = stored ?? (path ? fileURL(path) : undefined);
  return url ? (
    <span className="mark">
      <img className="full" src={url} alt="" />
    </span>
  ) : (
    <Mark letters={initials(fallback) || "–"} />
  );
}

function Items({ state, list }: { state: m.StashState; list: m.Item[] }) {
  const d = m.dataset(state);
  const front = state.cards.at(-1);
  const name = (i: m.Item) => m.text(d, i, "title") || "Ohne Bezeichnung";
  const stock = (i: m.Item) => {
    const have = m.number(d, i, "amount");
    return m.byRole(d, "amount")
      ? have === undefined
        ? "nicht gezählt"
        : `${have.toLocaleString("de-DE")} ${m.text(d, i, "unit")}`
      : "";
  };
  if (!list.length)
    return (
      <Placeholder
        text={d.items.length ? "Keine Treffer." : "Noch leer. Eintrag anlegen oder eine CSV-Datei einlesen."}
      >
        {!d.items.length && <TextButton onClick={() => m.addItem()}>{t("stash.eintragAnlegen")}</TextButton>}
      </Placeholder>
    );
  if (state.view === "tiles")
    return (
      <Tiles
        entries={list.map((i) => ({
          id: i.id,
          mark: <Photo id={i.image?.id} path={i.imagePath} fallback={name(i)} />,
          title: name(i),
          meta: m.text(d, i, "subtitle") || m.text(d, i, "group"),
          text: stock(i),
          current: i.id === front,
          onClick: () => m.openItem(i.id),
          onMenu: (event) => itemMenu(event, i),
        }))}
      />
    );
  if (state.view === "list")
    return (
      <>
        {list.map((i) => (
          <RichRow
            key={i.id}
            mark={<Photo id={i.image?.id} path={i.imagePath} fallback={name(i)} />}
            title={name(i)}
            meta={<span className={m.isLow(d, i) ? "flag" : ""}>{stock(i)}</span>}
            lines={[
              [m.text(d, i, "subtitle"), m.text(d, i, "group"), m.text(d, i, "place")].filter(Boolean).join(" · "),
            ]}
            selected={i.id === front}
            drag={i.id}
            onClick={(event) => (event.metaKey ? m.toggleMark(i.id) : m.openItem(i.id))}
            onMenu={(event) => itemMenu(event, i)}
          />
        ))}
      </>
    );
  return (
    <Table
      columns={d.fields.map((f) => ({
        id: f.id,
        title: f.name,
        numeric: f.type === "number" || f.type === "price",
        alert: f.role === "amount",
      }))}
      sort={state.sort}
      onSort={(field) => m.stash.set({ sort: { field, down: state.sort.field === field && !state.sort.down } })}
      open={m.openItem}
      mark={m.toggleMark}
      markAll={() => {
        const ids = list.map((i) => i.id);
        m.stash.set({ marked: ids.every((id) => state.marked.includes(id)) ? [] : ids });
      }}
      menu={(id, event) =>
        itemMenu(
          event,
          list.find((i) => i.id === id)!,
        )
      }
      rows={list.map((i) => ({
        id: i.id,
        current: i.id === front,
        marked: state.marked.includes(i.id),
        signal: m.isLow(d, i),
        cells: d.fields.map((f) => m.shown(f, i.values[f.id])),
      }))}
    />
  );
}

const groupTitle = (group: string) =>
  group === "all"
    ? "Alle"
    : group === "low"
      ? "Nachbestellen"
      : group === "uncounted"
        ? "Nicht gezählt"
        : group.slice(2) || "Ohne Gruppe";

async function startImport() {
  const pending = await readImport(m.dataset());
  if (!pending) return;
  pendingImport.set({ pending });
  m.openItem(IMPORT);
}

function Center({ control }: { control: LaneControl }) {
  const state = m.stash.use();
  const { needle } = view.use();
  const d = m.dataset(state);
  const list = visible(state, needle ?? "");
  const chosen = state.marked.length;
  return (
    <Lane
      name={groupTitle(state.group)}
      onFold={control.fold}
      head={
        needle !== null ? (
          <input
            autoFocus
            className="search"
            value={needle}
            placeholder={t("stash.scan.lookup")}
            aria-label={t("stash.imStashSuchen")}
            onChange={(e) => view.set({ needle: e.target.value })}
            onKeyDown={(e) => e.key === "Escape" && view.set({ needle: null })}
          />
        ) : (
          <h2>
            <span>{state.group === "all" ? d.name : groupTitle(state.group)}</span>
            <span className="counter">{list.length || ""}</span>
          </h2>
        )
      }
      tools={
        <>
          <SymbolButton
            icon={needle === null ? "search" : "close"}
            help={t("stash.scan.lookup")}
            onClick={() => view.set({ needle: needle === null ? "" : null })}
          />
          <SymbolButton
            icon={state.view === "tiles" ? "grid" : "list"}
            help={t("stash.airtable.view")}
            onClick={(event) =>
              showMenu(
                event,
                (
                  [
                    ["table", "Tabelle"],
                    ["list", "Liste"],
                    ["tiles", "Kacheln"],
                  ] as const
                ).map(([id, label]) => ({ label, checked: state.view === id, run: () => m.stash.set({ view: id }) })),
              )
            }
          />
          <SymbolButton icon="plus" help={t("stash.neuerEintrag")} onClick={() => m.addItem()} />
          <SymbolButton
            icon="more"
            help={t("chrome.count.more")}
            onClick={(event) =>
              showMenu(event, [
                { label: t("stash.csvEinlesen"), run: () => void startImport() },
                { label: t("stash.alsCsvSichern"), run: () => void exportFile(`${d.name}.csv`, m.exportRows(d, list)) },
                "separator",
                { label: t("stash.spaltenUndBereich"), run: () => m.openItem(FIELDS) },
              ])
            }
          />
          <SymbolButton icon={control.soloed ? "shrink" : "expand"} help={t("chrome.lane.solo")} onClick={control.solo} />
        </>
      }
      foot={
        chosen > 0 && (
          <>
            <b className="chosen">{count(chosen, "Eintrag markiert", "Einträge markiert")}</b>
            <span className="spacer" />
            <TextButton accent icon="cart" onClick={(event) => showMenu(event, checkoutMenu(marked()))}>
              {t("stash.basket.checkout")}
            </TextButton>
            <TextButton signal onClick={() => m.removeItems(state.marked)}>
              {t("stash.item.delete")}
            </TextButton>
            <SymbolButton icon="close" help={t("stash.markierungAufheben")} onClick={() => m.stash.set({ marked: [] })} />
          </>
        )
      }
    >
      <Items state={state} list={list} />
    </Lane>
  );
}

function Left({ control }: { control: LaneControl }) {
  const state = m.stash.use();
  const d = m.dataset(state);
  const groups = [...new Set(d.items.map((i) => m.text(d, i, "group")))].sort((a, b) => a.localeCompare(b, "de"));
  const pick = (group: string) => m.stash.set({ group });
  const size = (group: string) => d.items.filter((i) => inGroup(d, i, group)).length;
  const switchMenu = (event: MouseEvent) =>
    showMenu(event, [
      ...state.datasets.map((x) => ({
        label: x.name,
        checked: x.id === d.id,
        hint: String(x.items.length),
        run: () => m.stash.set({ current: x.id, group: "all", cards: [], marked: [] }),
      })),
      "separator",
      ...m.PACKS.map((pack) => ({
        label: t("stash.neuerBereich", pack.name),
        run: () => m.addDataset(pack.id, pack.name === "Leer" ? "Neuer Bereich" : pack.name),
      })),
    ]);
  return (
    <Lane
      name={t("stash.editor.stock")}
      onFold={control.fold}
      head={
        <button className="switcher" onClick={switchMenu}>
          <h2>
            <span>{d.name}</span>
          </h2>
          <span aria-hidden="true">⌄</span>
        </button>
      }
    >
      <LaneRow
        icon="box"
        label={t("settings.flows.connector.all")}
        count={d.items.length}
        selected={state.group === "all"}
        onClick={() => pick("all")}
      />
      {m.byRole(d, "min") && (
        <LaneRow
          icon="alert"
          label={t("stash.nachbestellen")}
          count={size("low")}
          selected={state.group === "low"}
          onClick={() => pick("low")}
        />
      )}
      {m.byRole(d, "amount") && size("uncounted") > 0 && (
        <LaneRow
          icon="question"
          label={t("stash.nichtGezahlt")}
          count={size("uncounted")}
          selected={state.group === "uncounted"}
          onClick={() => pick("uncounted")}
        />
      )}
      {m.byRole(d, "group") && groups.length > 0 && <SectionHead>{m.byRole(d, "group")!.name}</SectionHead>}
      {m.byRole(d, "group") &&
        groups.map((g) => (
          <LaneRow
            key={g}
            letters={initials(g) || "–"}
            label={g || "Ohne Gruppe"}
            count={size(`g:${g}`)}
            selected={state.group === `g:${g}`}
            onClick={() => pick(`g:${g}`)}
            onDrop={(event) => m.setValue(d.id, event.dataTransfer.getData("text/plain"), m.byRole(d, "group")!, g)}
          />
        ))}
      {d.bin.length > 0 && (
        <>
          <SectionHead>{t("stash.beiseite")}</SectionHead>
          <LaneRow
            icon="trash"
            label={t("stash.geloschtes")}
            count={d.bin.length}
            onClick={(event) =>
              showMenu(
                event,
                d.bin.slice(0, 15).map((item) => ({
                  label: t("stash.zuruckholen", m.text(d, item, "title") || "Ohne Bezeichnung"),
                  run: () => m.restore(d.id, [item.id]),
                })),
              )
            }
          />
        </>
      )}
    </Lane>
  );
}

function Right({ control }: { control: LaneControl }) {
  const state = m.stash.use();
  const { pending } = pendingImport.use();
  const d = m.dataset(state);
  const finish = () => {
    pendingImport.set({ pending: null });
    m.closeItem(IMPORT);
  };
  const cards = state.cards.flatMap<StackCard>((id) => {
    if (id === FIELDS)
      return [{ id, mark: <Mark icon="list" />, title: t("stash.syncSheet.columns"), meta: d.name, body: <FieldsCard dataset={d} /> }];
    if (id === IMPORT)
      return pending
        ? [
            {
              id,
              mark: <Mark icon="save" />,
              title: t("stash.source.readNow"),
              meta: t("stash.source.preview"),
              body: (
                <ImportCard
                  dataset={d}
                  pending={pending}
                  change={(p) => pendingImport.set({ pending: p })}
                  done={finish}
                />
              ),
            },
          ]
        : [];
    const item = d.items.find((i) => i.id === id);
    if (!item) return [];
    const title = m.text(d, item, "title") || "Neuer Eintrag";
    return [
      {
        id,
        mark: <Photo id={item.image?.id} path={item.imagePath} fallback={title} />,
        title,
        meta: m.text(d, item, "subtitle") || d.name,
        menu: [{ label: t("stash.item.delete"), signal: true, run: () => m.removeItems([item.id]) }],
        body: <ItemCard dataset={d} item={item} />,
        foot: (
          <>
            <span className="spacer" />
            <TextButton icon="cart" onClick={(event) => showMenu(event, checkoutMenu([m.piece(d, item)]))}>
              {t("stash.basket.checkout")}
            </TextButton>
          </>
        ),
      },
    ];
  });
  return (
    <StackLane
      name={t("stash.export.column.name")}
      cards={cards}
      empty={t("stash.einenEintragWahlenDann")}
      bring={m.openItem}
      close={(id) => (id === IMPORT ? finish() : m.closeItem(id))}
      onFold={control.fold}
    />
  );
}

function useStashPane(): Pane {
  const state = m.stash.use();
  const d = m.dataset(state);
  return {
    names: { left: "Bestand", center: d.name, right: "Artikel" },
    marks: {
      left: [
        { id: "all", icon: "box", help: t("settings.flows.connector.all"), on: state.group === "all", run: () => m.stash.set({ group: "all" }) },
        {
          id: "low",
          icon: "alert",
          help: t("stash.nachbestellen"),
          on: state.group === "low",
          run: () => m.stash.set({ group: "low" }),
        },
      ],
      center: [{ id: "new", icon: "plus", help: t("stash.neuerEintrag"), run: () => m.addItem() }],
      right: [],
    },
    render: (side, control) =>
      side === "left" ? (
        <Left control={control} />
      ) : side === "center" ? (
        <Center control={control} />
      ) : (
        <Right control={control} />
      ),
  };
}

export const stashArea: Area = {
  id: "stash",
  usePane: useStashPane,
  search: (needle) =>
    m.stash.get().datasets.flatMap((d) =>
      d.items
        .filter((i) => matches(needle, ...Object.values(i.values).map(String)))
        .map((i) => ({
          id: `${d.id}/${i.id}`,
          title: m.text(d, i, "title") || "Ohne Bezeichnung",
          detail: [d.name, m.text(d, i, "place")].filter(Boolean).join(" · "),
          open: () => {
            m.stash.set({ current: d.id, group: "all" });
            m.openItem(i.id);
          },
        })),
    ),
  today: () =>
    m.stash.get().datasets.flatMap((d) =>
      d.items
        .filter((i) => m.isLow(d, i))
        .map((i) => ({
          id: i.id,
          title: m.text(d, i, "title"),
          detail: d.name,
          meta: t("mail.list.progress", m.number(d, i, "amount") ?? "–", m.number(d, i, "min") ?? "–"),
          signal: true,
          open: () => {
            go("stash");
            m.stash.set({ current: d.id, group: "low" });
            m.openItem(i.id);
          },
        })),
    ),
};
