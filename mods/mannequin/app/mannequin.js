.pragma library
// Posable drawing mannequin: skeleton, posing, drawing and PDF export.
// Plain JavaScript with no QML types, so it can be tested off the device.
//
// Units are "heads" (one head height). World axes: x = the figure's left, y = up,
// z = the way the figure faces. View space is the world turned by the camera;
// view z points at the viewer, so a larger view z means nearer.

var CENTER = [0, 3.5, 0]      // world point the camera turns around: the middle of a standing figure
var FIGURE_HEIGHT = 7.4       // a standing figure in heads, with a little air above and below
var MAX_PITCH = 1.2           // camera tilt limit, radians
var BALL_JOINT_LIFT = 0.1     // ball joints are painted as if this much nearer, so they sit on top of the segments they join

// A bone runs from its parent's joint to its own joint, which carries the bone's name.
// Listed parent first. `carries` names bones that are not children but turn with this one:
// the two shoulders (and the two hips) move as one rigid bar, and the face follows the head.
var BONES = [
    { name: "waist",     parent: "pelvis",    len: 0.60, rest: [0, 1, 0] },
    { name: "chest",     parent: "waist",     len: 1.20, rest: [0, 1, 0] },
    { name: "neck",      parent: "chest",     len: 0.30, rest: [0, 1, 0] },
    { name: "head",      parent: "neck",      len: 0.90, rest: [0, 1, 0], carries: ["nose"] },
    { name: "nose",      parent: "neck",      len: 0.45, rest: [0, 0.35, 0.9] },
    { name: "shoulderL", parent: "chest",     len: 0.78, rest: [1, -0.1, 0], carries: ["shoulderR"] },
    { name: "elbowL",    parent: "shoulderL", len: 1.30, rest: [0.12, -1, 0] },
    { name: "wristL",    parent: "elbowL",    len: 1.10, rest: [0.05, -1, 0.1] },
    { name: "handL",     parent: "wristL",    len: 0.55, rest: [0.05, -1, 0.1] },
    { name: "shoulderR", parent: "chest",     len: 0.78, rest: [-1, -0.1, 0], carries: ["shoulderL"] },
    { name: "elbowR",    parent: "shoulderR", len: 1.30, rest: [-0.12, -1, 0] },
    { name: "wristR",    parent: "elbowR",    len: 1.10, rest: [-0.05, -1, 0.1] },
    { name: "handR",     parent: "wristR",    len: 0.55, rest: [-0.05, -1, 0.1] },
    { name: "hipL",      parent: "pelvis",    len: 0.42, rest: [1, -0.3, 0], carries: ["hipR"] },
    { name: "kneeL",     parent: "hipL",      len: 1.90, rest: [0, -1, 0] },
    { name: "ankleL",    parent: "kneeL",     len: 1.80, rest: [0, -1, 0] },
    { name: "toeL",      parent: "ankleL",    len: 0.60, rest: [0.15, -0.25, 1] },
    { name: "hipR",      parent: "pelvis",    len: 0.42, rest: [-1, -0.3, 0], carries: ["hipL"] },
    { name: "kneeR",     parent: "hipR",      len: 1.90, rest: [0, -1, 0] },
    { name: "ankleR",    parent: "kneeR",     len: 1.80, rest: [0, -1, 0] },
    { name: "toeR",      parent: "ankleR",    len: 0.60, rest: [-0.15, -0.25, 1] }
]
var REST_ROOT = [0, 3.97, 0]  // pelvis height that puts the feet on y = 0
var SIDES = ["L", "R"]

// Joints the user can grab. The pelvis is the fixed root, and the neck sits between chest and
// head where it would only add clutter.
var HANDLES = BONES.map(function (b) { return b.name }).filter(function (n) { return n !== "neck" })

