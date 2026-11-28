import type { Icon, Logo } from "../../chrome/basics";
import { t } from "../../design/text";
import claude from "../../design/logos/claude.svg";
import clickup from "../../design/logos/clickup.svg";
import google from "../../design/logos/google.svg";
import dhl from "../../design/logos/dhl.svg";
import clockodo from "../../design/logos/clockodo-kreis.png";
import airtable from "../../design/logos/airtable-farbe.png";
import sevdesk from "../../design/logos/sevdesk.png";

export const GROUPS: [string, Icon][] = [
  ["me", "person"],
  ["company", "building"],
  ["connections", "plug"],
  ["mail", "envelope"],
  ["projects", "folder"],
  ["areas", "grid"],
  ["system", "system"],
];
export const groupName = (id: string) => t(`settings.group.${id}`);

export type Entry = {
  id: string;
  title: string;
  text: string;
  meta?: string;
  logo?: Logo;
  section?: string;
  note?: string;
  add?: boolean;
};

export const CONNECTORS = [
  {
    id: "google",
    title: "Google",
    logo: { src: google, kind: "mark" } as Logo,
    text: "Mail, Kalender, Kontakte, Dateien",
    section: "Persönlich",
    hosts: "accounts.google.com · gmail.googleapis.com · www.googleapis.com",
  },
  {
    id: "clickup",
    title: "ClickUp",
    logo: { src: clickup, kind: "mark" } as Logo,
    text: "Aufgaben",
    section: "Persönlich",
    hosts: "api.clickup.com",
  },
  {
    id: "clockodo",
    title: "Clockodo",
    logo: { src: clockodo, kind: "full", ground: "#3657f7" } as Logo,
    text: "Zeiten",
    section: "Persönlich",
    hosts: "my.clockodo.com",
  },
  {
    id: "claude",
    title: "Claude",
    logo: { src: claude, kind: "full", ground: "#d77655" } as Logo,
    text: "Assistent",
    section: "Persönlich",
    hosts: "api.anthropic.com",
  },
  {
    id: "airtable",
    title: "Airtable",
    logo: { src: airtable, kind: "mark" } as Logo,
    text: "Katalog, Lager, Kunden",
    section: "Für die Firma",
    hosts: "api.airtable.com",
  },
  {
    id: "sevdesk",
    title: "sevDesk",
    logo: { src: sevdesk, kind: "full", ground: "#fb523b" } as Logo,
    text: "Belege",
    section: "Für die Firma",
    hosts: "my.sevdesk.de",
  },
  {
    id: "dhl",
    title: "DHL",
    logo: { src: dhl, kind: "wide", ground: "#ffcb01" } as Logo,
    text: "Sendungen",
    section: "Für die Firma",
    hosts: "api-eu.dhl.com",
  },
];
