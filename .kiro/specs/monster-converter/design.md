# Design Document

## Overview

The Converter is a single Python file, `scripts/convert_monster.py`, that turns a GIF or up to six PNG files into a Monster_File. It is a developer tool. It never runs in KOReader, and the release script does not pack it (the release whitelist has no `scripts/` folder).

The design starts from the author's `converter_monstro.py` and keeps its idea: clean the background, detect enlarged pixel art, crop, reduce, map tones to characters. It changes how the code is organized and fixes the review findings.

Key decisions:

- **Python with Pillow stays.** Pillow decodes GIF and PNG and resizes with NEAREST. Lua has no decoder outside KOReader, and the Blitbuffer path does not read GIF.
- **Split into small functions that take and return Pillow images or plain values.** Only `main` reads arguments, touches the disk or prints. This makes each rule testable on its own.
- **Tone mapping uses integer math.** The Converter repeats `Frame.THRESHOLDS` as constants (64, 160, 232) and a test ties both copies together. The tone is `299*r + 587*g + 114*b` compared with `limit * 1000`, the same as `Frame.toneChar`.
- **Detect the Scale_Factor before cropping.** The crop offset no longer hides the factor.
- **Validate everything before writing.** The Converter builds the whole text in memory and writes it once, so a failure leaves the disk unchanged.
- **Write only through a guarded path.** The id is validated, the output folder is explicit, and an existing file needs `--force`.
- **Cross-language contract with a Golden_File.** A committed `.txt` is parsed by the real `Format.parseTxt` in busted. pytest regenerates it and compares.

### Assumptions

- The Converter is run by a monster author on a desktop with Python 3.8 or newer. It is not tested on a device.
- Downscaling keeps NEAREST. It keeps the pixel art crisp and never invents tones the 4-tone display would then have to round again.
- A single input with one distinct frame gives a one-frame `[normal]` pose. The plugin shows pose icons when poses are missing.

## Architecture

```mermaid
flowchart TD
    A[argv] --> B[parse_args + validate_options]
    B --> C[load_frames]
    C --> D[clean each frame]
    D --> E[check same size + not empty]
    E --> F[detect_scale on whole frames]
    F --> G[common crop box]
    G --> H[divide by scale, reduce to limit]
    H --> I[tone_char per pixel]
    I --> J[build_text]
    J --> K[write_output guarded]
    K --> L[print summary]
    B -. ConverterError .-> X[stderr + exit 1]
    C -. ConverterError .-> X
    E -. ConverterError .-> X
    K -. ConverterError .-> X
```

Files added or changed:

| Path | Purpose |
|---|---|
| `scripts/convert_monster.py` | The Converter. |
| `scripts/tests/test_convert_monster.py` | pytest suite, with Hypothesis for the properties. |
| `spec/fixtures/converted_sample.txt` | Golden_File made by the Converter from a synthetic image. |
| `spec/monster_converter_spec.lua` | busted checks: parse the Golden_File, threshold constants, header, imports, release whitelist, docs. |
| `spec/language_scan_spec.lua` | Add the `.py` files to the English scan list. |
| `.gitignore` | Add `__pycache__/`, `.pytest_cache/`, `.hypothesis/`. |
| `README.md`, `README.pt-BR.md` | New "Way 3: convert an image or GIF" section and a line in "For developers". |
| `.kiro/steering/structure.md`, `tech.md` | List the script and its tests. |

## Components and Interfaces

All code is in `scripts/convert_monster.py`. Image arguments are Pillow `Image` objects in mode `RGBA`.

