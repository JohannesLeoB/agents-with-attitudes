// The estimates of a project, as a block of its card: a field for a new request, the newest estimate in full, the earlier ones folded, the correction form and what the ledger learned.
import { useEffect, useState } from "react";
import { BlockHead, BlockNote, Buttons, Chip, EstimateCard, EstimateCorrection, EstimateLearning, FieldRow, Fold, TextButton, ValueField } from "../../chrome";
import * as e from "../../core/estimate";
import { locale, money, t } from "../../core/texts";

/** What the estimate came from, in words: its request, or where the plan or the assistant made it. */
const origin = (card: e.Stored["card"]) => card.request || (card.origin ? t(`estimate.origin.${card.origin.split(":")[0]}`, card.origin.split(":").slice(1).join(":")) : "");

export function EstimateBlock({ projectID }: { projectID: string }) {
  const { cards, learning, working } = e.estimates.use();
  const [text, setText] = useState("");
  const [opened, setOpened] = useState<string | undefined>(undefined);
  const [correcting, setCorrecting] = useState(false);
  useEffect(() => {
    void e.loadCards(projectID);
    void e.loadLearning();
  }, [projectID]);
  const [latest, ...earlier] = cards[projectID] ?? [];
  const ask = () => text.trim() && void e.make({ text, projectID, origin: "project" }).then((card) => card && setText(""));
  // Loading again reads the company's values anew and makes the newest request once more.
  const retry = () => void e.refresh().then(() => latest && e.make({ text: latest.card.request, projectID, origin: latest.card.origin }));
  return (
    <>
      <BlockHead>{t("estimate.block")}</BlockHead>
      <FieldRow label={t("estimate.request")}>
        <ValueField label={t("estimate.request")} prompt={t("estimate.request.prompt")} value={text} wide onChange={setText} />
      </FieldRow>
      <Buttons>
        <TextButton accent icon="plusMinus" disabled={working || !text.trim()} onClick={ask}>
          {t("estimate.make")}
        </TextButton>
      </Buttons>
      {!latest && <BlockNote>{t("estimate.none")}</BlockNote>}
      {latest && (
        <>
          <FieldRow label={t("estimate.latest")} sub={origin(latest.card)}>
            <Chip>{new Date(latest.createdAt).toLocaleDateString(locale)}</Chip>
          </FieldRow>
          <EstimateCard card={latest.card} onRetry={retry} />
          <Fold label={t("estimate.correct.head")} open={correcting} onToggle={() => setCorrecting(!correcting)}>
            <EstimateCorrection
              card={latest.card}
              onWhole={(total, ground, reason, learn) => void e.adjust(latest.card.estimateID, total / latest.card.midNet, ground, reason, learn, projectID)}
              onValue={(key, value, ground, reason, learn) => void e.correct(latest.card.estimateID, key, value, ground, reason, learn)}
            />
          </Fold>
        </>
      )}
      {earlier.map((entry) => (
        <Fold
          key={entry.sessionID}
          label={`${money(entry.card.midNet)} · ${new Date(entry.createdAt).toLocaleDateString(locale)}`}
          open={opened === entry.sessionID}
          onToggle={() => setOpened(opened === entry.sessionID ? undefined : entry.sessionID)}
        >
          <EstimateCard card={entry.card} onRetry={retry} />
        </Fold>
      ))}
      {learning && <EstimateLearning learned={learning} actions={e.learningActions} />}
    </>
  );
}
