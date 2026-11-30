import { useEffect, useState } from "react";
import { BlockHead, BlockNote, Buttons, Choice, FacetList, FieldRow, Lane, Mark, Placeholder, RichRow, SectionHead, SymbolButton, TextButton, Toggle, ValueField, ValueText } from "../../chrome";
import type { Area, LaneControl, Pane } from "../../core/area";
import { useSignalReady } from "../../core/bridge";
import { connections, isConnected } from "../../core/connectors";
import { initials } from "../../core/format";
import { go } from "../../core/store";
import { locale, t } from "../../core/texts";
import * as m from "./model";
import "./times.css";

const dayName = (iso: string) => new Date(iso + "T12:00:00").toLocaleDateString(locale, { weekday: "long", day: "numeric", month: "long" });
const clockTime = (iso: string) => new Date(iso).toLocaleTimeString(locale, { hour: "2-digit", minute: "2-digit" });

function Left({ control }: { control: LaneControl }) {
  const { period, entries } = m.times.use();
  return (
    <Lane name={t("area.times.lane.leading")} title={t("area.times.lane.leading")} onFold={control.fold}>
      <FacetList
        groups={[{ id: "period", facets: m.PERIODS.map((id) => ({ id, icon: "clock" as const, label: t(`times.period.${id}`), selected: id === period, count: id === period ? entries.length : undefined })) }]}
        onPick={(id) => m.setPeriod(id as m.Period)}
      />
    </Lane>
  );
}

function NotConnected() {
  return (
    <Placeholder text={t("projects.time.notConnected.text")}>
      <TextButton onClick={() => go("settings")}>{t("projects.connect")}</TextButton>
    </Placeholder>
  );
}

function Center({ control }: { control: LaneControl }) {
  const { entries, loaded, failed, period } = m.times.use();
  connections.use();
  const days = [...new Set(entries.map(m.day))];
  return (
    <Lane name={t(`times.period.${period}`)} onFold={control.fold} head={<h2>{t(`times.period.${period}`)}</h2>}>
      {!isConnected("clockodo") ? (
        <NotConnected />
      ) : failed ? (
        <BlockNote>{t("projects.time.failed")}</BlockNote>
      ) : loaded && !entries.length ? (
        <Placeholder text={t("times.none")} />
      ) : (
        <>
          {entries.length > 0 && <BlockNote>{t("times.total", m.hours(m.total(entries)))}</BlockNote>}
          {days.map((iso) => {
            const of = entries.filter((entry) => m.day(entry) === iso);
            return (
              <div key={iso}>
                <SectionHead note={t("projects.time.hours", m.hours(m.total(of)))}>{dayName(iso)}</SectionHead>
                {of.map((entry) => (
                  <RichRow
                    key={entry.id}
                    mark={<Mark letters={initials(entry.customerName)} />}
                    title={[entry.customerName, entry.projectName].filter(Boolean).join(" · ")}
                    meta={t("projects.time.hours", m.hours(entry.seconds))}
                    lines={[entry.serviceName, entry.text].filter(Boolean)}
                    onClick={() => m.form.set({ project: entry.project ? String(entry.project) : "", service: String(entry.service), note: entry.text, billable: entry.billable })}
                    actions={<SymbolButton icon="trash" help={t("projects.zeitEntfernen")} bare onClick={() => void m.remove(entry)} />}
                  />
                ))}
              </div>
            );
          })}
        </>
      )}
    </Lane>
  );
}

/** Ticks once a second while a clock runs, so the elapsed time on screen moves. */
function useNow(running: boolean) {
  const [now, setNow] = useState(Date.now());
  useEffect(() => {
    if (!running) return;
    const timer = window.setInterval(() => setNow(Date.now()), 1000);
    return () => window.clearInterval(timer);
  }, [running]);
  return now;
}

