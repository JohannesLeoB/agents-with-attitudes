// An HTML mail as the sender wrote it, in a frame of its own: no scripts run (the sandbox grants none), links go to the Mac's browser or
// mail program through the main process, `cid:` images show from what the Swift app stored, and remote images load only when the user allows them.
import { useEffect, useMemo, useRef, useState } from "react";
import { fileURL } from "../../core/bridge";
import type { Message } from "./model";

const contentId = (cid: string) => {
  let id = cid.trim();
  try {
    id = decodeURIComponent(id);
  } catch {
    /* kept as written */
  }
  return id.replace(/^<|>$/g, "").toLowerCase();
};

/** What a `cid:` reference shows: the inline image of that content id, else a stored attachment file of that id or name. */
function resolver(message: Message) {
  const images = new Map(Object.entries(message.images).map(([cid, url]) => [contentId(cid), url]));
  return (cid: string) => {
    const id = contentId(cid);
    const image = images.get(id);
    if (image) return image;
    const file = message.attachments.find((a) => a.path && (a.id.toLowerCase() === id || a.name.toLowerCase() === id));
    return file?.path ? fileURL(file.path) : undefined;
  };
}

type Look = { color: string; background: string; family: string; size: string };

/** The document the frame shows: the mail's own HTML with the app's reading colours and type underneath, links opening outside, a policy that
 *  lets nothing but images in (remote ones only with `remote`), and `cid:` references resolved. */
export function framedHtml(message: Message, remote: boolean, look: Look) {
  const doc = new DOMParser().parseFromString(message.html ?? "", "text/html");
  doc.querySelectorAll("script, base, object, embed, iframe, link, form, meta[http-equiv]").forEach((element) => element.remove());
  doc.querySelectorAll("a[href], area[href]").forEach((link) => {
    link.setAttribute("target", "_blank");
    link.setAttribute("rel", "noopener noreferrer");
  });
  const meta = doc.createElement("meta");
  meta.setAttribute("http-equiv", "Content-Security-Policy");
  meta.setAttribute("content", `default-src 'none'; img-src data: blob: alfa:${remote ? " https: http:" : ""}; style-src 'unsafe-inline'; font-src data:`);
  const style = doc.createElement("style");
  style.textContent = `body { margin: 0; overflow-wrap: anywhere; color: ${look.color}; background: ${look.background}; font-family: ${look.family}; font-size: ${look.size}; } img { max-width: 100%; height: auto; }`;
  doc.head.prepend(meta, style);
  const resolve = resolver(message);
  return ("<!doctype html>" + doc.documentElement.outerHTML).replace(/cid:([^"'()\s<>]+)/gi, (whole, cid: string) => resolve(cid) ?? whole);
}

/** The reading colours and type, read from the page, whose body takes them from the tokens. */
const lookOf = (): Look => {
  const body = getComputedStyle(document.body);
  return { color: body.color, background: body.backgroundColor, family: body.fontFamily, size: body.fontSize };
};

function useDark() {
  const [dark, setDark] = useState(() => matchMedia("(prefers-color-scheme: dark)").matches);
  useEffect(() => {
    const query = matchMedia("(prefers-color-scheme: dark)");
    const change = () => setDark(query.matches);
    query.addEventListener("change", change);
    return () => query.removeEventListener("change", change);
  }, []);
  return dark;
}

export function MailFrame({ message, remote }: { message: Message; remote: boolean }) {
  const frame = useRef<HTMLIFrameElement>(null);
  const watch = useRef<ResizeObserver>(undefined);
  const [height, setHeight] = useState<number>();
  const dark = useDark();
  const source = useMemo(
    () => framedHtml(message, remote, lookOf()),
    // The colours change with light and dark; the frame is built again then.
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [message.html, message.images, message.attachments, remote, dark],
  );
  useEffect(() => () => watch.current?.disconnect(), []);
  const fit = () => {
    const root = frame.current?.contentDocument?.documentElement;
    if (!root) return;
    watch.current?.disconnect();
    const measure = () => setHeight(Math.ceil(root.getBoundingClientRect().height));
    watch.current = new ResizeObserver(measure);
    watch.current.observe(root);
    measure();
  };
  return (
    <iframe
      ref={frame}
      className="mail-frame"
      title={message.subject}
      sandbox="allow-same-origin allow-popups allow-popups-to-escape-sandbox"
      srcDoc={source}
      style={height === undefined ? undefined : { height }}
      onLoad={fit}
    />
  );
}
