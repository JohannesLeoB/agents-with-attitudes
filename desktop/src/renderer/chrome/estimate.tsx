// The estimate card, built from the rows and controls of the other parts. It shows what an estimate says (range, middle, confidence), the base values it stood on with the layer
// each came from, what is open, and where the company's own values could not be loaded; and it offers the correction form and the list of what was learned.
// It holds no data of its own: the area that shows it hands in the estimate and the actions. Origin labels belong to the result rows, never to a field the user types into.
import { type ReactNode, useState } from 'react'
import type { BasisValue, Card } from '../../shared/estimate/engine'
import { cabinetTargetKnown, type OfferEntry, type Position, type Summary } from '../../shared/estimate/learning'
import { reasons, type Reason } from '../../shared/estimate/types'
import { locale, money, named, sentence, t } from '../core/texts'
import { TextButton } from './basics'
import { BlockHead, BlockNote, Buttons, Choice, FieldRow, Fold, Hint, NumberField, Toggle, ValueField, ValueText } from './fields'

const number = new Intl.NumberFormat(locale, { maximumFractionDigits: 2 })
const percent = new Intl.NumberFormat(locale, { style: 'percent', maximumFractionDigits: 0 })

/** What a base value reads as: euros, a factor, hours or kilometres. */
const valueText = (entry: BasisValue) =>
  entry.unit === 'eur' ? money(entry.value) : entry.unit === 'factor' ? `×${number.format(entry.value)}` : `${number.format(entry.value)} ${t(entry.unit === 'hours' ? 'estimate.unit.hours' : 'estimate.unit.km')}`

/** The name of a base value: a value of an offer names itself, the values of the kitchen model have their texts, a workshop's factor names the workshop. */
export const basisLabel = (entry: Pick<BasisValue, 'key' | 'label'>) =>
  entry.label ?? (entry.key.startsWith('werkstatt_faktor_') ? `${t('estimate.cabinetTarget.werkstatt_faktor')} ${entry.key.slice('werkstatt_faktor_'.length)}` : named(`estimate.cabinetTarget.${entry.key}`, entry.key))

const sourceText = (entry: BasisValue) => [t(`estimate.source.${entry.source}`), entry.detail].filter(Boolean).join(' · ')

/** Where the company's own tables stand: a failed load is said with its reason and a way to try again; it never passes the pack's numbers off as the company's. */
function Setup({ card, onRetry }: { card: Card; onRetry: () => void }) {
  const { setup } = card
  return (
    <>
      {setup.company === 'failed' && setup.companyFailure && (
        <>
          <BlockNote>{t('estimate.card.companyFailed', sentence(setup.companyFailure))}</BlockNote>
          <Buttons>
            <TextButton icon="retry" onClick={onRetry}>
              {t('estimate.card.retry')}
            </TextButton>
          </Buttons>
        </>
      )}
      {setup.company === 'notSet' && <Hint>{t('estimate.card.companyNotSet')}</Hint>}
      {setup.corpus === 'failed' && setup.corpusFailure && <BlockNote>{t('estimate.card.corpusFailed', sentence(setup.corpusFailure))}</BlockNote>}
    </>
  )
}

/** One estimate: range, middle, confidence, the parts, the values it stood on, and what it assumes and leaves out. */
export function EstimateCard({ card, onRetry, extra }: { card: Card; onRetry: () => void; extra?: ReactNode }) {
  const [basis, setBasis] = useState(false)
  return (
    <>
      <Setup card={card} onRetry={onRetry} />
      <FieldRow label={t('estimate.card.range')} sub={sentence({ key: card.model === 'cabinet' ? 'estimate.model.cabinet' : 'estimate.model.evidence', arguments: [] })}>
        <ValueText>
          {money(card.minNet)} – {money(card.maxNet)}
        </ValueText>
      </FieldRow>
      <FieldRow label={t('estimate.card.mid')} sub={card.baseMidNet !== card.midNet ? t('estimate.card.beforeFactors', money(card.baseMidNet)) : undefined}>
        <ValueText>{money(card.midNet)}</ValueText>
      </FieldRow>
      <FieldRow label={t('estimate.card.confidence')}>
        <ValueText>{percent.format(card.confidence)}</ValueText>
      </FieldRow>
      {card.lines.map((line, index) => (
        <FieldRow key={index} label={sentence(line.label)}>
          <ValueText>{line.amount !== undefined && line.kind !== 'open' ? money(line.amount) : t('estimate.card.open')}</ValueText>
        </FieldRow>
      ))}
      {card.costFloor > 0 && (
        <FieldRow label={t('estimate.card.floor')} sub={t('estimate.card.floorNote')}>
          <ValueText>{money(card.costFloor)}</ValueText>
        </FieldRow>
      )}
      <Fold label={t('estimate.card.basis')} note={card.basis.length} open={basis} onToggle={() => setBasis(!basis)}>
        {card.basis.map((entry) => (
          <FieldRow key={entry.key} label={basisLabel(entry)} sub={sourceText(entry)}>
            <ValueText>{valueText(entry)}</ValueText>
          </FieldRow>
        ))}
      </Fold>
      {card.hints.map((hint, index) => (
        <Hint key={index}>{sentence(hint)}</Hint>
      ))}
      {extra}
    </>
  )
}

