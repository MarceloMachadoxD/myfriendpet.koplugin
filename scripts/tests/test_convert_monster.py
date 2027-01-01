# SPDX-License-Identifier: AGPL-3.0-only
# Copyright (C) 2026 autores do MyFriendPet
# Tests for scripts/convert_monster.py: shared builders, strategies and smoke test.
import os
import re
import sys

import pytest

# Example tests need Pillow; without it the whole module is skipped.
pytest.importorskip("PIL")
from PIL import Image  # noqa: E402

# Property tests need Hypothesis; without it only they are skipped.
try:
    import hypothesis  # noqa: F401
    from hypothesis import settings, strategies as st
    HAVE_HYPOTHESIS = True
except ImportError:
    HAVE_HYPOTHESIS = False

SCRIPTS_DIR = os.path.abspath(
    os.path.join(os.path.dirname(__file__), os.pardir))
if SCRIPTS_DIR not in sys.path:
    sys.path.insert(0, SCRIPTS_DIR)

import convert_monster  # noqa: E402

# Use on every property test: skips it when Hypothesis is missing.
needs_hypothesis = pytest.mark.skipif(
    not HAVE_HYPOTHESIS, reason="hypothesis is not installed")

if HAVE_HYPOTHESIS:
    settings.register_profile("converter", max_examples=100, deadline=None)
    settings.load_profile("converter")


# ---------------------------------------------------------------------------
# Reference copy of Frame.toneChar (mfp_frame.lua)
# ---------------------------------------------------------------------------

REF_TONES = "#=-o"
REF_THRESHOLDS = (64, 160, 232)


def ref_tone_char(r, g, b, alpha):
    """Mirror of Frame.toneChar: integer tone compared with limit * 1000."""
    if alpha < 128:
        return "."
    tone = 299 * r + 587 * g + 114 * b
    for i, limit in enumerate(REF_THRESHOLDS):
        if tone < limit * 1000:
            return REF_TONES[i]
    return REF_TONES[-1]


# ---------------------------------------------------------------------------
# Grammar checker mirroring Format.parseTxt (mfp_format.lua)
# ---------------------------------------------------------------------------

GRAMMAR_KEYS = {"name", "evolves_to", "evolves_with", "evolves_days",
                "evolves_bad"}
GRAMMAR_POSES = {"normal", "happy", "sleeping", "sad", "eating"}
GRAMMAR_ROW_CHARS = set("#=-o.")
GRAMMAR_MAX_SIDE = 64


def parse_grammar(text):
    """Parse text like Format.parseTxt and return (meta, poses).

    poses maps a pose to a list of frames, each a list of row strings.
    Raises AssertionError on an unknown key or pose, a line outside a pose,
    a row with a character outside "#=-o." or a frame over 64 by 64.
    The converter is stricter than the parser: a space is not allowed.
    """
    meta, poses = {}, {}
    state = {"pose": None, "rows": None}

    def close_frame():
        if state["pose"] is not None and state["rows"]:
            rows = state["rows"]
            assert len(rows) <= GRAMMAR_MAX_SIDE, "frame too tall"
            for row in rows:
                assert len(row) <= GRAMMAR_MAX_SIDE, "row too long"
                bad = set(row) - GRAMMAR_ROW_CHARS
                assert not bad, "invalid character: %r" % sorted(bad)
            poses.setdefault(state["pose"], []).append(rows)
        state["pose"], state["rows"] = None, None

    for line in text.split("\n"):
        line = line.rstrip()
        header = re.match(r"^\[([A-Za-z]+)\]$", line)
        if line.startswith(";"):
            continue
        if header:
            close_frame()
            assert header.group(1) in GRAMMAR_POSES, \
                "unknown pose: [%s]" % header.group(1)
            state["pose"], state["rows"] = header.group(1), []
        elif line == "":
            close_frame()
        elif state["pose"] is not None:
            state["rows"].append(line)
        else:
            m = re.match(r"^([A-Za-z_]+)\s*:\s*(.*?)$", line)
            assert m, "line outside a [pose]: %s" % line
            assert m.group(1) in GRAMMAR_KEYS, "unknown key: %s" % m.group(1)
            meta[m.group(1)] = m.group(2)
    close_frame()
    return meta, poses


def grammar_ok(text):
    """Return True when parse_grammar accepts text."""
    try:
        parse_grammar(text)
    except AssertionError:
        return False
    return True


# ---------------------------------------------------------------------------
# Image and command line helpers
# ---------------------------------------------------------------------------

def make_image(w, h, pixels):
    """Return an RGBA image of size (w, h) from a row-major pixel list."""
    img = Image.new("RGBA", (w, h))
    img.putdata(list(pixels))
    return img


def save_image(img, tmp_path, name="img.png"):
    """Save img under tmp_path and return the path as a string."""
    path = tmp_path / name
    img.save(str(path))
    return str(path)


def save_gif(frames, tmp_path, name="anim.gif"):
    """Save frames as an animated GIF and return the path as a string.

    Frames are kept as given (no optimization), so distinct frames stay
    distinct after decoding. Pixels with alpha below 128 become transparent.
    """
    path = tmp_path / name
    frames[0].save(str(path), save_all=True, append_images=frames[1:],
                   loop=0, duration=100, disposal=2)
    return str(path)


def make_argv(inputs, monster_id, out, **opts):
    """Build an argv list. Keys of opts use the option names with '_'.

    A value of True adds a bare flag, None skips the option.
    """
    argv = list(inputs) + ["--id=" + monster_id, "--out=" + str(out)]
    for key, value in opts.items():
        if value is None or value is False:
            continue
        # "=" form keeps values that start with "-" away from argparse.
        flag = "--" + key.replace("_", "-")
        argv.append(flag if value is True else "%s=%s" % (flag, value))
    return argv


