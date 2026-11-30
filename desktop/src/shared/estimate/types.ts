import type { Note } from './notes'

export type ComponentType =
  | 'base_cabinet_run' | 'island' | 'tall_cabinet_block' | 'wall_cabinets' | 'stone_countertop' | 'worktop_scope' | 'appliance_scope'
  | 'drawer_addon' | 'delivery' | 'installation' | 'project_logistics' | 'aggregate_kitchen' | 'other'
export type ComponentClass = 'base_unit' | 'kitchen_run' | 'island' | 'tall_cabinet_block' | 'aggregate_kitchen' | 'worktop_surface' | 'logistics' | 'appliance_handling' | 'alternative' | 'unknown_review'
export type Unit = 'lfm' | 'piece' | 'scope' | 'm2'
export type SizeQuality = 'measured' | 'estimated' | 'implausible'
export type Density = 'none' | 'low' | 'medium' | 'high' | 'very_high' | 'unknown'

export type Component = {
  type: ComponentType
  quantity: number
  unit: Unit
  widthM?: number
  heightM?: number
  depthM?: number
  drawerCount: number
  materials: string[]
  scopeNotes: Note[]
  sizeQuality: SizeQuality
  componentClass: ComponentClass
}

export type Scope = { includesDelivery: boolean; includesInstallation: boolean; excludesAppliances: boolean; excludesWorktop: boolean; excludesStone: boolean; notes: Note[] }
export type Input = { rawText: string; components: Component[]; materials: string[]; scope: Scope }
export type Range = { low: number; expected: number; high: number }

/** A price the estimator can stand on: a line of a read-in offer, a rule of the pack, a confirmed offer or position. */
export type Anchor = {
  candidateID: string; sourceFile: string; page: number; project: string; component: string; trade: string; priceNetGuess: number; confidence: number
  proposedStatus: string; supersededBy?: string; decisionScore: number; title: string; evidenceQuote: string; carryforwardRuleStatus: string
  ruleSafePriceNet?: number; ruleNotes: string; componentClass: ComponentClass; sourceKind: 'pdf_offer' | 'rule_based_anchor'; equipmentDensity: Density
}

export type Evidence = { priceAnchorID: string; sourceFile: string; page: number; project: string; component: string; scope: string; confidence: number; netPrice: number; unitPrice?: number; quote: string; risksExcluded: Note[] }
export type Requirement = { component: Component; allowed: ComponentClass[]; forbidden: ComponentClass[]; minEvidenceCount: number; maxScaleFactor: number }
export type Line = { component: Component; priceRange: Range; evidence: Evidence[]; rationale: Note }
export type BottomUp = { laborNet: number; materialNet: number; total: number; cabinetEquivalents: number; frontAreaM2: number; assumptions: Note[] }

export type Reason = 'material_underestimated' | 'execution_complexity' | 'supplier_level' | 'market_price' | 'logistics' | 'gut_feeling' | 'real_offer_received' | 'final_invoice_received' | 'correction_error'
export const reasons: Reason[] = ['material_underestimated', 'execution_complexity', 'supplier_level', 'market_price', 'logistics', 'gut_feeling', 'real_offer_received', 'final_invoice_received', 'correction_error']
export const reasonWeight = (reason: Reason) => (reason === 'final_invoice_received' ? 2 : reason === 'real_offer_received' ? 1.6 : reason === 'gut_feeling' ? 0.6 : reason === 'correction_error' ? 0.25 : 1)
export type Target = 'whole_estimate' | 'kitchen_run' | 'island' | 'tall_cabinet_block' | 'drawers' | 'fronts' | 'worktop' | 'logistics'
export const targets: Target[] = ['whole_estimate', 'kitchen_run', 'island', 'tall_cabinet_block', 'drawers', 'fronts', 'worktop', 'logistics']
export type Status = 'active' | 'inactive' | 'superseded' | 'promoted' | 'candidate' | 'strong_candidate' | 'review_outlier'

export type Factor = { id: string; candidateID: string; createdAt: string; reason: Reason; target: Target; multiplier: number; weightedPercentDelta: number; sampleCount: number; status: Status }

export const targetMatches = (target: Target, component: Component, frontMaterials: string[]): boolean => {
  switch (target) {
    case 'whole_estimate': return true
    case 'kitchen_run': return component.componentClass === 'kitchen_run'
    case 'island': return component.componentClass === 'island'
    case 'tall_cabinet_block': return component.componentClass === 'tall_cabinet_block'
    case 'drawers': return component.type === 'drawer_addon' || component.drawerCount > 0
    case 'fronts': return component.materials.some((material) => frontMaterials.includes(material))
    case 'worktop': return component.componentClass === 'worktop_surface'
    case 'logistics': return component.componentClass === 'logistics'
  }
}

export const defaultClass = (type: ComponentType, unit: Unit): ComponentClass => {
  switch (type) {
    case 'base_cabinet_run': return unit === 'piece' ? 'base_unit' : 'kitchen_run'
    case 'island': return 'island'
    case 'tall_cabinet_block': return 'tall_cabinet_block'
    case 'wall_cabinets': return 'kitchen_run'
    case 'stone_countertop': case 'worktop_scope': return 'worktop_surface'
    case 'drawer_addon': return 'base_unit'
    case 'delivery': case 'installation': case 'project_logistics': return 'logistics'
    case 'appliance_scope': return 'appliance_handling'
    case 'aggregate_kitchen': return 'aggregate_kitchen'
    case 'other': return 'unknown_review'
  }
}
export const makeComponent = (made: Partial<Component> & Pick<Component, 'type' | 'quantity' | 'unit'>): Component => ({
  drawerCount: 0, materials: [], scopeNotes: [], sizeQuality: 'measured', componentClass: made.componentClass ?? defaultClass(made.type, made.unit), ...made,
})
export const emptyScope = (): Scope => ({ includesDelivery: false, includesInstallation: false, excludesAppliances: false, excludesWorktop: false, excludesStone: false, notes: [] })