// Each preset lists only the bones that differ from the rest pose.
var PRESETS = {
    stand: { yaw: 0.45, pitch: 0.1, dirs: {} },
    walk: { yaw: 0.9, pitch: 0.1, dirs: {
        kneeL: [0, -1, 0.45], ankleL: [0, -1, -0.1],
        kneeR: [0, -1, -0.35], ankleR: [0, -1, -0.55], toeR: [-0.1, -0.8, 0.6],
        elbowR: [-0.12, -1, 0.4], wristR: [0, -1, 0.7],
        elbowL: [0.12, -1, -0.35], wristL: [0, -1, 0.05]
    } },
    run: { yaw: 1.1, pitch: 0.1, dirs: {
        waist: [0, 1, 0.15], chest: [0, 1, 0.3], neck: [0, 1, 0.2], nose: [0, 0.2, 1],
        kneeL: [0, -0.55, 1], ankleL: [0, -1, -0.35],
        kneeR: [0, -1, -0.6], ankleR: [0, -0.15, -1], toeR: [-0.1, -1, -0.2],
        elbowR: [-0.12, -0.8, 0.6], wristR: [0, 0.5, 1],
        elbowL: [0.12, -0.7, -0.7], wristL: [0, -0.7, 0.7]
    } },
    sit: { yaw: 0.8, pitch: 0.2, dirs: {
        kneeL: [0.12, -0.08, 1], ankleL: [0, -1, 0.05],
        kneeR: [-0.12, -0.08, 1], ankleR: [0, -1, 0.05],
        elbowL: [0.15, -1, 0.3], wristL: [-0.1, -0.45, 1],
        elbowR: [-0.15, -1, 0.3], wristR: [0.1, -0.45, 1]
    } },
    cheer: { yaw: 0.3, pitch: 0, dirs: {
        chest: [0, 1, -0.08], nose: [0, 0.6, 0.8],
        elbowL: [0.7, 0.8, 0], wristL: [0.2, 1, 0.1],
        elbowR: [-0.7, 0.8, 0], wristR: [-0.2, 1, 0.1],
        kneeL: [0.25, -1, 0], ankleL: [0.1, -1, 0],
        kneeR: [-0.25, -1, 0], ankleR: [-0.1, -1, 0]
    } }
}

// ─── Vectors ────────────────────────────────────────────────────────

function add(a, b) { return [a[0] + b[0], a[1] + b[1], a[2] + b[2]] }
function sub(a, b) { return [a[0] - b[0], a[1] - b[1], a[2] - b[2]] }
function scale(a, k) { return [a[0] * k, a[1] * k, a[2] * k] }
function dot(a, b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2] }
function cross(a, b) {
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
}
function unit(a) {
    var l = Math.sqrt(dot(a, a))
    return l > 1e-9 ? scale(a, 1 / l) : [0, 1, 0]
}
function lerp(a, b, t) { return add(scale(a, 1 - t), scale(b, t)) }

// The rotation that turns unit vector `from` onto unit vector `to` the short way,
// returned as a function applying it to any vector.
function rotationBetween(from, to) {
    var axis = cross(from, to)
    var sin = Math.sqrt(dot(axis, axis))
    var cos = dot(from, to)
    if (sin < 1e-9) {
        if (cos > 0) return function (v) { return v }
        // Opposite directions: half a turn about any axis square to `from`.
        axis = cross(from, Math.abs(from[0]) < 0.9 ? [1, 0, 0] : [0, 1, 0])
        sin = 0
        cos = -1
    }
    var k = unit(axis)
    return function (v) {   // Rodrigues' formula
        return add(add(scale(v, cos), scale(cross(k, v), sin)), scale(k, dot(k, v) * (1 - cos)))
    }
}

// ─── Camera ─────────────────────────────────────────────────────────

function toView(v, pose) {
    var cy = Math.cos(pose.yaw), sy = Math.sin(pose.yaw)
    var cp = Math.cos(pose.pitch), sp = Math.sin(pose.pitch)
    var x = v[0] * cy + v[2] * sy
    var z = -v[0] * sy + v[2] * cy
    return [x, v[1] * cp - z * sp, v[1] * sp + z * cp]
}

function fromView(v, pose) {
    var cy = Math.cos(pose.yaw), sy = Math.sin(pose.yaw)
    var cp = Math.cos(pose.pitch), sp = Math.sin(pose.pitch)
    var y = v[1] * cp + v[2] * sp
    var z = -v[1] * sp + v[2] * cp
    return [v[0] * cy - z * sy, y, v[0] * sy + z * cy]
}

