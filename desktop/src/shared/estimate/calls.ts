// What the page can ask the estimator: one call with an op and its arguments, answered by a value or by a sentence of Resources. The main process answers it for the app,
// the browser's sample world answers it with the same code on a ledger in memory.
import type { Estimator, Loaded, Override } from './engine'
import { LearningFailure, type Ledger, type Offer, type Position } from './learning'
import { note, type Note } from './notes'
import type { Reason } from './types'
import { reasons } from './types'

export type Reply<T> = { value: T } | { error: Note }
export type Offers = { state: 'notSet' } | { state: 'loaded'; report: ReturnType<Ledger['syncOffers']> }
/** What differs between the app and the browser: where the company's incoming offers come from, and how the company's values are read again. */
export type Sources = { offers: () => Promise<Loaded<Offer[]>>; refresh: () => void; failure: (note: Note) => string }

const isReason = (value: unknown): value is Reason => reasons.includes(value as Reason)

export async function answer(estimator: Estimator, ledger: Ledger, sources: Sources, op: string, args: any = {}): Promise<Reply<unknown>> {
  try {
    return { value: await dispatch(estimator, ledger, sources, op, args) }
  } catch (error) {
    if (error instanceof LearningFailure) return { error: error.said }
    return { error: note('estimate.fail.other', String((error as Error)?.message ?? error)) }
  }
}

async function dispatch(estimator: Estimator, ledger: Ledger, sources: Sources, op: string, args: any): Promise<unknown> {
  switch (op) {
    case 'estimate': return estimator.estimate({ text: String(args.text ?? ''), projectID: args.projectID, override: args.override as Override | undefined, keep: args.keep, origin: args.origin })
    case 'cards': return ledger.cardsOf(String(args.projectID ?? ''))
    case 'learning': return { summary: ledger.summary(), pendingOffers: ledger.pendingOffers(), pendingPositions: ledger.pendingPositions(), learnedValues: ledger.learnedValues() }
    case 'adjust': return estimator.adjust({ estimateID: args.estimateID, factor: Number(args.factor), reason: isReason(args.reason) ? args.reason : undefined, ground: String(args.ground ?? ''), learn: args.learn !== false })
    case 'correct': return estimator.correct({ estimateID: args.estimateID, key: String(args.key), observed: Number(args.observed), reason: isReason(args.reason) ? args.reason : 'real_offer_received', note: String(args.note ?? ''), learn: args.learn !== false })
    case 'promote': return estimator.promote(String(args.candidateID))
    case 'promoteValue': return estimator.promoteValue(String(args.candidateID))
    case 'withdrawValue': ledger.withdrawLearnedValue(String(args.key)); estimator.refresh(); return {}
    case 'confirmOffer': ledger.confirmOffer(String(args.id)); return {}
    case 'confirmPosition': ledger.confirmPosition(String(args.id)); return {}
    case 'recordOffers': return ledger.syncOffers(args.offers as Offer[])
    case 'importPositions': return ledger.importPositions(args.positions as Position[])
    case 'syncOffers': {
      const loaded = await sources.offers()
      if (loaded.state === 'failed') throw new Error(sources.failure(loaded.failure))
      return loaded.state === 'loaded' ? { state: 'loaded', report: ledger.syncOffers(loaded.value) } : { state: 'notSet' }
    }
    case 'refresh': sources.refresh(); return {}
    default: throw new Error('unknown estimate call ' + op)
  }
}
