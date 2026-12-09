#!/usr/bin/env python3
"""
Paper-free color check for Print Studio.

Renders a patch chart through the app's real color pipeline, pushes the resulting PDF through the
same macOS/Epson print filters a real job uses, but writes the result to a file instead of the printer.
Then it reads the patch colors back out and compares them with what the app converted.

Run:  python3 check_color_pipeline.py [paper-profile-file-name]
Uses no ink and no paper. Writes the report and raster artifacts under .build/color-check by default.
"""
import argparse
import json
import os
import struct
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
parser = argparse.ArgumentParser(description="Paper-free Print Studio / Epson P700 color check")
parser.add_argument("profile", nargs="?", default="Epson_SC-P900_700_EpsonPremiumGlossy.icc")
parser.add_argument("--app", default="~/Applications/Print Studio.app/Contents/MacOS/PrintStudio")
parser.add_argument("--queue", default="EPSON_SC_P700_Series_USB")
parser.add_argument("--output-dir", default=os.path.join(HERE, ".build", "color-check"))
args = parser.parse_args()
APP = os.path.expanduser(args.app)
SYSTEM_PPD = os.path.join("/etc/cups/ppd", args.queue + ".ppd")
OUT = os.path.abspath(args.output_dir)
REPORT = os.path.join(OUT, "color-check.txt")
PAPER = args.profile

lines = []


def say(text=""):
    print(text)
    lines.append(text)


def u32(buf, off, big):
    return struct.unpack((">" if big else "<") + "I", buf[off:off + 4])[0]


def load_raster(path):
    with open(path, "rb") as f:
        data = f.read()
    sync = data[:4]
    # (big endian, header size, compressed)
    table = {
        b"RaSt": (True, 420, False), b"tSaR": (False, 420, False),
        b"RaS2": (True, 1796, True), b"2SaR": (False, 1796, True),
        b"RaS3": (True, 1796, False), b"3SaR": (False, 1796, False),
    }
    if sync not in table:
        raise ValueError("not a CUPS raster stream, first bytes: %r" % (data[:16],))
    big, hsize, compressed = table[sync]
    hdr = data[4:4 + hsize]
    info = {
        "width": u32(hdr, 372, big), "height": u32(hdr, 376, big),
        "bpc": u32(hdr, 384, big), "bpp": u32(hdr, 388, big), "bpl": u32(hdr, 392, big),
        "order": u32(hdr, 396, big), "cspace": u32(hdr, 400, big),
        "hres": u32(hdr, 276, big), "vres": u32(hdr, 280, big),
        "sync": sync.decode("latin1"), "compressed": compressed,
        "big_endian": big,
    }
    return data, 4 + hsize, info


def iter_rows(data, pos, info):
    bpl, px, height = info["bpl"], info["bpp"] // 8, info["height"]
    y = 0
    if not info["compressed"]:
        while y < height:
            yield y, 1, data[pos:pos + bpl]
            pos += bpl
            y += 1
        return
    while y < height:
        rep = data[pos] + 1
        pos += 1
        line = bytearray()
        while len(line) < bpl:
            c = data[pos]
            pos += 1
            if c & 128:
                n = 257 - c
                line += data[pos:pos + px * n]
                pos += px * n
            else:
                line += data[pos:pos + px] * (c + 1)
                pos += px
        yield y, rep, bytes(line[:bpl])
        y += rep


