import { View, div } from "gpui-kit";
import { v_flex, h_flex, Input, InputState, TextView } from "gpui-base";
import { closeOverlay, exec, focused, home, props, readTextFile, run, theme } from "herdr";
import { isHtml, openHtml } from "./browser.js";

export default class DocumentViewer extends View {
  init(_props, cx) {
    const p = props() ?? {};
    this.fill = Boolean(p.fill);
    this.browserTerminal = p.browserTerminal;
    this.headerOnly = Boolean(p.headerOnly || p.browserTerminal);
    this.pidFile = p.pidFile;
    if (this.fill || this.headerOnly) return;
    this.text = null;
    this.focus = cx.focus_handle();
    const file = props()?.file;
    if (file) {
      this.focus.focus();
      this.load(file, cx);
      return;
    }
    this.input = InputState.new({ placeholder: "Paste a Markdown or HTML file path and press Enter" });
    this.input.on("submit", (_e, cx) => this.load(this.input.value(), cx));
    this.input.focus();
  }

  load(value, cx) {
    const path = value.trim().replace(/(\.(?:md|html?))(?::\d+){1,2}$/i, "$1");
    const cwd = focused()?.cwd;
    if (!/\.(?:md|html?)$/i.test(path)) {
      this.status = "Enter a path that ends in .md, .html or .htm.";
      cx.notify();
      return;
    }
    this.file = path;
    if (path.startsWith("~/")) this.file = home() + path.slice(1);
    else if (!path.startsWith("/") && cwd) this.file = cwd + "/" + path;
    this.text = null;
    this.status = "Loading file…";
    const file = this.file;
    cx.notify();
    cx.spawn(async cx => {
      if (isHtml(file)) {
        const opened = await openHtml(file);
        if (file !== this.file) return;
        if (opened) {
          closeOverlay(props().overlay);
        } else {
          this.status = "Cannot open the WebKit preview.";
          cx.notify();
        }
        return;
      }
      const text = await readTextFile(file).catch(() => null);
      if (file !== this.file) return;
      this.text = text;
      this.status = "Cannot read this file.";
      cx.notify();
    });
  }

  renderDocument(t) {
    if (this.text === null) return div().text_color(t.muted).child(this.status ?? "");
    return TextView.markdown("markdown-text", this.text);
  }

  async close() {
    if (this.browserTerminal) await run("terminal.kill", { terminal: this.browserTerminal });
    if (this.pidFile) {
      await exec("/bin/sh", [
        "-c",
        'kill "$(cat "$1" 2>/dev/null)" 2>/dev/null; rm -f "$1"',
        "sh",
        this.pidFile,
      ]).catch(() => null);
    }
  }

  async openExternal(file) {
    if (!file) return;
    if (isHtml(file)) {
      await exec("/usr/bin/open", [file]).catch(() => null);
      return;
    }
    const opened = await exec("/usr/bin/open", ["-a", "Visual Studio Code", file]).catch(() => null);
    if (opened?.code !== 0) await exec("/usr/local/bin/code", ["--goto", file]).catch(() => null);
  }

  renderHeader(file, overlay, t) {
    const openLabel = isHtml(file) ? "Open in Browser" : "Open in VS Code";
    return h_flex().size_full().flex_none().items_center().gap(12).px(18).h(42)
      .border_b(1).border_color(t.border)
      .child(div().flex_1().min_w(0).truncate().font_semibold()
        .child(file?.split("/").pop() ?? "Document Viewer"))
      .child(h_flex().items_center().gap(8).flex_none()
        .when(Boolean(file), el => el
          .child(div().id("open-external").px(10).py(5).rounded(6).bg(t.raised)
            .cursor_pointer().hover(s => s.bg(t.hover))
            .on_click(() => { this.openExternal(file); }).child(openLabel)))
        .child(div().id("close-document").px(10).py(5).rounded(6).bg(t.raised)
          .cursor_pointer().hover(s => s.bg(t.hover))
          .on_click(() => closeOverlay(overlay)).child("Close")));
  }

  render() {
    const t = theme();
    const { file, overlay } = props() ?? {};
    if (this.fill) return v_flex().id("markdown-fill").size_full().bg(t.popover);
    if (this.headerOnly) return this.renderHeader(file, overlay, t);
    return v_flex().id("markdown-viewer").track_focus(this.focus)
      .on_key_down((e, cx) => {
        if (e.key !== "escape") return;
        closeOverlay(overlay);
        cx.stop_propagation();
      })
      .size_full().min_h(0).bg(t.popover).text_color(t.foreground).text_size(14)
      .child(this.renderHeader(this.file, overlay, t))
      .when(Boolean(this.input), el => el.child(div().px(18).pt(12).child(Input.new(this.input))))
      .child(v_flex().id("markdown-content").flex_1().min_h(0).overflow_y_scrollbar().p(18)
        .child(this.renderDocument(t)));
  }
}