function turnCamera(pose, dYaw, dPitch) {
    pose.yaw += dYaw
    pose.pitch = Math.max(-MAX_PITCH, Math.min(MAX_PITCH, pose.pitch + dPitch))
}

// A frame says where the figure sits on screen: { x, y } is the pixel that CENTER lands on,
// and `scale` is pixels per head.

// The frame that fits a standing figure into a box of pixels.
function frameFor(box) {
    return { x: box.x + box.width / 2, y: box.y + box.height / 2, scale: box.height / FIGURE_HEIGHT }
}

// Screen pixel → view-space x, y in heads.
function screenToView(x, y, frame) {
    return [(x - frame.x) / frame.scale, (frame.y - y) / frame.scale]
}

// ─── Pose ───────────────────────────────────────────────────────────

function bone(name) {
    for (var i = 0; i < BONES.length; ++i)
        if (BONES[i].name === name) return BONES[i]
    return null
}

function presetPose(id) {
    var preset = PRESETS[id] || PRESETS.stand
    var dirs = {}
    BONES.forEach(function (b) { dirs[b.name] = unit(preset.dirs[b.name] || b.rest) })
    // A hand continues its forearm unless the preset says otherwise.
    SIDES.forEach(function (side) {
        if (!preset.dirs["hand" + side]) dirs["hand" + side] = dirs["wrist" + side]
    })
    return { root: REST_ROOT.slice(), dirs: dirs, yaw: preset.yaw, pitch: preset.pitch }
}

function isVector(v) {
    return Array.isArray(v) && v.length === 3 && v.every(function (n) { return isFinite(n) })
}

// A pose read back from storage, or null when it is not one this version can use.
function restoredPose(saved) {
    if (!saved || !isVector(saved.root) || !saved.dirs || !isFinite(saved.yaw) || !isFinite(saved.pitch))
        return null
    var dirs = {}
    for (var i = 0; i < BONES.length; ++i) {
        var d = saved.dirs[BONES[i].name]
        if (!isVector(d)) return null
        dirs[BONES[i].name] = unit(d)
    }
    return { root: saved.root.slice(), dirs: dirs, yaw: saved.yaw, pitch: saved.pitch }
}

// World position of every joint, by name.
function worldJoints(pose) {
    var joints = { pelvis: pose.root }
    BONES.forEach(function (b) {
        joints[b.name] = add(joints[b.parent], scale(pose.dirs[b.name], b.len))
    })
    return joints
}

// Names of the bones that turn along when `name` turns: its children all the way down,
// plus whatever it carries and their children.
function followers(name) {
    var moved = {}
    moved[name] = true
    var carried = bone(name).carries || []
    carried.forEach(function (n) { moved[n] = true })
    BONES.forEach(function (b) { if (moved[b.parent]) moved[b.name] = true })   // parent-first order
    delete moved[name]
    return Object.keys(moved)
}

// Point bone `name` along world direction `dir`, taking its followers with it.
function aimBone(pose, name, dir) {
    var rotate = rotationBetween(pose.dirs[name], dir)
    followers(name).forEach(function (n) { pose.dirs[n] = unit(rotate(pose.dirs[n])) })
    pose.dirs[name] = dir
}

// Drag joint `name` to view-space point (vx, vy), swinging its bone. A bone cannot stretch,
// so a target closer than the bone's length tips it toward or away from the viewer,
// whichever way it already leans.
function dragJoint(pose, name, vx, vy) {
    var b = bone(name)
    var origin = toView(sub(worldJoints(pose)[b.parent], CENTER), pose)
    var dx = vx - origin[0], dy = vy - origin[1]
    var flat = Math.sqrt(dx * dx + dy * dy)
    var leansNear = toView(pose.dirs[name], pose)[2] >= 0
    var dz = flat < b.len ? Math.sqrt(b.len * b.len - flat * flat) * (leansNear ? 1 : -1) : 0
    aimBone(pose, name, fromView(unit([dx, dy, dz]), pose))
}