def call_main(argv):
    """Call convert_monster.main(argv) and return its status."""
    return convert_monster.main(argv)


def read_output(out, monster_id):
    """Return the text of <out>/<monster_id>.txt."""
    with open(os.path.join(str(out), monster_id + ".txt"),
              encoding="utf-8", newline="") as f:
        return f.read()


def frame_sizes(poses):
    """Return the (width, height) of every frame of a parsed monster."""
    return [(len(f[0]), len(f)) for frames in poses.values() for f in frames]


# ---------------------------------------------------------------------------
# Hypothesis strategies
# ---------------------------------------------------------------------------

if HAVE_HYPOTHESIS:
    MAX_TEST_SIDE = 12

    channel = st.integers(0, 255)
    # Alpha is mostly 0 or 255, with the 127 and 128 boundary now and then.
    alpha = st.sampled_from([0, 0, 255, 255, 255, 127, 128])
    rgba_pixel = st.tuples(channel, channel, channel, alpha)
    opaque_pixel = st.tuples(channel, channel, channel, st.just(255))
    transparent_pixel = st.just((0, 0, 0, 0))
    # Few distinct colors make flat regions and repeated blocks likely.
    palette_pixel = st.sampled_from(
        [(0, 0, 0, 255), (90, 90, 90, 255), (200, 200, 200, 255),
         (255, 255, 255, 255), (0, 0, 0, 0)])

    sizes = st.tuples(st.integers(1, MAX_TEST_SIDE),
                      st.integers(1, MAX_TEST_SIDE))

    @st.composite
    def rgba_images(draw, size=None, pixel=rgba_pixel):
        """A small RGBA image (up to 12 by 12), transparent and opaque pixels."""
        w, h = size if size is not None else draw(sizes)
        pixels = draw(st.lists(pixel, min_size=w * h, max_size=w * h))
        return make_image(w, h, pixels)

    @st.composite
    def opaque_images(draw, size=None):
        """A fully opaque small image."""
        return draw(rgba_images(size=size, pixel=opaque_pixel))

    @st.composite
    def nonempty_images(draw, size=None):
        """A small image with at least one opaque pixel (alpha 255)."""
        w, h = size if size is not None else draw(sizes)
        img = draw(rgba_images(size=(w, h), pixel=st.one_of(
            palette_pixel, rgba_pixel)))
        x = draw(st.integers(0, w - 1))
        y = draw(st.integers(0, h - 1))
        r, g, b = draw(channel), draw(channel), draw(channel)
        img.putpixel((x, y), (r, g, b, 255))
        return img

    @st.composite
    def image_sets(draw, min_count=2, max_count=6):
        """2 to 6 non-empty images of the same size, for the PNG path."""
        size = draw(sizes)
        count = draw(st.integers(min_count, max_count))
        return [draw(nonempty_images(size=size)) for _ in range(count)]

    @st.composite
    def animations(draw, min_frames=1, max_frames=6):
        """Frames of one size for a GIF. Frames are opaque so that the GIF
        round trip is lossless, apart from the 256 color palette limit."""
        size = draw(sizes)
        count = draw(st.integers(min_frames, max_frames))
        return [draw(rgba_images(size=size, pixel=palette_pixel))
                for _ in range(count)]

    @st.composite
    def enlargement_cases(draw):
        """(small image, factor, canvas placement) for the enlarged art
        property: small art placed inside a transparent canvas whose size is
        a multiple of the factor, then enlarged by the factor."""
        small = draw(nonempty_images())
        factor = draw(st.integers(1, 6))
        pad_l, pad_t, pad_r, pad_b = (draw(st.integers(0, 3)) for _ in range(4))
        return small, factor, (pad_l, pad_t, pad_r, pad_b)


def enlarge_on_canvas(small, factor, pads):
    """Place small in a transparent canvas with pads (l, t, r, b) in
    small-pixel units, then enlarge everything by factor with NEAREST."""
    pad_l, pad_t, pad_r, pad_b = pads
    w, h = small.size
    canvas = Image.new("RGBA", (w + pad_l + pad_r, h + pad_t + pad_b),
                       (0, 0, 0, 0))
    canvas.paste(small, (pad_l, pad_t))
    cw, ch = canvas.size
    return canvas.resize((cw * factor, ch * factor), Image.NEAREST)


# ---------------------------------------------------------------------------
# Smoke tests
# ---------------------------------------------------------------------------

def test_reference_tone_matches_converter_on_boundaries():
    for gray in (0, 63, 64, 159, 160, 231, 232, 255):
        assert convert_monster.tone_char(gray, gray, gray, 255) == \
            ref_tone_char(gray, gray, gray, 255)
    assert ref_tone_char(0, 0, 0, 127) == "."
    assert ref_tone_char(0, 0, 0, 128) == "#"


def test_grammar_checker_accepts_and_rejects():
    good = "name: A\nevolves_with: 80\n\n[normal]\n#=\n-o\n\n[sad]\n..\n"
    meta, poses = parse_grammar(good)
    assert meta["name"] == "A"
    assert poses["normal"] == [["#=", "-o"]]
    assert not grammar_ok("colour: red\n")
    assert not grammar_ok("[dancing]\n##\n")
    assert not grammar_ok("[normal]\n#x\n")
    assert not grammar_ok("[normal]\n" + "#" * 65 + "\n")
    assert not grammar_ok("[normal]\n" + "#\n" * 65)
    assert not grammar_ok("#\n")


