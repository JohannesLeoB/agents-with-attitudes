// An HTML mail as the sender wrote it, in a frame of its own: no scripts run (the sandbox grants none), links go to the Mac's browser or
// mail program through the main process, `cid:` images show from what the Swift app stored, and remote images load only when the user allows them.
import { useEffect, useMemo, useRef, useState } from "react";
import { HtmlFrame } from "../../chrome";
import { fileURL } from "../../core/bridge";
import { type Message, withoutHandlers } from "./model";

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

/** The attributes that hold an address; a `javascript:` address in one of them is removed. */
const ADDRESSES = ["href", "src", "xlink:href", "action", "formaction", "background", "poster", "data", "srcset"];
/** The attributes whose value can name an inline image by `cid:`. */
const IMAGES = ["src", "srcset", "background", "poster", "data", "href", "xlink:href"];

/** The document the frame shows: the mail's own HTML with the app's reading colours and type underneath, links opening outside, a policy that
 *  lets nothing but images in (remote ones only with `remote`), and `cid:` references resolved. */
function framedHtml(message: Message, remote: boolean, look: Look) {
  const doc = new DOMParser().parseFromString(withoutHandlers(message.html ?? ""), "text/html");
  doc.querySelectorAll("script, base, object, embed, iframe, link, form, meta[http-equiv]").forEach((element) => element.remove());
  // Nothing in the mail runs, so what could run is taken out: event attributes and `javascript:` addresses (the sandbox and the policy stop them too).
  const resolve = resolver(message);
  const inCss = (css: string) =>
    css.replace(/url\(\s*(["']?)cid:([^"')\s]+)\1\s*\)/gi, (whole, _quote: string, cid: string) => {
      const found = resolve(cid);
      return found ? "url(" + JSON.stringify(found) + ")" : whole;
    });
  doc.querySelectorAll("*").forEach((element) => {
    for (const attribute of [...element.attributes]) {
      const name = attribute.name.toLowerCase();
      // Whitespace and control characters inside the scheme do not stop a browser from reading it.
      const value = attribute.value.replace(/[\u0000-\u0020\u007f-\u009f]+/g, "");
      if (name.startsWith("on") || (ADDRESSES.includes(name) && /^javascript:/i.test(value))) element.removeAttribute(attribute.name);
      else if (name === "style") element.setAttribute(attribute.name, inCss(attribute.value));
      else if (IMAGES.includes(name))
        element.setAttribute(attribute.name, attribute.value.replace(/(^|[\s,])cid:([^\s,"']+)/gi, (whole, lead: string, cid: string) => { const found = resolve(cid); return found ? lead + found : whole; }));
    }
    if (element.localName === "style") element.textContent = inCss(element.textContent ?? "");
  });
  doc.querySelectorAll("a[href], area[href]").forEach((link) => {
    link.setAttribute("target", "_blank");
    link.setAttribute("rel", "noopener noreferrer");
  });
  const meta = doc.createElement("meta");
  meta.setAttribute("http-equiv", "Content-Security-Policy");
  meta.setAttribute("content", `default-src 'none'; img-src data: blob: alfa:${remote ? " https: http:" : ""}; style-src 'unsafe-inline'; font-src data:`);
  // Reading colours and type come from the page's tokens through `look`; margin 0 and the image width cap have no token (they undo the mail's defaults).
  const rules: [string, [string, string][]][] = [
    ["body", [["margin", "0"], ["overflow-wrap", "anywhere"], ["color", look.color], ["background", look.background], ["font-family", look.family], ["font-size", look.size]]],
    ["img", [["max-width", "100%"], ["height", "auto"]]],
    ["svg", [["max-width", "100%"], ["height", "auto"]]],
    ["a:link, a:visited", [["color", look.color], ["text-decoration", "underline"]]],
  ];
  const style = doc.createElement("style");
  style.textContent = rules.map(([selector, list]) => `${selector} { ${list.map(([name, value]) => `${name}: ${value}`).join("; ")} }`).join(" ");
  doc.head.prepend(meta, style);
  return "<!doctype html>" + doc.documentElement.outerHTML;
}

/** The reading colours and type, read from the page, whose body takes them from the tokens. */
const lookOf = (): Look => {
  const body = getComputedStyle(document.body);
  return { color: body.color, background: body.backgroundColor, family: body.fontFamily, size: body.fontSize };
};

/** The theme the page shows: the one forced on the root by Settings (data-theme), else the system's. */
const themeNow = () => document.documentElement.getAttribute("data-theme") ?? (matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light");

function useTheme() {
  const [theme, setTheme] = useState(themeNow);
  useEffect(() => {
    const query = matchMedia("(prefers-color-scheme: dark)");
    const change = () => setTheme(themeNow());
    query.addEventListener("change", change);
    const watch = new MutationObserver(change);
    watch.observe(document.documentElement, { attributes: true, attributeFilter: ["data-theme"] });
    return () => {
      query.removeEventListener("change", change);
      watch.disconnect();
    };
  }, []);
  return theme;
}

export function MailFrame({ message, remote }: { message: Message; remote: boolean }) {
  const frame = useRef<HTMLIFrameElement>(null);
  const watch = useRef<ResizeObserver>(undefined);
  const [height, setHeight] = useState<number>();
  const theme = useTheme();
  // The store hands out new objects on every update; the frame is built again only when what it shows from them changed.
  const imagesKey = Object.entries(message.images).map(([cid, url]) => `${cid}=${url.length}:${url.slice(-32)}`).join("|");
  const attachmentsKey = message.attachments.map((a) => [a.id, a.name, a.path].join("/")).join("|");
  const source = useMemo(
    () => framedHtml(message, remote, lookOf()),
    // The colours change with light and dark; the frame is built again then.
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [message.html, imagesKey, attachmentsKey, remote, theme],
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
    <HtmlFrame
      ref={frame}
      title={message.subject}
      sandbox="allow-same-origin allow-popups allow-popups-to-escape-sandbox"
      srcDoc={source}
      style={height === undefined ? undefined : { height }}
      onLoad={fit}
    />
  );
}
