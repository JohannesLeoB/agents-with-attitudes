// The Electron main process: one window, the alfa:// scheme for the UI and the user's data, and the few
// things only the main process may do (PDF, save dialog, snapshot for checks without a visible window).
import { app, BrowserWindow, clipboard, dialog, ipcMain, Menu, nativeImage, protocol, screen, session, shell, type IpcMainEvent, type IpcMainInvokeEvent, type MenuItemConstructorOptions } from 'electron'
import fs from 'node:fs'
import path from 'node:path'
import * as mail from './mail'
import * as projects from './projects'
import * as settings from './settings'
import { message } from './settings'
import { support, within } from './sqlite'
import * as knowledge from './knowledge'
import * as stash from './stash'

const renderer = path.join(__dirname, '../renderer')
const works = path.join(support, 'Draws/Arbeiten')
const snapshot = process.env.ALFA_SNAPSHOT

app.setName('alfa_os')
app.setPath('userData', path.join(support, 'Electron'))
protocol.registerSchemesAsPrivileged([
  { scheme: 'alfa', privileges: { standard: true, secure: true, supportFetchAPI: true, corsEnabled: true, stream: true } },
])

const types: Record<string, string> = {
  '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json', '.svg': 'image/svg+xml',
  '.ttf': 'font/ttf', '.woff2': 'font/woff2', '.jpeg': 'image/jpeg', '.jpg': 'image/jpeg', '.png': 'image/png', '.heic': 'image/heic',
  '.pdf': 'application/pdf',
}

function send(file: string) {
  const type = types[path.extname(file).toLowerCase()] ?? 'application/octet-stream'
  return new Response(fs.readFileSync(file), { headers: { 'content-type': type } })
}

/** The page the app's own window shows: alfa://app, or the dev server when ELECTRON_RENDERER_URL is set. */
const appPage = () => new URL(process.env.ELECTRON_RENDERER_URL ?? 'alfa://app/')

/** Whether a message comes from the app's own page: only that page may ask the main process for anything. */
function fromApp(event: IpcMainEvent | IpcMainInvokeEvent) {
  try {
    const sender = new URL(event.senderFrame?.url ?? '')
    const page = appPage()
    return sender.protocol === page.protocol && sender.host === page.host
  } catch {
    return false
  }
}

/** ipcMain.handle for the app's page only. */
function handle(channel: string, work: (event: IpcMainInvokeEvent, ...args: any[]) => unknown) {
  ipcMain.handle(channel, (event, ...args) => {
    if (!fromApp(event)) throw new Error('not the app page')
    return work(event, ...args)
  })
}

/** Whether a URL is the app's own page. */
function isAppPage(url: string) {
  try {
    const page = appPage()
    const target = new URL(url)
    return target.protocol === page.protocol && target.host === page.host
  } catch {
    return false
  }
}

/** Hands a link to the Mac: the browser, the mail program, the phone app. */
function handOver(url: string) {
  let target: URL
  try { target = new URL(url) } catch { return }
  // A link is a web address, a mail address or a phone number; files open through openFile, never through a link.
  if (['http:', 'https:', 'mailto:', 'tel:'].includes(target.protocol)) void shell.openExternal(url)
}

/** A file name as it is written to disk: a "/" becomes ":", which Finder shows as "/". */
const diskName = (name: string) => name.replaceAll('/', ':').replaceAll('\0', '')

/** A small copy of a picture for a list: made once per file and size, kept while the app runs. The picture itself when it cannot be read as one. */
const thumbnails = new Map<string, Buffer>()
function thumbnail(file: string, width: number): Response {
  const stat = fs.statSync(file)
  const key = `${file}|${stat.mtimeMs}|${width}`
  let small = thumbnails.get(key)
  if (!small) {
    const image = nativeImage.createFromPath(file)
    if (image.isEmpty()) return send(file)
    small = image.getSize().width > width ? image.resize({ width, quality: 'good' }).toPNG() : fs.readFileSync(file)
    thumbnails.set(key, small)
  }
  return new Response(small, { headers: { 'content-type': imageType(small) } })
}
const imageType = (bytes: Buffer) => (bytes[0] === 0x89 ? 'image/png' : bytes[0] === 0xff ? 'image/jpeg' : 'application/octet-stream')

