"""Push src/*.luau into the Juice Ronin place already open in Studio (Edit mode), no new window.
  python tools/studio_sync.py            -> build/steps.json
  set STUDIO_MATCH=JuiceRonin.rbxlx & python C:/Dev/RobloxUIKit/tools/studio_mcp.py seq build/steps.json
Optional extra steps (JSON list) as argv[1] are appended (e.g. play + capture)."""
import glob, json, os, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "src")

code = ["""local function ensure(parent, name, class)
	local o = parent:FindFirstChild(name)
	if o and o.ClassName ~= class then o:Destroy(); o = nil end
	if not o then o = Instance.new(class); o.Name = name; o.Parent = parent end
	return o
end
local RS, SSS = game:GetService('ReplicatedStorage'), game:GetService('ServerScriptService')
local SPS = game:GetService('StarterPlayer'):FindFirstChildOfClass('StarterPlayerScripts')
local JR = ensure(RS, 'JuiceRonin', 'Folder')
local Scenes = ensure(JR, 'Scenes', 'Folder')"""]


def push(path, parent):
    base = os.path.basename(path)[:-5]
    cls, name = "ModuleScript", base
    if base.endswith(".server"):
        cls, name = "Script", base[:-7]
    elif base.endswith(".client"):
        cls, name = "LocalScript", base[:-7]
    src = open(path, encoding="utf-8").read()
    eq = "=" * 6
    assert f"]{eq}]" not in src, path
    code.append(f'ensure({parent}, "{name}", "{cls}").Source = [{eq}[{src}]{eq}]')


for p in sorted(glob.glob(os.path.join(SRC, "ReplicatedStorage", "JuiceRonin", "*.luau"))):
    push(p, "JR")
for p in sorted(glob.glob(os.path.join(SRC, "ReplicatedStorage", "JuiceRonin", "Scenes", "*.luau"))):
    push(p, "Scenes")
for p in sorted(glob.glob(os.path.join(SRC, "ServerScriptService", "*.luau"))):
    push(p, "SSS")
for p in sorted(glob.glob(os.path.join(SRC, "StarterPlayerScripts", "*.luau"))):
    push(p, "SPS")
code.append("return 'synced'")

steps = [["execute_luau", {"code": "\n".join(code), "datamodel_type": "Edit"}]]
if len(sys.argv) > 1:
    steps += json.loads(sys.argv[1])
out = os.path.join(ROOT, "build", "steps.json")
json.dump(steps, open(out, "w", encoding="utf-8"))
print("wrote", out, "size", sum(len(c) for c in code))
