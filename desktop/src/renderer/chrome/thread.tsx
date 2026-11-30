// The parts of a conversation with the assistant: prose, the thinking line, tool steps and their source chips, search results, pictures, files, code and
// diffs, the card of a change, GitHub issues and pull requests, follow-up suggestions, the notice of a stopped turn and the evidence at the foot.
// They know nothing of the assistant's state: an area hands them blocks and callbacks.
import { type ReactNode, type RefObject, useEffect, useLayoutEffect, useRef, useState } from 'react'
import { createPortal } from 'react-dom'
import type { CardRow, DiffFile, Evidence, NoticeKind, Said, SearchHit, SourceRef } from '../../shared/assistant_record'
import { counts, hunks, lineDiff } from '../../shared/diff'
import { type Inline, type Md, parseMarkdown } from '../../shared/markdown'
import { named, t, tn } from '../core/texts'
import { Chip, cx, Glyph, type Icon, Mark, TextButton } from './basics'
import './thread.css'

const KIND_ICON: Record<SourceRef['kind'], Icon> = { stash: 'box', projects: 'folder', mail: 'envelope', knowledge: 'lightbulb', draws: 'plan', github: 'link', web: 'link', file: 'doc' }
/** A sentence of Resources: its key and values. */
export const say = (said: Said) => t(said.key, ...said.args)
const initials = (site: string) => site.replace(/^www\./, '').slice(0, 2).toUpperCase()

// ---------------------------------------------------------------------------------------------------------------------------------- prose

/** Text that is still being written arrives in pieces; it is shown a few characters per frame, faster the more is waiting, so it flows instead of jumping. */
function useFlow(text: string, live: boolean) {
  const [shown, setShown] = useState(live ? 0 : text.length)
  const target = useRef(text.length)
  target.current = text.length
  useEffect(() => {
    if (!live) return void setShown(text.length)
    let frame = 0
    const step = () => {
      setShown((now) => {
        const wait = target.current - now
        return wait <= 0 ? now : now + Math.max(1, Math.ceil(wait / 10))
      })
      frame = requestAnimationFrame(step)
    }
    frame = requestAnimationFrame(step)
    return () => cancelAnimationFrame(frame)
  }, [live])
  return live ? text.slice(0, Math.min(shown, text.length)) : text
}

const safe = (href: string) => (/^(https?:|mailto:)/i.test(href) ? href : undefined)

function Inlines({ list }: { list: Inline[] }): ReactNode {
  return list.map((node, index) => {
    if (node.t === 'text') return node.text
    if (node.t === 'code') return <code key={index}>{node.text}</code>
    if (node.t === 'strong') return <b key={index}><Inlines list={node.children} /></b>
    if (node.t === 'em') return <em key={index}><Inlines list={node.children} /></em>
    return <a key={index} href={safe(node.href)} target="_blank" rel="noreferrer"><Inlines list={node.children} /></a>
  })
}

function Blocks({ list }: { list: Md[] }): ReactNode {
  return list.map((block, index) => {
    switch (block.t) {
      case 'heading': return <h4 key={index} className="prose-head"><Inlines list={block.inline} /></h4>
      case 'paragraph': return <p key={index}><Inlines list={block.inline} /></p>
      case 'list': {
        const Tag = block.ordered ? 'ol' : 'ul'
        return <Tag key={index}>{block.items.map((item, at) => <li key={at}><Inlines list={item} /></li>)}</Tag>
      }
      case 'quote': return <blockquote key={index}><Blocks list={block.blocks} /></blockquote>
      case 'code': return <CodeBlock key={index} code={block.text} language={block.language} />
      case 'rule': return <hr key={index} />
      case 'table':
        return (
          <div key={index} className="prose-table">
            <table>
              <thead><tr>{block.head.map((cell, at) => <th key={at} style={{ textAlign: block.align[at] || undefined }}><Inlines list={cell} /></th>)}</tr></thead>
              <tbody>{block.rows.map((row, at) => <tr key={at}>{row.map((cell, k) => <td key={k} style={{ textAlign: block.align[k] || undefined }}><Inlines list={cell} /></td>)}</tr>)}</tbody>
            </table>
          </div>
        )
    }
  })
}

/** The answer's text as markdown. While `live` it flows in; sources it cites sit beneath as chips. */
export function Prose({ text, live, sources, onSource }: { text: string; live?: boolean; sources?: SourceRef[]; onSource?: (source: SourceRef) => void }) {
  const shown = useFlow(text, !!live)
  return (
    <div className={cx('prose', live && 'live')}>
      <Blocks list={parseMarkdown(shown)} />
      {!!sources?.length && (
        <div className="prose-sources">
          {sources.map((source, index) => <SourceChip key={index} source={source} onClick={onSource} />)}
        </div>
      )}
    </div>
  )
}