function answer(request: Request): Response {
  const url = new URL(request.url)
  if (url.host === 'app') {
    const file = path.join(renderer, url.pathname === '/' ? 'index.html' : decodeURIComponent(url.pathname))
    return within(renderer, file) ? send(file) : new Response('', { status: 403 })
  }
  switch (url.pathname) {
    case '/works': {
      if (!fs.existsSync(works)) return Response.json([])
      const list = fs.readdirSync(works).filter((name) => name.endsWith('.json'))
        .map((name) => ({ name: name.slice(0, -5), modified: fs.statSync(path.join(works, name)).mtimeMs }))
        .sort((a, b) => b.modified - a.modified)
      return Response.json(list)
    }
    case '/work': {
      const file = path.join(works, (url.searchParams.get('name') ?? '') + '.json')
      return within(works, file) ? send(file) : new Response('', { status: 403 })
    }
    case '/settings':
      return Response.json(settings.read((url.searchParams.get('keys') ?? '').split(',').filter(Boolean)))
    case '/settings/services':
      return Response.json(settings.services())
    case '/settings/permissions':
      return Response.json(settings.permissions())
    case '/stash/datasets':
      return Response.json(stash.listDatasets())
    case '/stash/items':
      return Response.json(stash.items(url.searchParams.get('dataset') ?? ''))
    case '/stash/packs':
      return Response.json(stash.packs())
    case '/knowledge':
      return Response.json(knowledge.read())
    case '/projects':
      return Response.json(projects.list(JSON.parse(url.searchParams.get('rules') ?? '{}')))
    case '/projects/root':
      return Response.json(projects.root())
    case '/projects/files':
      return Response.json(projects.files(JSON.parse(url.searchParams.get('rules') ?? '{}'), JSON.parse(url.searchParams.get('ref') ?? '{}')))
    case '/mail/accounts':
      return Response.json(mail.accounts())
    case '/mail/folders':
      return Response.json(mail.folders(url.searchParams.get('inlet') ?? ''))
    case '/mail/messages':
      return Response.json(mail.messages(url.searchParams.get('inlet') ?? '', url.searchParams.get('folder') ?? '', Number(url.searchParams.get('offset')), Number(url.searchParams.get('limit'))))
    case '/mail/body':
      return Response.json(mail.body(url.searchParams.get('inlet') ?? '', url.searchParams.get('id') ?? ''))
    case '/file':
    {
      // A relative path is one a Draws work stored: it resolves against the folder of the work files.
      const wanted = url.searchParams.get('path') ?? ''
      const file = path.resolve(works, wanted)
      if (!fs.existsSync(file) || !fs.statSync(file).isFile()) return new Response('', { status: 404 })
      const width = Number(url.searchParams.get('thumb'))
      return width > 0 ? thumbnail(file, width) : send(file)
    }
  }
  return new Response('', { status: 404 })
}

const pdfOptions = { preferCSSPageSize: true, printBackground: true, margins: { top: 0, bottom: 0, left: 0, right: 0 } }

/** Snapshot steps from ALFA_STEPS: clicks by selector through real mouse events, key presses and waits. Saves go next to the snapshot. */
async function steps(window: BrowserWindow) {
  const list = JSON.parse(process.env.ALFA_STEPS ?? '[]') as { click?: string; key?: string; text?: string; js?: string; wait?: number }[]
  const pause = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms))
  for (const step of list) {
    if (step.click) {
      const at = await window.webContents.executeJavaScript(
        `(() => { const r = document.querySelector(${JSON.stringify(step.click)})?.getBoundingClientRect(); return r ? [r.x + r.width / 2, r.y + r.height / 2] : null })()`)
      if (!at) throw new Error('no element ' + step.click)
      const [x, y] = at.map(Math.round)
      window.webContents.sendInputEvent({ type: 'mouseMove', x, y })
      window.webContents.sendInputEvent({ type: 'mouseDown', x, y, button: 'left', clickCount: 1 })
      window.webContents.sendInputEvent({ type: 'mouseUp', x, y, button: 'left', clickCount: 1 })
    }
    if (step.text) await window.webContents.insertText(step.text)
    if (step.js) console.log('step', JSON.stringify(await window.webContents.executeJavaScript(step.js)))
    if (step.key) {
      window.webContents.sendInputEvent({ type: 'keyDown', keyCode: step.key })
      window.webContents.sendInputEvent({ type: 'keyUp', keyCode: step.key })
    }
    await pause(step.wait ?? 300)
  }
}

