#!/usr/bin/env python3
"""Play Asset Delivery for the Android App Bundle (wave 140). Nothing here compresses, scales or drops an asset: files are only sorted into packs.

Google Play limits the BASE module of an AAB to 200 MB. Asset packs do not count toward it: each may be 1.5 GB, and all install-time packs together 4 GB.
Godot 4.6 already writes the whole project into one install-time pack (`assetPackInstallTime`) when it exports an AAB, so the base module holds the engine
only. One pack stops at 1.5 GB, and the game is planned at 2 GB and more, so this tool sorts the exported files into several install-time packs by the
rules of asset_packs.json (textures, models, audio, world data) and opens a further pack by itself whenever one fills up.
Install-time packs arrive with the app and are read through the same Android AssetManager as the base, so `res://` paths work unchanged and the game needs
no download screen and no INTERNET permission. Fast-follow and on-demand packs need the Play Core library at run time, which the game does not carry: the
tool refuses them instead of building a bundle whose files cannot be found.

  asset_packs.py install <android/build>   patch the Godot Gradle template (after tools/install_android_template.sh, before the export)
  asset_packs.py split <android/build>     sort the exported files into the packs (Gradle runs this by itself when it reads settings.gradle)
  asset_packs.py check <file.aab>          fail when the base module or a pack of a built bundle is over Play's limits
  asset_packs.py plan [--json]             estimate the packs from the current import (run tools/import.sh first)
Use: python3 -I godot/tools/release/asset_packs.py ...   Test: godot/tests/test_w140_store.gd
"""
import fnmatch, glob, json, os, re, shutil, sys, zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
MB = 1048576
MARKER = "qt_asset_pack.marker"                    # a pack module made by this tool carries this file; settings.gradle includes every folder that has one
TOOL_DIR = "qt_asset_packs"                        # copy of this tool inside android/build, so the Gradle project does not depend on where the repository is
BEGIN, END = "// >>> quantum asset packs", "// <<< quantum asset packs"
ASSET_PACKS_LINE = 'assetPacks = [":assetPackInstallTime"]'
PHONE = (".etc2.ctex", ".astc.ctex", ".ctex", ".sample", ".oggvorbisstr", ".mp3str", ".scn", ".res", ".fontdata", ".mesh")
DESKTOP_ONLY = (".s3tc.ctex", ".bptc.ctex")
SETTINGS_SNIPPET = """%s (tools/release/asset_packs.py install). Do not edit: the install step rewrites it.
// Godot has written the exported project into assetPackInstallTime/src/main/assets before it starts Gradle. Sort it into the packs now, then include them.
def qtSplit = ["python3", "-I", new File(settingsDir, "%s/asset_packs.py").path, "split", settingsDir.path].execute()
def qtOut = new StringBuilder()
def qtErr = new StringBuilder()
qtSplit.waitForProcessOutput(qtOut, qtErr)
print qtOut
if (qtSplit.exitValue() != 0) { throw new GradleException("asset pack split failed:\\n" + qtOut + qtErr) }
gradle.ext.qtAssetPacks = []
settingsDir.eachDir { d -> if (new File(d, "%s").exists()) { include ":" + d.name; gradle.ext.qtAssetPacks << (":" + d.name) } }
%s
""" % (BEGIN, TOOL_DIR, MARKER, END)
PACK_GRADLE = """plugins {
    id 'com.android.asset-pack'
}

assetPack {
    packName = "%s" // Directory name for the asset pack
    dynamicDelivery {
        deliveryType = "%s" // Delivery mode
    }
}
"""


class Fail(Exception):
    pass


def load_config(path=None):
    cfg = json.load(open(path or os.path.join(HERE, "asset_packs.json"), encoding="utf-8"))
    names = set()
    for p in cfg["packs"]:
        if not re.match(r"^[A-Za-z][A-Za-z0-9_]*$", p["name"]) or p["name"] == cfg["godot_pack"] or p["name"] in names:
            raise Fail("asset_packs.json: pack name '%s' must be unique letters, digits and underscores (Play's rule), and not the engine's pack" % p["name"])
        names.add(p["name"])
        if p.get("delivery", "install-time") != "install-time":
            raise Fail("asset_packs.json: pack '%s' asks for %s delivery. Only install-time packs are read through res:// with no extra code; fast-follow and "
                       "on-demand need the Play Core library in the game (and the INTERNET permission), which it does not have. See docs/RELEASE.md section 11."
                       % (p["name"], p["delivery"]))
        if not p.get("include"):
            raise Fail("asset_packs.json: pack '%s' has no include patterns" % p["name"])
    if cfg["fill_mb"] > cfg["limits_mb"]["asset_pack"]:
        raise Fail("asset_packs.json: fill_mb is above the pack limit")
    return cfg


