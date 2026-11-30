// The place a question to the assistant is written: the text field that grows, files and mentions as chips above it, the attach button, send and stop,
// and the menu that offers what an @ can name.
import { type DragEvent, type KeyboardEvent, type ReactNode, type RefObject, useEffect, useState } from 'react'
import { t } from '../core/texts'
import { Chip, cx, Glyph, type Icon, Mark, SymbolButton } from './basics'
import './ask.css'

export type AskChip = { id: string; label: string; icon: Icon }

export type AskFieldProps = {
  value: string
  onChange: (value: string) => void
  onSend: () => void
  onStop: () => void
  running: boolean
  placeholder: string
  chips: AskChip[]
  onRemoveChip: (id: string) => void
  onAttach: (files: File[]) => void
  onPickFiles: () => void
  /** Called first for every key: returns true when it took the key (the mention menu does with arrows and Return). */
  onKey?: (event: KeyboardEvent) => boolean
  field: RefObject<HTMLTextAreaElement | null>
  menu?: ReactNode
}

/** The question field. Return sends, Shift+Return breaks the line, files dropped on it are attached; while an answer is written the send button becomes stop. */
export function AskField({ value, onChange, onSend, onStop, running, placeholder, chips, onRemoveChip, onAttach, onPickFiles, onKey, field, menu }: AskFieldProps) {
  const [over, setOver] = useState(false)
  useEffect(() => {
    const element = field.current
    if (!element) return
    element.style.height = '0'
    element.style.height = `${element.scrollHeight}px`
  }, [value, field])
  const drop = (event: DragEvent) => {
    event.preventDefault()
    setOver(false)
    onAttach(Array.from(event.dataTransfer.files))
  }
  const keys = (event: KeyboardEvent) => {
    if (onKey?.(event)) return
    if (event.key === 'Enter' && !event.shiftKey && !event.nativeEvent.isComposing) {
      event.preventDefault()
      if (!running && value.trim()) onSend()
    }
  }
  return (
    <div
      className={cx('ask-field', over && 'over')}
      onDragOver={(event) => { event.preventDefault(); setOver(true) }}
      onDragLeave={() => setOver(false)}
      onDrop={drop}
    >
      {menu}
      {!!chips.length && (
        <div className="ask-chips">
          {chips.map((chip) => <Chip key={chip.id} icon={chip.icon} onClick={() => onRemoveChip(chip.id)}>{chip.label}<Glyph icon="close" small /></Chip>)}
        </div>
      )}
      <div className="ask-line">
        <SymbolButton icon="attach" help={t('assistant.ask.attach')} onClick={onPickFiles} />
        <textarea ref={field} rows={1} value={value} placeholder={placeholder} aria-label={placeholder} onChange={(event) => onChange(event.target.value)} onKeyDown={keys} />
        {running
          ? <SymbolButton icon="stop" help={t('assistant.ask.stop')} onClick={onStop} on />
          : <SymbolButton icon="send" help={t('assistant.ask.send')} onClick={onSend} on={!!value.trim()} disabled={!value.trim()} />}
      </div>
    </div>
  )
}

export type MentionItem = { id: string; icon: Icon; label: string; detail?: string; kind: string }

/** What an @ can name: projects, Stash areas and entries, Draws works, issues; the first is chosen with Return. */
export function MentionMenu({ items, active, onPick }: { items: MentionItem[]; active: number; onPick: (item: MentionItem) => void }) {
  if (!items.length) return null
  return (
    <div className="mention-menu" role="listbox">
      {items.map((item, index) => (
        <button key={item.id} role="option" aria-selected={index === active} className={cx(index === active && 'active')} onMouseDown={(event) => { event.preventDefault(); onPick(item) }}>
          <Mark icon={item.icon} />
          <span><b>{item.label}</b>{item.detail && <small>{item.detail}</small>}</span>
          <small className="mention-kind">{t(`assistant.mention.${item.kind}`)}</small>
        </button>
      ))}
    </div>
  )
}
