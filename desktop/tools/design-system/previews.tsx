// One small scene per part for the junior design system page, built from the parts themselves.
// Sample content comes from the sample world (acceptance/world). build.mjs bundles this file; a preview calls mount(name, element).
import { type ReactNode, useState } from 'react'
import {
  AddRow,
  Board,
  CardDeck,
  Chip,
  Choice,
  FieldRow,
  Fold,
  GlassPanel,
  Glyph,
  Hint,
  icons,
  IdRow,
  Lane,
  LaneRow,
  Mark,
  Menu,
  ModeBar,
  NumberField,
  Placeholder,
  Rail,
  RichRow,
  Segmented,
  Slider,
  Stepper,
  StackLane,
  Surface,
  CanvasWell,
  CommandMenu,
  Kbd,
  SwatchGrid,
  Swatches,
  SymbolButton,
  SymbolGroup,
  Table,
  TextButton,
  TextField,
  TickDial,
  Tiles,
  Toast,
  Toggle,
  ToolSheet,
  ToolTray,
  ValueField,
  ValueText,
  type Icon,
} from '../../src/renderer/chrome'

const noop = () => {}
const css = `
  body { padding: var(--spacing-step16); background: var(--color-ground); }
  .plate { background: var(--color-lane); border-radius: var(--radius-lane); box-shadow: var(--shadow-lane); padding: var(--spacing-step8); }
  .line { display: flex; flex-wrap: wrap; align-items: center; gap: var(--spacing-step8); }
  .column { display: flex; flex-direction: column; }
  .stage { position: relative; display: flex; flex-direction: column; align-items: center; gap: var(--spacing-step16); padding: var(--spacing-step24); border-radius: var(--radius-lane); overflow: hidden; background: var(--color-well); }
  .stage > *:not(.back) { position: relative; }
  .back { position: absolute; inset: 0; display: grid; grid-template-columns: 3fr 1fr 2fr 1fr; }
  .back i:nth-child(1) { background: var(--stack-2-surface); }
  .back i:nth-child(2) { background: var(--color-inverse); }
  .back i:nth-child(3) { background: var(--stack-4-surface); }
  .back i:nth-child(4) { background: var(--color-mood-apricot); }
  .command-stage { position: relative; height: calc(var(--size-dialogHeightSmall) - var(--spacing-step16)); transform: translateZ(0); }
  .tall { display: flex; height: calc(var(--size-laneRestWidth) - var(--spacing-step8)); }
`
const Plate = ({ children, line }: { children: ReactNode; line?: boolean }) => <div className={line ? 'plate line' : 'plate column'}>{children}</div>
const Stage = ({ children, row }: { children: ReactNode; row?: boolean }) => (
  <div className="stage" style={row ? { flexDirection: 'row', justifyContent: 'center' } : undefined}>
    <div className="back" aria-hidden="true">
      <i />
      <i />
      <i />
      <i />
    </div>
    {children}
  </div>
)
const commandGroups = [
  { heading: 'Bereiche', items: [{ id: 'mail', icon: 'envelope', label: 'Mail', trailing: '⌘1' }, { id: 'projects', icon: 'folder', label: 'Projekte', trailing: '⌘2' }] },
  { heading: 'Projekte', items: [{ id: 'p1', icon: 'folder', label: 'Küche Huber', detail: 'Planung · 2024-017' }, { id: 'p2', icon: 'folder', label: 'Bad Hubertus', detail: 'Angebot · 2024-021' }] },
]
/** The command menu filtered by what is typed, over a stage that holds its fixed position. */
const Commands = () => {
  const [query, setQuery] = useState('')
  const groups = commandGroups.map((group) => ({
    ...group,
    items: group.items.filter((item) => item.label.toLowerCase().includes(query.toLowerCase())).map((item) => ({ ...item, icon: item.icon as Icon, run: noop })),
  }))
  return (
    <div className="command-stage">
      <CommandMenu groups={groups} query={query} onQuery={setQuery} placeholder="Gehe zu …" empty="Nichts gefunden." selectHint="Auswählen" onClose={noop} />
    </div>
  )
}
const folders: [string, Icon, string, number?][] = [['inbox', 'inbox', 'Eingang', 2], ['sent', 'sent', 'Gesendet'], ['archive', 'archive', 'Archiv'], ['bills', 'tag', 'Rechnungen']]