```python
class ConverterError(Exception): ...          # message shown on stderr, exit code 1

POSES = ["normal", "normal", "happy", "sleeping", "sad", "eating"]   # Pose_Order
TONES = "#=-o"
THRESHOLDS = (64, 160, 232)                   # must equal Frame.THRESHOLDS
MAX_SIDE = 64                                 # must equal Format.MAX_SIDE
DEFAULT_LIMIT = 32

def tone_char(r, g, b, a) -> str              # "." when a < 128, else one of TONES
def clean(img) -> Image                        # transparent background, alpha 0 or 255
def detect_scale(img) -> int                   # greatest k with k x k blocks, 1 when none
def common_box(frames) -> tuple                # union bbox of opaque pixels
def reduce_size(w, h, limit) -> tuple          # proportional, each side >= 1
def frame_rows(img) -> list[str]               # one string per row
def load_frames(paths) -> tuple[list[Image], list[str]]   # frames and their poses
def build_text(name, meta, poses, rows) -> str
def validate_id(monster_id) -> None
def write_output(text, out_dir, monster_id, force) -> str  # returns the path
def convert(args) -> tuple[str, int, int, int]            # path, w, h, frame count
def main(argv=None) -> int                                  # 0, or 1 after printing the error
```

### Command line

```
convert_monster.py INPUT [INPUT ...] --id ID
    [--name NAME] [--evolves-to ID] [--evolves-bad ID]
    [--pages N=80] [--days N=3] [--max N=32] [--out DIR=.] [--force]
```

Option names replace the Portuguese ones of the original (`--nome`, `--evolui`, `--paginas`, `--dias`). The help text carries one GIF example and one PNG example.

### Behavior of each function

- `tone_char`: `tone = 299*r + 587*g + 114*b`. For `i, limit in enumerate(THRESHOLDS)`, return `TONES[i]` when `tone < limit * 1000`. Otherwise return the last tone.
- `clean`: convert to RGBA. When no pixel has alpha below 128, flood fill from the border, starting from every border pixel equal to the top-left color, and set the reached pixels to `(0, 0, 0, 0)`. Then set every pixel with alpha below 128 to `(0, 0, 0, 0)` and every other pixel to alpha 255. Setting alpha 255 is new, and it stops a semi-transparent pixel from counting as a different color in the scale test.
- `detect_scale`: for `k` in the divisors of `gcd(w, h)` from the largest to 2, return the first `k` for which shrinking and enlarging with NEAREST gives back the same bytes. Testing only divisors removes the many useless resizes of the original loop. Return 1 when none fits.
- `common_box`: union of `getchannel("A").getbbox()` of every frame. Raises `ConverterError` naming the image when one frame is empty.
- `reduce_size`: when `max(w, h) <= limit` return `(w, h)`, else scale both sides by `limit / max(w, h)` with rounding and a minimum of 1.
- `load_frames`: one path gives the distinct frames of the file. Distinctness is compared after cleaning. More than two frames keep index 0 and index `len // 2`. Several paths must number 2 to 6, each gives one frame, and the pose of frame `i` is `POSES[i]`. Any problem opening a file raises a `ConverterError` with the file name.
- `validate_id`: accepts `^[A-Za-z0-9][A-Za-z0-9_-]*$`. An id that starts with `_` or `.` would be skipped by `Frame.pickFiles`, so it is rejected.
- `write_output`: creates the folder when `--out` names one that does not exist, refuses an existing file without `--force`, writes with `newline="\n"` and `encoding="utf-8"`.

### Order of checks in `convert`

1. Validate options (`id`, `max`, `pages`, `days`, text options without line breaks).
2. Load and clean frames. Check the count, the same size and non-empty frames.
3. Detect the scale, crop, reduce, build rows.
4. Build the text in memory.
5. Write the file.

Steps 1 to 4 write nothing. That gives "no file on failure" for Requirements 1, 3, 5 and 6.

### Output layout

```
name: Bicho
evolves_to: next          (only when --evolves-to)
evolves_bad: gosma        (only when --evolves-bad)
evolves_with: 80
evolves_days: 3

[normal]
....
.##.

[normal]
....
```

Keys come before the first pose. A blank line precedes each `[pose]`. The file ends with one line break. Only the five accepted keys are written.

## Data Models

