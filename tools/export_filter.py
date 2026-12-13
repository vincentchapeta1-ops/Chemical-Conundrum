"""Keeps the web export small: leaves models the game never loads out of it.

The game loads models by name in code (for example Models.instance("retro/wall")),
so Godot can't tell which ones are used. This script looks for those names in
scripts/*.gd and writes every other .glb into the exclude filter in
export_presets.cfg.

Run it from the project folder after you start using a new model:
    python3 tools/export_filter.py
"""
import glob
import os
import re

KITS = {
    "town": "assets/kenney/GLB format/",
    "retro": "assets/kenney/GLB format Retro/",
    "furniture": "assets/kenney/GLTF format/",
    "kaykit": "assets/kaykit/",
}
ALWAYS = ["tests/*", "tools/*", "assets/fonts/*.txt"]
# The loose copy of the Mage's texture (the model has its own copy inside).
ALWAYS += ["assets/kaykit/mage_texture.png"]


def main():
    source = "".join(open(f, encoding="utf-8").read() for f in glob.glob("scripts/*.gd"))
    used = {KITS[k] + name + ".glb" for k, name in re.findall(r'"(%s)/([A-Za-z0-9_-]+)"' % "|".join(KITS), source)}
    unused = [g for d in KITS.values() for g in sorted(glob.glob(d + "*.glb")) if g not in used]
    line = 'exclude_filter="%s"' % ",".join(ALWAYS + unused)
    cfg = open("export_presets.cfg", encoding="utf-8").read()
    cfg = re.sub(r'^exclude_filter=".*"$', lambda _: line, cfg, count=1, flags=re.M)
    open("export_presets.cfg", "w", encoding="utf-8").write(cfg)
    print("%d models used, %d left out of the export" % (len(used), len(unused)))


if __name__ == "__main__":
    os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
    main()
