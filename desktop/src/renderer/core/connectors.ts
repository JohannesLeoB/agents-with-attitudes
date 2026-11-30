// The state of the service connections as Settings and the areas see it, and what a person does with one: enter its credentials, check it, take over the Swift app's key, sign in, disconnect.
// The truth is in the main process (src/main/connectors); this keeps the last state it gave.
import type { Failure } from '../../shared/basics'
import type { ConnectorState } from '../../shared/connector_record'
import { connect, connectorsCheck, connectorsDisconnect, connectorsSave, connectorsStates, connectorsTakeOver } from './bridge'
import { fail } from './notices'
import { createStore } from './store'
import { t } from './texts'

export const connections = createStore('connections', { list: [] as ConnectorState[], busy: [] as string[] }, false)

const listeners = new Set<() => void>()
/** Runs when a connection's state changed: the areas that read a service load again. */
export const onConnectionsChange = (listen: () => void) => void listeners.add(listen)

export const connection = (id: string) => connections.get().list.find((entry) => entry.id === id)
export const isConnected = (id: string) => connection(id)?.status === 'connected'

const said = (failure: Failure['error']) => t(failure.key, ...failure.args)

function put(state: ConnectorState) {
  connections.set((s) => ({ list: s.list.some((entry) => entry.id === state.id) ? s.list.map((entry) => (entry.id === state.id ? state : entry)) : [...s.list, state] }))
  listeners.forEach((listen) => listen())
}

export async function loadConnections() {
  const found = await connectorsStates()
  if (Array.isArray(found)) {
    connections.set({ list: found })
    listeners.forEach((listen) => listen())
  } else fail(said(found.error))
}

/** Runs one action on a connection: it shows as busy meanwhile, its new state replaces the old, a refusal is said. */
async function act(id: string, work: () => Promise<ConnectorState | Failure>) {
  connections.set((s) => ({ busy: [...s.busy, id] }))
  try {
    const result = await work()
    if ('error' in result) fail(said(result.error))
    else put(result)
  } finally {
    connections.set((s) => ({ busy: s.busy.filter((entry) => entry !== id) }))
  }
}

export const saveConnection = (id: string, values: Record<string, string>) => act(id, () => connectorsSave(id, values))
export const checkConnection = (id: string) => act(id, () => connectorsCheck(id))
export const disconnectConnection = (id: string) => act(id, () => connectorsDisconnect(id))
export const takeOverConnection = (id: string) => act(id, () => connectorsTakeOver(id))

/** Signs in in the browser (the connection waits for the Mac's browser to come back), then reads the state. */
export async function signInConnection(id: string) {
  await act(id, async () => {
    const answer = await connect<string>(id, 'signIn')
    if ('error' in answer) return answer
    return connectorsCheck(id)
  })
}

/** The text a state is shown as: connected, failed or not set up. */
export const statusText = (state: ConnectorState | undefined) =>
  t(state?.status === 'connected' ? 'settings.link.connected' : state?.status === 'failed' ? 'settings.link.failed' : 'settings.link.notConnected')