There is no persistent data model. The values that cross function boundaries:

- **Frame**: a Pillow `RGBA` image, alpha 0 or 255 after `clean`.
- **Rows**: `list[str]`, all strings of equal length over `"#=-o."`.
- **Poses**: `list[str]` from `POSES`, as long as the list of frames.
- **Options**: the `argparse.Namespace` with `inputs`, `id`, `name`, `evolves_to`, `evolves_bad`, `pages`, `days`, `max`, `out`, `force`.

## Error Handling

Every failure raises `ConverterError` with an English message. `main` catches it, prints `error: <message>` to standard error and returns 1. Any other exception is a defect, is not caught and shows a traceback. `argparse` errors exit with status 2, which is also non-zero.

| Case | Message points at | Requirement |
|---|---|---|
| More than six inputs | the limit of six | 1.4 |
| Images of different sizes | the sizes found | 1.5 |
| Image with no opaque pixel | the file name | 1.6 |
| File missing or not decodable | the file name | 1.7 |
| `--max` outside 1 to 64 | the accepted range | 3.7 |
| `--pages` or `--days` below 1 | the option | 5.6 |
| Line break in `--name`, `--evolves-to` or `--evolves-bad` | the option | 5.7 |
| Invalid id | the allowed characters | 6.1 |
| Existing file without `--force` | the path, and `--force` | 6.3 |
| Pillow missing | `pip install pillow` | 8.5 |

The import of Pillow sits inside a `try` at the top. On `ImportError` the module prints the message and exits with status 1 when run as a script. When a test imports the module without Pillow, the test file skips itself with `pytest.importorskip("PIL")` before the import.

## Testing Strategy

Properties use **Hypothesis** for Python, with at least 100 examples per property (`max_examples=100`). Images are small (up to 12 by 12 before enlargement) and built in memory. Every property test carries the tag `Feature: monster-converter, Property N: <title>`.

| Layer | Tool | What it covers |
|---|---|---|
| Converter rules | pytest + Hypothesis | Properties 1 to 9 below and the example and edge tests in the next table |
| Cross-language contract | busted | Golden_File parses with `Format.parseTxt`, threshold constants match `Frame.THRESHOLDS`, header, imports, release whitelist, README text |
| Whole suite without Python | busted | Requirement 9.9, `busted` must pass with no Python installed |

Example and edge tests (pytest, no property):

| Topic | Requirements |
|---|---|
| Middle and first frame kept for a GIF with five frames | 1.2 |
| Seven inputs, undecodable file, fully transparent image | 1.4, 1.6, 1.7 |
| Enclosed same-color ring keeps its inside | 2.3 |
| Alpha 127 and 128 boundary | 2.2 |
| `--max` default 32, explicit value, 0 and 65 rejected | 3.5, 3.6, 3.7 |
| Name default, evolves keys present and absent, pages and days defaults and bounds | 5.1 to 5.6 |
| Line break in a text option | 5.7 |
| Out folder created, existing file kept, `--force` replaces, no other file touched | 6.2 to 6.5 |
| LF only, UTF-8, summary line, non-zero status | 6.6 to 6.8 |
| Source scan: no Portuguese words, SPDX header, only stdlib and PIL imports | 8.1, 8.2, 8.4 |
| Help text shows both examples | 10.6 |
| Pillow missing message (run with the import blocked) | 8.5 |

Golden_File: a pytest test builds a 12 by 10 synthetic image with all four tones, a transparent border and an enclosed spot, converts it and compares with `spec/fixtures/converted_sample.txt`. Running with `UPDATE_GOLDEN=1` rewrites the file. The drawing is abstract, so it carries no copyrighted character.

busted checks in `spec/monster_converter_spec.lua` (ASCII only, no KOReader `require`, uses plain file reads like the other specs):

