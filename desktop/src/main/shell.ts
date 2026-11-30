// What the Mac gives the window besides its page: the menu bar, the badge on the Dock icon, system notifications while the window is in
// the background, and the window's place, size and full screen kept from one start to the next. The page tells what the menu offers
// (the areas) and what the badge and the notifications say; the menu answers by sending commands back to the page.
import { app, BrowserWindow, Menu, Notification, screen, type MenuItemConstructorOptions } from 'electron'
import fs from 'node:fs'
import path from 'node:path'
import { isLocked } from './lock'
import { message } from './settings'

/** What the page sends: the areas of the window in their order, whether the app is locked, how many unread mails. */
export type Report = { areas?: { id: string; title: string }[]; locked?: boolean; unread?: number }

let areas: { id: string; title: string }[] = []
let target: BrowserWindow | undefined

const command = (name: string, value?: string) => target?.webContents.send('shell:command', name, value)

/** The menu bar. Under the lock nothing in it acts, as in the Swift app; the shortcuts shown are the ones the page already handles. */
function build() {
  const mac = process.platform === 'darwin'
  const open = !isLocked()
  const item = (key: string, name: string, accelerator?: string, value?: string): MenuItemConstructorOptions => ({
    label: message(key),
    accelerator,
    enabled: open,
    click: () => command(name, value),
  })
  const template: MenuItemConstructorOptions[] = [
    ...(mac
      ? [{
          label: app.name,
          submenu: [
            { role: 'about' as const, label: message('shell.menu.about', app.name) },
            { type: 'separator' as const },
            item('shell.menu.settings', 'area', 'CmdOrCtrl+,', 'settings'),
            { type: 'separator' as const },
            { role: 'services' as const, label: message('shell.menu.services') },
            { type: 'separator' as const },
            { role: 'hide' as const, label: message('shell.menu.hide', app.name) },
            { role: 'hideOthers' as const, label: message('shell.menu.hideOthers') },
            { role: 'unhide' as const, label: message('shell.menu.showAll') },
            { type: 'separator' as const },
            { role: 'quit' as const, label: message('shell.menu.quit', app.name) },
          ],
        }]
      : []),
    {
      label: message('shell.menu.edit'),
      submenu: [
        item('shell.action.undo', 'undo', 'CmdOrCtrl+Z'),
        item('shell.menu.redo', 'redo', 'CmdOrCtrl+Shift+Z'),
        { type: 'separator' },
        { role: 'cut', label: message('shell.menu.cut'), enabled: open },
        { role: 'copy', label: message('shell.menu.copy'), enabled: open },
        { role: 'paste', label: message('shell.menu.paste'), enabled: open },
        { role: 'selectAll', label: message('shell.menu.selectAll'), enabled: open },
      ],
    },
    {
      label: message('shell.menu.view'),
      submenu: [
        item('shell.menu.find', 'search', 'CmdOrCtrl+K'),
        item('shell.menu.assistant', 'assistant', 'CmdOrCtrl+J'),
        item('shell.lock.now', 'lock', 'CmdOrCtrl+Shift+L'),
        { type: 'separator' },
        { role: 'togglefullscreen', label: message('shell.menu.fullScreen') },
      ],
    },
    {
      label: message('shell.menu.goTo'),
      submenu: areas.map((area, index): MenuItemConstructorOptions => ({
        label: area.title,
        accelerator: index < 9 ? `CmdOrCtrl+${index + 1}` : undefined,
        enabled: open,
        click: () => command('area', area.id),
      })),
    },
    {
      label: message('shell.menu.window'),
      submenu: [
        { role: 'minimize', label: message('shell.menu.minimize') },
        { role: 'zoom', label: message('shell.menu.zoom') },
        { type: 'separator' },
        ...(mac ? [{ role: 'front' as const, label: message('shell.menu.bringAllToFront') }] : []),
        { role: 'close', label: message('shell.menu.close') },
      ],
    },
  ]
  Menu.setApplicationMenu(Menu.buildFromTemplate(template))
}

/** The menu is built again (the lock changed).  */
export const rebuild = () => build()

/** The page's report: the menu follows the areas and the lock, the Dock icon carries the unread mails. */
export function report(next: Report) {
  const menu = next.areas && JSON.stringify(next.areas) !== JSON.stringify(areas)
  if (next.areas) areas = next.areas
  if (menu) build()
  if (next.unread !== undefined) {
    const label = next.unread > 0 ? String(next.unread) : ''
    if (process.platform === 'darwin') app.dock?.setBadge(label)
    else app.setBadgeCount(next.unread)
  }
}

/** A system notification, only while the window is in the background; under the lock it names nothing. A click brings the window forward. */
export function notify(title: string, body: string) {
  if (!target || target.isDestroyed() || target.isFocused() || !Notification.isSupported()) return false
  const shown = new Notification({ title, body: isLocked() ? '' : body })
  shown.on('click', () => {
    if (target?.isMinimized()) target.restore()
    target?.show()
    target?.focus()
  })
  shown.show()
  return true
}

type Saved = { x?: number; y?: number; width: number; height: number; maximized?: boolean; fullScreen?: boolean }

const stateFile = () => path.join(app.getPath('userData'), 'window.json')

/** Where the window stood when the app last closed, if that place is still on a screen. */
export function restored(): Saved | undefined {
  try {
    const saved = JSON.parse(fs.readFileSync(stateFile(), 'utf8')) as Saved
    if (!(saved.width > 0 && saved.height > 0)) return undefined
    const visible = saved.x === undefined || saved.y === undefined || screen.getAllDisplays().some((display) => {
      const area = display.workArea
      return saved.x! < area.x + area.width && saved.x! + saved.width > area.x && saved.y! < area.y + area.height && saved.y! + saved.height > area.y
    })
    return visible ? saved : { width: saved.width, height: saved.height, maximized: saved.maximized, fullScreen: saved.fullScreen }
  } catch {
    return undefined
  }
}

/** Keeps the window's place from now on, and wires the menu, the badge and the notifications to this window. */
export function attach(window: BrowserWindow, remembered: boolean) {
  target = window
  build()
  if (!remembered) return
  let timer: NodeJS.Timeout | undefined
  const keep = () => {
    clearTimeout(timer)
    timer = undefined
    if (window.isDestroyed()) return
    const full = window.isFullScreen()
    const maximized = window.isMaximized()
    // While maximized or in full screen the normal bounds are the ones to come back to.
    const bounds = full || maximized ? window.getNormalBounds() : window.getBounds()
    try {
      fs.mkdirSync(path.dirname(stateFile()), { recursive: true })
      fs.writeFileSync(stateFile(), JSON.stringify({ ...bounds, maximized, fullScreen: full } satisfies Saved))
    } catch {
      // The place is a convenience; a disk that refuses it costs only the next start's place.
    }
  }
  const later = () => {
    clearTimeout(timer)
    timer = setTimeout(keep, 300)
  }
  for (const event of ['resize', 'move', 'maximize', 'unmaximize', 'enter-full-screen', 'leave-full-screen'] as const) window.on(event as 'resize', later)
  window.on('close', keep)
}
