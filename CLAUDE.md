# CLAUDE.md

Productivity templates and UI mods for the **reMarkable Paper Pro** (firmware **3.29.1.0**).

## Ground rules

- **This repo is public.** Never commit names, emails, device serials, document or author IDs, or other personal details. Refer to the owner as "the user".
- **Never commit `qml-dump/`.** It is reMarkable's copyrighted UI code, extracted for reference only, and is gitignored. Re-extract it with `tools/make_dump_qmd.py` when needed.
- `interview-notes.md` holds the user's requirements. Read it before designing anything new.
- Keep features minimal. The user wanted *spatial tagging*, not task management: a "done" state was built, then removed at their request. Don't add features they haven't asked for.

## Layout

| Path | What |
|---|---|
| `build.py` | Generates native templates → `templates/*.template` (source), `dist/` (device files), `previews/*.svg` |
| `install.sh` | Copies `dist/` templates to the device |
| `mods/todo-tag/todoTag.qmd` | Adds a tag button to the lasso menu; records the selected area as a todo |
| `mods/todo-view/todoView.qmd` | "Todos" entry in the file-browser sidebar; paged list of tagged areas with crops |
| `mods/mannequin/mannequin.qmd` | Adds a "Mannequin" entry to the notebook's three-dot menu and a layer over the page that loads the mannequin |
| `mods/mannequin/app/` | The mannequin itself: `MannequinLayer.qml` (modes, controls, putting it on the page) and `mannequin.js` (skeleton, posing, drawing). Plain Qt files, copied to `/home/root/.local/share/mannequin/` |
| `mods/install.sh` | Installs/removes all `mods/*/*.qmd` (`--remove`) and copies each `mods/<name>/app/` to `~/.local/share/<name>/` |
| `tools/make_dump_qmd.py` | Builds a temporary QMD that dumps the UI's QML to the device's disk |

## Commands

```sh
python3 build.py              # .tool-versions pins python 3.14.7 (asdf); /usr/bin/python3 also works
./install.sh [host]           # templates; host defaults to 10.11.99.1 (USB)
mods/install.sh [host]        # mods
mods/install.sh --remove      # remove mods (keeps todo data)
ssh root@10.11.99.1 'journalctl -u xochitl --since "-1min" --no-pager | grep -E "Error while|qml"'
```

After **every** mod install, grep the journal for `Error while`. A parse error silently drops the whole patch for that file.

## Device facts

- **SSH:** `root@10.11.99.1` over USB. The tablet must be awake, and it sleeps often.
- **Screen:** 1620×2160 portrait at 229 ppi, color E Ink (Gallery 3). Pale tints dither and purple looks muddy, so use thin, strong accent colors.
- **Template coordinates:** a portrait template is 1620×2160, but the *paper* is landscape-width. `paperOriginX` is −270, and the paper spans 2160 px, so content drawn over that full width fills the screen in landscape too.
- **Scene coordinates** (strokes, selections): x is centered, −810…810, and y runs 0…2160 from the top. Page thumbnails (`<doc>.thumbnails/<page>.png`, 384×512) cover exactly that area.
- **Data:** `/home/root/.local/share/remarkable/xochitl/` holds `<docId>.metadata`, `.content`, `<docId>/<pageId>.rm`.
- **BusyBox shell:** `head -n N` works, but `head -c` and `head -3` don't.

## Native templates

- **Format:** the JSON ".template" (rm_methods) format, installed as three files in the xochitl data dir: `<uuid>.template`, `<uuid>.metadata` (`"type": "TemplateType"`, `"source": "com.remarkable.methods"`) and `<uuid>.content` (`{}`). Device built-ins use the same format, so copy their keys when in doubt.
- **Items:** `group` / `path` / `text`, using expression strings with `templateWidth`, `templateHeight`, `paperOriginX`, `paperOriginY`, `parentWidth`, `parentHeight`. `repeat: {rows: "down"}` gives infinite scroll.
- **Text:** `position.y` is the baseline, `"bold": true` is supported, and there is no text color (it uses the foreground).
- **Reference:** cuttlefisch/RemarkableCustomTemplates on GitHub.

