-- SPDX-License-Identifier: AGPL-3.0-only
-- Copyright (C) 2026 autores do MyFriend.PET

-- Test helper: paints the blocks of a frame back into row strings.
local Painter = {}

-- Returns a list of frame.h strings, each frame.w long. chars maps a block color
-- to the character to draw; pixels with no block become ".".
function Painter.paint(frame, chars)
    local grid = {}
    for y = 1, frame.h do
        grid[y] = {}
        for x = 1, frame.w do grid[y][x] = "." end
    end
    for _, b in ipairs(frame.blocks) do
        for i = 0, b.w - 1 do
            grid[b.y + 1][b.x + i + 1] = chars[b.color]
        end
    end
    local rows = {}
    for y = 1, frame.h do rows[y] = table.concat(grid[y]) end
    return rows
end

return Painter
