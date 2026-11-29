// Brush engine for the sketch editor: dabs for marker, pencil and watercolour, smooth ribbons for fineliner, ink and eraser,
// pick-up-and-drag for smudge. Each stroke paints into a stroke buffer that is shown live and merged on pen-up.

export type ToolId = 'marker' | 'fineliner' | 'ink' | 'pencil' | 'watercolor' | 'smudge' | 'eraser' | 'bearing'
export type Blend = 'multiply' | 'source-over' | 'destination-out'

export interface Tool {
  id: ToolId; key: string
  kind: 'dab' | 'ribbon' | 'smudge' | 'bearing'
  size: number; opacity: number; flow: number; blend: Blend
  shape?: 'chisel' | 'round' | 'soft'; spacing?: number; grain?: boolean; wet?: boolean
  taper?: boolean; pressure?: number
}

export const tools: Tool[] = [
  { id: 'marker', key: 'm', kind: 'dab', size: 16, opacity: 0.85, flow: 1, blend: 'multiply', shape: 'chisel', spacing: 0.08 },
  { id: 'fineliner', key: 'f', kind: 'ribbon', size: 1.6, opacity: 1, flow: 1, blend: 'source-over', pressure: 0.25 },
  { id: 'ink', key: 't', kind: 'ribbon', size: 5, opacity: 1, flow: 1, blend: 'source-over', taper: true, pressure: 1 },
  { id: 'pencil', key: 'b', kind: 'dab', size: 3, opacity: 0.9, flow: 0.35, blend: 'multiply', shape: 'round', spacing: 0.2, grain: true },
  { id: 'watercolor', key: 'a', kind: 'dab', size: 40, opacity: 0.7, flow: 0.06, blend: 'multiply', shape: 'soft', spacing: 0.12, wet: true },
  { id: 'smudge', key: 'r', kind: 'smudge', size: 24, opacity: 0.6, flow: 0.5, blend: 'source-over' },
  { id: 'eraser', key: 'e', kind: 'ribbon', size: 18, opacity: 1, flow: 1, blend: 'destination-out', pressure: 0.5 },
  { id: 'bearing', key: 'l', kind: 'bearing', size: 0, opacity: 0, flow: 0, blend: 'source-over' },
]

export interface Sample { x: number; y: number; p: number; t: number }

function noise(size: number, low: number, high: number) {
  const canvas = document.createElement('canvas')
  canvas.width = canvas.height = size
  const ctx = canvas.getContext('2d')!
  const data = ctx.createImageData(size, size)
  for (let i = 0; i < data.data.length; i += 4) { const v = Math.random(); data.data[i + 3] = Math.round((low + (high - low) * v * v) * 255) }
  ctx.putImageData(data, 0, 0)
  return canvas
}
/** Paper tooth for pencil and watercolour; fixed to the sheet, not to the dab. */
export const grain = noise(256, 0.15, 1)
/** A faint fibre for the sheet itself. */
export const fibre = noise(256, 0, 0.05)

function rgba(hex: string, alpha: number) {
  const n = parseInt(hex.slice(1), 16)
  return `rgba(${n >> 16},${(n >> 8) & 255},${n & 255},${alpha})`
}

export class SketchEngine {
  readonly paint: HTMLCanvasElement
  readonly buffer: HTMLCanvasElement
  private pc: CanvasRenderingContext2D
  private sb: CanvasRenderingContext2D
  private stroke: { tool: Tool; color: string; points: Sample[]; lastDab?: Sample } | null = null
  private past: ImageData[] = []
  private future: ImageData[] = []
  private pick = document.createElement('canvas')
  width = 0
  height = 0
  onChange?: () => void

  constructor(paint: HTMLCanvasElement, buffer: HTMLCanvasElement) {
    this.paint = paint; this.buffer = buffer
    this.pc = paint.getContext('2d', { willReadFrequently: true })!
    this.sb = buffer.getContext('2d')!
  }

  resize(width: number, height: number) {
    this.width = width; this.height = height
    for (const c of [this.paint, this.buffer]) { c.width = width; c.height = height }
    this.past = []; this.future = []
    this.onChange?.()
  }

  get canUndo() { return this.past.length > 0 }
  get canRedo() { return this.future.length > 0 }
  private remember() {
    this.past.push(this.pc.getImageData(0, 0, this.width, this.height))
    if (this.past.length > 40) this.past.shift()
    this.future = []
  }
  undo() {
    const previous = this.past.pop(); if (!previous) return
    this.future.push(this.pc.getImageData(0, 0, this.width, this.height)); this.pc.putImageData(previous, 0, 0); this.onChange?.()
  }
  redo() {
    const next = this.future.pop(); if (!next) return
    this.past.push(this.pc.getImageData(0, 0, this.width, this.height)); this.pc.putImageData(next, 0, 0); this.onChange?.()
  }

