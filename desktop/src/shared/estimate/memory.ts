// The ledger's tables in memory: what a browser preview and a check keep while the page lives.
import type { Row, Tables } from './learning'

export function memoryTables(): Tables {
  const rows = new Map<string, Row[]>()
  return {
    all: (table) => [...(rows.get(table) ?? [])],
    find: (table, column, value) => (rows.get(table) ?? []).filter((row) => row[column] === value),
    count: (table) => (rows.get(table) ?? []).length,
    add: (table, row) => void rows.set(table, [...(rows.get(table) ?? []), { ...row }]),
    transact: (work) => work(),
  }
}
