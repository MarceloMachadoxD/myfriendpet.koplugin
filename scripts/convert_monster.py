#!/usr/bin/env python3
# SPDX-License-Identifier: AGPL-3.0-only
# Copyright (C) 2026 autores do MyFriendPet
# Convert a GIF or PNG files into a MyFriendPet monster .txt file.
import os
import re
import sys
from collections import deque
from math import gcd

try:
    from PIL import Image, ImageSequence  # noqa: F401
except ImportError:  # Pillow is missing
    Image = None
    ImageSequence = None
    if __name__ == "__main__":
        print("error: Pillow is required. Install it with: pip install pillow",
              file=sys.stderr)
        sys.exit(1)


class ConverterError(Exception):
    """A failure whose message is shown to the user, exit status 1."""


POSES = ["normal", "normal", "happy", "sleeping", "sad", "eating"]  # Pose_Order
TONES = "#=-o"
THRESHOLDS = (64, 160, 232)  # must equal Frame.THRESHOLDS
MAX_SIDE = 64  # must equal Format.MAX_SIDE
DEFAULT_LIMIT = 32

_ID_PATTERN = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_-]*$")


def tone_char(r, g, b, a):
    """Return the drawing character of a pixel, using integer math only."""
    if a < 128:
        return "."
    tone = 299 * r + 587 * g + 114 * b
    for i, limit in enumerate(THRESHOLDS):
        if tone < limit * 1000:
            return TONES[i]
    return TONES[-1]


def clean(img):
    """Return an RGBA copy with a transparent background and alpha 0 or 255.

    When the image has no pixel with alpha below 128, the color of the
    top-left pixel is flood filled (4-neighbour) from every border pixel
    of that color. Enclosed pixels of the same color keep their color.
    """
    img = img.convert("RGBA")
    w, h = img.size
    px = img.load()
    transparent = (0, 0, 0, 0)

    has_alpha = any(px[x, y][3] < 128 for y in range(h) for x in range(w))
    if not has_alpha:
        bg = px[0, 0]
        seen = set()
        queue = deque()
        border = set()
        for x in range(w):
            border.add((x, 0))
            border.add((x, h - 1))
        for y in range(h):
            border.add((0, y))
            border.add((w - 1, y))
        for pos in border:
            if px[pos] == bg:
                seen.add(pos)
                queue.append(pos)
        while queue:
            x, y = queue.popleft()
            px[x, y] = transparent
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if (0 <= nx < w and 0 <= ny < h and (nx, ny) not in seen
                        and px[nx, ny] == bg):
                    seen.add((nx, ny))
                    queue.append((nx, ny))

    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 128:
                px[x, y] = transparent
            else:
                px[x, y] = (r, g, b, 255)
    return img


def common_box(frames, names=None):
    """Return the union bbox of the opaque pixels of every frame.

    names gives a label per frame for error messages; the index is the
    fallback. A frame with no opaque pixel raises ConverterError.
    """
    box = None
    for i, img in enumerate(frames):
        bbox = img.getchannel("A").getbbox()
        if bbox is None:
            label = names[i] if names and i < len(names) else "#%d" % (i + 1)
            raise ConverterError(
                "image %s has no opaque pixel" % (label,))
        if box is None:
            box = bbox
        else:
            box = (min(box[0], bbox[0]), min(box[1], bbox[1]),
                   max(box[2], bbox[2]), max(box[3], bbox[3]))
    if box is None:
        raise ConverterError("no images to crop")
    return box


def reduce_size(w, h, limit):
    """Scale (w, h) proportionally so the longer side is at most limit."""
    longest = max(w, h)
    if longest <= limit:
        return (w, h)
    factor = limit / longest
    return (min(limit, max(1, int(w * factor + 0.5))),
            min(limit, max(1, int(h * factor + 0.5))))


def frame_rows(img):
    """Return one string per pixel row of an RGBA image."""
    w, h = img.size
    px = img.load()
    return ["".join(tone_char(*px[x, y]) for x in range(w)) for y in range(h)]