  /** Style of the live stroke buffer, so the preview looks like the merged result. */
  previewStyle(tool: Tool): { opacity: number; mixBlendMode: 'multiply' | 'normal' } {
    return { opacity: tool.blend === 'destination-out' ? 0.35 : tool.opacity, mixBlendMode: tool.blend === 'multiply' ? 'multiply' : 'normal' }
  }

  begin(tool: Tool, color: string, first: Sample) {
    this.stroke = { tool, color, points: [first] }
    this.sb.setTransform(1, 0, 0, 1, 0, 0); this.sb.clearRect(0, 0, this.width, this.height); this.sb.globalCompositeOperation = 'source-over'
    if (tool.kind === 'smudge') this.remember()
    if (tool.kind === 'dab') { this.dab(first); this.stroke.lastDab = first }
    if (tool.kind === 'ribbon') this.ribbon(false)
  }

  add(s: Sample) {
    const st = this.stroke; if (!st) return
    const prev = st.points[st.points.length - 1]
    st.points.push(s)
    if (st.tool.kind === 'ribbon') this.ribbon(false)
    else if (st.tool.kind === 'dab') this.stampAlong(prev, s)
    else if (st.tool.kind === 'smudge') this.smudgeAlong(prev, s)
  }

  end() {
    const st = this.stroke; if (!st) return
    const tool = st.tool
    if (tool.kind === 'ribbon') this.ribbon(true)
    if (tool.kind !== 'smudge') {
      if (tool.grain) this.maskWith(grain, 'destination-in', 1)
      if (tool.wet) this.wetEdge()
      this.remember()
      this.pc.save(); this.pc.globalAlpha = tool.opacity; this.pc.globalCompositeOperation = tool.blend; this.pc.drawImage(this.buffer, 0, 0); this.pc.restore()
      this.sb.clearRect(0, 0, this.width, this.height)
    }
    this.stroke = null
    this.onChange?.()
  }

  get active() { return this.stroke !== null }

  private maskWith(texture: HTMLCanvasElement, op: GlobalCompositeOperation, alpha: number) {
    this.sb.save(); this.sb.globalCompositeOperation = op; this.sb.globalAlpha = alpha
    this.sb.fillStyle = this.sb.createPattern(texture, 'repeat')!; this.sb.fillRect(0, 0, this.width, this.height); this.sb.restore()
  }

  private stampAlong(a: Sample, b: Sample) {
    const st = this.stroke!; const step = Math.max(0.5, st.tool.size * (st.tool.spacing ?? 0.1))
    const from = st.lastDab ?? a
    const length = Math.hypot(b.x - from.x, b.y - from.y); if (length < step) return
    const n = Math.floor(length / step)
    for (let i = 1; i <= n; i++) {
      const f = (i * step) / length
      const q = { x: from.x + (b.x - from.x) * f, y: from.y + (b.y - from.y) * f, p: a.p + (b.p - a.p) * f, t: b.t }
      this.dab(q); st.lastDab = q
    }
  }

  private dab(q: Sample) {
    const { tool, color } = this.stroke!; const g = this.sb, size = tool.size
    if (tool.shape === 'chisel') {           // alcohol marker: flat chisel at a fixed angle
      const w = size * (0.55 + 0.45 * q.p), h = w * 0.32
      g.save(); g.translate(q.x, q.y); g.rotate(-0.6); g.globalAlpha = tool.flow; g.fillStyle = color
      g.beginPath(); g.ellipse(0, 0, w / 2, h / 2, 0, 0, Math.PI * 2); g.fill(); g.restore()
    } else if (tool.shape === 'round') {
      const r = Math.max(0.4, (size * (0.35 + 0.65 * q.p)) / 2)
      g.globalAlpha = tool.flow * (0.25 + 0.75 * q.p); g.fillStyle = color; g.beginPath(); g.arc(q.x, q.y, r, 0, Math.PI * 2); g.fill(); g.globalAlpha = 1
    } else {                                   // soft wet dab
      const r = (size * (0.5 + 0.5 * q.p)) / 2, jx = (Math.random() - 0.5) * r * 0.3, jy = (Math.random() - 0.5) * r * 0.3
      const gr = g.createRadialGradient(q.x + jx, q.y + jy, 0, q.x + jx, q.y + jy, r)
      gr.addColorStop(0, rgba(color, tool.flow)); gr.addColorStop(0.7, rgba(color, tool.flow * 0.8)); gr.addColorStop(1, rgba(color, 0))
      g.fillStyle = gr; g.beginPath(); g.arc(q.x + jx, q.y + jy, r, 0, Math.PI * 2); g.fill()
    }
  }