// ---------------------------------------------------------------------------------------------------------------------------------- the line of thought and the steps

/** The thinking line: three dots breathe while the model thinks; what it has said of its thinking opens on a click and stays after. */
export function Thinking({ text, live }: { text: string; live: boolean }) {
  const [open, setOpen] = useState(false)
  return (
    <div className={cx('thinking', live && 'live', open && 'open')}>
      <button className="thinking-line" onClick={() => setOpen(!open)} aria-expanded={open} disabled={!text}>
        <span className="orb-dots" aria-hidden="true"><i /><i /><i /></span>
        <span>{live ? t('assistant.thread.thinking') : t('assistant.thread.thought')}</span>
        {!!text && <Glyph icon="chevron" small />}
      </button>
      {open && !!text && <p className="thinking-text">{text}</p>}
    </div>
  )
}

/** A source of what the assistant read or made: its area's mark and its name. With `onClick` it opens its area at that entry; a web page opens in the browser. */
export const SourceChip = ({ source, onClick }: { source: SourceRef; onClick?: (source: SourceRef) => void }) => (
  <Chip icon={KIND_ICON[source.kind]} onClick={onClick ? () => onClick(source) : undefined}>{source.label}</Chip>
)

export type StepView = { tool: string; label: string; state: 'running' | 'done' | 'failed'; seconds?: number; sources?: SourceRef[]; fail?: Said }

/** What a tool step says: the tool's own sentence with the thing it works on. */
export const stepText = (tool: string, label: string) => {
  const sentence = named(`assistant.step.${tool}`, '')
  return (sentence ? sentence.replace('{1}', label) : `${tool} ${label}`).trim()
}

/** A tool step: while it runs its sentence shimmers; when it is done it settles into the chips of what it read; a failed one says so. */
export function ToolStep({ step, onSource }: { step: StepView; onSource?: (source: SourceRef) => void }) {
  if (step.state === 'running')
    return (
      <div className="step running">
        <span className="orb-dots" aria-hidden="true"><i /><i /><i /></span>
        <span className="shimmer">{stepText(step.tool, step.label)}</span>
      </div>
    )
  if (step.state === 'failed')
    return (
      <div className="step failed">
        <Glyph icon="alert" small />
        <span>{stepText(step.tool, step.label)}</span>
        {step.fail && <small>{say(step.fail)}</small>}
      </div>
    )
  // A source with no entry behind it (a search across a whole area) is not a chip; the step's own sentence stands for it.
  const opened = (step.sources ?? []).filter((source) => source.key || source.url)
  return (
    <div className="step done">
      {opened.length ? opened.map((source, index) => <SourceChip key={index} source={source} onClick={onSource} />) : <Chip icon="check">{stepText(step.tool, step.label)}</Chip>}
      {step.seconds !== undefined && <small>{t('assistant.thread.seconds', step.seconds.toLocaleString())}</small>}
    </div>
  )
}

/** The result of a web search: each page with its site's initials, title and site. */
export function SearchResults({ query, hits }: { query: string; hits: SearchHit[] }) {
  return (
    <div className="search-results">
      <p className="search-query"><Glyph icon="search" small />{query}</p>
      {hits.map((hit, index) => (
        <a key={index} className="search-hit" href={safe(hit.url)} target="_blank" rel="noreferrer" style={{ ['--enter' as string]: Math.min(index, 8) }}>
          <Mark letters={initials(hit.site)} />
          <span><b>{hit.title}</b><small>{hit.site}{hit.age ? ` · ${hit.age}` : ''}</small></span>
        </a>
      ))}
    </div>
  )
}

// ---------------------------------------------------------------------------------------------------------------------------------- pictures and files

/** A picture the assistant made. It opens large over the window on a click and closes on a click or Escape. */
export function ImageBlock({ src, name, caption }: { src: string; name: string; caption?: string }) {
  const [large, setLarge] = useState(false)
  useEffect(() => {
    if (!large) return
    const keys = (event: KeyboardEvent) => event.key === 'Escape' && setLarge(false)
    addEventListener('keydown', keys)
    return () => removeEventListener('keydown', keys)
  }, [large])
  return (
    <figure className="image-block">
      <button onClick={() => setLarge(true)} aria-label={t('assistant.thread.imageLarge', name)}><img src={src} alt={caption ?? name} /></button>
      <figcaption>{caption ?? name}</figcaption>
      {large && createPortal(<div className="lightbox" onClick={() => setLarge(false)} role="dialog" aria-label={name}><img src={src} alt={caption ?? name} /></div>, document.body)}
    </figure>
  )
}