function open() {
  const area = screen.getPrimaryDisplay().workAreaSize
  const window = new BrowserWindow({
    show: !snapshot,
    width: snapshot ? 1512 : area.width,
    height: snapshot ? 944 : area.height,
    minWidth: 896,
    minHeight: 600,
    title: '',
    backgroundColor: '#ffffff',
    webPreferences: { preload: path.join(__dirname, '../preload/index.cjs'), contextIsolation: true, sandbox: true },
  })
  window.on('page-title-updated', (event) => event.preventDefault())
  // The window stays on the app's page; every other target goes to the Mac, which opens it in its program.
  window.webContents.on('will-navigate', (event, url) => {
    if (isAppPage(url)) return
    event.preventDefault()
    handOver(url)
  })
  window.webContents.setWindowOpenHandler(({ url }) => {
    handOver(url)
    return { action: 'deny' }
  })
  window.webContents.on('context-menu', (_event, params) => {
    const entries: MenuItemConstructorOptions[] = []
    if (params.isEditable && params.misspelledWord) {
      for (const word of params.dictionarySuggestions)
        entries.push({ label: word, click: () => window.webContents.replaceMisspelling(word) })
      entries.push({ label: message('shell.menu.addWord'), click: () => window.webContents.session.addWordToSpellCheckerDictionary(params.misspelledWord) })
      entries.push({ type: 'separator' })
    }
    if (params.linkURL) {
      entries.push({ label: message('shell.menu.openLink'), click: () => handOver(params.linkURL) })
      entries.push({ label: message('shell.menu.copyLink'), click: () => clipboard.writeText(params.linkURL) })
      entries.push({ type: 'separator' })
    }
    const edit = params.editFlags
    if (params.isEditable) entries.push({ label: message('shell.menu.cut'), role: 'cut', enabled: edit.canCut })
    if (params.isEditable || params.selectionText) entries.push({ label: message('shell.menu.copy'), role: 'copy', enabled: edit.canCopy })
    if (params.isEditable) entries.push({ label: message('shell.menu.paste'), role: 'paste', enabled: edit.canPaste })
    if (params.isEditable || params.selectionText) entries.push({ label: message('shell.menu.selectAll'), role: 'selectAll', enabled: edit.canSelectAll })
    while (entries.at(-1)?.type === 'separator') entries.pop()
    if (entries.length) Menu.buildFromTemplate(entries).popup({ window })
  })
  const query = process.env.ALFA_AREA ? '#' + process.env.ALFA_AREA : ''
  if (process.env.ELECTRON_RENDERER_URL) window.loadURL(process.env.ELECTRON_RENDERER_URL + query)
  else window.loadURL('alfa://app/index.html' + query)
  if (snapshot) {
    let taken = false
    ipcMain.on('ready', async (event) => {
      if (taken || !fromApp(event)) return
      taken = true
      await new Promise((resolve) => setTimeout(resolve, 600))
      await steps(window)
      const image = await window.webContents.capturePage()
      fs.mkdirSync(path.dirname(snapshot), { recursive: true })
      fs.writeFileSync(snapshot + '.png', image.toPNG())
      fs.writeFileSync(snapshot + '.pdf', await window.webContents.printToPDF(pdfOptions))
      app.quit()
    })
  }
}

