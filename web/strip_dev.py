#!/usr/bin/env python3
"""Web build only: empties the developer tools (tests, stills tools, probes, loggers) in build/web-src.

Phones loaded ~120 of these scripts for nothing: the layers preload them, and they only do anything with a dev flag.
Every loaded script costs memory for the whole session. The file, its class, constants, variables and function
signatures stay, so everything that names them still compiles; the function bodies go, and so do the per-frame callbacks.

    python3 web/strip_dev.py build/web-src            empty them
    python3 web/strip_dev.py --trace <project copy>   dev: the same, but each emptied function prints "[devcall] file func"
                                                      the first time it is called (a normal game should only show _ready,
                                                      _process and the like of the scripts/systems tests, which wait for a flag)
Only files named like a dev tool are touched, never anything on KEEP. A function a game script could call (its name
appears in a game script that names the file) keeps its body, and so does everything that function calls.
"""
import pathlib, re, sys

NAMES = re.compile(r"_(test|tests|shots?|stills?|probe|log|logger|bench|census|lineup|sheet|tour)\.gd$")
# used by web/memtest.js runs on a phone build, or shown to players
KEEP = {"zz_enemy_test.gd", "bench_screen.gd"}
FRAME = {"_process", "_physics_process", "_input", "_unhandled_input", "_unhandled_key_input", "_shortcut_input", "_draw"}
NODE = FRAME | {"_ready", "_enter_tree", "_exit_tree", "_notification"}   # called by the engine only
ZERO = {"int": "0", "float": "0.0", "bool": "false", "String": '""', "StringName": '&""', "NodePath": 'NodePath("")',
        "Array": "[]", "Dictionary": "{}", "Variant": "null"}
VALUE = {"Vector2", "Vector2i", "Vector3", "Vector3i", "Vector4", "Vector4i", "Color", "Transform3D", "Transform2D", "Basis",
         "Quaternion", "AABB", "Plane", "Rect2", "Rect2i", "Projection", "RID", "Callable", "Signal"}
FUNC = re.compile(r"^(\t*)(static )?func\s+(\w+)\s*\(")


def header_end(src, i):
    """index just past the ':' that ends the function header starting at i (skips strings, brackets, comments)"""
    depth = 0
    while i < len(src):
        c = src[i]
        if c in "\"'":
            q = c
            i += 1
            while src[i] != q:
                i += 2 if src[i] == "\\" else 1
        elif c == "#":
            i = src.index("\n", i)
        elif c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        elif c == ":" and depth == 0:
            return i + 1
        i += 1
    raise ValueError("no end of header")


def default(header):
    m = re.search(r"->\s*([\w.]+)", header[header.rfind(")"):])
    if not m:
        return "return null"
    t = m[1]
    if t == "void":
        return "pass"
    if t in ZERO:
        return "return " + ZERO[t]
    if t in VALUE or t.startswith("Packed"):
        return "return %s()" % t
    return "return null"


def functions(src):
    """(start, header end, body end, indent, name) of each function whose body is on its own lines"""
    pos = [0]
    for l in src.split("\n"):
        pos.append(pos[-1] + len(l) + 1)
    lines = src.split("\n")
    n = 0
    in_str = False
    while n < len(lines):
        l = lines[n]
        if in_str or l.count('"""') % 2:
            in_str = in_str ^ (l.count('"""') % 2 == 1)
            n += 1
            continue
        m = FUNC.match(l)
        if not m:
            n += 1
            continue
        he = header_end(src, pos[n] + m.end(3) - 0)
        eol = src.index("\n", he) if "\n" in src[he:] else len(src)
        rest = src[he:eol].strip()
        k = next(i for i in range(n, len(lines)) if pos[i + 1] > eol) + 1
        if rest and not rest.startswith("#"):
            n = k   # one-line body: leave it
            continue
        ind = len(m[1])
        last = k
        ms = False
        while k < len(lines):
            b = lines[k]
            if not ms and b.strip() and not b.strip().startswith("#") and len(b) - len(b.lstrip("\t")) <= ind:
                break
            if b.count('"""') % 2:
                ms = not ms
            if b.strip() and (ms or len(b) - len(b.lstrip("\t")) > ind):
                last = k + 1
            k += 1
        yield pos[n], he, pos[last] if last < len(lines) else len(src), m[1], m[3]
        n = last


def main():
    trace = "--trace" in sys.argv
    root = pathlib.Path([a for a in sys.argv[1:] if not a.startswith("--")][0]) / "scripts"
    dev, game = {}, {}
    for f in sorted(root.rglob("*.gd")):
        (dev if NAMES.search(f.name) and f.name not in KEEP else game)[f] = f.read_text(encoding="utf-8")
    funcs = {f: list(functions(src)) for f, src in dev.items()}
    # what each dev script is known by: its file name, and its class_name if it has one
    known = {}
    for f, src in dev.items():
        m = re.search(r"^class_name\s+(\w+)", src, re.M)
        known[f] = re.compile(re.escape("/" + f.name) + (r"|\b%s\b" % m[1] if m else ""))

    def words(text):
        return set(re.findall(r"\w+", text))

    # the words that can call into each dev script: all of any game script that names it, and its own top-level code
    calls = {f: set() for f in dev}
    for src in game.values():
        named = [f for f in dev if f.name in src or known[f].search(src)]
        if named:
            w = words(src)
            for f in named:
                calls[f] |= w
    for f, src in dev.items():
        at = 0
        for a, he, b, _ind, _name in funcs[f]:
            calls[f] |= words(src[at:a])
            at = b
        calls[f] |= words(src[at:])
    # a function that stays keeps what it calls, in its own script and in the dev scripts that script names
    links = {f: [g for g in dev if g != f and known[g].search(src)] for f, src in dev.items()}
    stay = {f: set() for f in dev}
    todo = list(dev)
    while todo:
        f = todo.pop()
        for n, (a, he, b, _ind, name) in enumerate(funcs[f]):
            if n in stay[f] or name in NODE or (name not in calls[f] and name != "_init"):
                continue
            stay[f].add(n)
            w = words(dev[f][he:b])
            for g in [f] + links[f]:
                if not w <= calls[g]:
                    calls[g] |= w
                    todo.append(g)

    files = cut = kept = 0
    for f, src in dev.items():
        out, at = [], 0
        for n, (a, he, b, ind, name) in enumerate(funcs[f]):
            if n in stay[f]:
                kept += 1
                continue
            out.append(src[at:a])
            at = b
            if name in FRAME and not trace:
                continue
            say = ""
            if trace:
                key = "dc_%s_%s" % (re.sub(r"\W", "_", f.stem), name)
                say = ('%s\tif not Engine.has_meta(&"%s"): Engine.set_meta(&"%s", 1); print("[devcall] %s %s")\n'
                       % (ind, key, key, f.relative_to(root), name))
            out.append(src[a:he] + "\n" + say + ind + "\t" + default(src[a:he]) + "\n")
        new = "".join(out) + src[at:]
        if new != src:
            files += 1
            cut += len(src) - len(new)
            f.write_text(new, encoding="utf-8")
    print("emptied %d dev scripts, %d KB of source out, %d of their functions stay" % (files, cut // 1000, kept))


main()