// Tip bone `name` toward the viewer by `angle` radians (negative: away), keeping the
// direction it points on screen. It stops when it points straight at or away from the viewer.
function tipBone(pose, name, angle) {
    var v = toView(pose.dirs[name], pose)
    var flat = Math.sqrt(v[0] * v[0] + v[1] * v[1])
    var onScreen = flat > 1e-6 ? [v[0] / flat, v[1] / flat] : [0, -1]
    var lean = Math.max(-Math.PI / 2, Math.min(Math.PI / 2, Math.atan2(v[2], flat) + angle))
    aimBone(pose, name, fromView([onScreen[0] * Math.cos(lean), onScreen[1] * Math.cos(lean), Math.sin(lean)], pose))
}

// Left ↔ right mirror image of the pose.
function mirror(pose) {
    var flipped = {}
    BONES.forEach(function (b) {
        var twin = b.name.replace(/[LR]$/, function (side) { return side === "L" ? "R" : "L" })
        var d = pose.dirs[twin]
        flipped[b.name] = [-d[0], d[1], d[2]]
    })
    pose.dirs = flipped
    pose.root = [-pose.root[0], pose.root[1], pose.root[2]]
}

// ─── Body shapes ────────────────────────────────────────────────────

// The body as the pieces of a wooden artist's mannequin: an egg head on a neck peg, a barrel
// chest, a belly ball, a pelvis block, and tapered limb segments strung between ball joints.
// Each piece is the outline stretched around a few spheres, given in view space as
// [x, y, z, radius]; a piece made of a single sphere is a ball joint. `j` holds view-space joints.
function bodyParts(j) {
    function ball(p, r) { return [p[0], p[1], p[2], r] }
    function between(a, b, t) { return lerp(j[a], j[b], t) }
    // A limb segment from joint a to joint b, stopping short of both so the ball joints show.
    function segment(a, ra, b, rb) { return [ball(between(a, b, 0.12), ra), ball(between(a, b, 0.88), rb)] }

    var acrossShoulders = unit(sub(j.shoulderL, j.shoulderR))
    var acrossHips = unit(sub(j.hipL, j.hipR))
    function beside(p, across, side, reach) { return add(p, scale(across, side * reach)) }

    var chestTop = between("waist", "chest", 0.80), chestBottom = between("waist", "chest", 0.36)
    var pelvisTop = between("pelvis", "waist", 0.45), crotch = lerp(j.hipL, j.hipR, 0.5)
    var parts = [
        [ball(beside(chestTop, acrossShoulders, 1, 0.42), 0.29), ball(beside(chestTop, acrossShoulders, -1, 0.42), 0.29),
         ball(beside(chestBottom, acrossShoulders, 1, 0.24), 0.26), ball(beside(chestBottom, acrossShoulders, -1, 0.24), 0.26)],
        [ball(j.waist, 0.26)],
        [ball(beside(pelvisTop, acrossHips, 1, 0.24), 0.26), ball(beside(pelvisTop, acrossHips, -1, 0.24), 0.26),
         ball(crotch, 0.22)],
        [ball(j.chest, 0.13), ball(j.neck, 0.12)],
        [ball(between("neck", "head", 0.60), 0.40), ball(lerp(between("neck", "head", 0.25), j.nose, 0.35), 0.27)]
    ]
    SIDES.forEach(function (s) {
        parts.push(
            segment("shoulder" + s, 0.17, "elbow" + s, 0.14),
            segment("elbow" + s, 0.14, "wrist" + s, 0.10),
            [ball(between("wrist" + s, "hand" + s, 0.30), 0.09), ball(between("wrist" + s, "hand" + s, 0.78), 0.13)],
            segment("hip" + s, 0.26, "knee" + s, 0.19),
            [ball(between("knee" + s, "ankle" + s, 0.12), 0.17), ball(between("knee" + s, "ankle" + s, 0.32), 0.19),
             ball(between("knee" + s, "ankle" + s, 0.90), 0.11)],
            [ball(j["ankle" + s], 0.11), ball(j["toe" + s], 0.10)],
            [ball(j["shoulder" + s], 0.19)],
            [ball(j["elbow" + s], 0.15)],
            [ball(j["wrist" + s], 0.10)],
            [ball(j["hip" + s], 0.25)],
            [ball(j["knee" + s], 0.19)],
            [ball(j["ankle" + s], 0.12)])
    })
    return parts
}

