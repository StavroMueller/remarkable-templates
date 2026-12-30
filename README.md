# reMarkable Paper Pro productivity templates

Native templates (vector, JSON-based) for the reMarkable Paper Pro, designed for low-friction daily planning.

![Daily Focus preview](previews/daily.svg)

## Templates

### Daily Focus
One page that follows a morning planning routine, top to bottom:

1. **Carried over:** three slots for things from yesterday. Rewriting each one is the "keep it or drop it" decision.
2. **Brain dump + Today's 1–3, side by side:** empty your head on the left, then choose from it on the right. #1 gets the most room, while #2 and #3 are a bonus. Each one has a "first step" line to make starting easy.
3. **Morning / Midday / Afternoon:** loose time chunks for commitments and meetings, with no clock times.
4. **Tomorrow, start with:** set up the next day before you close the page.
5. **Notes:** a dot grid that keeps going as you scroll down.

Layout notes:
- The page is **landscape width** (2160 px). In portrait the device shows it at about 0.75× to fit, and in landscape it fills the screen with no blank side bars.
- Color is kept to **thin section accents** (no tinted fills), because the Gallery 3 color screen dithers pale tints. Colors: gray, blue, red-orange, green, amber.

## Install

Requires **developer mode** and SSH on the Paper Pro. Enabling developer mode triggers a factory reset, so sync or back up first. The SSH password is under *Settings → Help → Copyrights and licenses → GPLv3 Compliance*.

```sh
python3 build.py         # regenerate templates/, dist/, previews/ (dist/ is committed, so this is optional)
./install.sh             # over USB (10.11.99.1)
./install.sh 192.168.1.50  # or over Wi-Fi
```

Then open a notebook, choose **Page settings → Template**, and pick **Daily Focus** under *Productivity*.

The files go into the user content directory (`/home/root/.local/share/remarkable/xochitl`) as a `com.remarkable.methods` template. This mechanism isn't officially documented by reMarkable and could change with firmware updates.

To uninstall, delete the three `<uuid>.*` files from that directory and run `systemctl restart xochitl`.

## Mods (XOVI)

Optional changes to the notes app itself. They require [XOVI](https://github.com/asivery/rm-xovi-extensions) with qt-resource-rebuilder, and are written for firmware 3.29.1.0. They won't load on other versions.

- **Todo tag** (`mods/todo-tag`): lasso some writing and tap the new tag button in the selection menu. Only the selected area is tagged.
- **Todos** (`mods/todo-view`): a sidebar entry under *Tags* that lists every tagged area as a zoomed-in crop. Tap one to jump to it. The list is paged, and it can be filtered to one notebook.
- **Mannequin** (`mods/mannequin`): tap *Mannequin* in a notebook's three-dot menu to stand a posable wooden-mannequin figure on the page. Pick one of five starting poses, bend joints by dragging their dots, turn the view with buttons, then tap *Done*: the blue outline becomes a picture on its own notebook layer, which you can lasso to move, scale, rotate or delete, and trace over. To change the pose, make another figure.

```sh
mods/install.sh            # install (restarts the notes app)
mods/install.sh --remove   # uninstall; tagged data is kept, and so are mannequins on your pages
```

XOVI doesn't survive a reboot. Triple-press the power button to turn the mods back on.

## Editing

All layout lives in `build.py`. Each template is a function that draws on a 2160-px-wide canvas. Change the numbers or colors, run `python3 build.py`, and reinstall.

## Credits

Format details learned from [cuttlefisch/RemarkableCustomTemplates](https://github.com/cuttlefisch/RemarkableCustomTemplates).
