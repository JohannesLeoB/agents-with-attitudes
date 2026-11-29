// A message to read or write: its lines, title, sender, body, files, and the place to compose.
import { type ComponentProps, type DragEvent, type MouseEvent, type ReactNode, useState } from 'react'
import { cx, Glyph } from './basics'
import { TextButton } from './basics'
import './letter.css'

/** A message laid out to read or write: lines, title, sender and body one under the other. */
export const Letter = ({ children }: { children: ReactNode }) => <div className="letter">{children}</div>

/** One labelled line of a letter. `read` shows a value; `pick` is written in by choosing (a button, see LetterPick); `type` is written in by typing (a text field, see LetterInput), and a click on its label goes to the field. */
export const LetterLine = ({ label, kind = 'read', children }: { label: string; kind?: 'read' | 'pick' | 'type'; children: ReactNode }) => {
  const Tag = kind === 'type' ? 'label' : 'div'
  return (
    <Tag className={cx('letter-line', kind !== 'read' && 'field')}>
      <span>{label}</span>
      {children}
    </Tag>
  )
}

/** The text field of a written-in line; `strong` for the subject. */
export const LetterInput = ({ strong, ...rest }: ComponentProps<'input'> & { strong?: boolean }) => <input className={cx(strong && 'strong')} {...rest} />

/** The button of a line that picks: what is picked and a chevron; it opens the choice. */
export const LetterPick = ({ children, onClick }: { children: ReactNode; onClick: (event: MouseEvent) => void }) => (
  <button className="letter-pick" onClick={onClick}>
    {children}
    <Glyph icon="chevron" small />
  </button>
)

/** The subject of a letter. */
export const LetterTitle = ({ children }: { children: ReactNode }) => <h3 className="letter-title">{children}</h3>

/** Who wrote it, and when. */
export const LetterSender = ({ name, date }: { name: string; date: string }) => (
  <div className="letter-sender">
    <b>{name}</b>
    <span>{date}</span>
  </div>
)

/** The text of a letter, line breaks kept, selectable. */
export const LetterBody = ({ children }: { children: ReactNode }) => <div className="letter-body">{children}</div>

/** The frame a letter's own page is shown in; the page decides its height. */
export const HtmlFrame = (props: Omit<ComponentProps<'iframe'>, 'className'>) => <iframe className="html-frame" {...props} />

/** A file that came with a letter or goes with it: its mark, name (opens it), size, and one action beside. Right click opens the menu. */
export const FileCard = ({ name, size, action, onOpen, onMenu }: { name: string; size: string; action: ReactNode; onOpen: () => void; onMenu: (event: MouseEvent) => void }) => (
  <div className="file-card" onContextMenu={onMenu}>
    <span className="file-mark">
      <Glyph icon="doc" />
    </span>
    <b title={name} onClick={onOpen}>
      {name}
    </b>
    <span>{size}</span>
    {action}
  </div>
)

/** The place a letter is written: it rings when files are dragged over it, and hands them to `onFiles` when dropped. */
export function Composer({ onFiles, children }: { onFiles: (files: File[]) => void; children: ReactNode }) {
  const [over, setOver] = useState(false)
  return (
    <div
      className={cx('composer', over && 'over')}
      onDragOver={(event: DragEvent) => {
        event.preventDefault()
        setOver(true)
      }}
      onDragLeave={() => setOver(false)}
      onDrop={(event: DragEvent) => {
        event.preventDefault()
        setOver(false)
        onFiles(Array.from(event.dataTransfer.files))
      }}
    >
      {children}
    </div>
  )
}

/** The text of a letter being written: free text that keeps lists and quotes. */
export const RichText = (props: Omit<ComponentProps<'div'>, 'className' | 'role' | 'contentEditable'>) => (
  <div className="editor" role="textbox" contentEditable suppressContentEditableWarning spellCheck {...props} />
)

/** A row under a long list that loads what is older. */
export const LoadMore = ({ label, onClick }: { label: string; onClick: () => void }) => (
  <div className="load-more">
    <TextButton onClick={onClick}>{label}</TextButton>
  </div>
)

/** A letter as it goes to paper: title, one line about it, then the text. */
export const PrintedLetter = ({ title, line, body }: { title: string; line: string; body: string }) => (
  <article className="printed-letter">
    <h1>{title}</h1>
    <p>{line}</p>
    <pre>{body}</pre>
  </article>
)

/** A list as it goes to paper: a title, then one row per entry with its picture, a heading and lines under it. */
export const PrintedList = ({ title, rows }: { title: string; rows: { id: string; picture?: string; heading: string; lines: string[] }[] }) => (
  <article className="printed-list">
    <h1>{title}</h1>
    {rows.map((row) => (
      <section key={row.id}>
        {row.picture ? <img src={row.picture} alt="" /> : <span />}
        <div>
          <h2>{row.heading}</h2>
          {row.lines.map((line, index) => (
            <p key={index}>{line}</p>
          ))}
        </div>
      </section>
    ))}
  </article>
)
