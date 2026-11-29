// The folders `alfa://data/file` may serve from: the app's own support folder, the Stash, alfa_earth, the projects root and the mail attachment folder.
import { execFileSync } from 'node:child_process'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import { bookmarkPath } from './bookmark'
import * as projects from './projects'
import * as settings from './settings'

const domain = 'com.johannesleoberger.alfaos'
const earthKey = 'alfa.earth.path'
const mailFolderKey = 'settings.mailStore.folder'
/** AppIdentity.mailAttachmentFolder */
const mailAttachmentFolder = 'mail-attachments'

export const support = path.join(os.homedir(), 'Library/Application Support/alfa_os')

/** EarthFolderStore.folder: the UserDefaults path `alfa.earth.path`, else ~/alfa_earth. */
function earth(): string {
  try {
    const value = execFileSync('defaults', ['read', domain, earthKey], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).trim()
    if (value) return value
  } catch { /* no such default */ }
  return path.join(os.homedir(), 'alfa_earth')
}

/** AttachmentFileStore.root(for:): `mail-attachments` inside the stored bookmark's folder, or in the support folder when no bookmark is set. A bookmark that cannot be read gives none. */
function mailAttachments(): string | undefined {
  const stored = settings.read([mailFolderKey])[mailFolderKey]
  if (stored === undefined || stored === null) return path.join(support, mailAttachmentFolder)
  const resolved = typeof stored === 'string' ? bookmarkPath(Buffer.from(stored, 'base64')) : undefined
  return resolved && path.join(resolved, mailAttachmentFolder)
}

const real = (file: string) => { try { return fs.realpathSync(file) } catch { return undefined } }

let resolvedRoots: string[] | undefined

/** The roots, resolved and realpathed once on the first request and kept: only one app runs at a time and these folders change only through Swift. */
function roots(): string[] {
  resolvedRoots ??= [support, path.join(os.homedir(), 'Library/Application Support/DIYStash'), earth(), projects.root().path, mailAttachments()]
    .flatMap((root) => { const resolved = root ? real(root) : undefined; return resolved ? [resolved] : [] })
  return resolvedRoots
}

/** Whether the file, with symlinks resolved, lies inside one of the allowed roots. A file that does not exist is outside. */
export function allowed(file: string, inside: (root: string, file: string) => boolean): boolean {
  const target = real(file)
  return !!target && roots().some((root) => inside(root, target))
}
