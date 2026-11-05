#!/usr/bin/env python3
"""Generate a one-off QMD patch that copies xochitl's QML sources to the tablet's disk.

Why: firmware 3.x ships its UI as Qt resources inside the xochitl binary, and there is
no maintained extractor. XOVI's hashtab lists every resource path, and with
QML_XHR_ALLOW_FILE_READ/WRITE=1 QML can read qrc: files and write file: URLs.

Usage:
  scp root@10.11.99.1:/home/root/xovi/exthome/qt-resource-rebuilder/hashtab /tmp/hashtab
  python3 tools/make_dump_qmd.py /tmp/hashtab > dump.qmd

Then install dump.qmd, restart xochitl, open any notebook, and copy /home/root/qmldump back.
The dumped files are reMarkable's code: keep them out of the public repo (qml-dump/ is gitignored).
"""
import json
import struct
import sys

HOOK_FILE = "/qml/common/SceneSelectionHandler.qml"   # root: Item#selectionRoot
OUT_DIR = "/home/root/qmldump"


def hashtab_paths(path):
    d = open(path, "rb").read()
    i, out = 0, set()
    while i + 12 <= len(d):
        _h, n = struct.unpack(">QI", d[i:i + 12])
        i += 12
        s = d[i:i + n].decode("utf-8", "replace")
        i += n
        if "/" in s and s.endswith((".qml", ".js", ".mjs")):
            out.add("/" + s.lstrip("/"))
    return sorted(out)


def main():
    paths = hashtab_paths(sys.argv[1])
    print(f"""; Temporary: dumps xochitl QML sources to {OUT_DIR}. Remove after use.
AFFECT {HOOK_FILE}
    TRAVERSE Item#selectionRoot
        LOCATE AFTER ALL
        INSERT {{
            Item {{
                id: qmlDumper
                property var paths: {json.dumps(paths)}
                property int idx: 0
                property var failed: []
                function put(name, body) {{
                    var w = new XMLHttpRequest()
                    w.open("PUT", "file://{OUT_DIR}/" + name)
                    w.send(body)
                }}
                function next() {{
                    if (idx >= paths.length) {{
                        put("_done.txt", "ok " + paths.length + " failed " + failed.length + "\\n" + failed.join("\\n"))
                        return
                    }}
                    var p = paths[idx]
                    var r = new XMLHttpRequest()
                    r.onreadystatechange = function() {{
                        if (r.readyState !== XMLHttpRequest.DONE) return
                        if (r.responseText && r.responseText.length > 0)
                            put(p.substring(1).split("/").join("__"), r.responseText)
                        else
                            failed.push(p)
                        idx++
                        next()
                    }}
                    r.open("GET", "qrc:" + p)
                    r.send()
                }}
                Component.onCompleted: {{
                    console.warn("qmlDumper: started")
                    put("_started.txt", "started")
                    var marker = new XMLHttpRequest()
                    marker.open("GET", "file://{OUT_DIR}/_done.txt")
                    marker.onreadystatechange = function() {{
                        if (marker.readyState !== XMLHttpRequest.DONE) return
                        if (!marker.responseText) next()
                    }}
                    marker.send()
                }}
            }}
        }}
    END TRAVERSE
END AFFECT""")


if __name__ == "__main__":
    main()
