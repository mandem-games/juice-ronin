"""Write Creator Hub ids from IDS.txt into Premium.luau, then rebuild.
  python tools/apply_ids.py           -> fills ids, runs tools/build.py
  python tools/apply_ids.py --check   -> only prints what is filled / missing
Lines in IDS.txt:  key | Name | Description | price | id = <number>   (subscription: id = EXP-...)
An empty id leaves the item at 0 (in a live game its button says SOON).
"""
import os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IDS = os.path.join(ROOT, "IDS.txt")
PREM = os.path.join(ROOT, "src", "ReplicatedStorage", "JuiceRonin", "Premium.luau")


def read_ids():
    ids, bad = {}, []
    for n, line in enumerate(open(IDS, encoding="utf-8"), 1):
        line = line.strip()
        if not line or line.startswith("#") or line.startswith("[") or "| id =" not in line:
            continue
        key = line.split("|")[0].strip()
        val = line.split("| id =", 1)[1].strip()
        if not val:
            ids[key] = None
        elif key == "club":
            if re.fullmatch(r"EXP-\d+", val):
                ids[key] = val
            else:
                bad.append(f"line {n}: {key}: subscription id must look like EXP-123456, got {val!r}")
        elif val.isdigit():
            ids[key] = int(val)
        else:
            bad.append(f"line {n}: {key}: id must be a number, got {val!r}")
    return ids, bad


def main():
    ids, bad = read_ids()
    nums = [v for k, v in ids.items() if isinstance(v, int)]
    dup = {v for v in nums if nums.count(v) > 1}
    for k, v in ids.items():
        if v in dup:
            bad.append(f"{k}: id {v} is used twice")
    if bad:
        print("\n".join(bad))
        sys.exit(1)
    src = open(PREM, encoding="utf-8").read()
    skins, missing, filled = {}, [], 0
    for key, val in ids.items():
        if key == "club":
            src, c = re.subn(r'(Premium\.Subscription = \{ id = )"[^"]*"', rf'\1"{val or ""}"', src)
        elif key.startswith("skin_"):
            if val:
                skins[key] = val
            c = 1
        else:
            src, c = re.subn(rf"(\n\t{re.escape(key)} = \{{ id = )\d+", rf"\g<1>{val or 0}", src)
        if c != 1:
            print(f"{key}: not found in Premium.luau")
            sys.exit(1)
        if val:
            filled += 1
        else:
            missing.append(key)
    body = "".join(f'\t["{k}"] = {v},\n' for k, v in sorted(skins.items()))
    src, c = re.subn(r"Premium\.SkinIds = \{\n.*?\}", lambda m: "Premium.SkinIds = {\n" + body + "}", src, flags=re.S)
    assert c == 1, "Premium.SkinIds not found"
    print(f"filled {filled} of {len(ids)}")
    if missing:
        print("still empty (SOON in game):", ", ".join(missing))
    if "--check" in sys.argv:
        return
    open(PREM, "w", encoding="utf-8", newline="\n").write(src)
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "build.py")], check=True)


if __name__ == "__main__":
    main()