def build_text(name, meta, poses, rows):
    """Return the Monster_File text.

    meta is a dict with optional "evolves_to" and "evolves_bad" (ids, falsy
    when absent) and "evolves_with" and "evolves_days" (whole numbers,
    defaults 80 and 3). poses[i] names the pose of the frame rows[i], a list
    of row strings. Only the five accepted keys are written, all before the
    first pose. The text uses LF only and ends with one line break.
    """
    lines = ["name: %s" % name]
    if meta.get("evolves_to"):
        lines.append("evolves_to: %s" % meta["evolves_to"])
    if meta.get("evolves_bad"):
        lines.append("evolves_bad: %s" % meta["evolves_bad"])
    lines.append("evolves_with: %d" % meta.get("evolves_with", 80))
    lines.append("evolves_days: %d" % meta.get("evolves_days", 3))
    for pose, frame in zip(poses, rows):
        lines.append("")  # one blank line before each pose header
        lines.append("[%s]" % pose)
        lines.extend(frame)
    return "\n".join(lines) + "\n"


def validate_id(monster_id):
    """Raise ConverterError unless the id is a safe, loadable file name."""
    if not isinstance(monster_id, str) or not _ID_PATTERN.fullmatch(monster_id):
        raise ConverterError(
            "invalid id %r: use letters, digits, '_' and '-', "
            "starting with a letter or digit" % (monster_id,))


def write_output(text, out_dir, monster_id, force):
    """Write text to <out_dir>/<monster_id>.txt and return the path.

    Creates out_dir when missing. Refuses to replace an existing file
    unless force is true. Touches no other file.
    """
    path = os.path.join(out_dir, monster_id + ".txt")
    try:
        os.makedirs(out_dir, exist_ok=True)
        if os.path.exists(path) and not force:
            raise ConverterError(
                "%s already exists; use --force to replace it" % path)
        # newline="\n" keeps LF endings on every platform
        with open(path, "w", encoding="utf-8", newline="\n") as f:
            f.write(text)
    except OSError as e:
        raise ConverterError("cannot write %s: %s" % (path, e))
    return path


