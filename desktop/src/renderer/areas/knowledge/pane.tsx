import { useEffect } from "react";
import { BlockHead, Chip, FieldRow, Hint, IdRow, Lane, LaneRow, Placeholder, SectionHead, SymbolButton, TextButton, ValueText } from "../../chrome";
import type { Area, LaneControl, Pane } from "../../core/area";
import { useSignalReady } from "../../core/bridge";
import { t } from "../../core/texts";
import * as m from "./model";
import "./knowledge.css";

const CLEAR = t("knowledge.filter.clear");

/** Status decided is inverted, proposed filled, open outlined. */
const StatusChip = ({ item }: { item: m.Item }) => (
  <Chip on={item.atom.status === "decided"} filled={item.atom.status === "proposed"}>
    {m.valueLabel("status", item.atom.status)}
  </Chip>
);

function Left({ control }: { control: LaneControl }) {
  const { facets, needle } = m.view.use();
  const { items } = m.knowledge.use();
  const issues = m.problems();
  return (
    <Lane
      name={t("area.knowledge.lane.leading")}
      title={t("area.knowledge.lane.leading")}
      onFold={control.fold}
      tools={
        <TextButton onClick={m.clearFacets} disabled={needle === null && !Object.values(facets).some(Boolean)}>
          {CLEAR}
        </TextButton>
      }
    >
      {m.FACETS.map((facet) => ({ facet, values: m.facetValues(items, facets, needle, facet) }))
        .filter(({ values }) => values.length > 0)
        .map(({ facet, values }) => (
        <div key={facet}>
          <SectionHead>{t("knowledge.facet." + facet)}</SectionHead>
          {values.map((entry) => (
            <LaneRow
              key={entry.value}
              label={entry.label}
              selected={facets[facet] === entry.value}
              count={entry.count}
              onClick={() => m.toggleFacet(facet, entry.value)}
            />
          ))}
        </div>
      ))}
      {issues.length > 0 && (
        <div>
          <SectionHead>{t("knowledge.problems", issues.length)}</SectionHead>
          {issues.map(({ set, problem }) => (
            <Hint key={`${set}/${problem.file}/${problem.line}/${problem.field ?? ""}`}>
              {t("knowledge.problem." + problem.reason, set + "/" + problem.file, problem.line, problem.field ?? "")}
            </Hint>
          ))}
        </div>
      )}
    </Lane>
  );
}

function Center({ control }: { control: LaneControl }) {
  const { facets, needle, selected } = m.view.use();
  const { items, done } = m.knowledge.use();
  const list = m.passing(items, facets, needle);
  const current = m.chosen(list, selected);
  // A choice made elsewhere (a link, the command menu) may lie outside what the lane shows.
  useEffect(() => {
    document.querySelector(".id-row[aria-current=true]")?.scrollIntoView({ block: "nearest" });
  }, [current?.key]);
  return (
    <Lane
      name={t("area.knowledge.lane.center")}
      onFold={control.fold}
      head={
        needle !== null ? (
          <input
            autoFocus
            className="search"
            value={needle}
            placeholder={t("knowledge.search")}
            aria-label={t("knowledge.search.label")}
            onChange={(event) => m.view.set({ needle: event.target.value })}
            onKeyDown={(event) => event.key === "Escape" && m.view.set({ needle: null })}
          />
        ) : (
          <h2>
            <span>{t("area.knowledge.lane.center")}</span>
          </h2>
        )
      }
      tools={
        <>
          {items.length > 0 && <span className="counter knowledge-count">{t("knowledge.count", list.length, items.length)}</span>}
          <SymbolButton icon={needle === null ? "search" : "close"} help={t("knowledge.search.label")} onClick={() => m.view.set({ needle: needle === null ? "" : null })} />
        </>
      }
    >
      {done && items.length === 0 && <Placeholder text={t("knowledge.empty.none")} />}
      {items.length > 0 && list.length === 0 && <Placeholder text={t("knowledge.empty.found")} />}
      {list.map((item) => (
        <IdRow
          key={item.key}
          id={item.atom.id}
          title={m.shown(item)}
          selected={item.key === current?.key}
          onClick={() => m.view.set({ selected: item.key })}
          chips={
            <>
              <Chip>{[m.valueLabel("domain", item.atom.domain), m.valueLabel("kind", item.atom.kind)].filter(Boolean).join(" · ")}</Chip>
              <StatusChip item={item} />
              <Chip>{m.valueLabel("evidence", item.atom.evidence)}</Chip>
            </>
          }
        />
      ))}
    </Lane>
  );
}

/** One quiet row of the detail: label and value, only when there is a value. */
const Fact = ({ name, children }: { name: string; children?: string }) =>
  children ? (
    <FieldRow label={name}>
      <ValueText>{children}</ValueText>
    </FieldRow>
  ) : null;

/** A longer text under its own head. */
const Block = ({ name, children, code }: { name: string; children?: string; code?: boolean }) =>
  children ? (
    <>
      <BlockHead>{name}</BlockHead>
      <p className={code ? "detail-text code" : "detail-text"}>{children}</p>
    </>
  ) : null;