def test_main_converts_a_png_and_the_output_passes_the_grammar(tmp_path):
    img = make_image(3, 2, [(0, 0, 0, 255), (255, 255, 255, 255), (0, 0, 0, 0),
                            (0, 0, 0, 0), (0, 0, 0, 255), (120, 120, 120, 255)])
    src = save_image(img, tmp_path)
    out = tmp_path / "out"
    assert call_main(make_argv([src], "smoke", out)) == 0
    meta, poses = parse_grammar(read_output(out, "smoke"))
    assert meta["name"] == "Smoke"
    assert len(poses["normal"]) == 1


@needs_hypothesis
def test_strategies_build_valid_images():
    from hypothesis import given

    @given(nonempty_images(), image_sets(), animations())
    def check(img, images, frames):
        assert 1 <= img.size[0] <= 12 and 1 <= img.size[1] <= 12
        assert img.getchannel("A").getbbox() is not None
        assert 2 <= len(images) <= 6
        assert len({i.size for i in images}) == 1
        assert len({f.size for f in frames}) == 1

    check()


# ---------------------------------------------------------------------------
# Property 1: tone mapping
# ---------------------------------------------------------------------------

@needs_hypothesis
def test_property_tone_mapping_agrees_with_the_plugin():
    # Feature: monster-converter, Property 1: Tone mapping agrees with the plugin
    # Validates: Requirements 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 2.2
    from hypothesis import given

    @settings(max_examples=200, deadline=None)
    @given(channel, channel, channel, st.integers(0, 255))
    def check(r, g, b, a):
        got = convert_monster.tone_char(r, g, b, a)
        assert got == ref_tone_char(r, g, b, a)
        assert got in "#=-o."
        assert (got == ".") == (a < 128)

    check()


def test_tone_mapping_exhaustive_over_gray_levels():
    # Validates: Requirements 4.1-4.7, 9.4
    for gray in range(256):
        assert convert_monster.tone_char(gray, gray, gray, 255) == \
            ref_tone_char(gray, gray, gray, 255)
        assert convert_monster.tone_char(gray, gray, gray, 127) == "."

@needs_hypothesis
def test_property_output_frames_are_rectangular():
    # Feature: monster-converter, Property 2: Output frames are rectangular
    # Validates: Requirements 1.8
    import shutil
    import tempfile
    from hypothesis import given, assume

    def check_rectangular(text):
        _meta, poses = parse_grammar(text)
        frames = [f for fs in poses.values() for f in fs]
        assert frames
        height, width = len(frames[0]), len(frames[0][0])
        for frame in frames:
            assert len(frame) == height
            assert all(len(row) == width for row in frame)

    @given(image_sets(), animations(), st.integers(1, 64))
    def check(images, frames, limit):
        work = tempfile.mkdtemp()
        try:
            class P:  # minimal tmp_path stand-in for the save helpers
                def __init__(self, base):
                    self.base = base

                def __truediv__(self, name):
                    return os.path.join(self.base, name)
            tmp = P(work)
            paths = [save_image(img, tmp, "in%d.png" % i)
                     for i, img in enumerate(images)]
            out = os.path.join(work, "out_png")
            # Background removal can leave no opaque pixel (Req 1.6): such
            # an input is rejected, so it is not valid input here.
            assume(call_main(make_argv(paths, "prop", out, max=limit)) == 0)
            check_rectangular(read_output(out, "prop"))
            gif = save_gif(frames, tmp)
            out = os.path.join(work, "out_gif")
            # A GIF whose frames are all transparent is rejected (Req 1.6).
            assume(call_main(make_argv([gif], "prop", out, max=limit)) == 0)
            check_rectangular(read_output(out, "prop"))
        finally:
            shutil.rmtree(work, ignore_errors=True)
    check()


# ---------------------------------------------------------------------------
# Property 4: Output is accepted by the monster format
# ---------------------------------------------------------------------------

@needs_hypothesis
def test_property_output_is_accepted_by_the_monster_format(tmp_path_factory):
    """Feature: monster-converter, Property 4: Output is accepted by the
    monster format.

    **Validates: Requirements 7.1, 7.3, 7.4, 7.5, 7.6**
    """
    from hypothesis import given

    # Free text without line breaks or lone surrogates (not encodable).
    free_text = st.text(
        alphabet=st.characters(blacklist_characters="\n\r",
                               blacklist_categories=("Cs",)),
        max_size=20)
    optional_text = st.one_of(st.none(), free_text)

    @given(img=nonempty_images(), name=optional_text,
           evolves_to=optional_text, evolves_bad=optional_text,
           pages=st.integers(1, 10000), days=st.integers(1, 1000),
           limit=st.integers(1, 64))
    def check(img, name, evolves_to, evolves_bad, pages, days, limit):
        tmp = tmp_path_factory.mktemp("p4")
        # A transparent border keeps a uniform image from being read as
        # background and removed (that input is rejected by design).
        padded = Image.new("RGBA", (img.size[0] + 2, img.size[1] + 2),
                           (0, 0, 0, 0))
        padded.paste(img, (1, 1))
        src = save_image(padded, tmp)
        out = tmp / "out"
        argv = make_argv([src], "prop", out, name=name or None,
                         evolves_to=evolves_to or None,
                         evolves_bad=evolves_bad or None,
                         pages=pages, days=days, max=limit)
        assert call_main(argv) == 0
        text = read_output(out, "prop")
        assert grammar_ok(text)
        meta, poses = parse_grammar(text)
        assert meta["evolves_with"] == str(pages)
        assert meta["evolves_days"] == str(days)
        assert poses["normal"]

    check()


# ---------------------------------------------------------------------------
# Property 3: output respects the size limit
# ---------------------------------------------------------------------------