## XOVI mods: how this device is set up

- **What's installed:** XOVI is in `/home/root/xovi`, with the qt-resource-rebuilder (qmldiff), appload and xovi-message-broker extensions. QMD patches go in `xovi/exthome/qt-resource-rebuilder/`, and `mods/install.sh` prefixes ours with `rmt-`.
- **XOVI does not persist across reboots** (by design: `xovi/start` mounts a tmpfs drop-in). After a reboot the UI is stock. Triple-press the power button (xovi-tripletap) or run `/home/root/xovi/start`.
- **Restart limit:** `xochitl.service` allows **4 starts per 10 minutes**. Going over makes the tablet **reboot**. Always run `systemctl reset-failed xochitl` before `systemctl restart xochitl` (`mods/install.sh` does this).
- **`/etc` is an overlay** whose upper layer is in volatile storage. A persistent systemd change has to be written to both `/etc` and the lower layer (`mount --bind / /tmp/rootro` → `/tmp/rootro/etc`).
- **File access from QML:** `QML_XHR_ALLOW_FILE_READ/WRITE=1` is set. QML can GET `qrc:`/`file:` URLs and PUT `file:` URLs, and this is how mods store data.
- **History:** a third-party suite (rmkit-cn) was previously installed and was removed. It hijacked the QMD folder and auto-started XOVI.

## Writing QMD patches (qmldiff)

- **Syntax:**
  - `AFFECT /qml/path.qml` … `END AFFECT`
  - `TRAVERSE Type#id > Child#id` … `END TRAVERSE`
  - `LOCATE BEFORE|AFTER <selector|ALL>`, `INSERT { … }`
  - `IMPORT module 1.0`, placed directly inside `AFFECT`
  - `VERSION 3.29.1.0` at the top, so a patch never applies to other firmware
- **The parser is stricter than Qt's.** Wrap a handler or binding in `{ }` if it contains an assignment, `++`/`--`, or an arrow function. For example `onTriggered: { x = false; }` and `prop: { return list.filter(t => …).length; }`. Otherwise you get `expected item assignment value token, got Some(Symbol('='))`.
- **Imports:** code inserted into a file only sees that file's imports. `Library` needs `IMPORT xofm.libs.library 1.0`.
- **Patching events:** to add behavior with context from a parent file, add a `signal` in the child file and an `on<Signal>:` handler on the child's instance in the parent. The todo tag works this way: `SceneSelectionHandler` → `DeviceSceneView`.
- **Testing:** there's no local qmldiff (no Rust toolchain), so test on the device. Keep an SSH rollback ready (`mods/install.sh --remove`).

## Useful UI internals (3.29.1.0)

- **Lasso menu:** `SelectionContextualMenu#tools` inside `Item#selectionRoot` in `/qml/common/SceneSelectionHandler.qml`. It has buttons `selectionCut`, `selectionDuplicate`, `convertToText` and `selectionDelete` (`ArkControls.ContextualMenu.Button`). `sceneSelectionRect` holds the selection in scene coordinates.
- **Three-dot menu:** `/qt/qml/xofm/libs/toolbar/qml/SettingsMenu.qml` (`ToolbarTool#root > Component#settingsComponent > ColumnLayout#content`). Its `root.toolbar` is the same `Toolbar` that `DeviceSceneView` has as `root.toolbar`, so a signal on `Toolbar.qml` connects the two. The toolbar is drawn over the page view; `root.availableSceneRect` in `DeviceSceneView` is the uncovered part.
- **The selection handler** is created in `/qml/device/view/documentview/DeviceSceneView.qml` (`FocusScope#root > Component#selectionHandlerComponent > SceneSelectionHandler#selectionHandler`). That file has `root.document`, `root.page`, `root.pageId`, `root.endItemSelection()`, `root.forceMoveTool()` and `hwcSelectionTool`.
- **Opening a notebook at a page:** `windowNavigator.open("legacydevice/window/main", { documentId, page })`.
- **Documents:**
  - `Library.entryForId(id)` returns an entry with `.visibleName` and `.pageForId(pageId)`.
  - `Common.PageThumbnail { document; page }` renders a page image.
