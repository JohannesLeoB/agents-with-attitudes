// One window, one area at a time. Areas not yet built for the desktop show their lane titles only.
import { useEffect, useState } from 'react'
import { useDraws } from './areas/draws/DrawsArea'
import { areas, Frame, type AreaLanes, type LaneMode } from './shell/Frame'
import { readSettings } from './shell/bridge'

const built: Record<string, () => AreaLanes> = { draws: useDraws }
const none = (): AreaLanes => ({})

function applyTheme(value: unknown) {
  const theme = value === 'light' || value === 'dark' || value === 'light-gray' ? value : undefined
  if (theme) document.documentElement.dataset.theme = theme
  else delete document.documentElement.dataset.theme
}

export function App() {
  const [current, setCurrent] = useState(() => areas.find((a) => a.id === location.hash.slice(1).split('/')[0])?.id ?? 'draws')
  const [modes, setModes] = useState<Record<string, LaneMode>>({})
  useEffect(() => {
    readSettings(['appearance']).then((found) => applyTheme(found.appearance)).catch(() => applyTheme(undefined))
  }, [])
  const area = areas.find((a) => a.id === current) ?? areas[0]
  return <AreaFrame key={area.id} area={area} use={built[area.id] ?? none} mode={modes[area.id] ?? { folded: {}, grown: false }}
    onMode={(mode) => setModes({ ...modes, [area.id]: mode })} onArea={setCurrent} />
}

function AreaFrame({ area, use, mode, onMode, onArea }: {
  area: (typeof areas)[number]; use: () => AreaLanes; mode: LaneMode; onMode: (mode: LaneMode) => void; onArea: (id: string) => void
}) {
  const content = use()
  return <Frame area={area} onArea={onArea} content={content} mode={mode} onMode={onMode} />
}