/** What a correction can be about: the estimate as a whole (the right total), or one base value of the kitchen model (the right value). */
export function EstimateCorrection({ card, onWhole, onValue }: {
  card: Card
  onWhole: (total: number, ground: string, reason: Reason, learn: boolean) => void
  onValue: (key: string, value: number, ground: string, reason: Reason, learn: boolean) => void
}) {
  const [what, setWhat] = useState('whole')
  const [value, setValue] = useState<number | undefined>(undefined)
  const [reason, setReason] = useState<Reason>('real_offer_received')
  const [learn, setLearn] = useState(true)
  const [ground, setGround] = useState('')
  const keys = card.basis.filter((entry) => cabinetTargetKnown(entry.key))
  const whole = what === 'whole'
  const name = t(whole ? 'estimate.correct.wholeValue' : 'estimate.correct.value')
  return (
    <>
      <FieldRow label={t('estimate.correct.what')}>
        <Choice value={what} onChange={setWhat} options={[['whole', t('estimate.correct.whole')], ...keys.map((entry) => [entry.key, basisLabel(entry)] as [string, string])]} />
      </FieldRow>
      <FieldRow label={name}>
        <NumberField value={value} label={name} above={0} onCommit={setValue} />
      </FieldRow>
      <FieldRow label={t('estimate.correct.reason')}>
        <Choice value={reason} onChange={setReason} options={reasons.map((id) => [id, t(`estimate.reason.${id}`)] as [Reason, string])} />
      </FieldRow>
      <FieldRow label={t('estimate.correct.ground')}>
        <ValueField label={t('estimate.correct.ground')} value={ground} wide onChange={setGround} />
      </FieldRow>
      <FieldRow label={t('estimate.correct.learn')} sub={t('estimate.correct.learnNote')}>
        <Toggle label={t('estimate.correct.learn')} on={learn} onChange={setLearn} />
      </FieldRow>
      <Buttons>
        <TextButton accent disabled={value === undefined || card.estimateID === 'preview'} onClick={() => value !== undefined && (whole ? onWhole(value, ground, reason, learn) : onValue(what, value, ground, reason, learn))}>
          {t('estimate.correct.save')}
        </TextButton>
      </Buttons>
    </>
  )
}

export type EstimateLearned = { summary: Summary; pendingOffers: OfferEntry[]; pendingPositions: Position[]; learnedValues: Record<string, number> }
export type LearningActions = {
  promote: (candidateID: string) => void
  promoteValue: (candidateID: string) => void
  withdraw: (key: string) => void
  confirmOffer: (id: string) => void
  confirmPosition: (id: string) => void
  sync: () => void
}

/** Candidates the corrections grew, values taken over, and the offers and positions waiting for the user's yes. */
export function EstimateLearning({ learned, actions }: { learned: EstimateLearned; actions: LearningActions }) {
  const { summary, pendingOffers, pendingPositions, learnedValues } = learned
  const promotable = (status: string) => status === 'candidate' || status === 'strong_candidate'
  const factors = summary.candidates.filter((c) => promotable(c.status))
  const values = summary.cabinetCandidates.filter((c) => promotable(c.status))
  const taken = Object.entries(learnedValues)
  const nothing = !factors.length && !values.length && !summary.activeFactors.length && !taken.length && !pendingOffers.length && !pendingPositions.length
  return (
    <>
      <BlockHead>{t('estimate.learning.head')}</BlockHead>
      {nothing && <BlockNote>{t('estimate.learning.none', summary.sessions, summary.adjustments)}</BlockNote>}
      {factors.map((c) => (
        <FieldRow key={c.id} label={`${t(`estimate.reason.${c.reason}`)} · ${t(`estimate.target.${c.target}`)}`} sub={t('estimate.learning.candidate', c.sampleCount, number.format(c.weightedPercentDelta))}>
          <TextButton onClick={() => actions.promote(c.id)}>{t('estimate.learning.promote')}</TextButton>
        </FieldRow>
      ))}
      {values.map((c) => (
        <FieldRow key={c.id} label={basisLabel({ key: c.key })} sub={t('estimate.learning.valueCandidate', c.sampleCount, number.format(c.currentValue), number.format(c.proposedValue))}>
          <TextButton onClick={() => actions.promoteValue(c.id)}>{t('estimate.learning.promote')}</TextButton>
        </FieldRow>
      ))}
      {summary.activeFactors.map((f) => (
        <FieldRow key={f.id} label={`${t(`estimate.reason.${f.reason}`)} · ${t(`estimate.target.${f.target}`)}`} sub={t('estimate.learning.active', f.sampleCount)}>
          <ValueText>{`${f.weightedPercentDelta > 0 ? '+' : ''}${number.format(f.weightedPercentDelta)} %`}</ValueText>
        </FieldRow>
      ))}
      {taken.map(([key, value]) => (
        <FieldRow key={key} label={basisLabel({ key })} sub={t('estimate.learning.taken')}>
          <ValueText>{number.format(value)}</ValueText>
          <TextButton onClick={() => actions.withdraw(key)}>{t('estimate.learning.withdraw')}</TextButton>
        </FieldRow>
      ))}
      {pendingOffers.map((offer) => (
        <FieldRow key={offer.id} label={offer.partner} sub={t('estimate.learning.offer', t(`estimate.offerStatus.${offer.offerStatus}`), offer.offerDate ?? '')}>
          <ValueText>{money(offer.netEur)}</ValueText>
          <TextButton onClick={() => actions.confirmOffer(offer.sourceRecordID)}>{t('estimate.learning.confirm')}</TextButton>
        </FieldRow>
      ))}
      {pendingPositions.map((position) => (
        <FieldRow key={position.id} label={position.title} sub={t('estimate.learning.position', position.sourceFile, position.pageNumber)}>
          <ValueText>{money(position.netPrice)}</ValueText>
          <TextButton onClick={() => actions.confirmPosition(position.id)}>{t('estimate.learning.confirm')}</TextButton>
        </FieldRow>
      ))}
      <Buttons>
        <TextButton icon="sync" onClick={actions.sync}>
          {t('estimate.learning.sync')}
        </TextButton>
      </Buttons>
    </>
  )
}
