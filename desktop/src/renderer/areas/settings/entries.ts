import type { Icon, Logo } from "../../chrome";
import { t } from "../../core/texts";
import claude from "@resources/Assets.xcassets/claude.imageset/claude.svg";
import clickup from "@resources/Assets.xcassets/clickup.imageset/clickup.svg";
import google from "@resources/Assets.xcassets/google.imageset/google.svg";
import dhl from "@resources/Assets.xcassets/dhl.imageset/dhl.svg";
import clockodo from "@resources/Assets.xcassets/clockodo.imageset/clockodo-kreis.png";
import airtable from "@resources/Assets.xcassets/airtable.imageset/airtable-farbe.png";
import sevdesk from "@resources/Assets.xcassets/sevdesk.imageset/sevdesk.png";
import grounds from "@resources/connector_logos.json";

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
    title: t("settings.service.google.name"),
    logo: { src: google, kind: "mark" } as Logo,
    text: t("settings.mailKalenderKontakteDateien"),
    section: t("settings.service.group.personal"),
    hosts: "accounts.google.com · gmail.googleapis.com · www.googleapis.com",
  },
  {
    id: "clickup",
    title: t("settings.service.clickup.name"),
    logo: { src: clickup, kind: "mark" } as Logo,
    text: t("settings.privacy.category.todos"),
    section: t("settings.service.group.personal"),
    hosts: "api.clickup.com",
  },
  {
    id: "clockodo",
    title: t("settings.service.clockodo.name"),
    logo: { src: clockodo, ...grounds.clockodo } as Logo,
    text: t("settings.socket.time"),
    section: t("settings.service.group.personal"),
    hosts: "my.clockodo.com",
  },
  {
    id: "claude",
    title: t("settings.service.claude.name"),
    logo: { src: claude, ...grounds.claude } as Logo,
    text: t("settings.section.assistant"),
    section: t("settings.service.group.personal"),
    hosts: "api.anthropic.com",
  },
  {
    id: "github",
    title: t("assistant.github.name"),
    text: t("assistant.github.text"),
    section: t("settings.service.group.personal"),
    hosts: "api.github.com",
  },
  {
    id: "airtable",
    title: t("settings.service.airtable.name"),
    logo: { src: airtable, kind: "mark" } as Logo,
    text: t("settings.katalogLagerKunden"),
    section: t("settings.service.group.company"),
    hosts: "api.airtable.com",
  },
  {
    id: "sevdesk",
    title: "sevDesk",
    logo: { src: sevdesk, ...grounds.sevdesk } as Logo,
    text: t("settings.socket.documents"),
    section: t("settings.service.group.company"),
    hosts: "my.sevdesk.de",
  },
  {
    id: "dhl",
    title: t("settings.service.dhl.name"),
    logo: { src: dhl, ...grounds.dhl } as Logo,
    text: t("settings.socket.shipping"),
    section: t("settings.service.group.company"),
    hosts: "api-eu.dhl.com",
  },
];
