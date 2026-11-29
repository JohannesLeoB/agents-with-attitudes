import { resolve } from 'node:path'
import { defineConfig } from 'electron-vite'
import react from '@vitejs/plugin-react'

/** The dev server injects an inline script (React refresh) and a websocket (hot reload): only there the page's script policy opens up for them. */
const devPolicy = {
  name: 'dev-content-security-policy',
  apply: 'serve' as const,
  transformIndexHtml: (html: string) => html.replace("script-src 'self'", "script-src 'self' 'unsafe-inline'").replace("default-src 'self' alfa:", "default-src 'self' alfa: ws:"),
}

const resources = resolve(__dirname, '../Resources')
const world = resolve(__dirname, '../acceptance/world')

export default defineConfig({
  main: { build: { rollupOptions: { input: resolve(__dirname, 'src/main/index.ts') } } },
  preload: { build: { rollupOptions: { input: resolve(__dirname, 'src/preload/index.ts'), output: { format: 'cjs', entryFileNames: '[name].cjs' } } } },
  renderer: {
    root: resolve(__dirname, 'src/renderer'),
    base: './',
    resolve: { alias: { '@resources': resources, '@world': world } },
    server: { fs: { allow: [resolve(__dirname, '..')] } },
    build: { rollupOptions: { input: resolve(__dirname, 'src/renderer/index.html') } },
    plugins: [react(), devPolicy],
  },
})
