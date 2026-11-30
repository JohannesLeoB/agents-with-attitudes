// What a Draws variant hands the estimator: the number of cabinets, the drawers of its Fächer by the drawer system each Fach names, and the front the variant is made of.
// The estimator stays a module of its own; this is only the translation from a plan to its request.
import raw from "@resources/draws_setup.json";
import estimatePack from "@resources/estimate_pack.json";
import { frontInfer } from "../../../shared/estimate/cabinet";
import { readPack } from "../../../shared/estimate/pack";
import { type MouseEvent, useEffect, useRef, useState } from "react";
import { Buttons, EstimateCard, Fold, Hint, TextButton, showMenu } from "../../chrome";
import * as e from "../../core/estimate";
import { notify } from "../../core/notices";
import { money, t } from "../../core/texts";
import type { Card } from "../../../shared/estimate/engine";
import { drawerSystems } from "./catalogue";
import type { Variant } from "./model";
import { parseSegments } from "./plan";
import { type Packs } from "./setup";
import { inventory } from "./sheet";

const pack = readPack(estimatePack);
const materials = (raw as { materials?: { id: string; name: string }[] }).materials ?? [];

/** The drawers of the variant by what its Fächer say: those of a Fach with a metal system, those of a solid-wood system, and the rest whose system the plan leaves open. */
function drawers(variant: Variant) {
  const found = { legrabox: 0, solid: 0 };
  for (const zone of variant.zones)
    parseSegments(zone.segments).forEach((_, index) => {
      for (const fach of zone.compartments[index] ?? []) {
        if (fach.kind !== "drawer") continue;
        const system = drawerSystems.find((entry) => entry.id === fach.system)?.material;
        if (system === "legrabox") found.legrabox += fach.count;
        else if (system) found.solid += fach.count;
      }
    });
  return found;
}

/** The estimate request of a variant, or nothing while it has no cabinet. The front is named by the pack's own name of the material the variant chose; without a choice it stays open and the estimator says so. */
export function estimateRequest(variant: Variant, packs: Packs, library: Parameters<typeof inventory>[2], text: string): e.Request | undefined {
  const inv = inventory(variant, packs, library);
  if (inv.cabinets < 1) return undefined;
  const front = materials.find((entry) => entry.id === variant.materials.front)?.name;
  const named = drawers(variant);
  const open = Math.max(0, inv.drawers - named.legrabox - named.solid);
  const solid = front !== undefined && frontInfer([front], pack).solidDrawers;
  return {
    text,
    override: {
      cabinetCount: inv.cabinets,
      frontExecution: front,
      drawersLegrabox: named.legrabox + (solid ? 0 : open),
      drawersSolid: named.solid + (solid ? open : 0),
    },
  };
}

/** The estimate of the variant as it is now (made again a moment after the plan changes), kept with a project when the user says so. */
export function EstimateOfVariant({ request, origin }: { request: e.Request; origin: string }) {
  const [card, setCard] = useState<Card | undefined>(undefined);
  const [open, setOpen] = useState(true);
  const [again, setAgain] = useState(0);
  const latest = useRef(0);
  const key = JSON.stringify(request);
  useEffect(() => {
    const mine = ++latest.current;
    const wait = setTimeout(() => void e.preview({ ...request, origin }).then((made) => mine === latest.current && setCard(made)), 350);
    return () => clearTimeout(wait);
    // The request is compared by its content, not by its identity.
  }, [key, origin, again]);
  const choices = e.projectChoices();
  const keep = (event: MouseEvent) =>
    showMenu(
      event,
      choices.map((choice) => ({
        label: choice.label,
        run: () => void e.make({ ...request, projectID: choice.id, origin }).then((made) => made && notify(t("estimate.kept", choice.label))),
      })),
    );
  return (
    <Fold label={t("estimate.fold")} note={card ? money(card.midNet) : undefined} open={open} onToggle={() => setOpen(!open)}>
      {card && <EstimateCard card={card} onRetry={() => void e.refresh().then(() => setAgain(again + 1))} />}
      {card && (
        <Buttons>
          <TextButton icon="plusMinus" disabled={!choices.length} onClick={keep}>
            {t("estimate.keep")}
          </TextButton>
        </Buttons>
      )}
      {!choices.length && card && <Hint>{t("estimate.keep.none")}</Hint>}
    </Fold>
  );
}