- **Sidebar:** `/qml/device/view/navigator/Sidebar.qml`, `FocusScope#root > ColumnLayout#filterColumn`, with `ArkControls.SidebarItem#filterTags` and `root.windowNavigator`.
- **Full-screen overlays:** `component.createObject(root.Window.window.contentItem, {})`, with a high `z` and a catch-all `MouseArea`.
- **Native page tags** exist (`LibraryController.setPageTags`) but must **not** be used for todo tagging, which is about the selected area only.
- **Extracting the QML:** XOVI's `hashtab` lists every resource path, and `tools/make_dump_qmd.py` turns that into a dumper. It runs when you lasso something in a notebook.

## Todo data

`/home/root/.local/share/todo-tags/todos.json` is an array of `{id, documentId, documentName, pageId, page, rect:{x,y,width,height} (scene coords), created}`. Always read, then modify, then write it, and never write over a file that failed to parse (`todoTag` saves an unreadable file aside as `.broken-<ts>`). The Todos screen is paged (about 6 rows) because scrolling is poor on E Ink. It has been tested with 300 entries.

## Mannequin

- **Flow:** three-dot menu > Mannequin puts a figure over the page to pose. "Done" saves the outline as a PNG, adds a notebook layer named "Mannequin", inserts the picture there, and removes the overlay. After that it is ordinary page content (lasso to move, scale, rotate, delete). The user asked for no re-posing: they make another figure. It is deliberately not in the lasso menu: it has nothing to do with a selection.
- **Why the figure is not in the QMD:** `Qt.createComponent("file://…/MannequinLayer.qml")` loads it at run time. That keeps almost all of the code away from qmldiff's strict parser, and lets it be run off the device (`QT_QPA_PLATFORM=offscreen`, PySide6 6.10.3 to match the device's Qt, and a stand-in `host` item that has `pageId`, `freeArea`, `toScene()` and `controller`).
- **Nothing is stored while posing:** changing page drops an unfinished figure. `render.png` is only the hand-over to the page. (`figures.json` on the device is left from an older version and unused.)
- **Putting things on a page:** `SceneController` (`root.controller` in `DeviceSceneView`) has `addLayer()`, `setLayerName(layer, name)` and `insertImageFileAsSceneItem(url, scenePoint)`. From the disassembly: the image is centred on the point, one pixel is one scene unit, and it goes on the layer that is current when the job runs. QML cannot build a `Line`, so real strokes are not possible this way.
- **Never call `Canvas.save()` inside `onPainted`:** it crashes Qt 6.10.3. Defer it with `Qt.callLater`.
- **The pen bypasses `MouseArea`:** it goes to `PenInputSurface` and draws on the page underneath. An overlay needs a `PenInputBlocker` with `manager: root.penInput.surfaceManager`.
- **`ArkControls` icons** cannot load `file:` URLs; use `qrc:/ark/icons/...`.
- **Controls** follow a UX review for slow E Ink: explicit Pose / Move modes, snap views and 15° turn buttons instead of free camera dragging, 15° Toward / Away steps for depth, 81 px buttons, 45 px grab radius, Undo.
- **`layer` is taken:** every QML `Item` already has a final `layer` property. Declaring `property var layer` fails to load.

## Open items

- **To confirm on the device:** the mannequin picture lands on its own layer at the right place and size, and the pen draws afterwards.

- **Pen presets** (one-tap pen + color + size), gestures and toolbar changes are next on the wishlist.
- **New stroke looks** are hard: rendering is native, and new pen types won't render in the desktop or mobile apps.
- **Tags point at an area, not at strokes.** Moving or erasing the writing leaves the tag on the old spot.
- **Crop math assumes 1620-wide pages.** Notebooks created on an rM2 (1404 wide) would be offset.
- **The "Open" button** on the Todos screen hasn't been confirmed on the device yet.