app.whenReady().then(() => {
  // The app's own page is given every permission it asks for (the clipboard, for one); any other origin none.
  session.defaultSession.setPermissionRequestHandler((_contents, _permission, callback, details) => callback(isAppPage(details.requestingUrl)))
  session.defaultSession.setPermissionCheckHandler((_contents, _permission, origin, details) =>
    isAppPage(details.requestingUrl ?? origin))
  protocol.handle('alfa', async (request) => {
    try {
      return answer(request)
    } catch (error) {
      return new Response(String(error), { status: 500 })
    }
  })
  handle('saveWork', (_event, name: string, text: string) => {
    const folder = snapshot ? path.dirname(snapshot) : works
    const file = path.join(folder, name + '.json')
    if (!within(folder, file)) throw new Error('outside works')
    const temporary = file + '.saving'
    fs.writeFileSync(temporary, text)
    fs.renameSync(temporary, file)
    return true
  })
  handle('stashSetValue', (_event, dataset: string, position: number, key: string, value: string | number | null, label?: string) =>
    stash.setValue(dataset, position, key, value, label))
  handle('stashSetQuantity', (_event, dataset: string, position: number, target: number, who: string, text: string, reason: string) =>
    stash.setQuantity(dataset, position, target, who, text, reason))
  handle('stashAddItem', (_event, dataset: string, name: string, preset: { group?: string; subgroup?: string; place?: string }) =>
    stash.addItem(dataset, name, preset))
  handle('stashDeleteItem', (_event, dataset: string, position: number) => stash.deleteItem(dataset, position))
  handle('stashRestoreItem', (_event, dataset: string, asideFile: string) => stash.restoreItem(dataset, asideFile))
  handle('stashAddDataset', (_event, id: string, pack: string, name: string) => stash.addDataset(id, pack, name))
  handle('stashChangeColumns', (_event, dataset: string, fields: { id: string; name: string; type?: string }[]) => stash.changeColumns(dataset, fields))
  handle('stashRemoveDataset', (_event, dataset: string) => stash.removeDataset(dataset))
  handle('stashRestoreDataset', (_event, aside: string) => stash.restoreDataset(aside))
  handle('stashSetImage', (_event, dataset: string, position: number, picture: { name: string; bytes: Uint8Array } | undefined) =>
    stash.setImage(dataset, position, picture))
  handle('stashImport', (_event, dataset: string, fields: { id: string; name: string; type?: string }[], rows: { id: string; values: Record<string, string | number>; origin: string }[]) =>
    stash.importRows(dataset, fields, rows))
  handle('stashUndoStock', (_event, dataset: string, position: number, who: string, undo: string, undoOf: string) =>
    stash.undoStock(dataset, position, who, undo, undoOf))
  handle('stashRenameDataset', (_event, dataset: string, name: string) => stash.renameDataset(dataset, name))
  handle('stashSetImageFile', (_event, dataset: string, position: number, file: string) => stash.setImageFile(dataset, position, file))
  handle('stashSetPack', (_event, dataset: string, pack: string) => stash.setPack(dataset, pack))
  handle('settingsWrite', (_event, key: string, value: unknown) => settings.write(key, value))
  handle('settingsSetPermission', (_event, name: string, on: boolean) => settings.setPermission(name, on))
  handle('projectsWrite', (_event, rules: projects.Rules, ref: projects.Ref, old: unknown, next: unknown) =>
    projects.write(rules, ref, old as never, next as never))
  handle('projectsCreate', (_event, rules: projects.Rules, draft: projects.Draft) => projects.create(rules, draft))
  handle('projectsRename', (_event, rules: projects.Rules, ref: projects.Ref, change: { name?: string; number?: string }) => projects.rename(rules, ref, change))
  // The folder dialog: the chosen folder becomes the projects folder (the setting); nothing happens when the dialog is cancelled.
  handle('projectsChooseFolder', async (event) => {
    const window = BrowserWindow.fromWebContents(event.sender)
    const answer = await dialog.showOpenDialog(window!, { defaultPath: projects.root().path, properties: ['openDirectory', 'createDirectory'] })
    if (answer.canceled || !answer.filePaths[0]) return {}
    const stored = projects.choose(answer.filePaths[0])
    return stored.error ? stored : { path: answer.filePaths[0] }
  })
  // Saves straight into Downloads (a number is added when the name is taken), or, with `ask`, where the user chooses.
  handle('saveDownload', async (event, name: string, bytes: Uint8Array, ask: boolean) => {
    const folder = app.getPath('downloads')
    const wanted = diskName(name)
    if (ask) {
      const window = BrowserWindow.fromWebContents(event.sender)
      const target = await dialog.showSaveDialog(window!, { defaultPath: path.join(folder, wanted) })
      if (target.canceled || !target.filePath) return ''
      fs.writeFileSync(target.filePath, bytes)
      return target.filePath
    }
    const ending = path.extname(wanted)
    const stem = wanted.slice(0, wanted.length - ending.length)
    let target = path.join(folder, wanted)
    for (let number = 2; fs.existsSync(target); number++) target = path.join(folder, `${stem} ${number}${ending}`)
    fs.writeFileSync(target, bytes)
    return target
  })
  handle('openFile', async (_event, file: string) => {
    const problem = await shell.openPath(file)
    if (problem) throw new Error(problem)
    return true
  })
  handle('revealFile', (_event, file: string) => { shell.showItemInFolder(file); return true })
  handle('previewFile', (event, file: string) => {
    BrowserWindow.fromWebContents(event.sender)?.previewFile(file, path.basename(file))
    return true
  })
  handle('pdf', async (event, name: string) => {
    const window = BrowserWindow.fromWebContents(event.sender)
    const target = await dialog.showSaveDialog(window!, { defaultPath: path.join(app.getPath('downloads'), name + '.pdf') })
    if (target.canceled || !target.filePath) return ''
    fs.writeFileSync(target.filePath, await event.sender.printToPDF(pdfOptions))
    return target.filePath
  })
  open()
})

app.on('window-all-closed', () => app.quit())
