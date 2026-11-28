const { app, BrowserWindow, ipcMain, protocol } = require('electron')
const fs = require('node:fs')
const os = require('node:os')
const path = require('node:path')

const dist = path.resolve(__dirname, '../web/dist')
const works = path.join(os.homedir(), 'Library/Application Support/alfa_os/Draws/Arbeiten')
const out = path.resolve(__dirname, '../out')

app.setName('alfa draws Electron')
app.setPath('userData', path.join(app.getPath('appData'), 'alfa_draws_electron'))
protocol.registerSchemesAsPrivileged([{ scheme: 'alfa', privileges: { standard: true, secure: true, supportFetchAPI: true, corsEnabled: true } }])

const types = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json',
  '.jpeg': 'image/jpeg', '.jpg': 'image/jpeg', '.png': 'image/png', '.heic': 'image/heic' }
const send = (file) => new Response(fs.readFileSync(file), { headers: { 'content-type': types[path.extname(file).toLowerCase()] ?? 'application/octet-stream' } })

function answer(request) {
  const url = new URL(request.url)
  if (url.host === 'app') {
    const file = path.join(dist, url.pathname === '/' ? 'index.html' : decodeURIComponent(url.pathname))
    if (!file.startsWith(dist)) return new Response('', { status: 403 })
    return send(file)
  }
  if (url.pathname === '/works') {
    const list = fs.readdirSync(works).filter((f) => f.endsWith('.json'))
      .map((f) => ({ name: f.slice(0, -5), modified: fs.statSync(path.join(works, f)).mtimeMs }))
      .sort((a, b) => b.modified - a.modified)
    return Response.json(list)
  }
  if (url.pathname === '/work') {
    const file = path.join(works, url.searchParams.get('name') + '.json')
    if (!file.startsWith(works)) return new Response('', { status: 403 })
    return send(file)
  }
  if (url.pathname === '/file') return send(url.searchParams.get('path'))
  return new Response('', { status: 404 })
}

app.whenReady().then(() => {
  protocol.handle('alfa', async (request) => {
    try { return answer(request) } catch (error) { return new Response(String(error), { status: 500 }) }
  })
  ipcMain.handle('pdf', async (event, name) => {
    const data = await event.sender.printToPDF({ preferCSSPageSize: true, printBackground: true, margins: { marginType: 'none' } })
    fs.mkdirSync(out, { recursive: true })
    const file = path.join(out, `${name} (Electron).pdf`)
    fs.writeFileSync(file, data)
    return file
  })
  const measure = process.env.ALFA_MEASURE
  const started = Number(process.env.ALFA_T0 || Date.now())
  const window = new BrowserWindow({
    show: !measure, width: 1280, height: 820, titleBarStyle: 'hiddenInset', trafficLightPosition: { x: 14, y: 14 },
    webPreferences: { preload: path.join(__dirname, 'preload.cjs'), contextIsolation: true, sandbox: true },
  })
  if (measure) {
    window.webContents.on('page-title-updated', async (_, title) => {
      if (title !== 'drawn') return
      const drawn = Date.now() - started
      await new Promise((r) => setTimeout(r, 1500))
      const image = await window.webContents.capturePage()
      fs.mkdirSync(out, { recursive: true })
      fs.writeFileSync(path.join(out, 'electron.png'), image.toPNG())
      const pdf = await window.webContents.printToPDF({ preferCSSPageSize: true, printBackground: true, margins: { marginType: 'none' } })
      fs.writeFileSync(path.join(out, 'Plan (Electron).pdf'), pdf)
      fs.writeFileSync(path.join(out, 'electron.json'), JSON.stringify({ drawnMs: drawn, pid: process.pid }))
    })
  }
  window.loadURL('alfa://app/index.html' + (process.env.ALFA_VIEW ? '#' + process.env.ALFA_VIEW : ''))
})
app.on('window-all-closed', () => app.quit())
