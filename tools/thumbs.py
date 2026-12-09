"""Optional args: name prefixes to export (default: every shot).
Scale the thumb*.png shots (480x270) x4 with nearest neighbour to 1920x1080 Roblox thumbnails in thumbnails/;
icon*.png shots: crop the 128x128 top-left square and scale x4 to a 512x512 game icon."""
import glob, os, sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "thumbnails")
os.makedirs(OUT, exist_ok=True)
WANT = sys.argv[1:]
def wanted(p): return not WANT or any(os.path.basename(p).startswith(w) for w in WANT)
for p in sorted(glob.glob(os.path.join(ROOT, "tools", "out", "shots", "thumb*.png"))):
    if not wanted(p): continue
    im = Image.open(p).convert("RGB")
    if im.size != (480, 270):
        im = im.resize((480, 270), Image.NEAREST)
    im.resize((1920, 1080), Image.NEAREST).save(os.path.join(OUT, os.path.basename(p)))
    print("wrote", os.path.join(OUT, os.path.basename(p)))
for p in sorted(glob.glob(os.path.join(ROOT, "tools", "out", "shots", "icon_*.png"))):
    if not wanted(p): continue
    im = Image.open(p).convert("RGB")
    if im.size != (480, 270):
        im = im.resize((480, 270), Image.NEAREST)
    im.crop((0, 0, 128, 128)).resize((512, 512), Image.NEAREST).save(os.path.join(OUT, os.path.basename(p)))
    print("wrote", os.path.join(OUT, os.path.basename(p)))