function Detail({ item }: { item: m.Item }) {
  const { atom } = item;
  const second = m.other(item);
  const cited = m.records<NonNullable<typeof atom.sources>[number]>(atom.sources);
  const made = m.records<NonNullable<typeof atom.links>[number]>(atom.links);
  const concepts = m.list(atom.concepts);
  return (
    <div className="knowledge-detail">
      <div className="detail-statements">
        <p className="detail-statement">{m.shown(item)}</p>
        {second && <p className="detail-quiet">{second}</p>}
      </div>
      <Fact name={t("knowledge.facet.kind")}>{m.valueLabel("kind", atom.kind)}</Fact>
      <Fact name={t("knowledge.facet.domain")}>{m.valueLabel("domain", atom.domain)}</Fact>
      <Fact name={t("knowledge.facet.status")}>{m.valueLabel("status", atom.status)}</Fact>
      <Fact name={t("knowledge.facet.evidence")}>{m.valueLabel("evidence", atom.evidence)}</Fact>
      <Fact name={t("knowledge.facet.stage")}>{m.valueLabel("stage", atom.stage)}</Fact>
      <Fact name={t("knowledge.field.value")}>{m.valueText(atom.value)}</Fact>
      <Fact name={t("knowledge.field.proposed_by")}>{m.str(atom.proposed_by)}</Fact>
      <Fact name={t("knowledge.field.decided_by")}>{m.str(atom.decided_by)}</Fact>
      <Fact name={t("knowledge.field.added")}>{m.str(atom.added)}</Fact>
      <Fact name={t("knowledge.field.checked")}>{m.str(atom.checked)}</Fact>
      <Block name={t("knowledge.field.condition")}>{m.str(atom.condition)}</Block>
      <Block name={t("knowledge.field.formula")} code>
        {m.str(atom.formula)}
      </Block>
      <Block name={t("knowledge.field.applies_to")} code>
        {m.list(atom.applies_to).join(", ")}
      </Block>
      <Block name={t("knowledge.field.rule")} code>
        {m.str(atom.rule)}
      </Block>
      <Block name={t("knowledge.field.note")}>{m.str(atom.note)}</Block>
      {cited.length > 0 && (
        <>
          <BlockHead>{t("knowledge.field.sources")}</BlockHead>
          {cited.map((entry, index) => {
            const source = m.sourceOf(item, m.str(entry.id));
            return (
              <div className="detail-source" key={`${m.str(entry.id)}/${index}`}>
                <span className="detail-title">{m.str(source?.title) || m.str(entry.id)}</span>
                {m.str(source?.publisher) && <span className="detail-quiet">{m.str(source?.publisher)}</span>}
                {m.str(source?.title) && <span className="detail-quiet detail-id">{m.str(entry.id)}</span>}
                {m.str(entry.locator) && (
                  <span className="detail-quiet">
                    <b>{t("knowledge.field.locator")}</b> {m.str(entry.locator)}
                  </span>
                )}
              </div>
            );
          })}
        </>
      )}
      {concepts.length > 0 && (
        <>
          <BlockHead>{t("knowledge.field.concepts")}</BlockHead>
          <div className="detail-chips">
            {concepts.map((id) => (
              <Chip key={id}>{m.conceptLabel(item, id)}</Chip>
            ))}
          </div>
        </>
      )}
      {made.length > 0 && (
        <>
          <BlockHead>{t("knowledge.field.links")}</BlockHead>
          {made.map((link, index) => {
            const to = m.str(link.to);
            const linked = m.target(item, to);
            return (
              <div className="detail-link" key={`${to}/${index}`}>
                <span className="detail-quiet">{m.named("knowledge.link." + m.str(link.rel), m.str(link.rel))}</span>
                {linked ? (
                  <>
                    <Chip onClick={() => m.select(linked.key)}>{to}</Chip>
                    <span className="detail-quiet">{m.shown(linked)}</span>
                  </>
                ) : (
                  <span>{to.startsWith("CON-") ? m.conceptLabel(item, to) : to}</span>
                )}
              </div>
            );
          })}
        </>
      )}
    </div>
  );
}

function Right({ control }: { control: LaneControl }) {
  const { facets, needle, selected } = m.view.use();
  const { items } = m.knowledge.use();
  const current = m.chosen(m.passing(items, facets, needle), selected);
  return (
    <Lane key={current?.key} name={t("area.knowledge.lane.trailing")} title={current?.atom.id ?? t("area.knowledge.lane.trailing")} onFold={control.fold}>
      {current ? <Detail item={current} /> : <Placeholder text={t("knowledge.empty.pick")} />}
    </Lane>
  );
}

function useKnowledgePane(): Pane {
  useSignalReady(m.knowledge.use().done);
  return {
    names: { left: t("area.knowledge.lane.leading"), center: t("area.knowledge.lane.center"), right: t("area.knowledge.lane.trailing") },
    marks: { left: [], center: [], right: [] },
    render: (side, control) => (side === "left" ? <Left control={control} /> : side === "center" ? <Center control={control} /> : <Right control={control} />),
  };
}

export const knowledgeArea: Area = {
  id: "knowledge",
  icon: "lightbulb",
  usePane: useKnowledgePane,
  search: (needle) =>
    m.passing(m.knowledge.get().items, {}, needle).map((item) => ({
      id: item.key,
      title: m.shown(item),
      detail: t("knowledge.hit.detail", item.atom.id, m.valueLabel("domain", item.atom.domain)),
      open: () => m.open(item.key),
    })),
};
