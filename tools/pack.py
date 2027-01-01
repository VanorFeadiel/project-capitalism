"""Copies source/ into the mod folder ProjectCapitalism and checks the texts. The generated map data is kept as it is:
run this alone after changing code or texts, and make_mod.py after changing the map, the prices or currency.txt."""
import pathlib, shutil, json, re
ROOT = pathlib.Path(__file__).parent.parent; SRC, OUT = ROOT / "source", ROOT / "ProjectCapitalism"
DATA = OUT / "42/media/lua/shared/ProjectCapitalism_Data.lua"
def pack(data=None):
    data = data if data is not None else DATA.read_text("utf8"); base = OUT / "42"
    if OUT.exists(): shutil.rmtree(OUT)
    for p in SRC.rglob("*"):
        r = p.relative_to(SRC)
        if p.is_file() and r.parts[0] in ("lua", "media"):
            t = base / "media" / (r if r.parts[0] == "lua" else pathlib.Path(*r.parts[1:])); t.parent.mkdir(parents=True, exist_ok=True); shutil.copy(p, t)
    DATA.parent.mkdir(parents=True, exist_ok=True); DATA.write_text(data, "utf8", newline="\n")
    texts = {l: json.loads((SRC / "text" / f"{l}.json").read_text("utf8")) for l in ("EN", "FR")}
    for lang, t in texts.items():
        d = base / "media/lua/shared/Translate" / lang; d.mkdir(parents=True, exist_ok=True)
        for f in t: (d / f"{f}.json").write_text(json.dumps(t[f], ensure_ascii=False, indent=4), "utf8")
    a, b = texts["EN"], texts["FR"]
    for f in a: assert set(a[f]) == set(b[f]), "texts differ: %s" % (set(a[f]) ^ set(b[f]))
    code = "".join(p.read_text("utf8") for p in (SRC / "lua").rglob("*.lua")); used = set(re.findall(r"IGUI_PC_\w+", code))
    miss = {u for u in used if u not in a["IG_UI"] and not u.endswith("_")}; assert not miss, miss
    idle = {k for k in a["IG_UI"] if k not in used and not k.startswith("IGUI_PC_Kind_")}; assert not idle, "texts never used: %s" % idle
    shutil.copy(SRC / "mod.info", base / "mod.info"); shutil.copy(SRC / "poster.png", base / "poster.png"); shutil.copy(SRC / "icon.png", base / "icon.png")
    (OUT / "common").mkdir(); (OUT / "common/readme.txt").write_text("Files for all game versions go here. This mod has none.\n")
if __name__ == "__main__": pack(); print("packed")
