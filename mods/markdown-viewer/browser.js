import { appHome, closeOverlay, exec, hc, openOverlay, settings } from "herdr";

export function isHtml(path) {
  return /\.html?$/i.test(path);
}

let current = null;

async function killPreview(entry) {
  if (!entry) return;
  await exec("/bin/sh", [
    "-c",
    'kill "$(cat "$1" 2>/dev/null)" 2>/dev/null; rm -f "$1"',
    "sh",
    entry.pidFile,
  ]).catch(() => null);
}

// The Herdr dialog draws the frame, header and Close button. A WebKit view
// covers the dialog body and follows the Herdr window, so scrolling is native.
async function openWebkit(path) {
  const mod = appHome() + "/mods/markdown-viewer";
  const helper = mod + "/Report Preview.app/Contents/MacOS/ReportPreview";
  const installed = await exec("/bin/test", ["-x", helper]).catch(() => null);
  if (installed?.code !== 0) return false;

  if (current) {
    const old = current;
    current = null;
    closeOverlay(old.overlay);
    await killPreview(old);
  }

  const id = Date.now().toString(36) + "-" + Math.floor(Math.random() * 1e6).toString(36);
  const pidFile = "/tmp/herdr-preview-" + id + ".pid";
  const zoom = Number(settings()?.zoom) || 1;
  const overlay = openOverlay({
    kind: "dialog", width: 0.8, height: 0.85,
    layout: {
      type: "column",
      children: [
        { type: "block", size: { px: 42 }, content: {
          mod: "markdown-viewer", props: { headerOnly: true, file: path, pidFile },
        } },
        { type: "block", content: {
          mod: "markdown-viewer", props: { fill: true },
        } },
      ],
    },
  });
  current = { overlay, pidFile };
  const launch = 'pid="$1"; shift; "$@" >/dev/null 2>&1 & echo $! > "$pid"';
  const res = await exec("/bin/sh", [
    "-c", launch, "sh", pidFile, helper, path, overlay, pidFile, String(zoom),
  ]).catch(() => null);
  return res?.code === 0;
}

export async function openHtml(path) {
  if (await openWebkit(path)) return true;

  const mod = appHome() + "/mods/markdown-viewer";
  const browser = mod + "/terminal-browser/bin/terminal-browser";
  const installed = await exec("/bin/test", ["-x", browser]).catch(() => null);
  if (installed?.code === 0) {
    const preview = await hc([
      "run", "--bg", "--no-parent", "--no-notify", "--rm", "--json", "--",
      "/usr/bin/env", "PIXEL_SKIP_GRAPHICS_CHECK=1", "TERMINAL_BROWSER_NO_TELEMETRY=1",
      "TERMINAL_BROWSER_NO_CHROME=1", "TERMINAL_BROWSER_CONFIG_DIR=" + mod + "/browser-config",
      "TERMINAL_BROWSER_APPDATA=" + mod + "/browser-data", "XDG_STATE_HOME=" + mod + "/browser-state",
      browser, "open", "--no-merge", path,
    ]).catch(() => null);
    if (preview?.code === 0) {
      const { address } = JSON.parse(preview.stdout);
      openOverlay({
        kind: "dialog", width: 0.8, height: 0.85,
        layout: {
          type: "column",
          children: [
            { type: "block", size: { px: 42 }, content: {
              mod: "markdown-viewer", props: { browserTerminal: address, file: path },
            } },
            { type: "block", content: { terminal: address } },
          ],
        },
      });
      return true;
    }
  }

  return false;
}
