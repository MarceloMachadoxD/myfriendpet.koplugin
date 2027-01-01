# Requirements Document

## Introduction

The author wrote a standalone Python script (`converter_monstro.py`) that turns a GIF or a set of PNG images into a MyFriendPet monster `.txt` file. This feature reviews that script, fixes its problems, tests it and adds it to the plugin repository as a developer tool.

The script is a tool for people who make monsters. It does not run inside KOReader and is not part of the plugin at run time. The plugin keeps working with hand-drawn `.txt` files and PNG strips exactly as before.

Review findings that drive these requirements:

- The command line, docstring and messages are in Portuguese. Project rules require English for code, comments and messages.
- The tone thresholds (64, 160, 232) are copied from `Frame.THRESHOLDS` and use floating point. `Frame.toneChar` uses integer math because floating point put pure gray 64 below 64. The two can disagree.
- The script writes into the current directory, overwrites existing files without asking and does not check the `--id`. The plugin skips ids that start with `_` or `.`.
- Images past the sixth are ignored without a warning. A frame with no opaque pixel is reported only after the crop step.
- The enlargement factor is found after cropping to the bounding box, so a crop offset that is not a multiple of the factor hides the real factor.
- Nothing checks that the output is accepted by `Format.parseTxt`.
- The script has no license header, no tests and no documentation.

## Glossary

- **Converter**: The Python command line tool `scripts/convert_monster.py`, the result of this feature.
- **Monster_File**: A `.txt` file in the monster format read by `Format.parseTxt`: metadata keys followed by pose sections of character rows.
- **Format**: The Lua module `mfp_format`, which parses a Monster_File and limits a frame to 64 by 64 characters.
- **Frame_Module**: The Lua module `mfp_frame`, which defines the tone characters (`Frame.TONES`) and thresholds (`Frame.THRESHOLDS`).
- **Tone_Character**: One of `#` (black), `=` (dark gray), `-` (light gray), `o` (white) for an opaque pixel, or `.` for a transparent pixel.
- **Input_Image**: A GIF or PNG file given to the Converter.
- **Pose**: A section of a Monster_File: `normal`, `happy`, `sleeping`, `sad` or `eating`.
- **Pose_Order**: The order in which several Input_Images map to poses: `normal`, `normal`, `happy`, `sleeping`, `sad`, `eating`.
- **Scale_Factor**: The integer by which pixel art was enlarged in an Input_Image. A factor of 1 means real size.
- **Output_Directory**: The folder where the Converter writes the Monster_File. The default is the current directory.
- **Monster_Id**: The file name of the Monster_File without `.txt`. It is the monster id in the plugin.
- **Golden_File**: A Monster_File committed under `spec/fixtures/` that the busted suite parses and the Converter tests compare against.

## Requirements

### Requirement 1: Conversion of images into a Monster_File

**User Story:** As a monster author, I want to convert a GIF or PNG files into a Monster_File, so that I do not have to draw every character by hand.

#### Acceptance Criteria

1. WHEN the Converter receives one Input_Image and a Monster_Id, THE Converter SHALL write a Monster_File holding a `[normal]` Pose with one frame for each distinct frame of the image, up to two frames.
2. WHEN the Converter receives an animated GIF with more than two distinct frames, THE Converter SHALL keep the first frame and the frame at the middle index of the distinct frames.
3. WHEN the Converter receives two to six Input_Images, THE Converter SHALL assign them to poses following the Pose_Order.
4. IF the Converter receives more than six Input_Images, THEN THE Converter SHALL exit with an error that names the limit and SHALL NOT write a Monster_File.
5. IF the Input_Images do not all have the same size, THEN THE Converter SHALL exit with an error and SHALL NOT write a Monster_File.
6. IF an Input_Image has no opaque pixel after cleaning, THEN THE Converter SHALL exit with an error that names the image and SHALL NOT write a Monster_File.
7. IF an Input_Image cannot be opened or decoded, THEN THE Converter SHALL exit with an error that names the file and SHALL NOT write a Monster_File.
8. WHEN the Converter writes a frame, THE Converter SHALL write one row per line, each row with the same number of Tone_Characters.