def pack_of(cfg, src):
    """The configured pack a source path (relative to res://) belongs to, or None for the engine's own pack."""
    for p in cfg["packs"]:
        if any(fnmatch.fnmatch(src, pat) for pat in p["include"]):
            return p["name"]
    return None


def remap_targets(import_file):
    """The res://-relative files an exported or source .import file points at."""
    try:
        text = open(import_file, encoding="utf-8", errors="replace").read()
    except OSError:
        return []
    out = re.findall(r'^path(?:\.[\w]+)?="res://([^"]+)"', text, re.M)
    m = re.search(r"^dest_files=\[(.*)\]", text, re.M)
    if m:
        out += re.findall(r'"res://([^"]+)"', m.group(1))
    return sorted(set(out))


def chunk(cfg, name, items):
    """Fill packs of at most fill_mb: name, name2, name3 ... items: [(path, size)] sorted. Returns [(pack name, [(path, size)])]."""
    fill = cfg["fill_mb"] * MB
    out, cur, used = [], [], 0
    for path, size in items:
        if size > cfg["limits_mb"]["asset_pack"] * MB:
            raise Fail("%s is %.0f MB: one file cannot be larger than an asset pack (%d MB)" % (path, size / MB, cfg["limits_mb"]["asset_pack"]))
        if cur and used + size > fill:
            out.append(cur)
            cur, used = [], 0
        cur.append((path, size))
        used += size
    if cur:
        out.append(cur)
    return [(name if i == 0 else "%s%d" % (name, i + 1), c) for i, c in enumerate(out)]


def tree_files(root):
    out = {}
    for d, _dirs, names in os.walk(root):
        for n in names:
            p = os.path.join(d, n)
            out[os.path.relpath(p, root).replace(os.sep, "/")] = os.path.getsize(p)
    return out


def sort_files(cfg, files, read_import):
    """files: {path: size} of one exported tree. read_import(path) gives the targets of a .import file. Returns ({pack: [(path, size)]}, [(path, size)] left)."""
    want = {}
    for path in sorted(files):
        if path.endswith(".import"):
            pk = pack_of(cfg, path[:-7])
            if pk:
                for t in read_import(path):
                    if t in files:
                        want.setdefault(t, pk)
        else:
            pk = pack_of(cfg, path)
            if pk:
                want.setdefault(path, pk)
    by = {}
    for path, pk in sorted(want.items()):
        by.setdefault(pk, []).append((path, files[path]))
    packs = {}
    for p in cfg["packs"]:
        for name, items in chunk(cfg, p["name"], by.get(p["name"], [])):
            packs[name] = items
    left = [(p, s) for p, s in sorted(files.items()) if p not in want]
    return packs, left


def check_sizes(cfg, sizes, base_mb=None):
    """sizes: {pack name: bytes}. Raises Fail when a limit of asset_packs.json is passed."""
    lim = cfg["limits_mb"]
    bad = []
    if base_mb is not None and base_mb > lim["base_module"]:
        bad.append("the base module is %.1f MB, over Play's %d MB" % (base_mb, lim["base_module"]))
    for name, b in sorted(sizes.items()):
        if b > lim["asset_pack"] * MB:
            hint = " (add a rule to asset_packs.json for what it holds)" if name == cfg["godot_pack"] else ""
            bad.append("asset pack %s is %.1f MB, over Play's %d MB%s" % (name, b / MB, lim["asset_pack"], hint))
    total = sum(sizes.values())
    if total > lim["install_time_total"] * MB:
        bad.append("the install-time packs are %.1f MB together, over Play's %d MB: the rest must become fast-follow packs, which need the Play Core "
                   "library in the game (docs/RELEASE.md section 11)" % (total / MB, lim["install_time_total"]))
    if bad:
        raise Fail("; ".join(bad))


def own_packs(build):
    return sorted(d for d in os.listdir(build) if os.path.isfile(os.path.join(build, d, MARKER)))