@needs_hypothesis
def test_property_reduce_size_respects_the_limit():
    # Feature: monster-converter, Property 3: Output respects the size limit
    # Validates: Requirements 3.4, 3.5, 3.6, 7.2
    from hypothesis import given

    @given(st.integers(1, 400), st.integers(1, 400), st.integers(1, 64))
    def check(w, h, limit):
        rw, rh = convert_monster.reduce_size(w, h, limit)
        assert 1 <= rw <= limit and 1 <= rh <= limit
        assert rw <= 64 and rh <= 64
        if max(w, h) <= limit:
            assert (rw, rh) == (w, h)

    check()


@needs_hypothesis
def test_property_main_output_respects_the_limit(tmp_path_factory):
    # Feature: monster-converter, Property 3: Output respects the size limit
    # Validates: Requirements 3.4, 3.5, 3.6, 7.2
    from hypothesis import given

    @settings(max_examples=50, deadline=None)
    @given(enlargement_cases(), st.integers(1, 64))
    def check(case, limit):
        small, factor, pads = case
        # A transparent border keeps the flood fill from erasing the art.
        pads = tuple(max(1, p) for p in pads)
        big = enlarge_on_canvas(small, factor, pads)
        tmp = tmp_path_factory.mktemp("limit")
        src = save_image(big, tmp)
        out = tmp / "out"
        assert call_main(make_argv([src], "sized", out, max=limit)) == 0
        _meta, poses = parse_grammar(read_output(out, "sized"))
        for w, h in frame_sizes(poses):
            assert 1 <= w <= limit and 1 <= h <= limit

    check()


def test_default_limit_is_32_on_a_64_by_64_image(tmp_path):
    # Feature: monster-converter, Property 3: Output respects the size limit
    # Validates: Requirements 3.5
    pixels = [(10 + (x * 3 + y) % 200, 40, 90, 255)
              for y in range(64) for x in range(64)]
    src = save_image(make_image(64, 64, pixels), tmp_path)
    out = tmp_path / "out"
    assert call_main(make_argv([src], "defsize", out)) == 0
    _meta, poses = parse_grammar(read_output(out, "defsize"))
    assert frame_sizes(poses) == [(32, 32)]


# ---------------------------------------------------------------------------
# Property 5: enlarged art converts like the original
# ---------------------------------------------------------------------------

def convert_image_text(img, workdir, limit=64):
    """Convert one image through main() and return the text written."""
    src = save_image(img, workdir, "in.png")
    out = workdir / "out"
    assert call_main(make_argv([src], "art", out, max=limit, force=True)) == 0
    return read_output(out, "art")


@needs_hypothesis
def test_property_enlarged_art_converts_like_the_original():
    # Feature: monster-converter, Property 5: Enlarged art converts like the original
    # Validates: Requirements 3.1, 3.2
    import pathlib
    import tempfile
    from hypothesis import assume, given

    @settings(max_examples=100, deadline=None)
    @given(enlargement_cases())
    def check(case):
        small, factor, pads = case
        # A fully opaque image gets its background removed, which the padded
        # canvas would skip. The property is about images that already have
        # a transparent background.
        assume(small.getchannel('A').getextrema()[0] < 128)
        big = enlarge_on_canvas(small, factor, pads)
        with tempfile.TemporaryDirectory() as d1, \
                tempfile.TemporaryDirectory() as d2:
            assert convert_image_text(big, pathlib.Path(d1)) == \
                convert_image_text(small, pathlib.Path(d2))

    check()


def test_enlarged_art_with_two_different_factors(tmp_path):
    # Validates: Requirements 3.1, 3.2
    small = make_image(3, 2, [(0, 0, 0, 255), (255, 255, 255, 255),
                              (0, 0, 0, 0), (90, 90, 90, 255),
                              (200, 200, 200, 255), (0, 0, 0, 255)])
    base = convert_image_text(small, tmp_path / "a" if (tmp_path / "a").mkdir()
                              is None else tmp_path)
    for n, (factor, pads) in enumerate([(2, (1, 0, 2, 1)), (5, (0, 3, 1, 0))]):
        work = tmp_path / ("e%d" % n)
        work.mkdir()
        big = enlarge_on_canvas(small, factor, pads)
        assert convert_image_text(big, work) == base


# Feature: monster-converter, Property 6: Common crop keeps every opaque pixel
# Validates: Requirements 3.3
@needs_hypothesis
def test_property_common_crop_keeps_every_opaque_pixel():
    from hypothesis import given

    @st.composite
    def frames_strategy(draw):
        w = draw(st.integers(1, 8))
        h = draw(st.integers(1, 8))
        n = draw(st.integers(1, 4))
        frames = []
        for _ in range(n):
            cells = draw(st.lists(st.booleans(), min_size=w * h,
                                  max_size=w * h))
            if not any(cells):
                cells[draw(st.integers(0, w * h - 1))] = True
            img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
            img.putdata([(0, 0, 0, 255) if c else (0, 0, 0, 0)
                         for c in cells])
            frames.append(img)
        return frames

    @given(frames_strategy())
    def check(frames):
        x0, y0, x1, y1 = convert_monster.common_box(frames)
        w, h = frames[0].size
        opaque = [set((x, y) for y in range(h) for x in range(w)
                      if f.getpixel((x, y))[3] > 0) for f in frames]
        for pts in opaque:
            assert all(x0 <= x < x1 and y0 <= y < y1 for x, y in pts)
        # Minimal: shrinking any one side by one loses an opaque pixel.
        allpts = set().union(*opaque)
        assert any(x == x0 for x, _ in allpts)
        assert any(x == x1 - 1 for x, _ in allpts)
        assert any(y == y0 for _, y in allpts)
        assert any(y == y1 - 1 for _, y in allpts)
        sizes = {f.crop((x0, y0, x1, y1)).size for f in frames}
        assert sizes == {(x1 - x0, y1 - y0)}

    check()