### Requirement 2: Background and transparency cleaning

**User Story:** As a monster author, I want the image background removed, so that the monster does not appear inside a colored box.

#### Acceptance Criteria

1. WHEN an Input_Image has no pixel with alpha below 128, THE Converter SHALL make transparent the pixels of the color found at the top left corner that connect to the image border through pixels of that same color.
2. THE Converter SHALL treat a pixel with alpha below 128 as transparent and any other pixel as opaque.
3. WHEN the Converter removes a background, THE Converter SHALL keep pixels of the same color that are not connected to the image border.

### Requirement 3: Size detection and reduction

**User Story:** As a monster author, I want enlarged pixel art brought back to its real size, so that the monster is small, sharp and fits the 64 by 64 limit.

#### Acceptance Criteria

1. THE Converter SHALL detect the Scale_Factor of the Input_Images before cropping them.
2. WHEN several Input_Images are given, THE Converter SHALL use the greatest factor that is a Scale_Factor of every image.
3. THE Converter SHALL crop all frames to the same box, the smallest box that holds every opaque pixel of every frame.
4. WHEN the cropped frame divided by the Scale_Factor is larger than the size limit on its longer side, THE Converter SHALL reduce it proportionally to the size limit with each side at least 1.
5. THE Converter SHALL use a default size limit of 32 pixels.
6. WHERE the `--max` option is given, THE Converter SHALL use its value as the size limit.
7. IF the `--max` value is below 1 or above 64, THEN THE Converter SHALL exit with an error and SHALL NOT write a Monster_File.

### Requirement 4: Tone mapping consistent with the plugin

**User Story:** As a monster author, I want the converted tones to match what the plugin does, so that a converted monster looks the same as one drawn with the plugin's own rules.

#### Acceptance Criteria

1. WHEN a pixel is transparent, THE Converter SHALL write `.`.
2. WHEN a pixel is opaque, THE Converter SHALL compute its tone as 299 times red plus 587 times green plus 114 times blue, using integer math only.
3. WHEN the computed tone is below 64000, THE Converter SHALL write `#`.
4. WHEN the computed tone is at least 64000 and below 160000, THE Converter SHALL write `=`.
5. WHEN the computed tone is at least 160000 and below 232000, THE Converter SHALL write `-`.
6. WHEN the computed tone is at least 232000, THE Converter SHALL write `o`.
7. THE Converter SHALL produce the same Tone_Character as `Frame.toneChar` for every red, green and blue value with alpha at least 128.

### Requirement 5: Monster metadata

**User Story:** As a monster author, I want to set the name and evolution of the monster on the command line, so that the file is ready to use.

#### Acceptance Criteria

1. THE Converter SHALL write the `name` key with the value of `--name`, or with the Monster_Id with its first letter in upper case when `--name` is absent.
2. WHERE the `--evolves-to` option is given, THE Converter SHALL write the `evolves_to` key with its value.
3. WHERE the `--evolves-bad` option is given, THE Converter SHALL write the `evolves_bad` key with its value.
4. THE Converter SHALL write the `evolves_with` key with the value of `--pages`, with a default of 80.
5. THE Converter SHALL write the `evolves_days` key with the value of `--days`, with a default of 3.
6. IF `--pages` or `--days` is below 1, THEN THE Converter SHALL exit with an error and SHALL NOT write a Monster_File.
7. IF `--name`, `--evolves-to` or `--evolves-bad` holds a line break, THEN THE Converter SHALL exit with an error and SHALL NOT write a Monster_File.

### Requirement 6: Safe output

**User Story:** As a monster author, I want the tool to protect my existing files, so that a typo does not destroy a monster I drew.

#### Acceptance Criteria