const size = (bytes: number) => (bytes >= 1048576 ? `${(bytes / 1048576).toFixed(1)} MB` : `${Math.max(1, Math.round(bytes / 1024))} KB`)

/** A file the assistant made: its name and size, and what can be done with it. */
export function FileBlock({ name, bytes, onOpen, onPreview, onSave }: { name: string; bytes: number; onOpen?: () => void; onPreview?: () => void; onSave: () => void }) {
  return (
    <div className="file-block">
      <Mark icon="doc" />
      <span><b title={name}>{name}</b><small>{size(bytes)}</small></span>
      <span className="file-actions">
        {onOpen && <TextButton onClick={onOpen}>{t('shell.action.open')}</TextButton>}
        {onPreview && <TextButton onClick={onPreview}>{t('projects.file.preview')}</TextButton>}
        <TextButton onClick={onSave}>{t('assistant.thread.save')}</TextButton>
      </span>
    </div>
  )
}

// ---------------------------------------------------------------------------------------------------------------------------------- code

/** Code as the assistant wrote it, with a button that copies it. */
export function CodeBlock({ code, language, title }: { code: string; language?: string; title?: string }) {
  const [copied, setCopied] = useState(false)
  return (
    <div className="code-block">
      <header>
        <span>{title ?? language ?? ''}</span>
        <button onClick={() => void navigator.clipboard.writeText(code).then(() => { setCopied(true); setTimeout(() => setCopied(false), 1400) })}>
          {copied ? t('assistant.thread.copied') : t('assistant.thread.copy')}
        </button>
      </header>
      <pre><code>{code}</code></pre>
    </div>
  )
}

/** The files a change touches, each with the lines that differ and a few around them. */
export function DiffBlock({ files }: { files: DiffFile[] }) {
  return (
    <div className="diff-block">
      {files.map((file) => {
        const diff = lineDiff(file.before, file.after)
        const total = counts(diff)
        return (
          <section key={file.path}>
            <header>
              <b>{file.path}</b>
              {file.created && <Chip>{t('assistant.diff.new')}</Chip>}
              <span className="diff-count"><i className="plus">+{total.additions}</i><i className="minus">−{total.deletions}</i></span>
            </header>
            <pre>
              {hunks(diff).map((line, index) =>
                line.skipped ? <div key={index} className="gap">{t('assistant.diff.gap', line.skipped)}</div> : <div key={index} className={cx('line', line.op === '+' && 'add', line.op === '-' && 'del')}><i>{line.op === ' ' ? '' : line.op === '+' ? '+' : '−'}</i>{line.text || ' '}</div>,
              )}
            </pre>
          </section>
        )
      })}
    </div>
  )
}

// ---------------------------------------------------------------------------------------------------------------------------------- the card of a change

export type CardView = { id: string; tool: string; title: string; rows: CardRow[]; diff?: DiffFile[]; state: 'pending' | 'confirmed' | 'declined' | 'failed' | 'unchanged'; result?: Said; link?: string; undo?: boolean; from?: SourceRef }

const CARD_ICON: Record<string, Icon> = {
  change_stock: 'box', change_project: 'folder', create_project: 'folder', rename_project: 'folder', add_project_file: 'doc', draft_mail: 'compose', send_mail: 'send', move_mail: 'archive', flag_mail: 'flag',
  create_issue: 'plus', create_issue_comment: 'reply', change_code: 'tools', edit_work: 'plan', change_setting: 'system', hand_to_checkout: 'cart', mcp_call: 'plug',
  create_task: 'checkCircle', change_task: 'checkCircle', book_time: 'clock', create_event: 'clock', create_contact: 'personAdd', create_offer: 'docText',
}

/** What the card calls a row: its field's text; `raw:` is data as it is (a position's name), `field:` is a field the user's project form names (`name` resolves it). */
const rowLabel = (label: string, name?: (field: string) => string) =>
  label.startsWith('raw:') ? label.slice(4) : label.startsWith('field:') ? (name?.(label.slice(6)) ?? label.slice(6)) : named(`assistant.field.${label}`, label)
/** What the card calls a value that is a code (a reason, yes and no, an op); anything else is data and stays as it is. */
const rowValue = (label: string, value: string) => named(`assistant.value.${label}.${value}`, named(`assistant.value.${value}`, value))

