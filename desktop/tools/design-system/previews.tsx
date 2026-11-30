// One small scene per part for the junior design system page, built from the parts themselves.
// Sample content comes from the sample world (acceptance/world). build.mjs bundles this file; a preview calls mount(name, element).
import { type ReactNode, useState } from 'react'
import {
  AddRow,
  Board,
  BlockHead,
  BlockNote,
  Buttons,
  CardDeck,
  Chip,
  Choice,
  Digits,
  FieldRow,
  Fold,
  GlassPanel,
  Glyph,
  Hint,
  icons,
  IdRow,
  Lane,
  FacetList,
  LaneRow,
  Mark,
  Menu,
  MenuChevron,
  NumberField,
  Placeholder,
  Rail,
  RichRow,
  SectionHead,
  Segmented,
  Slider,
  Stepper,
  StackLane,
  Surface,
  CanvasWell,
  CommandMenu,
  Kbd,
  LockScreen,
  OrbFace,
  Swatches,
  SymbolButton,
  Table,
  TextButton,
  TextField,
  Tiles,
  Toast,
  Toggle,
  ToolTray,
  ValueField,
  ValueText,
  CanvasStage,
  CardGrid,
  CheckRow,
  Citation,
  Composer,
  DetailBody,
  FieldStack,
  FileCard,
  FootAction,
  FootLabel,
  HtmlFrame,
  LaneSwitch,
  LayerButton,
  Letter,
  LetterBody,
  LetterInput,
  LetterLine,
  LetterPick,
  LetterSender,
  LetterTitle,
  LoadMore,
  PageHandle,
  PageItem,
  PagePicture,
  PageSheet,
  PageStage,
  PageTabs,
  PageText,
  PageTextArea,
  PickBox,
  PickName,
  Picture,
  PrintedLetter,
  PrintedList,
  PrintedPage,
  PrintedSketch,
  Quiet,
  RichEmphasis,
  RichText,
  SheetLayer,
  SketchLayer,
  StageCorner,
  StageHandle,
  StageNotice,
  StageTray,
  Statements,
  SummaryCard,
  TextBlock,
  TreeRow,
  ChipRow,
  BookRow,
  AnswerFrame,
  AskField,
  CodeBlock,
  ConfirmCard,
  DiffBlock,
  Enter,
  EstimateCard,
  EstimateCorrection,
  EstimateLearning,
  EvidenceFoot,
  FileBlock,
  FloatingLane,
  ImageBlock,
  IssueCard,
  MentionMenu,
  Notice,
  Prose,
  PullCard,
  SearchResults,
  SecretField,
  SourceChip,
  Suggestions,
  Thinking,
  ThreadColumn,
  ToolStep,
  UserLine,
  type Icon,
} from '../../src/renderer/chrome'