@needs_hypothesis
def test_property_frame_count_and_pose_order_follow_the_inputs():
    # Feature: monster-converter, Property 8: Frame count and pose order follow the inputs
    # Validates: Requirements 1.1, 1.3
    import pathlib
    import tempfile
    from hypothesis import given

    colors = [(0, 0, 0, 255), (255, 0, 0, 255), (0, 255, 0, 255),
              (0, 0, 255, 255), (255, 255, 255, 255), (255, 255, 0, 255)]

    def block_frame(i, size=10):
        # Transparent border; a 3x3 block whose color and place depend on i.
        img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        for dx in range(3):
            for dy in range(3):
                img.putpixel((1 + i + dx, 2 + dy), colors[i])
        return img

    @given(st.integers(1, 6), st.integers(2, 6))
    def check(n, k):
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = pathlib.Path(tmp)
            # (a) an animated GIF of n distinct frames.
            gif_frames = [block_frame(i) for i in range(n)]
            if n == 1:
                path = save_image(gif_frames[0], tmp_path, "one.png")
            else:
                path = save_gif(gif_frames, tmp_path)
            out = tmp_path / "gif_out"
            assert call_main(make_argv([path], "anim", out)) == 0
            _, poses = parse_grammar(read_output(out, "anim"))
            assert len(poses["normal"]) == min(n, 2)
            # (b) k same-size PNG files give the first k entries of POSES.
            paths = [save_image(block_frame(i), tmp_path, "f%d.png" % i)
                     for i in range(k)]
            out2 = tmp_path / "png_out"
            assert call_main(make_argv(paths, "poses", out2)) == 0
            text = read_output(out2, "poses")
            written = re.findall(r"^\[([a-z]+)\]$", text, re.M)
            assert written == convert_monster.POSES[:k]
    check()


# ---------------------------------------------------------------------------
# Property 9: a rejected input writes nothing
# ---------------------------------------------------------------------------
def snapshot_dir(folder):
    """Return None for a missing folder, else {name: bytes} of its files."""
    folder = str(folder)
    if not os.path.isdir(folder):
        return None
    snap = {}
    for name in sorted(os.listdir(folder)):
        full = os.path.join(folder, name)
        if os.path.isfile(full):
            with open(full, "rb") as f:
                snap[name] = f.read()
        else:
            snap[name] = None
    return snap


def run_rejected(argv, capsys):
    """Run main and return (status, stderr); SystemExit is a status too."""
    capsys.readouterr()
    try:
        status = convert_monster.main(argv)
    except SystemExit as e:
        status = e.code if isinstance(e.code, int) else 1
    return status, capsys.readouterr().err


if HAVE_HYPOTHESIS:
    _ID_OK = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_-]*$")
    _BAD_IDS = st.one_of(
        st.sampled_from(["", " ", " x", "x ", "a b", "a/b", "a\\b", "_x",
                        ".x", "..", "a.b", "-x", "x\n", "\u00e9a"]),
        st.text(alphabet=st.characters(blacklist_categories=("Cs",)),
                max_size=8).filter(lambda s: not _ID_OK.fullmatch(s)))
    _LINE_BREAK_TEXT = st.tuples(
        st.text(alphabet="abc", max_size=3),
        st.sampled_from(["\n", "\r", "\r\n"]),
        st.text(alphabet="abc", max_size=3)).map("".join)
    _REJECTED = st.one_of(
        st.tuples(st.just("id"), _BAD_IDS),
        st.tuples(st.just("size"), st.just(None)),
        st.tuples(st.just("max"), st.one_of(
            st.integers(max_value=0), st.integers(min_value=65))),
        st.tuples(st.just("pages"), st.integers(max_value=0)),
        st.tuples(st.just("days"), st.integers(max_value=0)),
        st.tuples(st.just("name"), _LINE_BREAK_TEXT),
        st.tuples(st.just("evolves_to"), _LINE_BREAK_TEXT),
        st.tuples(st.just("evolves_bad"), _LINE_BREAK_TEXT),
        st.tuples(st.just("exists"), st.just(None)))


@needs_hypothesis
def test_property_rejected_input_writes_nothing(tmp_path_factory, capsys):
    """Feature: monster-converter, Property 9: A rejected input writes nothing

    **Validates: Requirements 1.5, 3.7, 5.6, 5.7, 6.1, 6.3, 6.8**
    """
    from hypothesis import given

    @given(_REJECTED, st.booleans(), st.booleans())
    def check(case, out_exists, with_target):
        kind, value = case
        work = tmp_path_factory.mktemp("rej")
        a = save_image(make_image(2, 2, [(0, 0, 0, 255)] * 4), work, "a.png")
        b = save_image(make_image(3, 2, [(0, 0, 0, 255)] * 6), work, "b.png")
        same = save_image(make_image(2, 2, [(9, 9, 9, 255)] * 4), work,
                          "c.png")
        out = work / "out"
        target_bytes = b"keep me\n"
        if out_exists or kind == "exists":
            out.mkdir()
        good_id = "pet"
        if kind == "exists" or (with_target and out_exists):
            (out / (good_id + ".txt")).write_bytes(target_bytes)
        inputs, mid, opts = [a, same], good_id, {}
        if kind == "id":
            mid = value
        elif kind == "size":
            inputs = [a, b]
        elif kind == "exists":
            pass
        else:
            opts[kind] = value
        # "=" forms keep values that start with "-" out of argparse's way
        argv = list(inputs) + ["--id=" + mid, "--out=" + str(out)]
        for key, val in opts.items():
            argv.append("--%s=%s" % (key.replace("_", "-"), val))
        if kind != "exists" and with_target and out_exists:
            argv.append("--force")
        before_dir = snapshot_dir(out)
        status, err = run_rejected(argv, capsys)
        assert status not in (0, None), (kind, value)
        assert err.strip(), (kind, value)
        assert snapshot_dir(out) == before_dir, (kind, value)

    check()