const clock = (ms: number) => {
  const whole = Math.max(0, Math.floor(ms / 1000));
  const pad = (n: number) => String(n).padStart(2, "0");
  return `${Math.floor(whole / 3600)}:${pad(Math.floor(whole / 60) % 60)}:${pad(whole % 60)}`;
};

function Right({ control }: { control: LaneControl }) {
  const { choices, clock: running, busy } = m.times.use();
  const state = m.form.use();
  const now = useNow(!!running);
  const projects: [string, string][] = (choices?.projects ?? []).map((p) => [String(p.id), [choices?.customers.find((c) => c.id === p.customer)?.name, p.name].filter(Boolean).join(" · ")]);
  const services: [string, string][] = (choices?.services ?? []).map((s) => [String(s.id), s.name]);
  const ready = !!state.project && !!state.service;
  const label = (id: number | undefined, list: { id: number; name: string }[] | undefined) => list?.find((x) => x.id === id)?.name ?? "";
  return (
    <Lane name={t("area.times.lane.trailing")} title={t("area.times.lane.trailing")} onFold={control.fold}>
      {!isConnected("clockodo") ? (
        <NotConnected />
      ) : (
        <>
          <BlockHead>{t("times.clock")}</BlockHead>
          {running ? (
            <FieldRow label={<span className="times-clock">{clock(now - new Date(running.since).getTime())}</span>} sub={t("times.clock.running", clockTime(running.since), [label(running.project, choices?.projects), label(running.service, choices?.services)].filter(Boolean).join(" · "))}>
              <TextButton accent disabled={busy} onClick={() => void m.stopClock()}>
                {t("times.clock.stop")}
              </TextButton>
            </FieldRow>
          ) : (
            <BlockNote>{t("times.clock.idle")}</BlockNote>
          )}
          <BlockHead>{t("projects.time.book")}</BlockHead>
          <FieldRow label={t("times.project")}>
            <Choice value={state.project} options={projects} text={state.project ? undefined : t("projects.time.choose")} label={t("times.project")} onChange={(project) => m.form.set({ project })} />
          </FieldRow>
          <FieldRow label={t("projects.time.service")}>
            <Choice value={state.service} options={services} label={t("projects.time.service")} onChange={(service) => m.form.set({ service })} />
          </FieldRow>
          <FieldRow label={t("projects.time.duration")} sub={t("projects.time.duration.sub")}>
            <ValueField single label={t("projects.time.duration")} prompt={t("projects.time.duration.prompt")} value={state.duration} onChange={(duration) => m.form.set({ duration })} />
          </FieldRow>
          <FieldRow label={t("projects.time.note")}>
            <ValueField single label={t("projects.time.note")} value={state.note} onChange={(note) => m.form.set({ note })} />
          </FieldRow>
          <FieldRow label={t("projects.time.billable")}>
            <Toggle label={t("projects.time.billable")} on={state.billable} onChange={(billable) => m.form.set({ billable })} />
          </FieldRow>
          {state.duration && !m.seconds(state.duration) && <ValueText>{t("projects.time.duration.prompt")}</ValueText>}
          <Buttons>
            <TextButton accent disabled={!ready || !m.seconds(state.duration) || busy} onClick={() => void m.book()}>
              {t("projects.time.book")}
            </TextButton>
            {!running && (
              <TextButton disabled={!ready || busy} onClick={() => void m.startClock()}>
                {t("times.clock.start")}
              </TextButton>
            )}
          </Buttons>
        </>
      )}
    </Lane>
  );
}

function useTimesPane(): Pane {
  const { loaded } = m.times.use();
  useSignalReady(loaded);
  useEffect(() => void m.load(), []);
  return {
    names: { left: t("area.times.lane.leading"), center: t("area.times"), right: t("area.times.lane.trailing") },
    marks: { left: [], center: [], right: [] },
    render: (side, control) => (side === "left" ? <Left control={control} /> : side === "center" ? <Center control={control} /> : <Right control={control} />),
  };
}

export const timesArea: Area = { id: "times", icon: "clock", usePane: useTimesPane };
