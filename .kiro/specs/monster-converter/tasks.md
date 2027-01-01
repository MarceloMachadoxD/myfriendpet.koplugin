# Implementation Plan: monster-converter

## Overview

Rewrite the author's `converter_monstro.py` as `scripts/convert_monster.py` (Python 3 with Pillow), then test it with pytest and Hypothesis, tie it to the Lua side with a Golden_File and a busted spec, and document it in both READMEs and the steering files. Implementation language: Python for the tool and its tests, Lua for the busted spec, PowerShell is not touched.

Commits follow `commits.md`: the tool and its pytest tests under `scripts`, the busted spec and fixture under `spec`, the READMEs under `docs`, and the steering files under `steering`.

## Tasks

- [x] 1. Create the Converter skeleton
  - [x] 1.1 Create `scripts/convert_monster.py` with the constants and pure helpers
    - Add the SPDX and copyright header lines and a one-line purpose comment, all in English.
    - Add the guarded `import PIL` that prints `pip install pillow` and exits with status 1 when run as a script.
    - Define `ConverterError`, `POSES`, `TONES`, `THRESHOLDS = (64, 160, 232)`, `MAX_SIDE = 64`, `DEFAULT_LIMIT = 32`.
    - Implement `tone_char` with integer math and `validate_id` with the pattern `^[A-Za-z0-9][A-Za-z0-9_-]*$`.
    - _Requirements: 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 6.1, 8.1, 8.2, 8.3, 8.4, 8.5_
  - [x] 1.2 Update `.gitignore`
    - Add `__pycache__/`, `.pytest_cache/` and `.hypothesis/`.
    - _Requirements: 8.3_

- [x] 2. Implement the image functions
  - [x] 2.1 Implement `clean`
    - Flood fill from the border over the top-left color when no pixel has alpha below 128.
    - Set alpha below 128 to `(0, 0, 0, 0)` and every other pixel to alpha 255.
    - _Requirements: 2.1, 2.2, 2.3_
  - [x] 2.2 Implement `detect_scale`
    - Try only the divisors of `gcd(w, h)`, from the largest down to 2, compare bytes after a NEAREST shrink and enlarge.
    - _Requirements: 3.1, 3.2_
  - [x] 2.3 Implement `common_box`, `reduce_size` and `frame_rows`
    - Raise `ConverterError` naming the image for a frame with no opaque pixel.
    - Keep each side at least 1 and the longer side at most the limit.
    - _Requirements: 1.6, 1.8, 3.3, 3.4_
  - [x] 2.4 Implement `load_frames`
    - One input: distinct frames after cleaning, keep the first and the middle one when there are more than two.
    - Two to six inputs: one frame each, poses from `POSES`. More than six or a size mismatch raises an error.
    - Wrap file open and decode failures in a `ConverterError` that names the file.
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 1.7_

- [x] 3. Implement text building, output and the command line
  - [x] 3.1 Implement `build_text`
    - Write only the five accepted keys, keys before the first pose, one blank line before each `[pose]`, final line break.
    - _Requirements: 5.1, 5.2, 5.3, 5.4, 5.5, 7.3, 7.4, 7.5, 7.6_
  - [x] 3.2 Implement `write_output`
    - Create the folder for `--out`, refuse an existing file without `--force`, write UTF-8 with `\n` and touch no other file.
    - _Requirements: 6.2, 6.3, 6.4, 6.5, 6.6_
  - [x] 3.3 Implement `convert`, option validation, `main` and the help text
    - English options: `--id`, `--name`, `--evolves-to`, `--evolves-bad`, `--pages`, `--days`, `--max`, `--out`, `--force`.
    - Validate options first, build the whole text in memory, then write. Reject `--max` outside 1 to 64, `--pages` or `--days` below 1, and line breaks in text options.
    - Print the path, the size and the frame count on success. Print `error: ...` to standard error and return 1 on a `ConverterError`.
    - Put one GIF example and one PNG example in the `--help` text.
    - _Requirements: 3.5, 3.6, 3.7, 5.6, 5.7, 6.7, 6.8, 7.1, 7.2, 10.6_

- [x] 4. Checkpoint
  - Run a manual conversion of a synthetic image, parse the result by eye against `monsters/_template.txt`, and ask the user if questions come up.

