# Herdr Document Viewer

## Review a document without leaving your terminal.

Cmd-click a local Markdown or HTML path in a Herdr terminal. The file opens in a dialog over the window, so you can read it where you are working. No tab to find, no browser to switch to, no editor to start.

HTML is drawn by a real WebKit view inside the Herdr dialog, with the page's own CSS and JavaScript and smooth native scrolling. Markdown uses Herdr's own Markdown view. It follows the Herdr window, zoom and theme, and relative images and scripts work.

When a quick read turns into real work, the tool you need is one click away: **Open in VS Code** for Markdown, or **Open in Browser** for HTML. The dialog stays behind it. Press Esc to return to the terminal.

![Herdr window with a Launch Readiness Report open in a WebKit view over a Herdr dialog, with Open in Browser and Close in the header](preview.png)

[Install](#install) · [Use](#use) · [How HTML is drawn](#how-html-is-drawn) · [Inside the repo](#inside-the-repo)

*The screenshot is the real app in a demo workspace with a sample report.*

## Install

Requirements: macOS (Apple Silicon or Intel) and a Herdr desktop build with link handlers.

Ask your agent in a Herdr terminal: add this mod from `https://github.com/robotkad/herdr-document-viewer`.

Or install by hand:

1. Copy the mod into your Herdr app home:

   ```sh
   cp -R mods/markdown-viewer ~/.config/herdr-app/mods/
   ```

   The mod folder includes the built helper app (`Report Preview.app`) for Apple Silicon and Intel Macs, so there is no build step.

2. Check the mod:

   ```sh
   herdr-app check ~/.config/herdr-app/mods/markdown-viewer
   ```

3. Let Herdr see the link handler. Herdr adds `"markdown-viewer"` to the active personal layout the first time it sees the mod. On a shipped layout, duplicate the layout first. If Herdr has seen the mod before, add `"markdown-viewer"` to the root `link_handlers` list of your layout yourself.

Open a new terminal tab and Cmd-click a local path such as `/path/to/README.md` or `/path/to/report.html`.

To rebuild the helper app from source (Xcode command-line tools), run these commands in the mod folder:

```sh
preview="Report Preview.app"
mkdir -p "$preview/Contents/MacOS"
cp macos/Info.plist "$preview/Contents/"
xcrun swiftc -O macos/ReportPreview.swift -o "$preview/Contents/MacOS/ReportPreview"
codesign --force --sign - "$preview"
```

If the helper app is missing, the mod builds it on the first HTML open when the Xcode command-line tools are present.

## Use

| Action | How |
| --- | --- |
| Open a file | Cmd-click a local `.md`, `.html` or `.htm` path in a terminal (Ctrl-click on Linux and Windows) |
| Close the dialog | `Esc`, or the Close button |
| Close an HTML page | `Esc` or `Cmd+W` inside the page |
| Send Markdown to VS Code | The Open in VS Code button in the header |
| Send HTML to the default browser | The Open in Browser button in the header |
| Open a path by hand | `Cmd+Shift+M`, paste the path, press Enter |

`Cmd+Shift+M` comes from the optional `keys.json`. Merge it into your own keys if your Herdr build is older.

## How HTML is drawn

Herdr draws the dialog frame, the header and the Close button. `browser.js` starts `Report Preview.app`, a small borderless WebKit window. The helper finds the Herdr window, places the WebKit view over the dialog body, and follows the window. It hides while another app is in front and returns with Herdr. When the dialog closes, the mod stops the helper.

The mod runs these programs:

- `/bin/test` to check that the helper binary exists.
- `/bin/sh` to start the helper in the background and to stop it through its pid file.
- `/usr/bin/open` (and `/usr/local/bin/code --goto`) for the two header buttons.
- `herdr-app do overlay.close --id <id>` from the helper on Esc or Cmd+W.

The helper reads `~/.config/herdr-app/settings.json` for the zoom value. The mod reads only the file that Herdr passes to it. The mod does not use the network.

## Terminal Browser fallback

If the helper is missing, for example on Linux or Windows, the mod uses [Terminal Browser](https://github.com/zenbu-labs/terminal-browser) when it is installed. Extract the platform archive into the mod folder so the executable is `terminal-browser/bin/terminal-browser`. The integration was checked with Terminal Browser 0.15.9 on Apple Silicon macOS.

## Uninstall

Remove the mod folder and drop `"markdown-viewer"` from your layout's `link_handlers`:

```sh
rm -rf ~/.config/herdr-app/mods/markdown-viewer
```

## Inside the repo

```
mods/markdown-viewer/
  mod.json                  overlay size and the file link handler
  link.js                   sends Markdown and HTML paths to the viewer
  main.js                   the DocumentViewer view and its header buttons
  browser.js                starts the WebKit helper, or Terminal Browser
  macos/ReportPreview.swift the WebKit helper window source
  macos/Info.plist          helper app bundle settings
  Report Preview.app/       the built helper app (Apple Silicon and Intel)
keys.json                   Cmd+Shift+M binding
RECIPE.md                   build brief for this mod
preview.png                 screenshot
```

`RECIPE.md` is the brief another agent can build the mod from, in the Herdr mod directory format.

## Development

Run `herdr-app check ~/.config/herdr-app/mods/markdown-viewer` after a change. The mod reloads when you save a file. Rebuild `Report Preview.app` after a change to `macos/ReportPreview.swift`.