1. IF the Monster_Id is empty, starts with `_` or `.`, or holds a character other than letters, digits, `-` and `_`, THEN THE Converter SHALL exit with an error and SHALL NOT write a Monster_File.
2. WHERE the `--out` option is given, THE Converter SHALL write the Monster_File in that Output_Directory and SHALL create the folder when it does not exist.
3. IF the target Monster_File already exists and `--force` is absent, THEN THE Converter SHALL exit with an error and SHALL NOT change the existing file.
4. WHERE `--force` is given, THE Converter SHALL replace an existing Monster_File.
5. THE Converter SHALL NOT write, change or delete any file other than the Monster_File.
6. THE Converter SHALL write the Monster_File as UTF-8 text with `\n` line breaks.
7. WHEN the Converter finishes, THE Converter SHALL print the path of the Monster_File, its size in characters and the number of frames.
8. IF the Converter fails for any reason, THEN THE Converter SHALL exit with a non-zero status and an error message on the standard error stream.

### Requirement 7: Output accepted by the plugin

**User Story:** As a monster author, I want every file the tool writes to load in the plugin, so that I never get a monster that fails to appear.

#### Acceptance Criteria

1. THE Converter SHALL write only files that `Format.parseTxt` accepts without error.
2. THE Converter SHALL write frames of at most 64 rows and 64 characters per row.
3. THE Converter SHALL write the metadata keys before the first Pose section.
4. THE Converter SHALL separate Pose sections with one blank line.
5. THE Converter SHALL write each Pose section as a header line `[pose]` followed by the frame rows.
6. THE Converter SHALL write only these keys: `name`, `evolves_to`, `evolves_with`, `evolves_days`, `evolves_bad`.

### Requirement 8: English interface and project conventions

**User Story:** As a maintainer, I want the tool to follow the project rules, so that the repository stays consistent.

#### Acceptance Criteria

1. THE Converter SHALL use English for identifiers, comments, the help text, the options and every message.
2. THE Converter SHALL start with the SPDX license line `AGPL-3.0-only` and the copyright line used by the Lua files.
3. THE Converter SHALL live at `scripts/convert_monster.py`.
4. THE Converter SHALL need only the Python standard library and Pillow.
5. IF Pillow is not installed, THEN THE Converter SHALL exit with a message that says to run `pip install pillow`.
6. THE release script SHALL NOT pack the Converter into the plugin zip.
7. THE Converter SHALL be free of code copied from other authors and SHALL NOT convert art of characters from games, anime or movies in its examples.

### Requirement 9: Automated tests

**User Story:** As a maintainer, I want the converter tested, so that a change to the tool or to the monster format is caught.

#### Acceptance Criteria

1. THE Converter SHALL have Python tests that run with `pytest` and build their images in memory or in a temporary folder.
2. WHERE Pillow is not installed, THE Python tests SHALL be skipped and SHALL NOT fail.
3. THE Python tests SHALL cover cleaning, Scale_Factor detection, cropping, reduction, tone mapping, metadata, pose assignment, safe output and every error path of Requirements 1, 3, 5 and 6.
4. THE Python tests SHALL check that a tone computed for each gray level from 0 to 255 agrees with the thresholds of the Frame_Module.
5. THE repository SHALL hold a Golden_File generated by the Converter from a synthetic image, under `spec/fixtures/`.
6. THE busted suite SHALL parse the Golden_File with `Format.parseTxt` and SHALL check that every row uses only Tone_Characters and that no frame exceeds 64 by 64.
7. THE busted suite SHALL check that the tone thresholds used by the Converter equal `Frame.THRESHOLDS`, by reading the constants from the Converter source.
8. THE new busted spec SHALL be ASCII only and SHALL NOT `require` KOReader.
9. WHEN `busted` runs without Python or Pillow installed, THE busted suite SHALL still pass.

### Requirement 10: Documentation

**User Story:** As a monster author, I want to learn how to use the tool, so that I can create monsters without reading the code.

#### Acceptance Criteria

1. THE README.md SHALL describe how to install Pillow, run the Converter for a GIF and for several PNG files, and every option.
2. THE README.pt-BR.md SHALL hold the same section in Brazilian Portuguese.
3. THE README.md and README.pt-BR.md SHALL state that the Converter is a developer tool that does not run in KOReader and is not part of the plugin zip.
4. THE README.md SHALL tell the author to put the result in `koreader/myfriendpet/` and that the plugin never changes that folder.
5. THE README.md SHALL NOT claim that the Converter works on any device, because the plugin is tested only on the Kindle 10th generation.
6. THE Converter SHALL print a help text with examples when run with `--help`.