/** What the assistant changed, or is about to change when the settings ask first. Pending it has its buttons; settled it says in a sentence what was done and, where the app has one, offers the undo; a change that changed nothing says that. */
export function ConfirmCard({ card, onDecide, onUndo, onOpen, fieldName }: { card: CardView; onDecide: (accept: boolean) => void; onUndo: () => void; onOpen?: (url: string) => void; fieldName?: (field: string) => string }) {
  return (
    <section className={cx('confirm-card', card.state)} aria-label={card.title}>
      <header>
        <Mark icon={CARD_ICON[card.tool] ?? 'tools'} />
        <span><small>{named(`assistant.card.${card.tool}`, card.tool)}</small><b>{card.title}</b></span>
        {card.state !== 'pending' && <Chip filled={card.state === 'confirmed'}>{t(`assistant.card.state.${card.state}`)}</Chip>}
      </header>
      {card.from && <p className="card-from"><Glyph icon="alert" small />{t('assistant.card.after', card.from.label)}</p>}
      {!!card.rows.length && (
        <dl>
          {card.rows.map((row, index) => (
            <div key={index}><dt>{rowLabel(row.label, fieldName)}</dt><dd>{rowValue(row.label, row.value)}</dd></div>
          ))}
        </dl>
      )}
      {card.diff && <DiffBlock files={card.diff} />}
      {card.state === 'pending' && (
        <footer>
          <TextButton accent onClick={() => onDecide(true)}>{t('assistant.card.confirm')}</TextButton>
          <TextButton onClick={() => onDecide(false)}>{t('assistant.card.decline')}</TextButton>
        </footer>
      )}
      {card.state !== 'pending' && (card.result || card.undo || card.link) && (
        <footer className="settled">
          {card.result && <p>{say(card.result)}</p>}
          {card.link && onOpen && <TextButton icon="openLink" onClick={() => onOpen(card.link!)}>{t('assistant.thread.openLink')}</TextButton>}
          {card.undo && <TextButton icon="retry" onClick={onUndo}>{t('assistant.card.undo')}</TextButton>}
        </footer>
      )}
    </section>
  )
}

// ---------------------------------------------------------------------------------------------------------------------------------- GitHub

const link = (url: string, children: ReactNode) => <a className="github-open" href={safe(url)} target="_blank" rel="noreferrer">{children}</a>

/** A GitHub issue as a card: its number, title, state, labels and the start of its text. */
export function IssueCard({ repo, number, title, state, labels, body, comments, url }: { repo: string; number: number; title: string; state: string; labels: string[]; body?: string; comments?: number; url: string }) {
  return (
    <section className={cx('github-card', state)} aria-label={`${repo}#${number}`}>
      <header>
        <Mark icon={state === 'closed' ? 'checkCircle' : 'question'} />
        <span><small>{repo} · #{number}</small><b>{title}</b></span>
        <Chip filled={state === 'open'}>{t(`assistant.github.${state}`)}</Chip>
      </header>
      {!!labels.length && <div className="github-labels">{labels.map((label) => <Chip key={label}>{label}</Chip>)}</div>}
      {body && <div className="github-body"><Prose text={body.slice(0, 600)} /></div>}
      <footer>
        {!!comments && <small>{tn('assistant.github.comments', comments)}</small>}
        {link(url, <>{t('assistant.thread.openLink')}<Glyph icon="openLink" small /></>)}
      </footer>
    </section>
  )
}

/** A pull request the assistant opened: its branch into the base, and how much it changes. */
export function PullCard({ repo, number, title, branch, base, state, files, additions, deletions, url }: { repo: string; number: number; title: string; branch: string; base: string; state: string; files: number; additions: number; deletions: number; url: string }) {
  return (
    <section className={cx('github-card', 'pull', state)} aria-label={`${repo}#${number}`}>
      <header>
        <Mark icon="swap" />
        <span><small>{repo} · #{number}</small><b>{title}</b></span>
        <Chip filled={state === 'open'}>{t(`assistant.github.${state}`)}</Chip>
      </header>
      <p className="github-branch"><code>{branch}</code><Glyph icon="next" small /><code>{base}</code></p>
      <footer>
        <small>{tn('assistant.github.files', files)} <i className="plus">+{additions}</i> <i className="minus">−{deletions}</i></small>
        {link(url, <>{t('assistant.thread.openLink')}<Glyph icon="openLink" small /></>)}
      </footer>
    </section>
  )
}

