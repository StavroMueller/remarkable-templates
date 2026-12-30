// A posable drawing mannequin that becomes part of the page once it is posed.
//
// Created by mods/mannequin/mannequin.qmd as a layer over the page. While posing it has two modes:
//   pose    drag a joint dot to bend it; buttons turn the view and tip joints toward or away
//   move    drag anywhere to slide the figure; buttons resize it
// "Done" draws the outline into a picture, puts that on a new notebook layer, and takes this
// overlay away. From then on it is ordinary page content: lasso it to move, scale, rotate or
// delete it. There is no going back to posing; make another figure instead.
import QtQuick
import "mannequin.js" as Figure

Item {
    id: mannequin
    anchors.fill: parent

    // Set by the patch. Has pageId, freeArea, controller (the page's SceneController) and
    // toScene(point), which turns a point on this view into page coordinates.
    property var host

    readonly property string picturePath: "/home/root/.local/share/mannequin/render.png"
    readonly property color traceColor: "#1F5FBF"   // thin strong blue: pale tints dither on Gallery 3
    readonly property int undoLimit: 20
    readonly property real step: Math.PI / 12       // 15°, for turning the view and tipping a joint

    // The figure being posed, or null: { pose, box }. `box` is the area it stands in, in view pixels.
    property var figure: null
    property string mode: "pose"
    property string selected: ""    // joint touched last; Toward and Away act on it
    property var undoStack: []      // earlier figures, as JSON text

    onFigureChanged: stage.requestPaint()
    onModeChanged: stage.requestPaint()

    // The figure belongs to the page it was made for
    readonly property string pageId: host ? host.pageId : ""
    onPageIdChanged: {
        figure = null
        picture.pending = false
        newLayer.enabled = false
        layerTimeout.stop()
    }

    function frame() { return Figure.frameFor(figure.box) }

    // ─── Actions ────────────────────────────────────────────────────

    // Called by the three-dot menu entry: stand a figure in the open space above the panel.
    function open() {
        if (figure) return
        const area = host.freeArea, h = area.height * 0.55, w = h / 2
        selected = ""
        undoStack = []
        mode = "pose"
        figure = { pose: Figure.presetPose("stand"),
                   box: { x: area.x + (area.width - w) / 2, y: area.y + area.height * 0.08, width: w, height: h } }
    }

    function rememberForUndo() {
        const stack = undoStack.concat([JSON.stringify(figure)])
        undoStack = stack.slice(-undoLimit)
    }

    // Apply a change to the figure as one undoable step, then redraw.
    function edit(change) {
        rememberForUndo()
        change(figure)
        stage.requestPaint()
    }

    function undo() {
        const stack = undoStack.slice()
        figure = JSON.parse(stack.pop())
        undoStack = stack
    }

    function resize(factor) {
        edit(f => {
            const b = f.box
            f.box = { x: b.x - b.width * (factor - 1) / 2, y: b.y - b.height * (factor - 1) / 2,
                      width: b.width * factor, height: b.height * factor }
        })
    }

    // ─── Onto the page ──────────────────────────────────────────────
    // Done: `picture` paints the outline at page scale and saves it, then a new layer is asked for,
    // and the picture goes in once that layer is the current one.

    function finish() {
        const origin = host.toScene(Qt.point(0, 0))
        const k = (host.toScene(Qt.point(100, 0)).x - origin.x) / 100    // page units per view pixel
        const f = frame(), pad = 4
        const points = [].concat.apply([], Figure.scene(figure.pose, f).shapes)
        const xs = points.map(p => p[0]), ys = points.map(p => p[1])
        const left = Math.min.apply(null, xs) - pad, top = Math.min.apply(null, ys) - pad
        // One picture pixel becomes one page unit
        picture.width = Math.ceil((Math.max.apply(null, xs) + pad - left) * k)
        picture.height = Math.ceil((Math.max.apply(null, ys) + pad - top) * k)
        picture.frame = { x: (f.x - left) * k, y: (f.y - top) * k, scale: f.scale * k }
        picture.center = host.toScene(Qt.point(left + picture.width / k / 2, top + picture.height / k / 2))
        picture.pending = true
        picture.requestPaint()
    }

    function insertPicture() {
        layerTimeout.stop()
        newLayer.enabled = false
        host.controller.insertImageFileAsSceneItem("file://" + picturePath, picture.center)
    }

    Canvas {
        id: picture
        x: -width - 100         // out of sight, but "visible", or it would never paint
        property bool pending: false
        property var frame
        property point center   // where the middle of the picture goes, in page coordinates
        onPaint: {
            if (!pending || !mannequin.figure) return
            Figure.draw(getContext("2d"), width, height, Figure.scene(mannequin.figure.pose, frame),
                        { color: String(mannequin.traceColor), line: 3, dot: 0, selected: "" })
        }
        onPainted: if (pending) Qt.callLater(store)     // saving inside this signal crashes Qt

        function store() {
            if (!pending || !mannequin.figure) return
            pending = false
            if (!save(mannequin.picturePath)) {
                console.warn("mannequin: could not save " + mannequin.picturePath)
                return          // the figure stays, so the pose is not lost
            }
            mannequin.figure = null
            newLayer.enabled = true
            layerTimeout.start()
            mannequin.host.controller.addLayer()
        }
    }

    Connections {
        id: newLayer
        target: mannequin.host ? mannequin.host.controller : null
        enabled: false
        function onCurrentLayerChanged() {
            target.setLayerName(target.currentLayer, "Mannequin")
            mannequin.insertPicture()
        }
    }

    Timer {
        id: layerTimeout
        interval: 3000
        onTriggered: {
            console.warn("mannequin: no new layer, using the current one")
            mannequin.insertPicture()
        }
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
                color: "#000000",
                line: 3,
                dot: posing ? 14 : 0,
                selected: mannequin.selected
            })
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: !!mannequin.figure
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
                box.x += mouse.x - last.x
                box.y += mouse.y - last.y
            }
            last = Qt.point(mouse.x, mouse.y)
            stage.requestPaint()
        }
        onReleased: grabbed = ""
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

    Rectangle {
        id: panel
        visible: !!mannequin.figure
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
                Key { label: "Remove"; onTapped: mannequin.figure = null }
                Key { label: "Done"; active: true; onTapped: mannequin.finish() }
            }
        }
    }
}