function Folders() {
  const [chosen, choose] = useState('inbox')
  return (
    <>
      {folders.map(([id, icon, label, count]) => (
        <LaneRow key={id} icon={icon} label={label} count={count} selected={chosen === id} onClick={() => choose(id)} />
      ))}
    </>
  )
}

function Colours() {
  const [red, setRed] = useState(196)
  const [green, setGreen] = useState(188)
  const [blue, setBlue] = useState(0)
  const [opacity, setOpacity] = useState(100)
  const [mode, setMode] = useState('slider')
  const rgb = (r: number, g: number, b: number) => `rgb(${r}, ${g}, ${b})`
  const ramp = (from: string, to: string) => `linear-gradient(90deg, ${from}, ${to})`
  return (
    <Stage>
      <div style={{ width: 'var(--size-dialogWidthSmall)' }}>
        <ToolSheet title="Farben" lead={<SymbolButton icon="close" help="Schließen" />} trail={<SymbolButton icon="drop" help="Farbe aufnehmen" />}>
          <Segmented plate options={[['grid', 'Gitter'], ['spectrum', 'Spektrum'], ['slider', 'Regler']]} value={mode} onChange={setMode} />
          <Slider label="Rot" value={red} min={0} max={255} track={ramp(rgb(0, green, blue), rgb(255, green, blue))} onChange={setRed} />
          <Slider label="Grün" value={green} min={0} max={255} track={ramp(rgb(red, 0, blue), rgb(red, 255, blue))} onChange={setGreen} />
          <Slider label="Blau" value={blue} min={0} max={255} track={ramp(rgb(red, green, 0), rgb(red, green, 255))} onChange={setBlue} />
          <Slider label="Deckkraft" value={opacity} min={0} max={100} format={(v) => `${v} %`} onChange={setOpacity} />
          <Swatches colors={[rgb(red, green, blue)]} value={rgb(red, green, blue)} onChange={noop} onAdd={noop} addHelp="Farbe sichern" />
        </ToolSheet>
      </div>
    </Stage>
  )
}

function Stateful<T>({ initial, children }: { initial: T; children: (value: T, set: (value: T) => void) => ReactNode }) {
  const [value, set] = useState(initial)
  return <>{children(value, set)}</>
}

const hues = [200, 225, 255, 280, 330, 5, 22, 38, 48, 60, 75, 100]
const grid = [hues.map((_, i) => `hsl(0, 0%, ${Math.round(100 - (i * 100) / 11)}%)`), ...[22, 34, 46, 58, 70, 82].map((l) => hues.map((h) => `hsl(${h}, 70%, ${l}%)`))]

