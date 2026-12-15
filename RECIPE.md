# Herdr Document Viewer

Read local Markdown and HTML files over the Herdr window. Cmd-click a local file path in a Herdr terminal to open it in a dialog. Select Close or press Esc to return to the terminal.

![Herdr Document Viewer](preview.png)

## What you see

A dialog in the center of the Herdr window. The dialog takes 0.8 of the window width and 0.85 of the window height. Herdr dims the window behind the dialog. The dialog frame follows the Herdr theme.

- Header: 42 px high at the top of the dialog. The file name is on the left in semibold text. On the right are two buttons: "Open in Browser" for HTML or "Open in VS Code" for Markdown, then Close. A 1 px border divides the header from the body.
- Markdown body: the file content in Herdr's `TextView.markdown`. It uses 14 px text on the popover color with 18 px padding. The body scrolls vertically.
- HTML body: the page in a WebKit view, with its own CSS and JavaScript. The page fills the dialog body. The bottom corners follow the dialog radius.
- Path input: when the mod opens without a file, it shows one text input. The placeholder reads "Paste a Markdown or HTML file path and press Enter".
- Light and dark themes follow the Herdr theme colors.

## How it behaves

- Cmd-click a local `.md`, `.html` or `.htm` path in a terminal. On Linux and Windows, use Ctrl-click.
- Markdown: the dialog scrolls with the mouse wheel, the scrollbar or the keyboard. Esc or the Close button closes the dialog. The "Open in VS Code" button opens the file in Visual Studio Code.
- HTML: the WebKit view takes the keyboard. Arrows, Space and Page Down scroll the page. Esc or Cmd+W closes the page and the dialog. The "Open in Browser" button opens the file in the default browser.
- The Close button or Esc in Herdr closes the dialog. The mod stops the helper process.
- The WebKit view follows the Herdr window when it moves, resizes or changes zoom. It hides while another app is in front. It shows again with Herdr.
- When the helper cannot run, `browser.js` uses Terminal Browser in a terminal block if it is installed.
- Opening a second HTML file closes the first preview.
- `keys.json` binds Cmd+Shift+M to `mod.open:markdown-viewer`. This opens the dialog with the path input.

## Built from

Files:

- `mods/markdown-viewer/mod.json`: `place: "none"`, the dialog overlay size 0.8 x 0.85, and one file link handler for `(?i)\.(md|html?)$`.
- `mods/markdown-viewer/link.js`: `handleLink` returns `"pass"` for paths that are not local files. For an HTML path it calls `openHtml`. For a Markdown path it calls `openOverlay` with `{ mod: "markdown-viewer", kind: "dialog", props: { file } }`.
- `mods/markdown-viewer/main.js`: the `DocumentViewer` view.
  - `props().file` is the file path. `props().overlay` is the dialog id.
  - `props().headerOnly` draws only the header. `props().fill` draws only a popover-colored body block. `props().browserTerminal` is the Terminal Browser fallback terminal. `props().pidFile` is the helper pid file.
  - Markdown files use `readTextFile` and `TextView.markdown` in a scrollable column.
  - `openExternal(file)` opens an HTML file with `/usr/bin/open`. It opens a Markdown file with `/usr/bin/open -a "Visual Studio Code"`, then `/usr/local/bin/code --goto`.
  - `close(cx)` kills the Terminal Browser terminal or the helper process named by the pid file.
- `mods/markdown-viewer/browser.js`: `openHtml` and `openWebkit`.
  - `openHtml` tries the macOS helper first. `helperReady` checks the binary, then builds it from `macos/ReportPreview.swift` when Xcode command-line tools are present. If the helper is still missing, `openHtml` starts Terminal Browser with `hc run` in a background terminal and places it in a dialog layout.
  - `openWebkit` opens a dialog layout with two blocks: a 42 px block with the `markdown-viewer` mod and `headerOnly`, then a body block with the `markdown-viewer` mod and `fill`.
  - It starts `Report Preview.app/Contents/MacOS/ReportPreview` with `/bin/sh`. The arguments are the file path, the dialog id, the pid file and the zoom from `settings()`. The helper pid goes to `/tmp/herdr-preview-<id>.pid`.
