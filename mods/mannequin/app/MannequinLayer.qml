// A posable drawing mannequin pinned to a spot on a notebook page, to trace over.
//
// Created by mods/mannequin/mannequin.qmd as a layer over the page. It has three modes:
//   pose    drag a joint dot to bend it; buttons turn the view and tip joints toward or away
//   move    drag anywhere to slide the figure; buttons resize it
//   locked  outline only, touches pass through to the page, so the pen draws over it
// Each page keeps its own figure in figures.json, next to this file on the device.
import QtQuick
import "mannequin.js" as Figure

Item {
    id: mannequin
    anchors.fill: parent

    property var host               // set by the patch: has documentId, pageId and freeArea of the open page

    readonly property string dataPath: "file:///home/root/.local/share/mannequin/figures.json"
    readonly property color traceColor: "#1F5FBF"   // thin strong blue: pale tints dither on Gallery 3
    readonly property int undoLimit: 20
    readonly property real step: Math.PI / 12       // 15°, for turning the view and tipping a joint

    // Saved figures on every page: [{ id, documentId, pageId, box, pose, created }].
    // `box` is the area the figure stands in, in scene coordinates (see CLAUDE.md).
    property var figures: []
    readonly property var figure: figures.find(f => f.documentId === host.documentId && f.pageId === host.pageId) || null
    property string shownId: ""     // id of the figure the state below belongs to
    property string mode: "locked"
    property string selected: ""    // joint touched last; Toward and Away act on it
    property var undoStack: []      // earlier { pose, box } of this figure, as JSON text

    onFigureChanged: {
        const id = figure ? figure.id : ""
        if (id !== shownId) {       // a different page, not just a save of the same figure
            shownId = id
            mode = "locked"
            selected = ""
            undoStack = []
        }
        stage.requestPaint()
    }
    onModeChanged: stage.requestPaint()
    Component.onCompleted: readFigures((list, readable) => { figures = list })

    // ─── Scene ↔ screen ─────────────────────────────────────────────
    // ASSUMPTION, not yet checked on the device: the page is shown fitted to the view's width
    // and not scrolled, so scene x (−810…810) and y (0…) map straight onto the view.
    // The figure does not follow page scrolling or zooming.
    readonly property real pixelsPerSceneUnit: width / 1620

    function frame() {
        const k = pixelsPerSceneUnit, box = figure.box
        return Figure.frameFor({ x: (box.x + 810) * k, y: box.y * k, width: box.width * k, height: box.height * k })
    }

    // ─── Storage ────────────────────────────────────────────────────
    // cb(list, readable). A missing file reads as an empty list; one that will not parse is
    // set aside and reported unreadable, so it is never written over.
    function readFigures(cb) {
        const request = new XMLHttpRequest()
        request.onreadystatechange = function () {
            if (request.readyState !== XMLHttpRequest.DONE) return
            const text = request.responseText || ""
            if (!text) { cb([], true); return }
            try {
                cb(JSON.parse(text), true)
            } catch (e) {
                console.warn("mannequin: unreadable " + dataPath + ": " + e)
                putFile(dataPath + ".broken-" + Date.now(), text)
                cb([], false)
            }
        }
        request.open("GET", dataPath)
        request.send()
    }

    function putFile(path, text) {
        const request = new XMLHttpRequest()
        request.open("PUT", path)
        request.send(text)
    }

    // Re-read the file, apply `change` to the list, write it back.
    function updateFigures(change) {
        readFigures((list, readable) => {
            if (!readable) return
            change(list)
            putFile(dataPath, JSON.stringify(list, null, 1))
            figures = list
        })
    }

    function saveFigure() {
        const mine = figure
        updateFigures(list => {
            const i = list.findIndex(f => f.id === mine.id)
            if (i >= 0) list[i] = mine
            else list.push(mine)
        })
    }

    // ─── Actions ────────────────────────────────────────────────────

    // Called by the three-dot menu entry. A page holds one figure: bring back the controls of
    // the one already there, or stand a new one in the open space above the panel.
    function open() {
        if (figure) { mode = "pose"; return }
        const area = host.freeArea, k = pixelsPerSceneUnit
        const h = area.height * 0.55, w = h / 2
        place({ x: (area.x + (area.width - w) / 2) / k - 810, y: (area.y + area.height * 0.08) / k,
                width: w / k, height: h / k })
    }

    // Put a new figure on this page, in an area given in scene coordinates.
    function place(sceneRect) {
        const placed = {
            id: String(Date.now()),
            documentId: host.documentId,
            pageId: host.pageId,
            box: sceneRect,
            pose: Figure.presetPose("stand"),
            created: new Date().toISOString()
        }
        updateFigures(list => {
            const i = list.findIndex(f => f.documentId === placed.documentId && f.pageId === placed.pageId)
            if (i >= 0) list.splice(i, 1)
            list.push(placed)
        })
        // updateFigures finishes later; show the figure now
        figures = figures.filter(f => !(f.documentId === placed.documentId && f.pageId === placed.pageId)).concat([placed])
        mode = "pose"
    }

    function removeFigure() {
        const id = figure.id
        updateFigures(list => {
            const i = list.findIndex(f => f.id === id)
            if (i >= 0) list.splice(i, 1)
        })
        figures = figures.filter(f => f.id !== id)
    }

    function rememberForUndo() {
        const stack = undoStack.concat([JSON.stringify({ pose: figure.pose, box: figure.box })])
        undoStack = stack.slice(-undoLimit)
    }

    // Apply a change to the figure as one undoable step, then redraw and save.
    function edit(change) {
        rememberForUndo()
        change(figure)
        stage.requestPaint()
        saveFigure()
    }

    function undo() {
        const stack = undoStack.slice()
        const before = JSON.parse(stack.pop())
        undoStack = stack
        figure.pose = before.pose
        figure.box = before.box
        stage.requestPaint()
        saveFigure()
    }

    function resize(factor) {
        edit(f => {
            const b = f.box
            f.box = { x: b.x - b.width * (factor - 1) / 2, y: b.y - b.height * (factor - 1) / 2,
                      width: b.width * factor, height: b.height * factor }
        })
    }

    // ─── Figure ─────────────────────────────────────────────────────
    Canvas {
        id: stage
        anchors.fill: parent
        visible: !!mannequin.figure
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            if (!mannequin.figure) { ctx.clearRect(0, 0, width, height); return }
            const posing = mannequin.mode === "pose"
            Figure.draw(ctx, width, height, Figure.scene(mannequin.figure.pose, mannequin.frame()), {
                color: mannequin.mode === "locked" ? String(mannequin.traceColor) : "#000000",
                line: 3,
                dot: posing ? 14 : 0,
                selected: mannequin.selected
            })
        }
    }

    // Disabled while locked, so pen and finger reach the page underneath.
    MouseArea {
        anchors.fill: parent
        enabled: !!mannequin.figure && mannequin.mode !== "locked"
        preventStealing: true

        property string grabbed: ""     // joint being dragged in pose mode
        property point last
        property bool changed: false
        readonly property real grabReach: 45    // 5 mm at 229 ppi

        onPressed: function (mouse) {
            changed = false
            last = Qt.point(mouse.x, mouse.y)
            if (mannequin.mode !== "pose") return
            grabbed = Figure.handleAt(Figure.scene(mannequin.figure.pose, mannequin.frame()).handles, mouse.x, mouse.y, grabReach)
            if (grabbed) mannequin.selected = grabbed
            stage.requestPaint()
        }
        onPositionChanged: function (mouse) {
            if (mannequin.mode === "pose" && !grabbed) return
            if (!changed) mannequin.rememberForUndo()   // one undo step per drag
            changed = true
            if (mannequin.mode === "pose") {
                const target = Figure.screenToView(mouse.x, mouse.y, mannequin.frame())
                Figure.dragJoint(mannequin.figure.pose, grabbed, target[0], target[1])
            } else {
                const box = mannequin.figure.box
                box.x += (mouse.x - last.x) / mannequin.pixelsPerSceneUnit
                box.y += (mouse.y - last.y) / mannequin.pixelsPerSceneUnit
            }
            last = Qt.point(mouse.x, mouse.y)
            stage.requestPaint()
        }
        onReleased: {
            grabbed = ""
            if (changed) mannequin.saveFigure()
        }
    }

    // ─── Controls ───────────────────────────────────────────────────
    // Everything here stays inside freeArea: the toolbar is drawn over this layer.
    Item {
        id: free
        x: mannequin.host.freeArea.x
        y: mannequin.host.freeArea.y
        width: mannequin.host.freeArea.width
        height: mannequin.host.freeArea.height
    }

    // 81 px is 9 mm at 229 ppi: a comfortable finger target on a slow screen.
    component Key: Rectangle {
        id: key
        property string label
        property bool active: false     // shown filled: the current mode
        property bool usable: true
        signal tapped()
        width: Math.max(81, keyLabel.implicitWidth + 36)
        height: 81
        radius: 12
        color: active ? "#000000" : "#ffffff"
        border.color: "#000000"
        border.width: 3
        opacity: usable ? 1 : 0.3
        Text {
            id: keyLabel
            anchors.centerIn: parent
            text: key.label
            font.pixelSize: 28
            color: key.active ? "#ffffff" : "#000000"
        }
        MouseArea {
            anchors.fill: parent
            enabled: key.usable
            onClicked: key.tapped()
        }
    }

    // While locked: one chip to get the controls back.
    Key {
        visible: !!mannequin.figure && mannequin.mode === "locked"
        anchors { left: free.left; bottom: free.bottom; margins: 24 }
        height: 108
        label: "Pose"
        onTapped: mannequin.mode = "pose"
    }

    Rectangle {
        id: panel
        visible: !!mannequin.figure && mannequin.mode !== "locked"
        anchors { left: free.left; right: free.right; bottom: free.bottom }
        height: keys.implicitHeight + 48
        color: "#ffffff"

        Rectangle { width: parent.width; height: 3; color: "#000000" }
        MouseArea { anchors.fill: parent }      // touches on the panel never reach the figure

        Column {
            id: keys
            anchors.centerIn: parent
            spacing: 18

            Row {   // starting poses
                spacing: 18
                Repeater {
                    model: ["stand", "walk", "run", "sit", "cheer"]
                    delegate: Key {
                        required property string modelData
                        label: modelData.charAt(0).toUpperCase() + modelData.slice(1)
                        onTapped: mannequin.edit(f => { f.pose = Figure.presetPose(modelData); mannequin.selected = "" })
                    }
                }
                Key { label: "Mirror"; onTapped: mannequin.edit(f => Figure.mirror(f.pose)) }
            }

            Row {   // which way the whole figure faces, and how high the eye is
                spacing: 18
                Repeater {
                    model: [{ label: "Front", yaw: 0 }, { label: "3/4", yaw: Math.PI / 4 },
                            { label: "Side", yaw: Math.PI / 2 }, { label: "Back", yaw: Math.PI }]
                    delegate: Key {
                        required property var modelData
                        label: modelData.label
                        onTapped: mannequin.edit(f => { f.pose.yaw = modelData.yaw })
                    }
                }
                Key { label: "‹ Turn"; onTapped: mannequin.edit(f => Figure.turnCamera(f.pose, -mannequin.step, 0)) }
                Key { label: "Turn ›"; onTapped: mannequin.edit(f => Figure.turnCamera(f.pose, mannequin.step, 0)) }
                Repeater {
                    model: [{ label: "From below", pitch: -0.35 }, { label: "Level", pitch: 0 }, { label: "From above", pitch: 0.52 }]
                    delegate: Key {
                        required property var modelData
                        label: modelData.label
                        onTapped: mannequin.edit(f => { f.pose.pitch = modelData.pitch })
                    }
                }
            }

            Row {   // what dragging does, and the rest
                spacing: 18
                Key { label: "Pose"; active: mannequin.mode === "pose"; onTapped: mannequin.mode = "pose" }
                Key { label: "Move"; active: mannequin.mode === "move"; onTapped: mannequin.mode = "move" }
                Key {
                    label: "Toward"
                    visible: mannequin.mode === "pose"
                    usable: mannequin.selected !== ""
                    onTapped: mannequin.edit(f => Figure.tipBone(f.pose, mannequin.selected, mannequin.step))
                }
                Key {
                    label: "Away"
                    visible: mannequin.mode === "pose"
                    usable: mannequin.selected !== ""
                    onTapped: mannequin.edit(f => Figure.tipBone(f.pose, mannequin.selected, -mannequin.step))
                }
                Key { label: "Smaller"; visible: mannequin.mode === "move"; onTapped: mannequin.resize(1 / 1.1) }
                Key { label: "Larger"; visible: mannequin.mode === "move"; onTapped: mannequin.resize(1.1) }
                Key { label: "Undo"; usable: mannequin.undoStack.length > 0; onTapped: mannequin.undo() }
                Key { label: "Remove"; onTapped: mannequin.removeFigure() }
                Key { label: "Lock to trace"; active: true; onTapped: mannequin.mode = "locked" }
            }
        }
    }
}