const scenes: Record<string, () => ReactNode> = {
  Glyph: () => (
    <Plate line>
      {Object.keys(icons).map((name) => (
        <span key={name} title={name} style={{ display: 'inline-flex' }}>
          <Glyph icon={name as Icon} />
        </span>
      ))}
    </Plate>
  ),
  Mark: () => (
    <Plate line>
      <Mark icon="inbox" />
      <Mark letters="TH" />
      <Mark letters="W" filled />
      <Mark icon="flag" signal />
    </Plate>
  ),
  SymbolButton: () => (
    <Plate line>
      <SymbolButton icon="compose" help="Neue Mail" />
      <Stateful initial={false}>{(on, set) => <SymbolButton icon="pin" help="Anheften" on={on} onClick={() => set(!on)} />}</Stateful>
      <SymbolButton icon="trash" help="Löschen" signal />
      <SymbolButton icon="close" help="Schließen" bare />
      <SymbolButton icon="print" help="Drucken" disabled />
    </Plate>
  ),
  TextButton: () => (
    <Plate line>
      <TextButton accent icon="send">Senden</TextButton>
      <TextButton icon="attach">Anhängen</TextButton>
      <TextButton signal>Löschen</TextButton>
      <TextButton disabled>Hinzufügen</TextButton>
    </Plate>
  ),
  Chip: () => (
    <Plate line>
      <Chip icon="attach">Skizze_Fensterzeile.pdf</Chip>
      <Chip>Vorschlag</Chip>
      <Chip filled>Vorschlag</Chip>
      <Stateful initial="unread">
        {(v, set) => (
          <>
            <Chip on={v === 'unread'} onClick={() => set('unread')}>Ungelesen</Chip>
            <Chip on={v === 'flagged'} onClick={() => set('flagged')}>Markiert</Chip>
          </>
        )}
      </Stateful>
    </Plate>
  ),
  FieldRow: () => (
    <Plate>
      <FieldRow label="Name der Firma">
        <ValueField value="Werkstatt" prompt="Name der Firma" onChange={noop} />
      </FieldRow>
      <FieldRow label="Konto" sub="erika@example.org">
        <ValueText>verbunden</ValueText>
      </FieldRow>
      <FieldRow label="Draws mit Projektordnern verbinden">
        <Stateful initial={true}>{(on, set) => <Toggle on={on} label="Draws mit Projektordnern verbinden" onChange={set} />}</Stateful>
      </FieldRow>
    </Plate>
  ),
  ValueField: () => (
    <Plate>
      <Stateful initial="">{(v, set) => <FieldRow label="Telefon"><ValueField value={v} prompt="Nummer" onChange={set} /></FieldRow>}</Stateful>
      <FieldRow label="Adresse">
        <ValueField value="" prompt="Straße, PLZ Ort" wide onChange={noop} />
      </FieldRow>
    </Plate>
  ),
  Toggle: () => (
    <Plate line>
      <Stateful initial={false}>{(on, set) => <Toggle on={on} label="Live" onChange={set} />}</Stateful>
      <Toggle on label="An" onChange={noop} />
    </Plate>
  ),
  Segmented: () => (
    <Plate line>
      <Stateful initial="list">
        {(v, set) => <Segmented options={[['list', 'Liste'], ['tiles', 'Kacheln'], ['board', 'Board']]} value={v} onChange={set} />}
      </Stateful>
    </Plate>
  ),
  Choice: () => (
    <Plate line>
      <Stateful initial="elevation">
        {(v, set) => <Choice options={[['elevation', 'Ansicht und Iso'], ['plan', 'Grundriss'], ['perspective', 'Perspektive']]} value={v} onChange={set} />}
      </Stateful>
    </Plate>
  ),
  NumberField: () => (
    <Plate>
      <Stateful initial={600 as number | undefined}>
        {(v, set) => (
          <FieldRow label="Breite">
            <NumberField label="Breite" value={v} unit="mm" onCommit={set} />
          </FieldRow>
        )}
      </Stateful>
      <FieldRow label="Höhe">
        <NumberField label="Höhe" value={undefined} placeholder={800} unit="mm" onCommit={noop} />
      </FieldRow>
    </Plate>
  ),
  Stepper: () => (
    <Plate>
      <Stateful initial={2}>
        {(v, set) => (
          <FieldRow label="Einlegeböden">
            <Stepper value={v} min={0} max={8} label="Einlegeböden" onChange={set} />
          </FieldRow>
        )}
      </Stateful>
    </Plate>
  ),
  TextField: () => (
    <Plate>
      <Stateful initial="600t 600 3s 900sp 600gs 900 600t">{(v, set) => <TextField label="Zeile" value={v} onCommit={set} />}</Stateful>
    </Plate>
  ),
  AddRow: () => (
    <Plate>
      <AddRow prompt="Neue Aufgabe" add={noop} />
    </Plate>
  ),
  Fold: () => (
    <Plate>
      <Stateful initial={true}>
        {(open, set) => (
          <Fold label="Unterschränke" note={2} open={open} onToggle={() => set(!open)}>
            <LaneRow letters="BA" label="Unterschrank" trailing="600 mm" onClick={noop} />
            <LaneRow letters="CO" label="Eckunterschrank" trailing="880 mm" onClick={noop} />
          </Fold>
        )}
      </Stateful>
    </Plate>
  ),
  Hint: () => (
    <Plate>
      <Hint>Spülenschrank: 900 mm ist keine Rasterbreite.</Hint>
    </Plate>
  ),
  LaneRow: () => (
    <Plate>
      <Folders />
    </Plate>
  ),
  IdRow: () => (
    <Plate>
      <Stateful initial="a">
        {(v, set) => (
          <>
            <IdRow
              id="ATM-BRD-0001"
              title="Standardplatte für den Korpus ist 19 mm Dekorspan oder Furnierplatte."
              chips={
                <>
                  <Chip>Platte · Muster</Chip>
                  <Chip filled>Vorschlag</Chip>
                  <Chip>vom Bauherrn</Chip>
                </>
              }
              selected={v === 'a'}
              onClick={() => set('a')}
            />
            <IdRow
              id="ATM-DRW-0001"
              title="Lichte Schubkastenweite = lichte Korpusweite minus 42 mm."
              chips={
                <>
                  <Chip>Schubkasten · Regel</Chip>
                  <Chip on>entschieden</Chip>
                  <Chip>aus Quelle</Chip>
                </>
              }
              selected={v === 'b'}
              onClick={() => set('b')}
            />
          </>
        )}
      </Stateful>
    </Plate>
  ),
  RichRow: () => (
    <Plate>
      <Stateful initial="h1">
        {(v, set) => (
          <>
            <RichRow
              mark={<Mark letters="TH" />}
              title="Thomas Huber"
              meta="18.11."
              selected={v === 'h1'}
              onClick={() => set('h1')}
              actions={<SymbolButton icon="archive" help="Archivieren" />}
              lines={['Küche Huber: neuer Termin und Angebot 4711', 'Die Küche soll zwei Wochen später kommen.']}
            />
            <RichRow
              mark={<Mark letters="W" filled />}
              title="Werkstatt"
              meta="17.11."
              selected={v === 'w'}
              onClick={() => set('w')}
              lines={['Lieferung Fronten', <Chip icon="attach">Skizze_Fensterzeile.pdf</Chip>]}
            />
          </>
        )}
      </Stateful>
    </Plate>
  ),
  Tiles: () => (
    <Plate>
      <Tiles
        entries={[
          { id: 'h', mark: <Mark letters="H" />, title: 'Huber', meta: 'Küche mit Fensterzeile', text: 'Planung', onClick: noop, current: true },
          { id: 'p', mark: <Mark letters="P" />, title: 'Probe', meta: 'Bad Dachgeschoss', text: 'Briefing', onClick: noop },
          { id: 'n', mark: <Mark icon="plus" />, title: 'Neues Projekt', add: true, onClick: noop },
        ]}
      />
    </Plate>
  ),
  Table: () => (
    <Plate>
      <Stateful initial={['b']}>
        {(marked, set) => (
          <Table
            columns={[{ id: 'title', title: 'Bezeichnung' }, { id: 'amount', title: 'Bestand', numeric: true, alert: true }, { id: 'place', title: 'Ort' }]}
            rows={[
              { id: 'a', cells: ['Topfband 110° mit Dämpfung', 46, 'Regal A1'], marked: marked.includes('a') },
              { id: 'b', cells: ['Montageplatte kreuzförmig', 12, 'Regal A1'], marked: marked.includes('b'), signal: true },
              { id: 'c', cells: ['Hartwachsöl farblos', 2, 'Schrank B'], marked: marked.includes('c'), signal: true, current: true },
            ]}
            sort={{ field: 'title', down: false }}
            onSort={noop}
            open={noop}
            mark={(id) => set(marked.includes(id) ? marked.filter((x) => x !== id) : [...marked, id])}
            markAll={() => set(['a', 'b', 'c'])}
          />
        )}
      </Stateful>
    </Plate>
  ),
  Board: () => (
    <div className="tall">
      <Board
        columns={[
          { id: 'todo', title: 'Offen', cards: [{ id: '1', body: 'Termin Aufmaß bestätigen', open: noop }, { id: '2', body: 'Angebot 4711 prüfen', open: noop }] },
          { id: 'doing', title: 'Dran', cards: [{ id: '3', body: 'Neuen Einbautermin abstimmen', open: noop }] },
          { id: 'done', title: 'Erledigt', cards: [] },
        ]}
        move={noop}
      />
    </div>
  ),
  Lane: () => (
    <div className="tall" style={{ maxWidth: 'var(--size-laneRestWidth)' }}>
      <Lane name="Postfächer" title="Werkstatt" count={2} onFold={noop} tools={<SymbolButton icon="compose" help="Neue Mail" />} foot={<TextButton icon="plus">Konto</TextButton>}>
        <Folders />
      </Lane>
    </div>
  ),
  Rail: () => (
    <div className="tall" style={{ width: 'var(--size-foldedWidth)' }}>
      <Rail name="Postfächer" onOpen={noop} marks={[{ id: 'i', icon: 'inbox', help: 'Eingang', on: true, run: noop }, { id: 's', icon: 'sent', help: 'Gesendet', run: noop }]} />
    </div>
  ),
  StackLane: () => (
    <div className="tall" style={{ maxWidth: 'var(--size-laneRestWidth)' }}>
      <StackLane
        name="Karten"
        empty="Ein Projekt wählen, dann öffnet es sich hier."
        bring={noop}
        close={noop}
        onFold={noop}
        cards={[
          { id: 'p', mark: <Mark letters="P" />, title: 'Probe · Bad Dachgeschoss', body: null },
          { id: 'h', mark: <Mark letters="H" />, title: 'Huber · Küche mit Fensterzeile', meta: 'Planung', body: <Hint>Als Nächstes: neuen Einbautermin abstimmen.</Hint> },
        ]}
      />
    </div>
  ),
  CardDeck: () => (
    <div className="tall" style={{ maxWidth: 'var(--size-laneRestWidth)' }}>
      <Lane
        name="Schränke"
        title="Schränke"
        foot={
          <Stateful initial="plan">
            {(v, set) => (
              <CardDeck
                current={{ id: v, icon: v === 'plan' ? 'plan' : 'configurator', name: v === 'plan' ? 'Plan' : 'Konfigurator' }}
                entries={[{ id: 'configurator', icon: 'configurator', name: 'Konfigurator' }, { id: 'plan', icon: 'plan', name: 'Plan' }, { id: 'files', icon: 'folder', name: 'Dateien' }]}
                onPick={set}
                help={(open) => (open ? 'Editoren verbergen' : 'Editoren zeigen')}
              />
            )}
          </Stateful>
        }
      >
        <LaneRow letters="BA" label="Unterschrank" trailing="600 mm" onClick={noop} />
      </Lane>
    </div>
  ),
  Surface: () => (
    <div className="tall">
      <CanvasWell>
        <Surface world={{ x: 0, y: 0, w: 420, h: 297 }} fitKey="sheet">
          <rect x={0} y={0} width={420} height={297} className="paper-edge" />
          <rect x={60} y={120} width={300} height={80} fill="none" stroke="var(--color-ink)" />
        </Surface>
      </CanvasWell>
    </div>
  ),
  Toast: () => (
    <div className="line">
      <Toast text="In Archiv gelegt" action="Rückgängig" onAction={noop} />
      <Toast text="Gesendet" />
    </div>
  ),
  Placeholder: () => (
    <Plate>
      <Placeholder text="Kein Postfach gewählt.">
        <TextButton icon="plus">Konto verbinden</TextButton>
      </Placeholder>
    </Plate>
  ),
  GlassPanel: () => (
    <Stage>
      <GlassPanel>
        <div style={{ padding: 'var(--spacing-step16)', width: 'var(--size-laneRestWidth)' }}>Was über Inhalt schwebt, liegt auf Glas.</div>
      </GlassPanel>
      <GlassPanel round>
        <div className="line" style={{ padding: 'var(--spacing-step8)' }}>
          <SymbolButton icon="close" help="Abbrechen" bare />
          <SymbolButton icon="check" help="Fertig" on />
        </div>
      </GlassPanel>
    </Stage>
  ),
  ToolSheet: () => <Colours />,
  CommandMenu: () => <Commands />,
  Kbd: () => (
    <div className="line">
      <Kbd>↵</Kbd>
      <Kbd>esc</Kbd>
      <Kbd>⌘</Kbd>
      <Kbd>K</Kbd>
    </div>
  ),
  SymbolGroup: () => (
    <Stage row>
      <SymbolGroup>
        <SymbolButton icon="reply" help="Widerrufen" bare />
        <SymbolButton icon="forward" help="Wiederholen" bare />
      </SymbolGroup>
      <SymbolGroup>
        <SymbolButton icon="mirror" help="Spiegeln" bare />
        <SymbolButton icon="turn" help="Drehen" bare />
      </SymbolGroup>
      <SymbolGroup>
        <SymbolButton icon="check" help="Fertig" on />
      </SymbolGroup>
    </Stage>
  ),
  Slider: () => (
    <Plate>
      <Stateful initial={60}>{(v, set) => <Slider label="Stärke" value={v} min={0} max={100} format={(x) => `${x} %`} onChange={set} />}</Stateful>
      <Stateful initial={-23}>
        {(v, set) => <Slider label="Helligkeit" value={v} min={-100} max={100} format={(x) => `${x} %`} track="linear-gradient(90deg, var(--color-ink), var(--color-well))" onChange={set} />}
      </Stateful>
    </Plate>
  ),
  SwatchGrid: () => (
    <Plate>
      <Stateful initial={grid[3][9]}>{(v, set) => <SwatchGrid rows={grid} value={v} onChange={set} />}</Stateful>
    </Plate>
  ),
  Swatches: () => (
    <Plate line>
      <Stateful initial="var(--color-signal)">
        {(v, set) => (
          <Swatches
            colors={['var(--color-ink)', 'var(--color-signal)', 'var(--color-mood-apricot)', 'var(--color-mood-rose)']}
            names={['Tinte', 'Signal', 'Aprikose', 'Rosé']}
            value={v}
            onChange={set}
            onAdd={noop}
            addHelp="Farbe sichern"
          />
        )}
      </Stateful>
    </Plate>
  ),
  TickDial: () => (
    <Plate>
      <Stateful initial={21}>{(v, set) => <TickDial label="Drehen" value={v} min={-45} max={45} onChange={set} />}</Stateful>
    </Plate>
  ),
  ModeBar: () => (
    <Stage>
      <Stateful initial="crop">
        {(v, set) => (
          <ModeBar
            value={v}
            onChange={set}
            items={[{ id: 'adjust', icon: 'contrast', label: 'Anpassen' }, { id: 'filter', icon: 'drop', label: 'Filter' }, { id: 'crop', icon: 'select', label: 'Zuschneiden' }]}
          />
        )}
      </Stateful>
    </Stage>
  ),
  ToolTray: () => (
    <Stage>
      <div style={{ width: 'var(--size-dialogWidthSmall)' }}>
        <Stateful initial="pen">
          {(v, set) => (
            <ToolTray
              value={v}
              onChange={set}
              tools={[{ id: 'pen', icon: 'pen', help: 'Stift' }, { id: 'line', icon: 'line', help: 'Linie' }, { id: 'measure', icon: 'measure', help: 'Maß' }, { id: 'eraser', icon: 'eraser', help: 'Radierer' }]}
              trail={<Swatches colors={['var(--color-mood-apricot)']} value="var(--color-mood-apricot)" onChange={noop} onAdd={noop} addHelp="Werkzeug hinzufügen" />}
            />
          )}
        </Stateful>
      </div>
    </Stage>
  ),
}

/** The menu panel on its own, without the host that places it. */
scenes.Menu = () => (
  <div className="menu" style={{ display: 'inline-block' }}>
    <Menu entries={[{ label: 'Antworten', hint: '⌘R' }, { label: 'Weiterleiten' }, { label: 'Ungelesen', checked: true }, 'separator', { label: 'In Rechnungen legen', disabled: true }, { label: 'Löschen', signal: true }]} />
  </div>
)

export function mount(name: string, element: HTMLElement) {
  const style = document.createElement('style')
  style.textContent = css
  document.head.append(style)
  const Scene = scenes[name]
  ;(window as unknown as { ReactDOM: { createRoot: (e: HTMLElement) => { render: (n: ReactNode) => void } } }).ReactDOM.createRoot(element).render(<Scene />)
}