// ---------------------------------------------------------------------------------------------------------------------------------- the end of an answer

/** The answer's own next steps, as buttons that ask the next question. */
export function Suggestions({ items, onPick }: { items: string[]; onPick: (text: string) => void }) {
  return (
    <div className="suggestions">
      {items.map((item, index) => <button key={index} style={{ ['--enter' as string]: index }} onClick={() => onPick(item)}><Glyph icon="next" small />{item}</button>)}
    </div>
  )
}

/** Why a turn did not end as an answer does: the model refused, ran out of room, was stopped, or the service said no. */
export function Notice({ kind, text }: { kind: NoticeKind; text?: string }) {
  return (
    <div className={cx('notice', kind)} role="status">
      <Glyph icon={kind === 'stopped' ? 'stop' : 'alert'} small />
      <span>{t(`assistant.notice.${kind}`)}{text ? <small>{text}</small> : null}</span>
    </div>
  )
}

/** The user's question. */
export const UserLine = ({ children, attachments }: { children: ReactNode; attachments?: ReactNode }) => (
  <div className="user-line">
    <div>{children}</div>
    {attachments}
  </div>
)

/** The assistant's answer: its blocks one under the other; each enters as it comes. */
export const AnswerFrame = ({ children, working }: { children: ReactNode; working?: boolean }) => <div className={cx('answer-frame', working && 'working')}>{children}</div>

/** The wrapper that gives a block its entrance. */
export const Enter = ({ children }: { children: ReactNode }) => <div className="enter">{children}</div>

/** The column a conversation's blocks stand in; `side` is the narrower one of the right lane. `follow` keeps its end in view. */
export const ThreadColumn = ({ children, follow, side }: { children: ReactNode; follow?: RefObject<HTMLDivElement | null>; side?: boolean }) => (
  <div className={cx('thread', side && 'side')} ref={follow}>{children}</div>
)

/** A lane that floats over the left lane of whatever area is open: its head, the scrolling body, the foot. */
export function FloatingLane({ name, title, tools, foot, children }: { name: string; title: ReactNode; tools?: ReactNode; foot?: ReactNode; children: ReactNode }) {
  return (
    <aside className="lane-panel" aria-label={name}>
      <header><b>{title}</b>{tools}</header>
      <div className="lane-scroll">{children}</div>
      {foot && <footer>{foot}</footer>}
    </aside>
  )
}

/** Keeps the end of a scrolling thread in view while it grows, until the user scrolls up. */
export function useFollow(dependency: unknown) {
  const element = useRef<HTMLDivElement>(null)
  const following = useRef(true)
  useLayoutEffect(() => {
    const scroller = element.current?.closest('.lane-scroll') as HTMLElement | null
    if (!scroller) return
    const watch = () => { following.current = scroller.scrollHeight - scroller.scrollTop - scroller.clientHeight < 80 }
    scroller.addEventListener('scroll', watch)
    return () => scroller.removeEventListener('scroll', watch)
  }, [])
  useLayoutEffect(() => {
    const scroller = element.current?.closest('.lane-scroll') as HTMLElement | null
    if (scroller && following.current) scroller.scrollTop = scroller.scrollHeight
  }, [dependency])
  return element
}

/** The evidence at the foot of an answer: what was read (each source opens its area at that entry), what was changed, what failed; each once. */
export function EvidenceFoot({ evidence, onSource }: { evidence: Evidence; onSource: (source: SourceRef) => void }) {
  const empty = !evidence.read.length && !evidence.changed.length && !evidence.failed.length
  if (empty) return null
  return (
    <div className="evidence">
      {!!evidence.read.length && (
        <section>
          <h5>{t('assistant.evidence.read')}</h5>
          <div className="chip-line">{evidence.read.map((source, index) => <SourceChip key={index} source={source} onClick={onSource} />)}</div>
        </section>
      )}
      {!!evidence.changed.length && (
        <section>
          <h5>{t('assistant.evidence.changed')}</h5>
          <ul>{evidence.changed.map((entry) => <li key={entry.id}><Glyph icon="check" small />{entry.title}</li>)}</ul>
        </section>
      )}
      {!!evidence.failed.length && (
        <section className="failed">
          <h5>{t('assistant.evidence.failed')}</h5>
          <ul>{evidence.failed.map((entry) => <li key={entry.id}><Glyph icon="alert" small />{entry.title}{entry.reason ? <small>{say(entry.reason)}</small> : null}</li>)}</ul>
        </section>
      )}
    </div>
  )
}

