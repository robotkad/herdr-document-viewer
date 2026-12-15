import { openOverlay } from "herdr";
import { isHtml, openHtml } from "./browser.js";

export async function handleLink({ link }) {
  if (link.kind !== "file" || !link.path) return "pass";
  if (isHtml(link.path)) return await openHtml(link.path) ? "handled" : "pass";
  openOverlay({
    mod: "markdown-viewer",
    kind: "dialog",
    width: 0.8,
    height: 0.85,
    props: { file: link.path },
  });
  return "handled";
}
