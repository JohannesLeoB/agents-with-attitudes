import { useEffect, useRef, type FormEvent } from 'react'
import { TextButton } from './basics'
import './lock.css'

/** The screen over everything while the app is locked: the person's mark and name, and the one way on. With `asking` the passcode field is shown, else the buttons. */
export function LockScreen({
  initials,
  name,
  asking,
  touch,
  waiting,
  error,
  labels,
  onTouch,
  onAsk,
  onSubmit,
  onBack,
  inline,
}: {
  initials: string
  name: string
  asking: boolean
  /** Touch ID is there to use. */
  touch: boolean
  waiting: boolean
  error?: string
  labels: { touch: string; touchWaiting: string; password: string; unlock: string; useTouch: string; prompt: string }
  onTouch: () => void
  onAsk?: () => void
  onSubmit: (code: string) => void
  onBack: () => void
  /** Fills its container instead of the window (the design system page). */
  inline?: boolean
}) {
  const field = useRef<HTMLInputElement>(null)
  useEffect(() => {
    if (asking) field.current?.focus()
  }, [asking])
  // Return does the main thing, as the buttons do.
  useEffect(() => {
    if (asking) return
    const keys = (event: KeyboardEvent) => {
      if (event.key !== 'Enter' || event.metaKey) return
      event.preventDefault()
      if (touch) onTouch()
      else onAsk?.()
    }
    addEventListener('keydown', keys)
    return () => removeEventListener('keydown', keys)
  }, [asking, touch, onTouch, onAsk])
  const submit = (event: FormEvent) => {
    event.preventDefault()
    const code = field.current?.value ?? ''
    if (field.current) field.current.value = ''
    onSubmit(code)
  }
  return (
    <div className={inline ? 'lock-screen inline' : 'lock-screen'} role="dialog" aria-modal="true" aria-label={name}>
      <span className="lock-mark">{initials}</span>
      <h2>{name}</h2>
      {asking ? (
        <form className="lock-actions" onSubmit={submit}>
          <input ref={field} className="lock-field" type="password" autoComplete="off" spellCheck={false} placeholder={labels.prompt} aria-label={labels.prompt} />
          <div className="lock-row">
            <button type="submit" className="text-button accent">
              {labels.unlock}
            </button>
            {touch && <TextButton onClick={onBack}>{labels.useTouch}</TextButton>}
          </div>
        </form>
      ) : (
        <div className="lock-actions">
          {touch && (
            <TextButton accent onClick={onTouch}>
              {waiting ? labels.touchWaiting : labels.touch}
            </TextButton>
          )}
          {onAsk && <TextButton onClick={onAsk}>{labels.password}</TextButton>}
        </div>
      )}
      {error && <p className="lock-error">{error}</p>}
    </div>
  )
}
