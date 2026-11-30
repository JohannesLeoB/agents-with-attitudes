import { useEffect, useState, type CSSProperties } from 'react'
import tokens from '@resources/tokens.json'
import { cx } from './basics'
import './orb.css'

/** How the orb looks: eyes open, curious (a little raised), asleep, closed, listening (wide), joyful, low. */
export type OrbMood = 'open' | 'curious' | 'sleep' | 'closed' | 'listen' | 'joy' | 'low'
/** Where the orb looks besides straight ahead. */
export type OrbLook = 'ahead' | 'file' | 'typing' | 'work' | 'think' | 'notice'

type Curve = number[]
const glyph = tokens.glyph.orb as unknown as Record<string, { $value: number | number[] }>
const curve = (name: string) => glyph[name].$value as Curve
const CURVES: Record<OrbMood, Curve> = {
  open: curve('eyeOpen'),
  curious: curve('eyeCurious'),
  sleep: curve('eyeSleep'),
  closed: curve('eyeClosed'),
  listen: curve('eyeListen'),
  joy: curve('eyeJoy'),
  low: curve('eyeLow'),
}
const LOOKS: Record<OrbLook, [number, number]> = {
  ahead: [0, 0],
  file: curve('lookFile') as [number, number],
  typing: curve('lookTyping') as [number, number],
  work: curve('lookWork') as [number, number],
  think: curve('lookThink') as [number, number],
  notice: curve('lookNotice') as [number, number],
}
const BOX = glyph.eyeBox.$value as number
const GAP = glyph.eyeGap.$value as number

/** The two eye strokes of a curve (start, control, end, width) in the orb's own 28-box, moved by `look`. */
function eyes([sx, sy, cx, cy, ex, ey, width]: Curve, [lx, ly]: [number, number]) {
  const path = [0, GAP].map((shift) => `M${sx + shift + lx} ${sy + ly}Q${cx + shift + lx} ${cy + ly} ${ex + shift + lx} ${ey + ly}`).join('')
  return { d: ["path(", JSON.stringify(path), ")"].join(""), width }
}

/** The assistant's face: a dark orb with a few soft lights circling in it, and two eyes. The glow and the pace of the lights follow the mood; `busy` makes them quick. */
export function OrbFace({ mood = 'open', look = 'ahead', busy }: { mood?: OrbMood; look?: OrbLook; busy?: boolean }) {
  const [blinking, setBlinking] = useState(false)
  const blinks = mood === 'open' || mood === 'curious'
  // An orb with open eyes blinks now and then; a blink is the closed curve for a moment.
  useEffect(() => {
    if (!blinks) return
    const interval = parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--motion-duration-blobBlinkInterval'))
    const close = parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--motion-duration-short'))
    let timer: number
    const next = () => {
      timer = window.setTimeout(() => {
        setBlinking(true)
        timer = window.setTimeout(() => {
          setBlinking(false)
          next()
        }, close)
      }, interval + Math.random() * interval)
    }
    next()
    return () => window.clearTimeout(timer)
  }, [blinks])
  const shown = blinking && blinks ? 'closed' : mood
  const stroke = eyes(CURVES[shown], LOOKS[look])
  return (
    <span className={cx('orb', `mood-${mood}`, busy && 'busy')} aria-hidden="true">
      <i className="orbit a">
        <b />
      </i>
      <i className="orbit b">
        <b />
      </i>
      <i className="orbit c">
        <b />
      </i>
      <svg viewBox={`0 0 ${BOX} ${BOX}`}>
        <path style={{ d: stroke.d, strokeWidth: stroke.width } as CSSProperties} />
      </svg>
    </span>
  )
}
