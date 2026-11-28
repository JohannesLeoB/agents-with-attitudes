// Walks through the running app in headless Chrome: node tools/walk.mjs <outdir>  (starts its own dev server)
import { spawn } from "node:child_process";
import { mkdirSync, mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";

const out = process.argv[2] ?? mkdtempSync(`${tmpdir()}/walk-`);
mkdirSync(out, { recursive: true });
const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
const URL_ = "http://localhost:1422/";
const server = spawn("npx", ["vite", "--port", "1422", "--strictPort"], { stdio: "ignore" });
const chrome = spawn(
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
  [
    "--headless=new",
    "--disable-gpu",
    "--remote-debugging-port=9334",
    `--user-data-dir=${mkdtempSync(`${tmpdir()}/walk-profile-`)}`,
    "about:blank",
  ],
  { stdio: "ignore" },
);
const stop = (code) => {
  chrome.kill();
  server.kill();
  process.exit(code);
};
await sleep(3500);

const page = (await (await fetch("http://127.0.0.1:9334/json")).json()).find((t) => t.type === "page");
const ws = new WebSocket(page.webSocketDebuggerUrl);
await new Promise((resolve) => (ws.onopen = resolve));
let id = 0;
const pending = new Map();
const errors = [];
ws.onmessage = (event) => {
  const message = JSON.parse(event.data);
  if (message.id) pending.get(message.id)?.(message);
  else if (message.method === "Runtime.exceptionThrown")
    errors.push(message.params.exceptionDetails.exception?.description);
  else if (message.method === "Runtime.consoleAPICalled" && message.params.type === "error")
    errors.push(String(message.params.args[0]?.value ?? message.params.args[0]?.description).slice(0, 300));
};
const send = (method, params = {}) =>
  new Promise((resolve) => {
    pending.set(++id, resolve);
    ws.send(JSON.stringify({ id, method, params }));
  });
const run = async (js) =>
  (await send("Runtime.evaluate", { expression: js, returnByValue: true, awaitPromise: true })).result?.result?.value;
await send("Runtime.enable");
await send("Emulation.setDeviceMetricsOverride", { width: 1512, height: 982, deviceScaleFactor: 1.5, mobile: false });
await send("Page.navigate", { url: URL_ });
await sleep(2000);

const q = (value) => JSON.stringify(value);
/** Clicks the first element matching the selector, optionally the one containing the text. */
const click = async (selector, text = "") => {
  const ok =
    await run(`(() => { const e = [...document.querySelectorAll(${q(selector)})].find(e => e.textContent.includes(${q(text)}));
    if (!e) return false; e.click(); return true })()`);
  if (!ok) errors.push(`missing ${selector} ${text}`);
  await sleep(300);
};
const type = async (selector, value) => {
  await run(`(() => { const e = document.querySelector(${q(selector)}); e?.focus(); e?.select?.() })()`);
  await send("Input.insertText", { text: value });
  await sleep(200);
};
const key = async (name, code = name, modifiers = 0, windowsVirtualKeyCode = 0) => {
  await send("Input.dispatchKeyEvent", { type: "keyDown", key: name, code, modifiers, windowsVirtualKeyCode });
  await send("Input.dispatchKeyEvent", { type: "keyUp", key: name, code, modifiers, windowsVirtualKeyCode });
  await sleep(300);
};
const enter = () => key("Enter", "Enter", 0, 13);
const all = (selector) =>
  run(`[...document.querySelectorAll(${q(selector)})].map(e => e.textContent.trim()).join(" | ")`);
const area = async (name) => {
  await click(".blob");
  await click(".menu button", name);
};
const snap = async (name) =>
  writeFileSync(`${out}/${name}.png`, Buffer.from((await send("Page.captureScreenshot")).result.data, "base64"));
let failed = 0;
const check = async (what, actual, expected) => {
  const value = await actual;
  const ok = expected instanceof RegExp ? expected.test(String(value)) : value === expected;
  if (!ok) failed++;
  console.log(`${ok ? "ok  " : "FAIL"} ${what}: ${String(value).slice(0, 140)}`);
};
const rows = () => all(".rich-title");
const toast = () => all(".toast");

// Mail
await area("Mail");
await check("Eingang", rows(), "Thomas Huber | Holz und Co | Lena Probe");
await click(".lane-foot [title='In den Papierkorb']");
await check("gelöscht", rows(), "Holz und Co | Lena Probe");
await key("z", "KeyZ", 4, 90);
await check("⌘Z holt zurück", rows(), /Thomas Huber/);
await click(".compose-row");
await type(".stack-body [data-field=to]", "lena@example.org");
await type(".stack-body input.subject", "Probe");
await type(".stack-body .editor", "Hallo Lena");
await snap("mail-entwurf");
await click(".lane-foot [title^=Senden]");
await check("senden", toast(), /Widerrufen/);
await click(".toast button", "Widerrufen");
await check("Entwurf zurück", all(".stack-body .editor"), "Hallo Lena");
await click(".lane-foot [title='Entwurf verwerfen']");
await snap("mail");

// Projekte
await area("Projekte");
await check("Projekte", rows(), /Huber/);
await click(".lane-head [title=Ansicht]");
await click(".menu button", "Board");
await check("Board-Spalten", all(".board-column header b"), /Briefing.*Planung/);
await snap("projekte-board");
await click(".board-card", "Huber");
await check("Projektkarte", all(".stack-title b"), "Huber");
await type(".stack-body input[aria-label='Neue Aufgabe']", "Fronten bemustern");
await enter();
await check("Aufgabe angelegt", all(".stack-body .check-row"), /Fronten bemustern/);
await click(".lane-row", "Aufgaben");
await check("Aufgabenboard", all(".board-card"), /Fronten bemustern/);
await snap("projekte-aufgaben");
await click(".lane-row", "Termine");
await check("Termine", rows(), /Werkplanung frei/);
await click(".lane-row", "Alle");

// Draws
await area("Draws");
await check("Konfigurator", run(`document.querySelectorAll(".drawing").length`), 2);
await type(".short input", "600s 900xx");
await enter();
await check("Kurzschrift meldet Unbekanntes", toast(), /900xx/);
await check("Mängel", all(".issue"), /länger als die Wand/);
await snap("draws-kueche");
await key("z", "KeyZ", 4, 90);
await click(".lane-row", "Fensterzeile");
const box = await run(
  `(() => { const r = document.querySelector(".sketch").getBoundingClientRect(); return [r.x + r.width / 3, r.y + r.height / 2] })()`,
);
const mouse = (kind, x, y) =>
  send("Input.dispatchMouseEvent", { type: kind, x, y, button: "left", buttons: 1, clickCount: 1 });
await mouse("mousePressed", box[0], box[1]);
for (let i = 1; i <= 20; i++) await mouse("mouseMoved", box[0] + i * 12, box[1] + Math.sin(i / 3) * 60);
await mouse("mouseReleased", box[0] + 240, box[1]);
await sleep(300);
await check("Strich gezählt", all(".stack-body, .lane .layer"), /Neu1/);
await snap("draws-skizze");
await click(".lane-row", "Materialbild");

// Stash und Checkout
await area("Stash");
await check("Tabelle", run(`document.querySelectorAll("tbody tr").length`), 9);
await click("tbody tr .box");
await click(".lane-foot .text-button", "Checkout");
await snap("stash-checkout");
await click(".menu button", "Moodboard: Materialbild");
await check("an Moodboard", toast(), /Sammelmappe/);
await click(".lane-foot .text-button", "Checkout");
await click(".menu button", "Projekt: Huber");
await check("an Projekt", toast(), /Am Projekt/);
await click("tbody tr td:nth-child(2)");
await check("Artikelkarte", all(".stack-title b"), /Topfband/);
await click(".stack-body [title='Eins mehr']");
await check("Bestand erhöht", all(".stack-body .value-text"), /47 Stk/);
await snap("stash");
await area("Draws");
await check("Sammelmappe", rows(), /Topfband/);
await click(".rich-row", "Topfband");
await snap("draws-moodboard");

// Heute, Suche, Einstellungen, Neustart
await area("Heute");
await check("Heute-Karten", all(".today-head b"), /Mail.*Projekte.*Stash/);
await snap("heute");
await key("k", "KeyK", 4, 75);
await type(".search-sheet input", "Huber");
await check("Suche über alles", all(".search-sheet .section-head"), /Mail.*Projekte/);
await snap("suche");
await key("Escape", "Escape", 0, 27);
await area("Einstellungen");
await click(".lane-row", "Ich");
await click(".rich-row", "Profil");
await type(".stack-body .value-field", "Erika Neu");
await run("document.activeElement.blur()");
await sleep(500);
await send("Page.navigate", { url: URL_ });
await sleep(2000);
await check("nach Neustart", run(`document.querySelector(".stack-body .value-field")?.value`), "Erika Neu");
for (const group of ["Integrationen", "Mail", "Projekte", "Bereiche", "System"]) await click(".lane-row", group);
await snap("einstellungen");

console.log(errors.length ? `Fehler im Browser:\n${errors.join("\n")}` : "Keine Fehler im Browser");
console.log(`${failed} Prüfungen rot. Fotos: ${out}`);
stop(failed || errors.length ? 1 : 0);