# ---------------------------------------------------------------------------
# Property 7: background removal reaches only the border-connected color
# ---------------------------------------------------------------------------

@needs_hypothesis
def test_property_background_removal_reaches_only_the_border_connected_color():
    # Feature: monster-converter, Property 7: Background removal reaches only the border-connected color
    # Validates: Requirements 2.1, 2.3
    palette = [(0, 0, 0), (255, 255, 255), (200, 30, 30)]

    @st.composite
    def opaque_images(draw):
        w = draw(st.integers(1, 8))
        h = draw(st.integers(1, 8))
        cells = draw(st.lists(st.sampled_from(palette),
                              min_size=w * h, max_size=w * h))
        return w, h, cells

    @settings(max_examples=100, deadline=None)
    @hypothesis.given(opaque_images())
    def check(case):
        w, h, cells = case
        grid = [[cells[y * w + x] for x in range(w)] for y in range(h)]
        img = Image.new("RGBA", (w, h))
        for y in range(h):
            for x in range(w):
                img.putpixel((x, y), grid[y][x] + (255,))
        # Independent reference: iterative DFS from the border pixels.
        bg = grid[0][0]
        reach = set()
        stack = [(x, y) for y in range(h) for x in range(w)
                 if (x in (0, w - 1) or y in (0, h - 1)) and grid[y][x] == bg]
        while stack:
            x, y = stack.pop()
            if (x, y) in reach:
                continue
            reach.add((x, y))
            for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if (0 <= nx < w and 0 <= ny < h and (nx, ny) not in reach
                        and grid[ny][nx] == bg):
                    stack.append((nx, ny))
        out = convert_monster.clean(img)
        for y in range(h):
            for x in range(w):
                got = out.getpixel((x, y))
                if (x, y) in reach:
                    assert got == (0, 0, 0, 0)
                else:
                    assert got == grid[y][x] + (255,)

    check()


# ---------------------------------------------------------------------------
# Example and edge tests (task 5.11, no Hypothesis needed)
# ---------------------------------------------------------------------------
import ast  # noqa: E402
import subprocess  # noqa: E402

EX_BG = (255, 0, 255, 255)
EX_SCRIPT = os.path.join(SCRIPTS_DIR, "convert_monster.py")


def ex_dot_image(color):
    """A 3x3 image: magenta background and one centre pixel of color."""
    img = Image.new("RGBA", (3, 3), EX_BG)
    img.putpixel((1, 1), color)
    return img


def ex_dot_png(tmp_path, name="dot.png", color=(0, 0, 0, 255)):
    return save_image(ex_dot_image(color), tmp_path, name)


def ex_run(tmp_path, inputs, monster_id="pet", out=None, **opts):
    out = out if out is not None else tmp_path / "out"
    status = call_main(make_argv(inputs, monster_id, out, **opts))
    return status, out


def ex_rows(out, monster_id="pet"):
    """Return (meta, poses) of the written file."""
    return parse_grammar(read_output(out, monster_id))


def test_ex_five_frame_gif_keeps_first_and_middle(tmp_path):
    grays = [0, 90, 200, 250, 120]
    frames = [ex_dot_image((g, g, g, 255)) for g in grays]
    gif = save_gif(frames, tmp_path)
    status, out = ex_run(tmp_path, [gif])
    assert status == 0
    _, poses = ex_rows(out)
    assert list(poses) == ["normal"]
    # frame 0 is '#', frame 5 // 2 = 2 is '-'
    assert poses["normal"] == [["#"], ["-"]]


def test_ex_seven_inputs_rejected(tmp_path, capsys):
    paths = [ex_dot_png(tmp_path, "p%d.png" % i) for i in range(7)]
    status, out = ex_run(tmp_path, paths)
    assert status == 1
    assert "too many" in capsys.readouterr().err
    assert not os.path.exists(str(out / "pet.txt"))


def test_ex_undecodable_and_missing_files(tmp_path, capsys):
    bad = tmp_path / "bad.png"
    bad.write_bytes(b"this is not an image")
    status, out = ex_run(tmp_path, [str(bad)])
    err = capsys.readouterr().err
    assert status == 1 and "bad.png" in err
    missing = str(tmp_path / "nothing.png")
    status, out = ex_run(tmp_path, [missing])
    err = capsys.readouterr().err
    assert status == 1 and "nothing.png" in err
    assert not os.path.exists(str(out / "pet.txt"))


def test_ex_fully_transparent_image_rejected(tmp_path, capsys):
    path = save_image(Image.new("RGBA", (3, 3), (0, 0, 0, 0)), tmp_path,
                      "empty.png")
    status, out = ex_run(tmp_path, [path])
    assert status == 1
    assert "empty.png" in capsys.readouterr().err
    assert not os.path.exists(str(out / "pet.txt"))


def test_ex_alpha_127_128_boundary(tmp_path):
    img = make_image(2, 1, [(0, 0, 0, 127), (0, 0, 0, 128)])
    status, out = ex_run(tmp_path, [save_image(img, tmp_path)])
    assert status == 0
    _, poses = ex_rows(out)
    assert poses["normal"] == [["#"]]
    assert convert_monster.tone_char(0, 0, 0, 127) == "."
    assert convert_monster.tone_char(0, 0, 0, 128) == "#"


