"""Build Juice Ronin without Rojo:  python tools/build.py  -> build/JuiceRonin.rbxlx
Layout (file -> instance):
  src/ReplicatedStorage/JuiceRonin/X.luau          -> ReplicatedStorage.JuiceRonin.X (ModuleScript)
  src/ReplicatedStorage/JuiceRonin/Scenes/X.luau   -> ReplicatedStorage.JuiceRonin.Scenes.X
  src/ServerScriptService/X.server.luau            -> ServerScriptService.X (Script)
  src/StarterPlayerScripts/X.client.luau           -> StarterPlayer.StarterPlayerScripts.X (LocalScript)
"""
import glob, os, subprocess, sys
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")
LUAU = "C:/Dev/VoxelWorld/tools/bin/luau.exe"
ref = 0


def item(cls, name, children="", source=None, props=""):
    global ref
    ref += 1
    p = f'<string name="Name">{escape(name)}</string>' + props
    if source is not None:
        assert "]]>" not in source, name
        p += f'<ProtectedString name="Source"><![CDATA[{source}]]></ProtectedString>'
    return f'<Item class="{cls}" referent="RBX{ref}"><Properties>{p}</Properties>{children}</Item>'


def script(path):
    base = os.path.basename(path)[:-5]
    src = open(path, encoding="utf-8").read()
    if base.endswith(".server"):
        return item("Script", base[:-7], source=src)
    if base.endswith(".client"):
        return item("LocalScript", base[:-7], source=src)
    return item("ModuleScript", base, source=src)


def folder(rel):
    return "".join(script(p) for p in sorted(glob.glob(os.path.join(SRC, rel, "*.luau"))))


def check():
    """Syntax-check every script with luau.exe (wrapped in an uncalled function: compiles, runs nothing)."""
    files = glob.glob(os.path.join(SRC, "**", "*.luau"), recursive=True)
    tmp = os.path.join(ROOT, "build", "_check.luau")
    os.makedirs(os.path.dirname(tmp), exist_ok=True)
    ok = True
    for f in files:
        open(tmp, "w", encoding="utf-8").write("local _ = function(...)\n" + open(f, encoding="utf-8").read() + "\nend\n")
        r = subprocess.run([LUAU, tmp], capture_output=True, text=True, encoding="utf-8", errors="replace")
        if r.returncode != 0:
            ok = False
            print("FAIL", f, "(line numbers +1)", (r.stderr or r.stdout)[:400])
    print("syntax ok" if ok else "syntax errors")
    return ok


def place():
    jr = folder("ReplicatedStorage/JuiceRonin") + item("Folder", "Scenes", folder("ReplicatedStorage/JuiceRonin/Scenes"))
    return (
        '<roblox version="4">'
        + item("Workspace", "Workspace", props='<bool name="StreamingEnabled">false</bool>')
        + item("Lighting", "Lighting", props='<token name="Technology">2</token>')
        + item("Players", "Players", props='<bool name="CharacterAutoLoads">false</bool>')
        + item("ReplicatedStorage", "ReplicatedStorage", item("Folder", "JuiceRonin", jr))
        + item("ServerScriptService", "ServerScriptService", folder("ServerScriptService"))
        + item("StarterPlayer", "StarterPlayer", item("StarterPlayerScripts", "StarterPlayerScripts", folder("StarterPlayerScripts")))
        + "</roblox>"
    )


def main():
    ok = check()
    out = os.path.join(ROOT, "build", "JuiceRonin.rbxlx")
    open(out, "w", encoding="utf-8").write(place())
    print("wrote", out)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