- Parse the Golden_File with `Format.parseTxt`. Every row uses only `#=-o.` and no frame passes 64 by 64. (9.5, 9.6, 7.1, 7.2)
- Read `scripts/convert_monster.py`, find `THRESHOLDS = (...)` and compare with `Frame.THRESHOLDS`. Find `MAX_SIDE = ...` and compare with `Format.MAX_SIDE`. (9.7)
- Header lines and the absence of accented letters. (8.1, 8.2)
- `scripts/release.ps1` has no `scripts` entry in `$folders`. (8.6)
- `README.md` and `README.pt-BR.md` mention `convert_monster.py` and state it is not part of the plugin. (10.1 to 10.4)

### Manual checks left to the user

An assistant cannot run a device. After `busted` and `pytest` pass, the user checks on the emulator and the Kindle that a converted monster copied to `koreader/myfriendpet/`:

1. Shows in the album as a shadow and joins the draw.
2. Draws with the same look as the `.txt` drawn by hand (four tones, transparent background).
3. Logs no `MyFriendPet:` warning when the evolution ids exist.

This is not claimed as tested.

## Correctness Properties

*A property is a statement that holds for all valid inputs. Each one below has one Hypothesis test.*

### Property 1: Tone mapping agrees with the plugin

*For any* red, green, blue in 0 to 255 and any alpha in 0 to 255, `tone_char` returns `.` when alpha is below 128, and otherwise returns the character that a reference copy of `Frame.toneChar` (integer tone compared with `limit * 1000` over `Frame.TONES`) returns.

**Validates: Requirements 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 2.2**

### Property 2: Output frames are rectangular

*For any* valid input, every frame written has the same number of rows, and every row of every frame has the same length as every other row.

**Validates: Requirements 1.8**

### Property 3: Output respects the size limit

*For any* valid image of any size and any limit from 1 to 64, the frame written has width and height each at least 1 and at most the limit, and each at most 64. When the scaled frame was already within the limit it is not changed in size.

**Validates: Requirements 3.4, 3.5, 3.6, 7.2**

### Property 4: Output is accepted by the monster format

*For any* valid input and valid options, the text written passes a grammar check that mirrors `Format.parseTxt`: metadata keys only from the accepted five, all before the first pose, poses only from the five names, rows only over `#=-o.`, and frames separated by blank lines. The busted spec runs the real parser on the Golden_File.

**Validates: Requirements 7.1, 7.3, 7.4, 7.5, 7.6**

### Property 5: Enlarged art converts like the original

*For any* small image, any enlargement factor from 1 to 6 and any placement of the art inside a transparent canvas whose size is a multiple of the factor, converting the enlarged image gives the same text as converting the small image, when the limit is not lower than the small image.

**Validates: Requirements 3.1, 3.2**

### Property 6: Common crop keeps every opaque pixel

*For any* list of frames of the same size with at least one opaque pixel each, the crop box holds every opaque pixel of every frame, and every frame is cut to the same size. Any box that is smaller loses an opaque pixel.

**Validates: Requirements 3.3**

### Property 7: Background removal reaches only the border-connected color

*For any* fully opaque image, after `clean` every pixel that was connected to the border through the top-left color is transparent, and every pixel that was not connected keeps its color and is opaque.

**Validates: Requirements 2.1, 2.3**

### Property 8: Frame count and pose order follow the inputs

*For any* animation of N distinct frames, the `[normal]` pose of the output holds `min(N, 2)` frames. *For any* k from 2 to 6 images of the same size, the poses written are the first k entries of the Pose_Order.

**Validates: Requirements 1.1, 1.3**

### Property 9: A rejected input writes nothing

*For any* invalid input (an id that breaks the allowed pattern, images of different sizes, `--max` outside 1 to 64, `--pages` or `--days` below 1, or a text option with a line break), `main` returns a non-zero status, prints an error on standard error, and leaves the output folder exactly as it was, including the contents of an existing target file.

**Validates: Requirements 1.5, 3.7, 5.6, 5.7, 6.1, 6.3, 6.8**
