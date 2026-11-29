// Colour swatches: a grid of named colours, one picked; small chips for a recent row.
export interface Swatch { id: string; hex: string; label: string }

const light = (hex: string) => {
  const n = parseInt(hex.slice(1), 16)
  return (0.299 * (n >> 16) + 0.587 * ((n >> 8) & 255) + 0.114 * (n & 255)) / 255 > 0.55
}

export function SwatchGrid({ swatches, selected, onPick, small = false }: {
  swatches: Swatch[]; selected?: string; onPick: (id: string) => void; small?: boolean
}) {
  return (
    <div className={'swatch-grid' + (small ? ' small' : '')} role="listbox">
      {swatches.map((s) => (
        <button key={s.id} role="option" aria-selected={s.id === selected} title={s.label} className={'swatch' + (s.id === selected ? ' selected' : '')}
          style={{ background: s.hex, color: light(s.hex) ? '#222' : '#fff' }} onClick={() => onPick(s.id)}>
          {small ? null : <span className="swatch-code">{s.id}</span>}
        </button>
      ))}
    </div>
  )
}