- [x] 5. Write the Python tests in `scripts/tests/test_convert_monster.py`
  - [x] 5.1 Create the test module and shared builders
    - Start with `pytest.importorskip("PIL")` and `importorskip("hypothesis")` where the properties need it, so the tests skip when they are missing.
    - Add Hypothesis strategies for small RGBA images, a grammar checker that mirrors `Format.parseTxt`, and a reference copy of `Frame.toneChar`.
    - _Requirements: 9.1, 9.2_
  - [x] 5.2 Write property test for tone mapping
    - **Property 1: Tone mapping agrees with the plugin**
    - **Validates: Requirements 4.1, 4.2, 4.3, 4.4, 4.5, 4.6, 4.7, 2.2**
    - Include an exhaustive loop over gray levels 0 to 255 for Requirement 9.4.
  - [x] 5.3 Write property test for rectangular output
    - **Property 2: Output frames are rectangular**
    - **Validates: Requirements 1.8**
  - [x] 5.4 Write property test for the size limit
    - **Property 3: Output respects the size limit**
    - **Validates: Requirements 3.4, 3.5, 3.6, 7.2**
  - [x] 5.5 Write property test for format acceptance
    - **Property 4: Output is accepted by the monster format**
    - **Validates: Requirements 7.1, 7.3, 7.4, 7.5, 7.6**
  - [x] 5.6 Write property test for enlarged art
    - **Property 5: Enlarged art converts like the original**
    - **Validates: Requirements 3.1, 3.2**
  - [x] 5.7 Write property test for the common crop box
    - **Property 6: Common crop keeps every opaque pixel**
    - **Validates: Requirements 3.3**
  - [x] 5.8 Write property test for background removal
    - **Property 7: Background removal reaches only the border-connected color**
    - **Validates: Requirements 2.1, 2.3**
  - [x] 5.9 Write property test for frame count and pose order
    - **Property 8: Frame count and pose order follow the inputs**
    - **Validates: Requirements 1.1, 1.3**
  - [x] 5.10 Write property test for rejected inputs
    - **Property 9: A rejected input writes nothing**
    - **Validates: Requirements 1.5, 3.7, 5.6, 5.7, 6.1, 6.3, 6.8**
  - [x] 5.11 Write the example and edge tests
    - Cover the first and middle frame of a five-frame GIF, seven inputs, an undecodable file, a fully transparent image, the alpha 127 and 128 boundary, the enclosed ring, `--max` 0 and 65, name and metadata defaults, `--out`, `--force`, no other file touched, LF only, summary output, help text and the missing-Pillow message.
    - Add a source scan for Portuguese words, the SPDX header and the imports.
    - _Requirements: 1.2, 1.4, 1.6, 1.7, 2.2, 2.3, 3.5, 3.6, 3.7, 5.1, 5.2, 5.3, 5.4, 5.5, 5.6, 5.7, 6.2, 6.3, 6.4, 6.5, 6.6, 6.7, 8.1, 8.2, 8.4, 8.5, 9.3, 10.6_

- [x] 6. Tie the Converter to the Lua side
  - [x] 6.1 Add the Golden_File test and generate the fixture
    - Build a 12 by 10 abstract synthetic image with four tones, a transparent border and an enclosed spot, convert it and compare with `spec/fixtures/converted_sample.txt`.
    - Rewrite the fixture when `UPDATE_GOLDEN=1` is set. Generate and commit the file.
    - _Requirements: 9.5_
  - [x] 6.2 Write `spec/monster_converter_spec.lua`
    - ASCII only, no KOReader `require`, plain file reads like the other specs.
    - Parse the fixture with `Format.parseTxt` and check the characters and the 64 by 64 limit.
    - Compare `THRESHOLDS` and `MAX_SIDE` read from the Python source with `Frame.THRESHOLDS` and `Format.MAX_SIDE`.
    - Check the header lines, that `release.ps1` does not pack `scripts`, and that both READMEs mention `convert_monster.py` and say it is not part of the plugin.
    - _Requirements: 7.1, 7.2, 8.1, 8.2, 8.6, 9.5, 9.6, 9.7, 9.8, 10.1, 10.2, 10.3_
  - [x] 6.3 Add the Python files to `spec/language_scan_spec.lua`
    - Add `scripts/convert_monster.py` and `scripts/tests/test_convert_monster.py` to `textFiles`.
    - Run `busted` and confirm it passes with no Python installed.
    - _Requirements: 8.1, 9.9_

- [x] 7. Update the documentation and steering
  - [x] 7.1 Add "Way 3: convert an image or GIF" to `README.md`
    - Explain `pip install pillow`, the GIF and PNG commands, every option, that the tool is for developers and is not in the plugin zip, and that the result goes in `koreader/myfriendpet/`, which the plugin never changes.
    - Add one line under "For developers". Do not claim it works on any device.
    - _Requirements: 10.1, 10.3, 10.4, 10.5_
  - [x] 7.2 Add the same section to `README.pt-BR.md`
    - Keep it in sync with `README.md`.
    - _Requirements: 10.2, 10.3_
  - [x] 7.3 Update `.kiro/steering/structure.md` and `tech.md`
    - Add `scripts/convert_monster.py` to the layout, add the new specs and the pytest command to the test list, and state that the Converter's tone constants must equal `Frame.THRESHOLDS`.
    - _Requirements: 8.3, 9.1, 9.7_

- [x] 8. Final checkpoint
  - Run `busted` and `pytest scripts/tests`, then list the manual checks of the design for the user to run and leave them to the user.

## Notes

- Tasks marked `*` are optional property tests. The example tests in 5.11 stay required.
- Each property test carries the tag `Feature: monster-converter, Property N: <title>` and runs at least 100 examples.
- An assistant cannot run a device or the emulator. Loading a converted monster in KOReader is a manual check for the user and must not be reported as passed.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "1.2"] },
    { "id": 1, "tasks": ["2.1", "2.2", "2.3", "3.1", "3.2"] },
    { "id": 2, "tasks": ["2.4"] },
    { "id": 3, "tasks": ["3.3"] },
    { "id": 4, "tasks": ["4"] },
    { "id": 5, "tasks": ["5.1", "7.1", "7.2", "7.3", "6.3"] },
    { "id": 6, "tasks": ["5.2", "5.3", "5.4", "5.5", "5.6", "5.7", "5.8", "5.9", "5.10", "5.11"] },
    { "id": 7, "tasks": ["6.1"] },
    { "id": 8, "tasks": ["6.2"] },
    { "id": 9, "tasks": ["8"] }
  ]
}
```