def cmd_install(build):
    cfg = load_config()
    settings, gradle = os.path.join(build, "settings.gradle"), os.path.join(build, "build.gradle")
    for f in (settings, gradle):
        if not os.path.isfile(f):
            raise Fail("%s not found: run tools/install_android_template.sh first" % f)
    if not os.path.isfile(os.path.join(build, cfg["godot_pack"], "build.gradle")):
        raise Fail("the Gradle template has no %s module: this Godot version exports bundles differently, see docs/RELEASE.md section 11" % cfg["godot_pack"])
    for d in own_packs(build):                                         # packs of an earlier export: a file deleted from the project must not ship
        shutil.rmtree(os.path.join(build, d))
    tool = os.path.join(build, TOOL_DIR)
    os.makedirs(tool, exist_ok=True)
    for f in ("asset_packs.py", "asset_packs.json"):
        shutil.copyfile(os.path.join(HERE, f), os.path.join(tool, f))
    text = open(settings, encoding="utf-8").read()
    text = re.sub(re.escape(BEGIN) + r".*?" + re.escape(END) + r"\n?", "", text, flags=re.S).rstrip("\n") + "\n"
    if "include ':%s'" % cfg["godot_pack"] not in text:
        raise Fail("settings.gradle does not include ':%s': the template changed, see docs/RELEASE.md section 11" % cfg["godot_pack"])
    open(settings, "w", encoding="utf-8").write(text + "\n" + SETTINGS_SNIPPET)
    g = open(gradle, encoding="utf-8").read()
    patched = ASSET_PACKS_LINE + " + gradle.ext.qtAssetPacks"
    if patched not in g:
        if g.count(ASSET_PACKS_LINE) != 1:
            raise Fail("build.gradle has no single '%s' line: the template changed, see docs/RELEASE.md section 11" % ASSET_PACKS_LINE)
        open(gradle, "w", encoding="utf-8").write(g.replace(ASSET_PACKS_LINE, patched))
    print("asset packs: Gradle template patched (%s); packs: %s" % (build, ", ".join(p["name"] for p in cfg["packs"])))


def cmd_split(build):
    cfg = load_config(os.path.join(HERE, "asset_packs.json"))
    src = os.path.join(build, cfg["godot_pack"], "src", "main", "assets")
    files = tree_files(src) if os.path.isdir(src) else {}
    if not files:                                                      # an APK build (assets live in the base) or nothing exported yet: no packs
        for d in own_packs(build):
            shutil.rmtree(os.path.join(build, d))
        print("asset packs: nothing exported into %s, no packs" % cfg["godot_pack"])
        return
    packs, left = sort_files(cfg, files, lambda p: remap_targets(os.path.join(src, p)))
    # Gradle can read settings.gradle more than once in one export: files already moved by an earlier pass stay where they are, and a pack keeps its number.
    have = {d: tree_files(os.path.join(build, d, "src", "main", "assets")) for d in own_packs(build)}
    sizes = {d: sum(f.values()) for d, f in have.items()}
    fill = cfg["fill_mb"] * MB
    for p in cfg["packs"]:
        items = [it for name, its in packs.items() if re.sub(r"\d+$", "", name) == p["name"] for it in its]
        n = 1
        for path, size in items:
            while True:
                name = p["name"] if n == 1 else "%s%d" % (p["name"], n)
                if sizes.get(name, 0) == 0 or sizes[name] + size <= fill:
                    break
                n += 1
            mod = os.path.join(build, name)
            dst = os.path.join(mod, "src", "main", "assets", path)
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            if not os.path.isfile(os.path.join(mod, MARKER)):
                open(os.path.join(mod, "build.gradle"), "w", encoding="utf-8").write(PACK_GRADLE % (name, p.get("delivery", "install-time")))
                open(os.path.join(mod, MARKER), "w", encoding="utf-8").write("made by tools/release/asset_packs.py\n")
            os.replace(os.path.join(src, path), dst)
            sizes[name] = sizes.get(name, 0) + size
    sizes[cfg["godot_pack"]] = sum(s for _p, s in left)
    for name in sorted(sizes):
        print("asset packs: %-22s %8.1f MB" % (name, sizes[name] / MB))
    check_sizes(cfg, sizes)