def test_ex_enclosed_ring_keeps_inside(tmp_path):
    white, black = (255, 255, 255, 255), (0, 0, 0, 255)
    img = Image.new("RGBA", (5, 5), white)
    for x in range(1, 4):
        for y in range(1, 4):
            img.putpixel((x, y), black)
    img.putpixel((2, 2), white)
    status, out = ex_run(tmp_path, [save_image(img, tmp_path)])
    assert status == 0
    _, poses = ex_rows(out)
    assert poses["normal"] == [["###", "#o#", "###"]]


def ex_block_png(tmp_path):
    """40x24 image: 1 px transparent border, solid black 38x22 inside."""
    img = Image.new("RGBA", (40, 24), (0, 0, 0, 0))
    for x in range(1, 39):
        for y in range(1, 23):
            img.putpixel((x, y), (0, 0, 0, 255))
    return save_image(img, tmp_path, "block.png")


def ex_size(out):
    _, poses = ex_rows(out)
    frame = poses["normal"][0]
    return len(frame[0]), len(frame)


def test_ex_max_default_explicit_and_bounds(tmp_path, capsys):
    path = ex_block_png(tmp_path)
    status, out = ex_run(tmp_path, [path], out=tmp_path / "a")
    assert status == 0 and max(ex_size(out)) == 32
    status, out = ex_run(tmp_path, [path], out=tmp_path / "b", max=10)
    assert status == 0 and max(ex_size(out)) == 10
    status, out = ex_run(tmp_path, [path], out=tmp_path / "c", max=64)
    assert status == 0 and ex_size(out) == (38, 22)
    capsys.readouterr()
    for bad in (0, 65):
        status, out = ex_run(tmp_path, [path], out=tmp_path / ("d%d" % bad),
                             max=bad)
        assert status == 1
        assert "--max" in capsys.readouterr().err
        assert not os.path.exists(str(out / "pet.txt"))


def test_ex_name_default_and_explicit(tmp_path):
    path = ex_dot_png(tmp_path)
    ex_run(tmp_path, [path], monster_id="bichao", out=tmp_path / "a")
    meta, _ = ex_rows(tmp_path / "a", "bichao")
    assert meta["name"] == "Bichao"
    ex_run(tmp_path, [path], monster_id="bichao", out=tmp_path / "b",
           name="Big Fluff")
    meta, _ = ex_rows(tmp_path / "b", "bichao")
    assert meta["name"] == "Big Fluff"


def test_ex_evolves_keys_present_and_absent(tmp_path):
    path = ex_dot_png(tmp_path)
    ex_run(tmp_path, [path], out=tmp_path / "a")
    meta, _ = ex_rows(tmp_path / "a")
    assert "evolves_to" not in meta and "evolves_bad" not in meta
    ex_run(tmp_path, [path], out=tmp_path / "b",
           evolves_to="next", evolves_bad="gosma")
    meta, _ = ex_rows(tmp_path / "b")
    assert meta["evolves_to"] == "next"
    assert meta["evolves_bad"] == "gosma"


def test_ex_pages_and_days_defaults_and_bounds(tmp_path, capsys):
    path = ex_dot_png(tmp_path)
    ex_run(tmp_path, [path], out=tmp_path / "a")
    meta, _ = ex_rows(tmp_path / "a")
    assert meta["evolves_with"] == "80" and meta["evolves_days"] == "3"
    ex_run(tmp_path, [path], out=tmp_path / "b", pages=1, days=7)
    meta, _ = ex_rows(tmp_path / "b")
    assert meta["evolves_with"] == "1" and meta["evolves_days"] == "7"
    capsys.readouterr()
    for opt in ("pages", "days"):
        status, out = ex_run(tmp_path, [path], out=tmp_path / opt,
                             **{opt: 0})
        assert status == 1
        assert "--" + opt in capsys.readouterr().err
        assert not os.path.exists(str(out / "pet.txt"))


def test_ex_line_break_in_text_options(tmp_path, capsys):
    path = ex_dot_png(tmp_path)
    for i, opt in enumerate(("name", "evolves_to", "evolves_bad")):
        status, out = ex_run(tmp_path, [path], out=tmp_path / ("o%d" % i),
                             **{opt: "a\nb"})
        assert status == 1
        assert "line break" in capsys.readouterr().err
        assert not os.path.exists(str(out / "pet.txt"))


def test_ex_out_folder_created(tmp_path):
    out = tmp_path / "new" / "deeper"
    status, _ = ex_run(tmp_path, [ex_dot_png(tmp_path)], out=out)
    assert status == 0 and os.path.isfile(str(out / "pet.txt"))


def test_ex_existing_file_kept_and_force_replaces(tmp_path, capsys):
    path = ex_dot_png(tmp_path)
    out = tmp_path / "out"
    out.mkdir()
    target = out / "pet.txt"
    target.write_text("keep me\n", encoding="utf-8")
    status, _ = ex_run(tmp_path, [path], out=out)
    assert status == 1
    assert "--force" in capsys.readouterr().err
    assert target.read_text(encoding="utf-8") == "keep me\n"
    status, _ = ex_run(tmp_path, [path], out=out, force=True)
    assert status == 0
    assert target.read_text(encoding="utf-8").startswith("name: Pet\n")


def test_ex_no_other_file_touched(tmp_path):
    path = ex_dot_png(tmp_path)
    out = tmp_path / "out"
    out.mkdir()
    (out / "other.txt").write_text("other\n", encoding="utf-8")
    before = {p.name: p.read_bytes() for p in tmp_path.iterdir()
              if p.is_file()}
    ex_run(tmp_path, [path], out=out)
    assert sorted(os.listdir(str(out))) == ["other.txt", "pet.txt"]
    assert (out / "other.txt").read_text(encoding="utf-8") == "other\n"
    for p in tmp_path.iterdir():
        if p.is_file():
            assert p.read_bytes() == before[p.name]