// Convex outline around circles [x, y, r], as a polygon (Andrew's monotone chain).
function outline(circles) {
    var STEPS = 24
    var pts = []
    circles.forEach(function (c) {
        for (var i = 0; i < STEPS; ++i) {
            var a = 2 * Math.PI * i / STEPS
            pts.push([c[0] + c[2] * Math.cos(a), c[1] + c[2] * Math.sin(a)])
        }
    })
    if (circles.length === 1) return pts
    pts.sort(function (p, q) { return p[0] - q[0] || p[1] - q[1] })
    function turn(o, a, b) { return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]) }
    function halfHull(points) {
        var h = []
        points.forEach(function (p) {
            while (h.length >= 2 && turn(h[h.length - 2], h[h.length - 1], p) <= 0) h.pop()
            h.push(p)
        })
        h.pop()
        return h
    }
    return halfHull(pts).concat(halfHull(pts.slice().reverse()))
}

// Everything needed to draw or hit-test the pose in `frame`:
//   shapes   polygons in pixels, farthest first, so painting in order hides what is behind
//   handles  { name: [x, y] } pixel position of each grabbable joint
function scene(pose, frame) {
    var s = frame.scale
    var world = worldJoints(pose)
    var view = {}
    Object.keys(world).forEach(function (n) { view[n] = toView(sub(world[n], CENTER), pose) })
    function px(x, y) { return [frame.x + x * s, frame.y - y * s] }

    var shapes = bodyParts(view).map(function (balls) {
        var depth = balls.reduce(function (sum, b) { return sum + b[2] }, 0) / balls.length
        if (balls.length === 1) depth += BALL_JOINT_LIFT
        var circles = balls.map(function (b) { var p = px(b[0], b[1]); return [p[0], p[1], b[3] * s] })
        return { depth: depth, points: outline(circles) }
    }).sort(function (a, b) { return a.depth - b.depth })
      .map(function (shape) { return shape.points })

    var handles = {}
    HANDLES.forEach(function (n) { handles[n] = px(view[n][0], view[n][1]) })
    return { shapes: shapes, handles: handles }
}

// The handle nearest to pixel (x, y) within `reach` pixels, or "".
function handleAt(handles, x, y, reach) {
    var best = "", bestDist = reach
    Object.keys(handles).forEach(function (n) {
        var d = Math.sqrt(Math.pow(handles[n][0] - x, 2) + Math.pow(handles[n][1] - y, 2))
        if (d < bestDist) { best = n; bestDist = d }
    })
    return best
}

// ─── Drawing ────────────────────────────────────────────────────────

// Paint onto an HTML-style 2D canvas context, as outlines only: the inside of every piece is
// left see-through so the page shows, while nearer pieces still hide the lines of those behind.
// `look`: { color, line, dot, selected } with the outline colour and width, the handle radius
// (0 hides the handles) and the selected joint's name.
function draw(ctx, w, h, sc, look) {
    ctx.clearRect(0, 0, w, h)
    ctx.lineJoin = "round"
    ctx.lineWidth = look.line
    ctx.strokeStyle = look.color
    sc.shapes.forEach(function (points) {
        ctx.beginPath()
        points.forEach(function (p, i) { if (i) ctx.lineTo(p[0], p[1]); else ctx.moveTo(p[0], p[1]) })
        ctx.closePath()
        ctx.globalCompositeOperation = "destination-out"   // rub out whatever this piece covers
        ctx.fill()
        ctx.globalCompositeOperation = "source-over"
        ctx.stroke()
    })
    if (!look.dot) return
    Object.keys(sc.handles).forEach(function (n) {
        var p = sc.handles[n]
        var picked = n === look.selected
        ctx.beginPath()
        ctx.arc(p[0], p[1], look.dot * (picked ? 1.7 : 1), 0, 2 * Math.PI)
        ctx.fillStyle = picked ? "#ffffff" : "#000000"
        ctx.fill()
        ctx.strokeStyle = "#000000"
        ctx.stroke()
        if (!picked) return
        ctx.beginPath()
        ctx.arc(p[0], p[1], look.dot * 0.8, 0, 2 * Math.PI)
        ctx.fillStyle = "#000000"
        ctx.fill()
    })
}