def cmd_check(aab):
    cfg = load_config()
    if not os.path.isfile(aab):
        raise Fail("%s not found" % aab)
    mods, delivery, in_base = {}, {}, []
    with zipfile.ZipFile(aab) as z:
        for i in z.infolist():
            top, _, rest = i.filename.partition("/")
            if not rest or top in ("BUNDLE-METADATA", "META-INF"):
                continue
            mods[top] = mods.get(top, 0) + i.file_size                 # the unpacked size: never smaller than what Play counts, so a pass here is a pass there
            if top == "base" and (rest.startswith("assets/.godot/") or rest == "assets/project.binary"):
                in_base.append(rest)                                   # the exported project: it belongs in an asset pack, never in the base
            if rest == "manifest/AndroidManifest.xml":
                raw = z.read(i)
                delivery[top] = next((d for d in ("install-time", "fast-follow", "on-demand") if d.encode() in raw), "")
    if "base" not in mods:
        raise Fail("%s has no base module: not an Android App Bundle" % aab)
    packs = {m: b for m, b in mods.items() if m != "base"}
    print("bundle %s" % os.path.basename(aab))
    print("  %-24s %8.1f MB  (limit %d MB)" % ("base module", mods["base"] / MB, cfg["limits_mb"]["base_module"]))
    for m in sorted(packs):
        print("  %-24s %8.1f MB  %s (limit %d MB)" % (m, packs[m] / MB, delivery.get(m, "") or "asset pack", cfg["limits_mb"]["asset_pack"]))
    bad = [m for m in sorted(packs) if delivery.get(m, "install-time") not in ("install-time", "")]
    if bad:
        raise Fail("asset pack(s) %s are not install-time: the game cannot read them (no Play Core library)" % ", ".join(bad))
    if not packs:
        raise Fail("the bundle has no asset pack: the whole game sits in the base module (%.1f MB). Build it with tools/export_android.sh aab" % (mods["base"] / MB))
    if in_base:
        raise Fail("%d game file(s) sit in the base module (first: %s): they count toward Play's %d MB base limit and exist twice when a pack holds them "
                   "too. Build the bundle with tools/export_android.sh aab" % (len(in_base), in_base[0], cfg["limits_mb"]["base_module"]))
    check_sizes(cfg, packs, mods["base"] / MB)
    print("  OK: base module and %d asset pack(s) are inside Play's limits" % len(packs))


def cmd_plan(as_json):
    cfg = load_config()
    root = os.path.normpath(os.path.join(HERE, "..", ".."))
    ex = []
    for m in re.finditer(r'^exclude_filter="(.*)"', open(os.path.join(root, "export_presets.cfg"), encoding="utf-8").read(), re.M):
        ex += [p.strip() for p in m.group(1).split(",") if p.strip()]
    files, targets = {}, {}
    for f in glob.glob(os.path.join(root, "**", "*.import"), recursive=True):
        rel = os.path.relpath(f, root).replace(os.sep, "/")
        if any(fnmatch.fnmatch(rel[:-7], p) for p in ex):
            continue
        files[rel] = os.path.getsize(f)
        keep = []
        for t in remap_targets(f):
            p = os.path.join(root, t)
            if t.endswith(PHONE) and not t.endswith(DESKTOP_ONLY) and os.path.exists(p):
                files[t] = os.path.getsize(p)
                keep.append(t)
        targets[rel] = keep
    if not any(t for t in targets.values()):
        raise Fail("the project is not imported: run tools/import.sh first")
    packs, left = sort_files(cfg, files, lambda p: targets.get(p, []))
    sizes = {n: sum(s for _p, s in its) for n, its in packs.items()}
    sizes[cfg["godot_pack"]] = sum(s for _p, s in left)
    if as_json:
        print(json.dumps({"packs_mb": {n: round(b / MB, 1) for n, b in sizes.items()}, "limits_mb": cfg["limits_mb"]}))
    else:
        print("Play Asset Delivery plan from the current import (imported content only; scripts and scenes add a few MB to %s)" % cfg["godot_pack"])
        for n in sorted(sizes):
            print("  %-24s %8.1f MB  install-time (limit %d MB)" % (n, sizes[n] / MB, cfg["limits_mb"]["asset_pack"]))
        print("  %-24s %8.1f MB  (limit %d MB)" % ("all install-time packs", sum(sizes.values()) / MB, cfg["limits_mb"]["install_time_total"]))
        print("  base module: the engine only (about 60-90 MB; limit %d MB). No game file is in it." % cfg["limits_mb"]["base_module"])
    check_sizes(cfg, sizes)


def main(argv):
    try:
        if len(argv) == 3 and argv[1] == "install":
            cmd_install(argv[2])
        elif len(argv) == 3 and argv[1] == "split":
            cmd_split(argv[2])
        elif len(argv) == 3 and argv[1] == "check":
            cmd_check(argv[2])
        elif len(argv) >= 2 and argv[1] == "plan":
            cmd_plan("--json" in argv)
        else:
            print(__doc__)
            return 2
    except Fail as e:
        print("asset packs: FAIL: %s" % e)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