const noop = () => {}
const css = `
  body { padding: var(--size-16); background: var(--color-ground); }
  .plate { background: var(--color-lane); border-radius: var(--raster-laneRadius); box-shadow: var(--shadow-lane); padding: var(--size-8); }
  .line { display: flex; flex-wrap: wrap; align-items: center; gap: var(--size-8); }
  .column { display: flex; flex-direction: column; }
  .stage { position: relative; display: flex; flex-direction: column; align-items: center; gap: var(--size-16); padding: var(--size-24); border-radius: var(--raster-laneRadius); overflow: hidden; background: var(--color-well); }
  .stage > *:not(.back) { position: relative; }
  .back { position: absolute; inset: 0; display: grid; grid-template-columns: 3fr 1fr 2fr 1fr; }
  .back i:nth-child(1) { background: var(--stack-2-surface); }
  .back i:nth-child(2) { background: var(--color-ink); }
  .back i:nth-child(3) { background: var(--stack-4-surface); }
  .back i:nth-child(4) { background: var(--color-mark); }
  .command-stage { position: relative; height: calc(var(--raster-laneRest) * 2); transform: translateZ(0); }
  .tall { display: flex; height: calc(var(--raster-laneRest) - var(--size-8)); }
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

function Stateful<T>({ initial, children }: { initial: T; children: (value: T, set: (value: T) => void) => ReactNode }) {
  const [value, set] = useState(initial)
  return <>{children(value, set)}</>
}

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
  BlockHead: () => (
    <Plate>
      <BlockHead>Beschläge</BlockHead>
    </Plate>
  ),
  BlockNote: () => (
    <Plate>
      <BlockNote>Gilt für alle Schränke dieser Zeile, bis ein Schrank etwas anderes sagt.</BlockNote>
    </Plate>
  ),
  Buttons: () => (
    <Plate>
      <Buttons>
        <TextButton accent>Speichern</TextButton>
        <TextButton>Abbrechen</TextButton>
      </Buttons>
    </Plate>
  ),
  SectionHead: () => (
    <Plate>
      <Stateful initial={true}>{(open, set) => <SectionHead note="3" open={open} onToggle={() => set(!open)}>Vorlagen</SectionHead>}</Stateful>
    </Plate>
  ),
  Digits: () => (
    <Plate line>
      <Digits>01:23:45</Digits>
      <Digits>11:11:11</Digits>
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
  FacetList: () => (
    <Plate>
      <Stateful initial="all">
        {(v, set) => (
          <FacetList
            onPick={(id) => set(id)}
            groups={[
              { id: 'filters', facets: [{ id: 'all', icon: 'box', label: 'Alle', count: 14, selected: v === 'all' }, { id: 'low', icon: 'alert', label: 'Nachbestellen', count: 2, selected: v === 'low' }] },
              { id: 'places', heading: 'Container', facets: [{ id: 'k1', icon: 'box', label: 'Kiste 1', count: 6, selected: v === 'k1' }, { id: 'k3', icon: 'box', label: 'Kiste 3', count: 8, selected: v === 'k3' }] },
            ]}
          />
        )}
      </Stateful>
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
    <div className="tall" style={{ maxWidth: 'var(--raster-laneRest)' }}>
      <Lane name="Postfächer" title="Werkstatt" count={2} onFold={noop} tools={<SymbolButton icon="compose" help="Neue Mail" />} foot={<TextButton icon="plus">Konto</TextButton>}>
        <Folders />
      </Lane>
    </div>
  ),
  Rail: () => (
    <div className="tall" style={{ width: 'var(--size-56)' }}>
      <Rail name="Postfächer" onOpen={noop} marks={[{ id: 'i', icon: 'inbox', help: 'Eingang', on: true, run: noop }, { id: 's', icon: 'sent', help: 'Gesendet', run: noop }]} />
    </div>
  ),
  StackLane: () => (
    <div className="tall" style={{ maxWidth: 'var(--raster-laneRest)' }}>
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
    <div className="tall" style={{ maxWidth: 'var(--raster-laneRest)' }}>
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
  LockScreen: () => (
    <div style={{ position: 'relative', height: 320, overflow: 'hidden', borderRadius: 'var(--raster-laneRadius)' }}>
      <LockScreen
        inline
        initials="JP"
        name="Johanna Prüfer"
        asking={false}
        touch
        waiting={false}
        labels={{ touch: 'Mit Touch ID entsperren', touchWaiting: 'Warte auf Touch ID', password: 'Passwort eingeben', unlock: 'Entsperren', useTouch: 'Touch ID', prompt: 'Passwort' }}
        onTouch={noop}
        onAsk={noop}
        onSubmit={noop}
        onBack={noop}
      />
    </div>
  ),
  OrbFace: () => (
    <div className="line" style={{ background: 'var(--color-lane)', padding: 'var(--size-16)', gap: 'var(--size-16)' }}>
      {(['open', 'curious', 'sleep', 'closed', 'listen', 'joy', 'low'] as const).map((mood) => (
        <OrbFace key={mood} mood={mood} />
      ))}
      <OrbFace busy look="work" />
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
        <div style={{ padding: 'var(--size-16)', width: 'var(--raster-laneRest)' }}>Was über Inhalt schwebt, liegt auf Glas.</div>
      </GlassPanel>
      <GlassPanel round>
        <div className="line" style={{ padding: 'var(--size-8)' }}>
          <SymbolButton icon="close" help="Abbrechen" bare />
          <SymbolButton icon="check" help="Fertig" on />
        </div>
      </GlassPanel>
    </Stage>
  ),
  CommandMenu: () => <Commands />,
  Kbd: () => (
    <div className="line">
      <Kbd>↵</Kbd>
      <Kbd>esc</Kbd>
      <Kbd>⌘</Kbd>
      <Kbd>K</Kbd>
    </div>
  ),
  Slider: () => (
    <Plate>
      <Stateful initial={60}>{(v, set) => <Slider label="Stärke" value={v} min={0} max={100} format={(x) => `${x} %`} onChange={set} />}</Stateful>
      <Stateful initial={-23}>
        {(v, set) => <Slider label="Helligkeit" value={v} min={-100} max={100} format={(x) => `${x} %`} track="linear-gradient(90deg, var(--color-ink), var(--color-well))" onChange={set} />}
      </Stateful>
    </Plate>
  ),
  Swatches: () => (
    <Plate line>
      <Stateful initial="var(--color-signal)">
        {(v, set) => (
          <Swatches
            colors={['var(--color-ink)', 'var(--color-signal)', 'var(--color-mark)', 'var(--color-lineStrong)']}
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
  ToolTray: () => (
    <Stage>
      <div style={{ width: 'var(--size-600)' }}>
        <Stateful initial="pen">
          {(v, set) => (
            <ToolTray
              value={v}
              onChange={set}
              tools={[{ id: 'pen', icon: 'pen', help: 'Stift' }, { id: 'line', icon: 'line', help: 'Linie' }, { id: 'measure', icon: 'measure', help: 'Maß' }, { id: 'eraser', icon: 'eraser', help: 'Radierer' }]}
              trail={<Swatches colors={['var(--color-mark)']} value="var(--color-mark)" onChange={noop} onAdd={noop} addHelp="Werkzeug hinzufügen" />}
            />
          )}
        </Stateful>
      </div>
    </Stage>
  ),
}

// --- Cards of the start page and of one thing
scenes.CardGrid = () => (
  <CardGrid>
    <SummaryCard title="Mail" count={2} onOpen={noop}>
      <RichRow mark={<Mark letters="KH" />} title="Karin Holzer" meta="18:12" lines={['Angebot Arbeitsplatte']} onClick={noop} />
    </SummaryCard>
    <SummaryCard title="Projekte" count={0} empty="Nichts offen." onOpen={noop} />
  </CardGrid>
)
scenes.SummaryCard = () => (
  <Plate>
    <SummaryCard title="DIY Stash" count={1} onOpen={noop}>
      <RichRow mark={<Mark letters="AN" />} title="Arduino Nano" meta="3 Stk" lines={['Unter Mindestmenge']} onClick={noop} />
    </SummaryCard>
  </Plate>
)
scenes.Picture = () => (
  <Plate>
    <Picture src="data:image/svg+xml;utf8,%3Csvg xmlns='http://www.w3.org/2000/svg' width='240' height='120'%3E%3Crect width='240' height='120' fill='%23ddd'/%3E%3C/svg%3E" />
  </Plate>
)
scenes.DetailBody = () => (
  <Plate>
    <DetailBody>
      <Statements>
        <p>Eine Arbeitsplatte aus Eiche wird nach Maß gefertigt.</p>
      </Statements>
      <FieldRow label="Status">
        <ValueText>entschieden</ValueText>
      </FieldRow>
    </DetailBody>
  </Plate>
)
scenes.Statements = () => (
  <Plate>
    <Statements>
      <p>Die Aussage steht oben.</p>
      <Quiet>Eine zweite, leisere folgt darunter.</Quiet>
    </Statements>
  </Plate>
)
scenes.Quiet = () => (
  <Plate>
    <Quiet>Leiser Text</Quiet>
    <Quiet code>ATOM-0042</Quiet>
  </Plate>
)
scenes.TextBlock = () => (
  <Plate>
    <TextBlock name="Regel">Wenn die Breite über 600 mm liegt, kommt ein Mittelsteg dazu.</TextBlock>
    <TextBlock name="Formel" code>
      breite / 2 - 18
    </TextBlock>
  </Plate>
)
scenes.Citation = () => (
  <Plate>
    <Citation title="Küchenplanung Handbuch">
      <Quiet>Verlag Holz</Quiet>
      <Quiet code>SRC-0007</Quiet>
    </Citation>
  </Plate>
)
scenes.ChipRow = () => (
  <Plate>
    <ChipRow>
      <Chip icon="attach">angebot.pdf</Chip>
      <Chip icon="attach">skizze.pdf</Chip>
    </ChipRow>
    <ChipRow inset>
      <Chip>Eiche</Chip>
      <Chip>Arbeitsplatte</Chip>
      <Chip>Nach Maß</Chip>
    </ChipRow>
  </Plate>
)

// --- Rows of a project
scenes.CheckRow = () => (
  <Plate>
    <CheckRow title="Aufmaß abstimmen" state="open" done={false} due={{ value: '2026-12-03', label: 'Fällig', onChange: noop }} onToggle={noop} onRemove={noop} removeHelp="Entfernen" />
    <CheckRow title="Angebot senden" state="done" done due={{ value: '', label: 'Fällig', empty: true, onChange: noop }} onToggle={noop} onRemove={noop} removeHelp="Entfernen" />
    <CheckRow title="Montage" diamond done={false} due={{ value: '2026-11-20', label: 'Datum', late: true, onChange: noop }} onToggle={noop} onRemove={noop} removeHelp="Entfernen" />
  </Plate>
)
scenes.TreeRow = () => (
  <Plate>
    <TreeRow depth={0} icon="folder" name="2026-014 Küche Huber" onFiles={noop}>
      <SymbolButton icon="plus" help="Datei hinzufügen" bare />
    </TreeRow>
    <TreeRow depth={1} icon="folder" name="Angebote" onFiles={noop} />
    <TreeRow depth={2} icon="doc" name="Angebot_4711.pdf" note="212 KB">
      <SymbolButton icon="close" help="Entfernen" bare />
    </TreeRow>
  </Plate>
)
scenes.BookRow = () => (
  <Plate>
    <Stateful initial={['2', 'Aufmaß']}>
      {([hours, text], set) => (
        <BookRow
          lead={{ value: hours, placeholder: 'Std.', label: 'Stunden', decimal: true, onChange: (v) => set([v, text]) }}
          text={{ value: text, placeholder: 'Wofür', label: 'Wofür', onChange: (v) => set([hours, v]) }}
          action="Buchen"
          enabled
          onBook={noop}
        />
      )}
    </Stateful>
  </Plate>
)
scenes.FieldStack = () => (
  <Plate>
    <FieldStack>
      <small className="muted">Zone 1</small>
      <TextField label="Zone" value="U60 U80" onCommit={noop} />
    </FieldStack>
  </Plate>
)

// --- Heads and feet of lanes
scenes.LaneSwitch = () => (
  <Plate>
    <LaneSwitch title="Werkstattlager" onClick={noop} />
  </Plate>
)
scenes.FootLabel = () => (
  <Plate line>
    <FootLabel>2 gewählt</FootLabel>
    <span className="spacer" />
    <TextButton accent icon="cart">Auschecken</TextButton>
  </Plate>
)
scenes.FootAction = () => (
  <Plate line>
    <FootAction icon="compose" label="Neue Mail" note="Werkstatt" onClick={noop} />
  </Plate>
)
scenes.RichEmphasis = () => (
  <Plate>
    <RichRow
      mark={<Mark letters="TN" />}
      title="Tom Nord"
      meta="Gestern"
      lines={[<RichEmphasis strong>Termin Aufmaß</RichEmphasis>, 'Passt Donnerstag?']}
      onClick={noop}
    />
  </Plate>
)

// --- A message to read or write
scenes.Letter = () => (
  <Plate>
    <Letter>
      <LetterLine label="An">
        <b>post@pruefwerkstatt.example</b>
      </LetterLine>
      <LetterTitle>Angebot Arbeitsplatte</LetterTitle>
      <LetterSender name="Karin Holzer" date="Sonntag, 29. November 2026" />
      <LetterBody>Anbei das Angebot.</LetterBody>
    </Letter>
  </Plate>
)
scenes.LetterLine = () => (
  <Plate>
    <Letter>
      <LetterLine label="An">
        <b>Karin Holzer</b>
      </LetterLine>
      <LetterLine label="Von" kind="pick">
        <LetterPick onClick={noop}>Werkstatt</LetterPick>
      </LetterLine>
      <LetterLine label="Betreff" kind="type">
        <LetterInput strong defaultValue="Angebot Arbeitsplatte" />
      </LetterLine>
    </Letter>
  </Plate>
)
scenes.LetterInput = () => (
  <Plate>
    <Letter>
      <LetterLine label="Betreff" kind="type">
        <LetterInput strong defaultValue="Angebot Arbeitsplatte" />
      </LetterLine>
    </Letter>
  </Plate>
)
scenes.LetterPick = () => (
  <Plate>
    <Letter>
      <LetterLine label="Von" kind="pick">
        <LetterPick onClick={noop}>Werkstatt</LetterPick>
      </LetterLine>
    </Letter>
  </Plate>
)
scenes.LetterTitle = () => (
  <Plate>
    <Letter>
      <LetterTitle>Angebot Arbeitsplatte</LetterTitle>
    </Letter>
  </Plate>
)
scenes.LetterSender = () => (
  <Plate>
    <Letter>
      <LetterSender name="Karin Holzer" date="Sonntag, 29. November 2026" />
    </Letter>
  </Plate>
)
scenes.LetterBody = () => (
  <Plate>
    <Letter>
      <LetterBody>{'Guten Tag,\n\nanbei das Angebot für die Arbeitsplatte.'}</LetterBody>
    </Letter>
  </Plate>
)
scenes.HtmlFrame = () => (
  <Plate>
    <HtmlFrame title="Mail" srcDoc="<p style='font-family:sans-serif'>Die Mail, wie der Absender sie schrieb.</p>" style={{ height: 'var(--size-56)' }} />
  </Plate>
)
scenes.FileCard = () => (
  <Plate>
    <Letter>
      <FileCard name="angebot.pdf" size="212 KB" onOpen={noop} onMenu={noop} action={<SymbolButton icon="export" help="Sichern" bare />} />
    </Letter>
  </Plate>
)
scenes.Composer = () => (
  <Plate>
    <Composer onFiles={noop}>
      <LetterLine label="An" kind="type">
        <LetterInput placeholder="Adresse" />
      </LetterLine>
      <RichText aria-label="Text" />
    </Composer>
  </Plate>
)
scenes.RichText = () => (
  <Plate>
    <Letter>
      <RichText aria-label="Text" />
    </Letter>
  </Plate>
)
scenes.LoadMore = () => (
  <Plate>
    <LoadMore label="Ältere laden" onClick={noop} />
  </Plate>
)
scenes.PrintedLetter = () => (
  <Plate>
    <PrintedLetter title="Angebot Arbeitsplatte" line="Karin Holzer, 29. November 2026, an post@pruefwerkstatt.example" body="Anbei das Angebot." />
  </Plate>
)

scenes.PrintedList = () => (
  <Plate>
    <PrintedList
      title="Musterliste"
      rows={[
        { id: "1", heading: "Eiche geölt", lines: ["Eiche · Natur", "2 Stück"] },
        { id: "2", heading: "Linoleum Forbo", lines: ["Grün · 2,5 mm", "1 Stück"] },
      ]}
    />
  </Plate>
)

// --- A sketch, a plan and a moodboard
const stageSample = (children: ReactNode) => (
  <div className="tall">
    <CanvasStage>{children}</CanvasStage>
  </div>
)
scenes.CanvasStage = () =>
  stageSample(
    <StageTray>
      <GlassPanel>
        <Chip>Stift</Chip>
      </GlassPanel>
    </StageTray>,
  )
scenes.StageHandle = () => stageSample(<StageHandle x={120} y={80} />)
scenes.StageCorner = () =>
  stageSample(
    <StageCorner>
      <GlassPanel round>
        <TextButton>100 % · Einpassen</TextButton>
      </GlassPanel>
    </StageCorner>,
  )
scenes.StageTray = () =>
  stageSample(
    <StageTray>
      <GlassPanel>
        <SymbolButton icon="pen" help="Stift" />
      </GlassPanel>
    </StageTray>,
  )
scenes.StageNotice = () =>
  stageSample(
    <StageNotice>
      <GlassPanel>
        <span>Wie lang ist die Strecke?</span>
        <input placeholder="mm" aria-label="Länge" />
      </GlassPanel>
    </StageNotice>,
  )
const world = { x: 0, y: 0, w: 420, h: 297 }
scenes.SheetLayer = () => (
  <div className="tall">
    <CanvasWell>
      <Surface world={world} fitKey="layer">
        <SheetLayer>
          <rect x={60} y={120} width={300} height={80} fill="none" stroke="var(--color-ink)" />
          <text x={210} y={165} textAnchor="middle" fontSize={14}>
            Unterschrank 600
          </text>
        </SheetLayer>
      </Surface>
    </CanvasWell>
  </div>
)
scenes.PickBox = () => (
  <div className="tall">
    <CanvasWell>
      <Surface world={world} fitKey="pick">
        <PickBox id={0} box={{ x: 40, y: 90, w: 150, h: 120 }} selected />
        <PickBox id={1} box={{ x: 200, y: 90, w: 150, h: 120 }} selected={false} />
      </Surface>
    </CanvasWell>
  </div>
)
scenes.PickName = () => (
  <div className="tall">
    <CanvasWell>
      <Surface world={world} fitKey="name">
        <PickBox id={0} box={{ x: 40, y: 90, w: 150, h: 120 }} selected />
        <PickName box={{ x: 40, y: 90, w: 150, h: 120 }}>Unterschrank</PickName>
      </Surface>
    </CanvasWell>
  </div>
)
scenes.SketchLayer = () => (
  <div className="tall">
    <CanvasWell>
      <Surface world={world} fitKey="sketch">
        <SketchLayer
          strokes={[
            { id: 'a', from: { x: 60, y: 80 }, to: { x: 360, y: 80 }, dashed: false },
            { id: 'b', from: { x: 60, y: 200 }, to: { x: 360, y: 200 }, dashed: true },
          ]}
          inks={[[{ x: 80, y: 120 }, { x: 160, y: 150 }, { x: 240, y: 120 }]]}
          marks={[{ id: 'm', at: { x: 300, y: 140 }, symbol: 'ST' }]}
          line={1}
        />
      </Surface>
    </CanvasWell>
  </div>
)
scenes.LayerButton = () => (
  <Plate>
    <FieldRow label={<LayerButton name="Bestand" count={4} on onClick={noop} />}>
      <SymbolButton icon="eye" help="Zeigen" bare />
    </FieldRow>
    <FieldRow label={<LayerButton name="Neu" count={0} on={false} onClick={noop} />}>
      <SymbolButton icon="eyeOff" help="Zeigen" bare />
    </FieldRow>
  </Plate>
)
scenes.PageTabs = () => (
  <Plate>
    <Stateful initial={0}>
      {(v, set) => (
        <PageTabs count={3} current={v} label={(n) => `Seite ${n}`} onPick={set}>
          <SymbolButton icon="plus" help="Neue Seite" />
        </PageTabs>
      )}
    </Stateful>
  </Plate>
)
const pageSample = (children: ReactNode) => (
  <Plate>
    <PageStage style={{ height: 'var(--raster-laneRest)' }}>
      <PageSheet width={280} height={200}>
        {children}
      </PageSheet>
    </PageStage>
  </Plate>
)
const sampleSvg = "data:image/svg+xml;utf8,%3Csvg xmlns='http://www.w3.org/2000/svg' width='90' height='60'%3E%3Crect width='90' height='60' fill='%23ddd'/%3E%3C/svg%3E"
scenes.PageStage = () => pageSample(null)
scenes.PageSheet = () =>
  pageSample(
    <PageItem at={{ left: 20, top: 20, width: 120, height: 40 }}>
      <PageText fontSize={16}>Überschrift</PageText>
    </PageItem>,
  )
scenes.PageItem = () =>
  pageSample(
    <>
      <PageItem at={{ left: 20, top: 20, width: 120, height: 40 }} selected>
        <PageText fontSize={16}>Überschrift</PageText>
        <PageHandle />
      </PageItem>
      <PageItem at={{ left: 160, top: 90, width: 90, height: 60 }} picture>
        <PagePicture src={sampleSvg} />
      </PageItem>
    </>,
  )
scenes.PagePicture = () =>
  pageSample(
    <PageItem at={{ left: 20, top: 20, width: 90, height: 60 }} picture>
      <PagePicture src={sampleSvg} />
    </PageItem>,
  )
scenes.PageText = () =>
  pageSample(
    <PageItem at={{ left: 20, top: 20, width: 160, height: 40 }}>
      <PageText fontSize={16}>Ein Text auf der Seite</PageText>
    </PageItem>,
  )
scenes.PageTextArea = () =>
  pageSample(
    <PageItem at={{ left: 20, top: 20, width: 160, height: 60 }}>
      <PageTextArea fontSize={16} defaultValue="Text bearbeiten" aria-label="Text" />
    </PageItem>,
  )
scenes.PageHandle = () =>
  pageSample(
    <PageItem at={{ left: 40, top: 40, width: 120, height: 60 }} selected>
      <PageText fontSize={14}>Ziehen am Punkt ändert die Größe</PageText>
      <PageHandle />
    </PageItem>,
  )
scenes.PrintedSketch = () => (
  <Plate>
    <PrintedSketch picture={sampleSvg} caption="Aufmaß Küche Huber, 29.11.2026" facts={[["Projekt", "Küche Huber"], ["Datum", "29.11.2026"], ["Maßstab", "kalibriert"], ["Blatt", "1"]]} rows={[["Wand links", "3600"], ["Fenster", "1200"]]} total={["Summe", "4800"]} />
  </Plate>
)
scenes.PrintedPage = () => (
  <Plate>
    <PrintedPage width={200} height={120}>
      <p style={{ left: '10pt', top: '10pt', width: '120pt', height: '30pt', fontSize: '14pt' }}>Moodboard</p>
    </PrintedPage>
  </Plate>
)

/** The menu panel on its own, without the host that places it. */
scenes.Menu = () => (
  <div className="menu" style={{ display: 'inline-block' }}>
    <Menu entries={[{ label: 'Antworten', hint: '⌘R' }, { label: 'Drucken', more: [{ label: 'A4', checked: true }, { label: 'A3' }, { label: 'Letter' }] }, { label: 'Weiterleiten' }, { label: 'Ungelesen', checked: true }, 'separator', { label: 'In Rechnungen legen', disabled: true }, { label: 'Löschen', signal: true }]} />
  </div>
)

/** A button that does its thing at once, with the chevron beside it for the other ways. */
scenes.MenuChevron = () => (
  <div className="line">
    <TextButton accent icon="export">PDF</TextButton>
    <MenuChevron help="Papierformat wählen" entries={[{ label: 'A4', checked: true }, { label: 'A3' }, { label: 'Letter' }]} />
  </div>
)

const Spaced = ({ children }: { children: ReactNode }) => <div className="plate column" style={{ gap: 'var(--size-12)' }}>{children}</div>
/** The assistant's parts, each on the sample of a conversation about Huber's kitchen. */
const answerText = 'Herr Huber schreibt, dass der Einbau **zwei Wochen später** kommen soll, und fragt, ob das Angebot 4711 noch gilt.\n\n| Punkt | Stand |\n|---|---|\n| Angebot | 18.400 € netto |\n| Platte | Eiche, sechs Wochen |\n\n- Gültig bis `31.12.2026`\n- [Lieferzeiten](https://www.example.com)'
const webSource = { kind: 'web' as const, label: 'example.com', url: 'https://www.example.com' }
const mailSource = { kind: 'mail' as const, label: 'Neuer Termin und Angebot 4711', key: 'a|inbox', sub: 'm1' }
const drawingSource = { kind: 'draws' as const, label: 'Küche Huber', key: 'Küche Huber' }
const diffFile = { path: 'desktop/src/renderer/areas/projects/card.tsx', before: 'const rows = [\n  customer,\n  phase,\n  note,\n]\n', after: 'const rows = [\n  customer,\n  phase,\n  deliveryWeeks,\n  note,\n]\n' }
const stockCard = { id: 'c1', tool: 'change_stock', title: 'Eichenplatte 40 mm', rows: [{ label: 'item', value: 'Eichenplatte 40 mm' }, { label: 'quantity', value: '6 → 4' }, { label: 'reason', value: 'project' }] }
scenes.Prose = () => <Plate><Stateful initial={false}>{() => <Prose text={answerText} sources={[webSource]} />}</Stateful></Plate>
scenes.Thinking = () => <Spaced><Thinking text="Erst die Mail suchen, dann das Angebot." live /><Thinking text="Erst die Mail suchen, dann das Angebot." live={false} /></Spaced>
scenes.SourceChip = () => <Plate line><SourceChip source={mailSource} onClick={noop} /><SourceChip source={drawingSource} onClick={noop} /><SourceChip source={webSource} /></Plate>
scenes.ToolStep = () => (
  <Spaced>
    <ToolStep step={{ tool: 'search_mail', label: 'Huber', state: 'running' }} />
    <ToolStep step={{ tool: 'search_mail', label: 'Huber', state: 'done', seconds: 0.4, sources: [mailSource, drawingSource] }} onSource={noop} />
    <ToolStep step={{ tool: 'read_project', label: '2026-014', state: 'failed', fail: { key: 'assistant.fail.noProject', args: ['2026-014'] } }} />
  </Spaced>
)
scenes.SearchResults = () => <Plate><SearchResults query="Eiche massiv Lieferzeit" hits={[{ url: 'https://www.example.org/eiche', title: 'Eiche massiv: Pflege und Lieferzeit', site: 'example.org', age: '2 Tage' }, { url: 'https://www.example.com/lieferzeiten', title: 'Lieferzeiten Arbeitsplatten', site: 'example.com' }]} /></Plate>
scenes.ImageBlock = () => <Plate><ImageBlock src={sampleSvg} name="Küche Huber A.png" caption="Küche Huber, Variante A" /></Plate>
scenes.FileBlock = () => <Plate><FileBlock name="Huber Zusammenfassung.pdf" bytes={48213} onOpen={noop} onPreview={noop} onSave={noop} /></Plate>
scenes.CodeBlock = () => <Plate><CodeBlock title="projekt.json" code={'{\n  "phase": "Planung"\n}'} /></Plate>
scenes.DiffBlock = () => <Spaced><DiffBlock files={[diffFile, { path: 'desktop/src/shared/neu.ts', before: '', after: 'export const a = 1\n', created: true }]} /></Spaced>
scenes.ConfirmCard = () => (
  <Spaced>
    <ConfirmCard card={{ ...stockCard, state: 'pending' }} onDecide={noop} onUndo={noop} />
    <ConfirmCard card={{ ...stockCard, state: 'confirmed', result: { key: 'assistant.done.change_stock', args: ['Eichenplatte 40 mm', '6', '4'] }, undo: true }} onDecide={noop} onUndo={noop} />
    <ConfirmCard card={{ id: 'c2', tool: 'change_code', title: 'Lieferzeit anzeigen', rows: [{ label: 'repository', value: 'owner/name' }], diff: [diffFile], state: 'pending' }} onDecide={noop} onUndo={noop} />
    <ConfirmCard card={{ ...stockCard, id: 'c3', state: 'failed', result: { key: 'assistant.fail.github.403', args: ['Resource not accessible'] } }} onDecide={noop} onUndo={noop} />
  </Spaced>
)
scenes.IssueCard = () => <Plate><IssueCard repo="owner/name" number={112} title="Lieferzeit aus dem Angebot übernehmen" state="open" labels={['assistant', 'bauauftrag']} body={'Das Angebot nennt keine Lieferzeit.\n\n- am Angebot ablegen'} comments={2} url="https://github.com" /></Plate>
scenes.PullCard = () => <Plate><PullCard repo="owner/name" number={113} title="Lieferzeit anzeigen" branch="assistant/lieferzeit-m3x" base="main" state="open" files={1} additions={4} deletions={1} url="https://github.com" /></Plate>
scenes.Suggestions = () => <Plate><Suggestions items={['Antwort an Herrn Huber entwerfen', 'Liefertermin der Platte vormerken']} onPick={noop} /></Plate>
scenes.Notice = () => <Spaced><Notice kind="refusal" /><Notice kind="max_tokens" /><Notice kind="rate_limit" text="Retry after 20 s" /><Notice kind="stopped" /></Spaced>
scenes.UserLine = () => <Plate><UserLine attachments={<Chip icon="doc">Skizze.pdf</Chip>}>Fass die Mail von gestern zusammen und such das Angebot dazu.</UserLine></Plate>
scenes.AnswerFrame = () => <Plate><AnswerFrame><ToolStep step={{ tool: 'search_mail', label: 'Huber', state: 'done', seconds: 0.4, sources: [mailSource] }} /><Prose text="Das Angebot gilt bis 31.12.2026." /></AnswerFrame></Plate>
scenes.Enter = () => <Plate><Enter><Chip>Tritt mit der Bewegung der App ein</Chip></Enter></Plate>
scenes.ThreadColumn = () => <Plate><ThreadColumn><UserLine>Was kostet die Platte?</UserLine><Prose text="Sie kostet **1.240 €**." /></ThreadColumn></Plate>
scenes.FloatingLane = () => (
  <div className="command-stage">
    <FloatingLane name="Assistent" title="Küche Huber" tools={<TextButton>Im Bereich öffnen</TextButton>} foot={<Chip>Frage</Chip>}>
      <ThreadColumn><UserLine>Was fehlt noch?</UserLine><Prose text="Die Lieferzeit der Platte." /></ThreadColumn>
    </FloatingLane>
  </div>
)
scenes.EvidenceFoot = () => <Spaced><EvidenceFoot evidence={{ read: [mailSource, drawingSource, webSource], changed: [{ id: 'a', title: 'Eichenplatte 40 mm' }], failed: [{ id: 'b', title: '#98', reason: { key: 'assistant.fail.github.403', args: ['Resource not accessible'] } }] }} onSource={noop} /></Spaced>
scenes.AskField = () => (
  <Plate>
    <Stateful initial="Fass zusammen">
      {(value, set) => <AskField value={value} onChange={set} onSend={noop} onStop={noop} running={false} placeholder="Frag etwas" chips={[{ id: 'p', label: 'Küche Huber', icon: 'folder' }]} onRemoveChip={noop} onAttach={noop} onPickFiles={noop} field={{ current: null }} />}
    </Stateful>
  </Plate>
)
scenes.MentionMenu = () => (
  <div className="command-stage">
    <div style={{ position: 'relative', top: 160 }}>
      <MentionMenu items={[{ id: 'a', icon: 'folder', label: 'Küche Huber', detail: 'Huber', kind: 'project' }, { id: 'b', icon: 'box', label: 'Eichenplatte 40 mm', detail: 'Lager', kind: 'item' }, { id: 'c', icon: 'plan', label: 'Küche Huber', kind: 'work' }]} active={0} onPick={noop} />
    </div>
  </div>
)
scenes.SecretField = () => <Spaced><SecretField stored prompt="Schlüssel eintragen" label="Schlüssel" onCommit={noop} /><SecretField stored={false} prompt="Schlüssel eintragen" label="Schlüssel" onCommit={noop} /></Spaced>

const estimateSample: Parameters<typeof EstimateCard>[0]['card'] = {
  estimateID: 'sample', projectID: '', model: 'cabinet', minNet: 8133, midNet: 11295, maxNet: 15813, baseMidNet: 11295, confidence: 0.65, evidenceCount: 0, costFloor: 0, costFloorRatio: 0,
  hints: [{ key: 'estimate.hint.openFields', arguments: ['estimate.field.cabinetCount', 'estimate.field.workshop'] }],
  lines: [{ label: { key: 'estimate.line.furniture', arguments: [] }, amount: 9424, kind: 'estimated' }, { label: { key: 'estimate.line.installation', arguments: [] }, amount: 1871, kind: 'estimated' }, { label: { key: 'estimate.exclude.margin.label', arguments: [] }, kind: 'open' }],
  excludes: [], request: 'Küche 4,2 lfm Linoleum',
  basis: [{ key: 'fixkosten_sockel', value: 6500, unit: 'eur', source: 'company' }, { key: 'variabel_pro_korpus', value: 685, unit: 'eur', source: 'pack' }, { key: 'front_faktor_linoleum', value: 1, unit: 'factor', source: 'pack' }],
  setup: { company: 'failed', companyFailure: { key: 'estimate.setup.failed', arguments: ['Airtable antwortet nicht'] }, corpus: 'notSet' }, madeAt: '2026-11-30T09:00:00Z',
}
scenes.EstimateCard = () => <Plate><EstimateCard card={estimateSample} onRetry={noop} /></Plate>
scenes.EstimateCorrection = () => <Plate><EstimateCorrection card={estimateSample} onWhole={noop} onValue={noop} /></Plate>
scenes.EstimateLearning = () => (
  <Plate>
    <EstimateLearning
      learned={{
        summary: { sessions: 4, adjustments: 3, outliers: 0, activeFactors: [], candidates: [{ id: 'CAL-gut_feeling-whole_estimate', createdAt: '', reason: 'gut_feeling', target: 'whole_estimate', sampleCount: 3, weightedPercentDelta: 10, multiplier: 1.1, adjustmentIDs: [], status: 'candidate', note: { key: '', arguments: [] } }], cabinetCandidates: [] },
        pendingOffers: [{ id: 'o', sourceRecordID: 'rec1', offerKind: 'incoming', netEur: 14800, offerStatus: 'accepted', partner: 'Tischlerei Weber', importedAt: '', offerDate: '03.05.2025' }],
        pendingPositions: [], learnedValues: {},
      }}
      actions={{ promote: noop, promoteValue: noop, withdraw: noop, confirmOffer: noop, confirmPosition: noop, sync: noop }}
    />
  </Plate>
)

export function mount(name: string, element: HTMLElement) {
  const style = document.createElement('style')
  style.textContent = css
  document.head.append(style)
  const Scene = scenes[name]
  ;(window as unknown as { ReactDOM: { createRoot: (e: HTMLElement) => { render: (n: ReactNode) => void } } }).ReactDOM.createRoot(element).render(<Scene />)
}