def detect_scale(img):
    """Return the greatest k >= 2 that divides gcd(w, h) and for which the
    image is a NEAREST enlargement by k, or 1 when there is none."""
    w, h = img.size
    g = gcd(w, h)
    original = img.tobytes()
    for k in range(g, 1, -1):
        if g % k:
            continue  # only divisors of gcd(w, h) are tried
        small = img.resize((w // k, h // k), Image.NEAREST)
        back = small.resize((w, h), Image.NEAREST)
        if back.tobytes() == original:
            return k
    return 1

MAX_INPUTS = 6


def _open_frames(path):
    """Return the cleaned frames of one file, in order.

    Any failure to open or decode raises ConverterError naming the file.
    """
    try:
        with Image.open(path) as im:
            return [clean(frame) for frame in ImageSequence.Iterator(im)]
    except ConverterError:
        raise
    except (OSError, ValueError, SyntaxError, EOFError) as e:
        raise ConverterError("cannot read image %s: %s" % (path, e))


def load_frames(paths):
    """Return (frames, poses, names) for the input files.

    One path: the distinct frames of that file (compared after cleaning).
    With more than two distinct frames only index 0 and index len // 2 are
    kept, and every pose is "normal". Several paths: 2 to 6 files, one
    cleaned frame each, and the pose of frame i is POSES[i]. All frames
    must have the same size. names holds one label per frame, the file
    path, for error messages.
    """
    paths = list(paths)
    if not paths:
        raise ConverterError("no input image given")

    if len(paths) == 1:
        path = paths[0]
        distinct = []
        seen = set()
        for frame in _open_frames(path):
            key = (frame.size, frame.tobytes())
            if key not in seen:
                seen.add(key)
                distinct.append(frame)
        if len(distinct) > 2:
            distinct = [distinct[0], distinct[len(distinct) // 2]]
        frames = distinct
        poses = ["normal"] * len(frames)
        names = [path] * len(frames)
    else:
        if len(paths) > MAX_INPUTS:
            raise ConverterError(
                "too many input images (%d): the limit is %d"
                % (len(paths), MAX_INPUTS))
        frames = []
        for path in paths:
            # Only the first frame of each file is used
            frames.append(_open_frames(path)[0])
        poses = POSES[:len(frames)]
        names = list(paths)

    sizes = {f.size for f in frames}
    if len(sizes) > 1:
        found = ", ".join("%s is %dx%d" % (n, f.size[0], f.size[1])
                          for n, f in zip(names, frames))
        raise ConverterError(
            "all frames must have the same size (%s)" % found)
    return frames, poses, names


def validate_options(args):
    """Raise ConverterError for the first invalid option."""
    validate_id(args.id)
    if not 1 <= args.max <= MAX_SIDE:
        raise ConverterError(
            "invalid --max %d: use a whole number from 1 to %d"
            % (args.max, MAX_SIDE))
    if args.pages < 1:
        raise ConverterError(
            "invalid --pages %d: use a whole number of 1 or more" % args.pages)
    if args.days < 1:
        raise ConverterError(
            "invalid --days %d: use a whole number of 1 or more" % args.days)
    for option, value in (("--name", args.name),
                          ("--evolves-to", args.evolves_to),
                          ("--evolves-bad", args.evolves_bad)):
        if value is not None and ("\n" in value or "\r" in value):
            raise ConverterError("%s must not contain a line break" % option)


def convert(args):
    """Convert the inputs and write the monster file.

    Returns (path, width, height, frame_count). Every check and the whole
    text come before the only write, so a failure leaves the disk unchanged.
    """
    validate_options(args)
    frames, poses, names = load_frames(args.inputs)

    # Detect the scale on the whole frames, before any crop offset hides it
    scale = 0  # gcd(0, k) == k
    for frame in frames:
        scale = gcd(scale, detect_scale(frame))
    if scale > 1:
        frames = [f.resize((f.size[0] // scale, f.size[1] // scale),
                           Image.NEAREST) for f in frames]

    box = common_box(frames, names)
    frames = [f.crop(box) for f in frames]
    w, h = frames[0].size
    new_w, new_h = reduce_size(w, h, args.max)
    if (new_w, new_h) != (w, h):
        frames = [f.resize((new_w, new_h), Image.NEAREST) for f in frames]

    rows = [frame_rows(f) for f in frames]
    name = args.name if args.name else args.id[:1].upper() + args.id[1:]
    meta = {
        "evolves_to": args.evolves_to,
        "evolves_bad": args.evolves_bad,
        "evolves_with": args.pages,
        "evolves_days": args.days,
    }
    text = build_text(name, meta, poses, rows)
    path = write_output(text, args.out, args.id, args.force)
    return path, new_w, new_h, len(frames)


_EPILOG = """\
examples:
  Animated GIF (two distinct frames are kept, pose normal):
    python convert_monster.py pet.gif --id pet --name Pet

  PNG files, one per pose in the order normal, normal, happy, sleeping,
  sad, eating (2 to 6 files, all with the same size):
    python convert_monster.py n1.png n2.png happy.png sleep.png --id pet \\
        --evolves-to bichao --evolves-bad gosma --out monsters
"""


def build_parser():
    import argparse
    p = argparse.ArgumentParser(
        prog="convert_monster.py",
        description="Convert a GIF or PNG files into a MyFriendPet "
                    "monster .txt file.",
        epilog=_EPILOG,
        formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("inputs", nargs="+", metavar="INPUT",
                   help="one GIF or PNG, or 2 to 6 PNG files (one per pose)")
    p.add_argument("--id", required=True,
                   help="monster id, used as the file name")
    p.add_argument("--name", help="display name (default: the id capitalized)")
    p.add_argument("--evolves-to", dest="evolves_to", metavar="ID",
                   help="id of the next form")
    p.add_argument("--evolves-bad", dest="evolves_bad", metavar="ID",
                   help="id of the form when neglected")
    p.add_argument("--pages", type=int, default=80,
                   help="pages needed to evolve (default: 80)")
    p.add_argument("--days", type=int, default=3,
                   help="days needed to evolve in Care Mode (default: 3)")
    p.add_argument("--max", type=int, default=DEFAULT_LIMIT,
                   help="longest side in pixels, 1 to %d (default: %d)"
                        % (MAX_SIDE, DEFAULT_LIMIT))
    p.add_argument("--out", default=".",
                   help="output folder (default: current folder)")
    p.add_argument("--force", action="store_true",
                   help="replace an existing file")
    return p


def main(argv=None):
    if Image is None:
        print("error: Pillow is required. Install it with: pip install pillow",
              file=sys.stderr)
        return 1
    args = build_parser().parse_args(argv)
    try:
        path, w, h, count = convert(args)
    except ConverterError as e:
        print("error: %s" % e, file=sys.stderr)
        return 1
    print("%s: %dx%d, %d frame(s)" % (path, w, h, count))
    return 0


if __name__ == "__main__":
    sys.exit(main())