def find_bbox(data, pos, info):
    px = info["bpp"] // 8
    x0, x1, y0, y1 = 10 ** 9, -1, None, None
    for y, rep, row in iter_rows(data, pos, info):
        if row.strip(b"\xff"):
            left = len(row) - len(row.lstrip(b"\xff"))
            right = len(row.rstrip(b"\xff"))
            x0 = min(x0, left // px)
            x1 = max(x1, (right - 1) // px)
            if y0 is None:
                y0 = y
            y1 = y + rep - 1
    return x0, y0, x1, y1


def grab_rows(data, pos, info, wanted):
    got = {}
    remaining = set(wanted)
    for y, rep, row in iter_rows(data, pos, info):
        for t in list(remaining):
            if y <= t < y + rep:
                got[t] = row
                remaining.discard(t)
        if not remaining:
            break
    return got


def run_variant(label, pdf, expected, ppd):
    say("--- %s ---" % label)
    cmd = ["/usr/sbin/cupsfilter", "-p", ppd, "-m", "application/vnd.cups-raster"]
    for o in expected["jobOptions"]:
        cmd += ["-o", o]
    cmd.append(pdf)
    ras = os.path.join(OUT, "%s.ras" % label)
    with open(ras, "wb") as fh:
        res = subprocess.run(cmd, stdout=fh, stderr=subprocess.PIPE)
    if res.returncode != 0 or os.path.getsize(ras) < 2000:
        say("cupsfilter failed (exit %s): %s" % (res.returncode, res.stderr.decode("utf8", "replace")[-600:]))
        return None

    data, pos, info = load_raster(ras)
    say("raster: %(width)dx%(height)d px, %(bpc)d bit/channel, %(bpp)d bit/pixel, colorspace id %(cspace)d, "
        "%(hres)dx%(vres)d dpi, stream %(sync)s" % info)
    if info["bpc"] not in (8, 16) or info["order"] != 0 or info["cspace"] not in (1, 19, 20):
        say("Unexpected raster format (not chunky 8/16-bit RGB). Inspect this raster before printing.")
        return None

    x0, y0, x1, y1 = find_bbox(data, pos, info)
    if y0 is None:
        say("The raster is blank, nothing was drawn.")
        return None
    say("picture found at x %d-%d, y %d-%d" % (x0, x1, y0, y1))

    cols, rows = expected["cols"], expected["rows"]
    pw, ph = x1 - x0 + 1, y1 - y0 + 1
    targets = {}
    for p in expected["patches"]:
        tx = x0 + int((p["col"] + 0.5) * pw / cols)
        ty = y0 + int((p["row"] + 0.5) * ph / rows)
        targets[p["name"]] = (tx, ty)
    rows_data = grab_rows(data, pos, info, {t[1] for t in targets.values()})
    px = info["bpp"] // 8
    step = info["bpc"] // 8

    worst = 0
    say("%-8s %-16s %-16s %-16s %s" % ("patch", "original sRGB", "app converted", "after filters", "diff"))
    for p in expected["patches"]:
        tx, ty = targets[p["name"]]
        row = rows_data[ty]
        if step == 1:
            got = list(row[tx * px:tx * px + 3])
        else:
            # CUPS stores 16-bit components in the stream's native word order.
            # Reading only the first byte misreads little-endian 16-bit output.
            values = struct.unpack_from((">" if info["big_endian"] else "<") + "3H", row, tx * px)
            got = [round(value / 257) for value in values]
        diff = max(abs(a - b) for a, b in zip(got, p["expected"]))
        worst = max(worst, diff)
        say("%-8s %-16s %-16s %-16s %d" % (p["name"], tuple(p["src"]), tuple(p["expected"]), tuple(got), diff))
    ok = worst <= 3
    say("result: %s (largest difference %d)" % ("PASS, filters left the colors alone" if ok else "FAIL, filters changed the colors", worst))
    return ok


def main():
    os.makedirs(OUT, exist_ok=True)
    if not os.path.exists(APP):
        say("Print Studio is not installed. Run ./build.sh first.")
        return 2
    say("Building the test chart with the app's color pipeline (paper profile: %s)..." % PAPER)
    res = subprocess.run([APP, "--selftest", OUT, PAPER], capture_output=True, text=True)
    if res.returncode != 0:
        say("self test failed: " + (res.stderr or res.stdout).strip())
        return 2
    with open(os.path.join(OUT, "expected.json")) as fh:
        expected = json.load(fh)
    for n in expected.get("notes", []):
        say("note: " + n)

    if not os.access(SYSTEM_PPD, os.R_OK):
        say("P700 driver not found for this queue. Install the Epson driver or pass --queue.")
        return 2
    with open(SYSTEM_PPD) as fh:
        driver = fh.read()
    if '*ModelName: "EPSON SC-P700 Series"' not in driver or '*EPIJ_CMat 3/' not in driver:
        say("The color check needs the Epson P700 driver, not an AirPrint queue.")
        return 2
    ppd = SYSTEM_PPD
    results = {}
    for label, name in (("tagged", expected["pdfs"]["tagged"]), ("device", expected["pdfs"]["device"])):
        say()
        results[label] = run_variant(label, os.path.join(OUT, name), expected, ppd)

    say()
    say("=== summary ===")
    if results.get("device"):
        say("Default untagged PDF path passed. Leave 'Tag PDF with paper profile' OFF.")
    elif results.get("tagged"):
        say("Only tagged output passed. Enable 'Tag PDF with paper profile' in Advanced before printing.")
    else:
        say("Neither variant passed. Review color-check.txt before printing.")

    with open(REPORT, "w") as fh:
        fh.write("\n".join(lines) + "\n")
    print("\n(saved to %s)" % REPORT)
    return 0 if results.get("device") else 1


if __name__ == "__main__":
    sys.exit(main())
