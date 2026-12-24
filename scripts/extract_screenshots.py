#!/usr/bin/env python3
"""Extracts PNG screenshot attachments from an Xcode .xcresult bundle."""
import json
import subprocess
import sys
from pathlib import Path


def run(cmd: list[str]) -> str:
    return subprocess.check_output(cmd, text=True)


def main() -> int:
    if len(sys.argv) < 3:
        print("Usage: extract_screenshots.py <path.xcresult> <output_dir>")
        return 1

    xcresult = Path(sys.argv[1])
    out_dir = Path(sys.argv[2])
    out_dir.mkdir(parents=True, exist_ok=True)

    # Xcode 16+/26 supports `xcresulttool export attachments`
    res = subprocess.run(
        ["xcrun", "xcresulttool", "export", "attachments", "--path", str(xcresult), "--output-path", str(out_dir)],
        capture_output=True,
        text=True,
    )
    if res.returncode == 0:
        pngs = sorted(out_dir.rglob("*.png"))
        manifest = out_dir / "manifest.json"
        if manifest.exists():
            try:
                data = json.loads(manifest.read_text())
                for test_entry in data:
                    for att in test_entry.get("attachments", []):
                        fname = att.get("exportedFileName")
                        suggested = att.get("suggestedHumanReadableName", "")
                        if fname and suggested:
                            src = out_dir / fname
                            if src.exists():
                                # Sanitize suggested name
                                clean = suggested.split("_0_")[0].strip()
                                if not clean.endswith(".png"):
                                    clean += ".png"
                                dst = out_dir / clean
                                if dst != src and not dst.exists():
                                    src.rename(dst)
            except Exception as exc:
                print(f"manifest rename warning: {exc}")
        final_pngs = sorted(out_dir.glob("*.png"))
        print(f"Exported {len(final_pngs)} PNG screenshots to {out_dir}")
        for p in final_pngs:
            print(f"  - {p.name}")
        return 0

    print(f"xcresulttool export attachments failed: {res.stderr}")
    return res.returncode


if __name__ == "__main__":
    raise SystemExit(main())
