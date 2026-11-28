// The window's frame: blob top left, sync button top right, three lanes below. An area fills the lanes.
import { useEffect, useLayoutEffect, useRef, useState, type ReactNode } from 'react'
import areasFile from '@resources/areas.json'
import { LaneHead, LaneRow } from '../chrome/lane'
import { SymbolButton, avatar, initials } from '../chrome/marks'
import { readSettings } from '../core/bridge'
import { t } from '../core/texts'

export type LaneKind = 'leading' | 'center' | 'trailing'
export const lanes: LaneKind[] = ['leading', 'center', 'trailing']

export interface AreaInfo { id: string; titleKey: string; lanes: { leadingKey?: string; trailingKey?: string } }
export const areas: AreaInfo[] = (areasFile as { groups: { areas: AreaInfo[] }[] }).groups.flatMap((group) => group.areas)

/** What an area hands the frame: content and head for each lane. A lane without a head shows the area's lane title. */
export interface LaneContent { head?: ReactNode; body?: ReactNode; title?: string; detail?: string }
export type AreaLanes = Partial<Record<LaneKind, LaneContent>>

function css(name: string) {
  return parseFloat(getComputedStyle(document.documentElement).getPropertyValue(name)) || 0
}

function useWindowSize() {
  const [size, setSize] = useState({ w: window.innerWidth, h: window.innerHeight })
  useLayoutEffect(() => {
    const resize = () => setSize({ w: window.innerWidth, h: window.innerHeight })
    window.addEventListener('resize', resize)
    return () => window.removeEventListener('resize', resize)
  }, [])
  return size
}

export interface LaneMode { folded: Partial<Record<LaneKind, boolean>>; grown: boolean }

function widths(width: number, mode: LaneMode) {
  const edge = css('--size-edge'), gutter = css('--size-gutter'), rest = css('--size-laneRestWidth'), folded = css('--size-foldedWidth')
  const side = (lane: LaneKind) => (mode.grown || mode.folded[lane] ? folded : rest)
  const leading = side('leading'), trailing = side('trailing')
  const center = Math.max(css('--size-middleMinimumWidth'), width - 2 * edge - 2 * gutter - leading - trailing)
  return { leading, center, trailing, lefts: [edge, edge + leading + gutter, edge + leading + center + 2 * gutter] }
}

export function Frame({ area, onArea, content, mode, onMode }: {
  area: AreaInfo; onArea: (id: string) => void; content: AreaLanes; mode: LaneMode; onMode: (mode: LaneMode) => void
}) {
  const size = useWindowSize()
  const [menu, setMenu] = useState(false)
  const [face, setFace] = useState('')
  useEffect(() => {
    readSettings(['settings.identity.code', 'settings.identity.name'])
      .then((found) => setFace(avatar(String(found['settings.identity.code'] ?? ''), String(found['settings.identity.name'] ?? ''))))
      .catch(() => setFace(''))
  }, [])
  const w = widths(size.w, mode)
  const strip = css('--size-edge') + css('--size-blobHeight') + css('--size-gutter')
  const height = size.h - strip - css('--size-edge')
  const laneTitle = (lane: LaneKind) => {
    const key = lane === 'leading' ? area.lanes.leadingKey : lane === 'trailing' ? area.lanes.trailingKey : undefined
    return key ? t(key) : ''
  }

  return (
    <div className="frame">
      <button className="blob" title={t(area.titleKey)} aria-label={t(area.titleKey)} onClick={() => setMenu(!menu)}>
        <span className="orb-face"><span className="orb-eyes"><i /><i /></span></span>
      </button>
      {menu ? <BlobMenu current={area.id} onPick={(id) => { onArea(id); setMenu(false) }} onClose={() => setMenu(false)} /> : null}
      <div className="sync" title={face}>
        <span className="orb-face text-markSmall">{face}</span>
      </div>
      {lanes.map((lane, index) => {
        const width = w[lane]
        const folded = width <= css('--size-foldedWidth')
        const part = content[lane] ?? {}
        const title = part.title ?? laneTitle(lane)
        const fold = () => onMode({ ...mode, grown: false, folded: { ...mode.folded, [lane]: !mode.folded[lane] } })
        const tools = (
          <>
            {lane === 'center' ? (
              <SymbolButton help={mode.grown ? t('chrome.lane.shrink') : t('chrome.lane.grow.named', title || t(area.titleKey))} glyph={mode.grown ? 'shrink' : 'expand'}
                onClick={() => onMode({ folded: {}, grown: !mode.grown })} />
            ) : null}
            {lane !== 'center' ? <SymbolButton help={t('chrome.lane.fold.named', title)} glyph="minus" onClick={fold} /> : null}
          </>
        )
        return (
          <section key={lane} className={'lane' + (folded ? ' folded' : '')} aria-label={title}
            style={{ left: w.lefts[index], top: strip, width, height }}>
            {folded ? (
              <div className="lane-strip" onClick={fold} role="button" title={title}>
                <span className="mark"><span className="mark-letters">{initials(title) || '…'}</span></span>
              </div>
            ) : null}
            <div className="lane-inner" style={{ minWidth: lane === 'center' ? undefined : css('--size-laneRestWidth') }}>
              {part.head ?? <LaneHead title={title} detail={part.detail} tools={tools} />}
              {part.body}
            </div>
          </section>
        )
      })}
    </div>
  )
}

function BlobMenu({ current, onPick, onClose }: { current: string; onPick: (id: string) => void; onClose: () => void }) {
  const host = useRef<HTMLDivElement>(null)
  useEffect(() => {
    const close = (event: MouseEvent) => { if (!host.current?.contains(event.target as Node)) onClose() }
    const escape = (event: KeyboardEvent) => { if (event.key === 'Escape') onClose() }
    window.addEventListener('mousedown', close)
    window.addEventListener('keydown', escape)
    return () => { window.removeEventListener('mousedown', close); window.removeEventListener('keydown', escape) }
  }, [onClose])
  return (
    <div className="blob-panel" ref={host} role="menu">
      <div className="lane-list">
        {areas.map((area) => (
          <LaneRow key={area.id} letters={initials(t(area.titleKey))} label={t(area.titleKey)} selected={area.id === current} onClick={() => onPick(area.id)} />
        ))}
      </div>
    </div>
  )
}