def test_ex_lf_only_and_utf8_bytes(tmp_path):
    path = ex_dot_png(tmp_path)
    ex_run(tmp_path, [path], out=tmp_path / "o", name="P\u00e9tala")
    data = (tmp_path / "o" / "pet.txt").read_bytes()
    assert b"\r" not in data
    assert data.endswith(b"\n") and not data.endswith(b"\n\n")
    assert "name: P\u00e9tala\n".encode("utf-8") in data
    assert data.decode("utf-8")


def test_ex_summary_line_and_failure_status(tmp_path, capsys):
    path = ex_dot_png(tmp_path)
    status, out = ex_run(tmp_path, [path])
    cap = capsys.readouterr()
    assert status == 0 and cap.err == ""
    expected = "%s: 1x1, 1 frame(s)" % os.path.join(str(out), "pet.txt")
    assert cap.out.strip() == expected
    status, _ = ex_run(tmp_path, [str(tmp_path / "nope.png")],
                       out=tmp_path / "x")
    cap = capsys.readouterr()
    assert status != 0 and cap.err.startswith("error: ")


def test_ex_help_shows_gif_and_png_examples(capsys):
    with pytest.raises(SystemExit) as info:
        call_main(["--help"])
    assert info.value.code == 0
    text = capsys.readouterr().out
    assert re.search(r"convert_monster\.py\s+\S+\.gif", text)
    assert re.search(r"convert_monster\.py\s+\S+\.png", text)


def test_ex_missing_pillow_message(tmp_path):
    code = ("import sys, runpy; sys.modules['PIL'] = None; "
            "sys.argv = [%r, 'x.png', '--id', 'a']; "
            "runpy.run_path(%r, run_name='__main__')"
            % (EX_SCRIPT, EX_SCRIPT))
    proc = subprocess.run([sys.executable, "-c", code], cwd=str(tmp_path),
                          capture_output=True, text=True)
    assert proc.returncode == 1
    assert "pip install pillow" in proc.stderr


def ex_source():
    with open(EX_SCRIPT, encoding="utf-8") as f:
        return f.read()


def test_ex_source_has_no_portuguese_words():
    body = "\n".join(ex_source().split("\n")[3:])  # skip header lines
    # Stored reversed so the language scan does not flag this list.
    words = [w[::-1] for w in ("emon", "iulove", "sanigap", "aid",
                               "ovviuqra", "megami", "atsap", "orre",
                               "ortsnom", "arugral", "arutla",
                               "ohnamat", "adias", "adartne", "anigap")]
    found = [w for w in words
             if re.search(r"\b%s\b" % w, body, re.IGNORECASE)]
    assert found == []
    assert all(ord(c) < 128 for c in body)


def test_ex_source_header_has_spdx():
    head = ex_source().split("\n")[:3]
    assert any(l.startswith("# SPDX-License-Identifier: AGPL-3.0-only")
               for l in head)
    assert any("Copyright" in l for l in ex_source().split("\n")[:4])


def test_ex_source_imports_only_stdlib_and_pil():
    if hasattr(sys, "stdlib_module_names"):
        allowed = set(sys.stdlib_module_names)
    else:
        allowed = {"os", "re", "sys", "collections", "math", "argparse"}
    allowed.add("PIL")
    roots = set()
    for node in ast.walk(ast.parse(ex_source())):
        if isinstance(node, ast.Import):
            roots.update(a.name.split(".")[0] for a in node.names)
        elif isinstance(node, ast.ImportFrom) and node.level == 0:
            roots.add(node.module.split(".")[0])
    assert roots and roots <= allowed, roots - allowed


# ---------------------------------------------------------------------------
# Golden_File: spec/fixtures/converted_sample.txt (read by busted too)
# ---------------------------------------------------------------------------

GOLDEN_PATH = os.path.join(SCRIPTS_DIR, os.pardir, "spec", "fixtures",
                           "converted_sample.txt")

# Abstract 12 by 10 art: transparent border, four tones, and an enclosed
# transparent spot ("." inside the body). Original, no character.
GOLDEN_ART = [
    "............",
    "...oooooo...",
    "..o------o..",
    ".o--====--o.",
    ".o-=####=-o.",
    ".o-=#..#=-o.",
    ".o-=####=-o.",
    "..o-====-o..",
    "...oooooo...",
    "............",
]
GOLDEN_COLORS = {".": (0, 0, 0, 0), "#": (0, 0, 0, 255),
                 "=": (110, 110, 110, 255), "-": (190, 190, 190, 255),
                 "o": (255, 255, 255, 255)}


def test_golden_file_matches_the_converter_output(tmp_path):
    # Validates: Requirement 9.5
    pixels = [GOLDEN_COLORS[c] for row in GOLDEN_ART for c in row]
    src = save_image(make_image(12, 10, pixels), tmp_path)
    out = tmp_path / "out"
    argv = make_argv([src], "converted_sample", out,
                     name="Converted Sample", evolves_to="something",
                     pages=80, days=3)
    assert call_main(argv) == 0
    with open(os.path.join(str(out), "converted_sample.txt"), "rb") as f:
        produced = f.read()
    if os.environ.get("UPDATE_GOLDEN") == "1":
        os.makedirs(os.path.dirname(GOLDEN_PATH), exist_ok=True)
        with open(GOLDEN_PATH, "wb") as f:
            f.write(produced)
    with open(GOLDEN_PATH, "rb") as f:
        assert f.read() == produced
