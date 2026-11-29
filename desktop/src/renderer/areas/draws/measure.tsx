// Measures of a cabinet and of the kitchen: every field shows the value that is in force.
// The chain is always: typed on the cabinet, else typed on the variant, else the pack (draws_setup.json layers).
import { FieldRow, NumberField } from '../../chrome'
import { limits } from './edits'
import { cabinetSize } from './kitchen'
import type { Cabinet, CabinetOverride, KitchenSetup, VariantHeights } from './model'

/** The three kitchen heights of a variant: its own where typed, else the pack's. */
export function kitchenHeights(own: VariantHeights, setup: KitchenSetup): Record<'plinth' | 'carcass' | 'worktop', number> {
  return {
    plinth: own.plinth ?? setup.heights.plinth,
    carcass: own.carcass ?? setup.heights.cabinet,
    worktop: own.worktop ?? setup.heights.worktop,
  }
}

export interface CabinetMeasures { width: number; height: number; depth: number; plinth?: number }

/** What a cabinet is made of in mm. `plinth` only for cabinets that stand on the floor. */
export function measuresOf(cab: Cabinet, _override: CabinetOverride, width: number, setup: KitchenSetup, own: VariantHeights): CabinetMeasures | undefined {
  const kind = setup.kinds[cab.kind]
  if (!kind) return undefined
  const size = cabinetSize(cab, kind, width, own.carcass)
  return { width, height: size.h, depth: size.d, plinth: kind.mount === 'floor' ? kitchenHeights(own, setup).plinth : undefined }
}

/** A field row with the value in force. Emptying it takes the inherited value over; something invalid brings the shown value back. */
export function MeasureField({ label, value, range, onCommit }: {
  label: string
  value: number
  range: readonly [number, number]
  onCommit: (value: number | undefined) => void
}) {
  return (
    <FieldRow label={label}>
      <NumberField label={label} value={value} unit="mm" min={range[0]} max={range[1]} onCommit={onCommit} />
    </FieldRow>
  )
}

export { limits }
