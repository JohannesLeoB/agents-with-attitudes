// The connections' side of the main process: the calls the page makes (state, save, check, disconnect, take over, a service's own calls) and the mail writes.
import { BrowserWindow, type IpcMainInvokeEvent } from 'electron'
import type { Failure } from '../../shared/basics'
import { failureOf } from './failure'
import * as mailbox from './mailbox'
import * as registry from './registry'

type Handle = (channel: string, work: (event: IpcMainInvokeEvent, ...args: any[]) => unknown) => void

/** A call that ends in a Failure instead of throwing, as the page reads it. */
const guarded = <T>(work: () => Promise<T> | T): Promise<T | Failure> => Promise.resolve().then(work).catch((error) => ({ error: failureOf(error) }))

export function install(handle: Handle) {
  handle('connectorsStates', () => guarded(() => registry.states(registry.known())))
  handle('connectorsState', (_event, id: string) => guarded(() => registry.state(id)))
  handle('connectorsSave', (_event, id: string, values: Record<string, string>) => guarded(() => registry.save(id, values)))
  handle('connectorsCheck', (_event, id: string) => guarded(() => registry.check(id)))
  handle('connectorsDisconnect', (_event, id: string) => guarded(() => registry.disconnect(id)))
  handle('connectorsTakeOver', (_event, id: string) => guarded(() => registry.takeOver(id)))
  handle('connectorsCall', (_event, id: string, op: string, args: unknown[]) => registry.call(id, op, args))
  handle('mailChange', (_event, inlet: string, folder: string, id: string, next: mailbox.Change) => guarded(() => mailbox.change(inlet, folder, id, next)))
  handle('mailSend', (event, inlet: string, mail: mailbox.Outgoing, delay: number) =>
    guarded(() => mailbox.send(inlet, mail, delay, (failure, copyFailure) => event.sender.send('mailSendDone', { failure: failure ?? null, copyFailure: copyFailure ?? null }))))
  handle('mailUnsend', (_event, token: string) => mailbox.unsend(token))
}

/** At the start: what was held in the outbox when the app quit is sent when due, and its outcome is told to every window. */
export function start() {
  mailbox.onSendDone((failure, copyFailure) => BrowserWindow.getAllWindows().forEach((window) => window.webContents.send('mailSendDone', { failure: failure ?? null, copyFailure: copyFailure ?? null })))
  mailbox.resume()
}

export const connected = registry.connected