- `mods/markdown-viewer/macos/ReportPreview.swift`: the macOS helper. `macos/Info.plist` sets `LSUIElement`.
  - The helper makes a borderless, transparent, floating `NSWindow` with a `WKWebView` content view. The view has an 8 px radius on the bottom corners.
  - Every 100 ms it finds the Herdr window with `CGWindowListCopyWindowInfo`. It selects the owner `Herdr`, layer 0, largest window.
  - The dialog body rectangle is: dialog 0.8 x 0.85 of the Herdr window, centered; body top at `(1 + 42) * zoom` from the dialog top; 1 px inset.
  - The helper hides the window when the frontmost app is not Herdr and not the helper. It shows the window again when Herdr is frontmost.
  - Every second it reads `zoom` from `$HERDR_APP_HOME/settings.json`, default `~/.config/herdr-app/settings.json`.
  - Esc and Cmd+W close the helper. The helper runs `herdr-app do overlay.close --id <dialog id>`, removes the pid file, activates Herdr and exits.
- `keys.json`: binds `cmd-shift-m` to `mod.open:markdown-viewer`.

Herdr functions used: `appHome`, `closeOverlay`, `exec`, `focused`, `hc`, `home`, `openOverlay`, `props`, `readTextFile`, `run`, `settings`, `theme`.

Programs and files the mod uses:

- `/bin/test -x <helper>` checks the helper binary and Terminal Browser.
- `/usr/bin/xcrun --find swiftc` and `/bin/sh -c ...` build and sign the helper app when it is missing.
- `/bin/sh -c ...` starts the helper in the background, writes its pid file and kills the helper from the pid file.
- `hc run --bg ... terminal-browser open ...` starts Terminal Browser only when the helper is missing.
- The helper runs `herdr-app do overlay.close --id <id>` on Esc or Cmd+W.
- `/usr/bin/open <file>` opens the HTML preview in the default browser. `/usr/bin/open -a "Visual Studio Code" <file>` or `/usr/local/bin/code --goto <file>` opens a Markdown preview in Visual Studio Code.
- The helper reads `~/.config/herdr-app/settings.json` for the zoom value. The mod reads only the file path that Herdr passes.
- The mod does not use the network.

## Install

Ask your agent in a Herdr terminal: add this mod from `https://github.com/robotkad/herdr-document-viewer`.

Or copy `mods/markdown-viewer` into `~/.config/herdr-app/mods/`. The mod folder includes the built `Report Preview.app` for Apple Silicon and Intel Macs. Run `herdr-app check ~/.config/herdr-app/mods/markdown-viewer`.

Use a Herdr desktop build with link handlers. If Herdr has seen this mod before, add `"markdown-viewer"` to the root `link_handlers` list of the active layout. On a shipped layout, duplicate the layout first.

## Rebuild the macOS helper

The helper app is in the mod folder. To rebuild it from source, use the Xcode command-line tools. Run these commands from the mod folder.

```sh
preview="Report Preview.app"
mkdir -p "$preview/Contents/MacOS"
cp macos/Info.plist "$preview/Contents/"
xcrun swiftc -O -target arm64-apple-macos13.0 macos/ReportPreview.swift -o /tmp/rp-arm
xcrun swiftc -O -target x86_64-apple-macos13.0 macos/ReportPreview.swift -o /tmp/rp-x86
lipo -create -output "$preview/Contents/MacOS/ReportPreview" /tmp/rp-arm /tmp/rp-x86
codesign --force --sign - "$preview"
```

If the helper app is missing, `helperReady` in `browser.js` builds it once for the host architecture with `xcrun swiftc` when the Xcode command-line tools are present. The helper gives WebKit access to the HTML file and its folder, so relative images and scripts work.

Optional Terminal Browser fallback: extract the platform archive from [Terminal Browser releases](https://github.com/zenbu-labs/terminal-browser/releases) into the mod folder. The executable path must be `terminal-browser/bin/terminal-browser` inside the mod folder. The integration was checked with version 0.15.9 on Apple Silicon macOS.

## Build this mod

Create a mod called `markdown-viewer` with a file link rule for `.md`, `.html` and `.htm`. In `link.js`, pass unresolved paths through. Open Markdown paths in a dialog. For HTML paths, open the dialog layout and start the helper as described above. Read the file with `readTextFile`. Use `TextView.markdown` inside a scrollable area. Show the file name and a Close button. Close the dialog on Esc. When the mod opens without a file prop, show a path input.