  /** Watercolour: darker rim where the wash ends, and the paper's tooth lifts some pigment. */
  private wetEdge() {
    const rim = document.createElement('canvas'); rim.width = this.width; rim.height = this.height
    const x = rim.getContext('2d')!
    x.drawImage(this.buffer, 0, 0); x.globalCompositeOperation = 'destination-out'; x.filter = 'blur(6px)'; x.drawImage(this.buffer, 0, 0)
    this.sb.save(); this.sb.globalAlpha = 0.9; this.sb.drawImage(rim, 0, 0); this.sb.restore()
    this.maskWith(grain, 'destination-out', 0.25)
  }

  /** Smooth ribbon with pressure width; ink tapers at both ends once the pen lifts. */
  private ribbon(final: boolean) {
    const { tool, color, points } = this.stroke!; const g = this.sb
    g.clearRect(0, 0, this.width, this.height)
    const sm: Sample[] = [points[0]]
    for (let i = 1; i < points.length; i++) {
      const p = sm[sm.length - 1], q = points[i]
      sm.push({ x: p.x + (q.x - p.x) * 0.55, y: p.y + (q.y - p.y) * 0.55, p: q.p, t: q.t })
    }
    const n = sm.length, press = tool.pressure ?? 0.5
    const width = sm.map((q, i) => {
      let w = tool.size * (1 - press + press * q.p)
      if (tool.taper) { const k = Math.min(1, i / 8, (n - 1 - i) / 8 + (final ? 0 : 1)); w *= 0.15 + 0.85 * k }
      return Math.max(0.35, w / 2)
    })
    g.fillStyle = tool.blend === 'destination-out' ? '#777' : color; g.globalAlpha = 1
    if (n === 1) { g.beginPath(); g.arc(sm[0].x, sm[0].y, width[0], 0, Math.PI * 2); g.fill(); return }
    const left: [number, number][] = [], right: [number, number][] = []
    for (let i = 0; i < n; i++) {
      const a = sm[Math.max(0, i - 1)], b = sm[Math.min(n - 1, i + 1)]
      let dx = b.x - a.x, dy = b.y - a.y; const l = Math.hypot(dx, dy) || 1; dx /= l; dy /= l
      left.push([sm[i].x - dy * width[i], sm[i].y + dx * width[i]]); right.push([sm[i].x + dy * width[i], sm[i].y - dx * width[i]])
    }
    g.beginPath(); g.moveTo(left[0][0], left[0][1])
    for (const p of left) g.lineTo(p[0], p[1])
    for (let i = right.length - 1; i >= 0; i--) g.lineTo(right[i][0], right[i][1])
    g.closePath(); g.fill()
    for (const i of [0, n - 1]) { g.beginPath(); g.arc(sm[i].x, sm[i].y, width[i], 0, Math.PI * 2); g.fill() }
  }

  /** Smudge: picks up what lies under the tip and drags it along. */
  private smudgeAlong(a: Sample, b: Sample) {
    const tool = this.stroke!.tool, size = tool.size
    const step = Math.max(1, size * 0.15), length = Math.hypot(b.x - a.x, b.y - a.y), n = Math.max(1, Math.floor(length / step))
    const r = Math.ceil(size / 2), x = this.pick.getContext('2d')!
    this.pick.width = this.pick.height = r * 2
    for (let i = 1; i <= n; i++) {
      const p = { x: a.x + ((b.x - a.x) * (i - 1)) / n, y: a.y + ((b.y - a.y) * (i - 1)) / n }
      const q = { x: a.x + ((b.x - a.x) * i) / n, y: a.y + ((b.y - a.y) * i) / n }
      x.globalCompositeOperation = 'source-over'; x.clearRect(0, 0, r * 2, r * 2)
      x.drawImage(this.paint, p.x - r, p.y - r, r * 2, r * 2, 0, 0, r * 2, r * 2)
      x.globalCompositeOperation = 'destination-in'
      const gr = x.createRadialGradient(r, r, 0, r, r, r); gr.addColorStop(0, 'rgba(0,0,0,1)'); gr.addColorStop(1, 'rgba(0,0,0,0)')
      x.fillStyle = gr; x.fillRect(0, 0, r * 2, r * 2)
      this.pc.save(); this.pc.globalAlpha = tool.opacity * (0.4 + 0.6 * b.p); this.pc.drawImage(this.pick, q.x - r, q.y - r); this.pc.restore()
    }
  }
}
