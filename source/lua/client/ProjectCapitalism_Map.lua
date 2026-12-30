-- Project Capitalism: your land (green) and the deeds for sale (yellow, roads blue) on the world map.
require "ProjectCapitalism_Core"
require "ISUI/Maps/ISWorldMap"

PCap.showMap = true

-- one section as rectangles in world tiles, worked out once: for the section under the mouse and the one looked up
local shapes = {}
function PCap.shape(id)
    if shapes[id] then return shapes[id] end
    local s, out = PCap.info(id).span, {}
    if id < 0 then out = { { s[1] * 256, s[2] * 256, s[1] * 256 + 256, s[2] * 256 + 256 } }; shapes[id] = out; return out end
    for cx = s[1], s[3] do
        for cy = s[2], s[4] do
            local g = PCap.grid(cx, cy)
            local open = {}
            for y = 0, g and 63 or -1 do
                local now, x = {}, 0
                while x < 64 do
                    if g[y * 64 + x + 1] == id then
                        local a = x
                        while x < 64 and g[y * 64 + x + 1] == id do x = x + 1 end
                        local k = a * 100 + x
                        local r = open[k]
                        if r then r[4] = cy * 256 + y * 4 + 4 else r = { cx * 256 + a * 4, cy * 256 + y * 4, cx * 256 + x * 4, cy * 256 + y * 4 + 4 }; table.insert(out, r) end
                        now[k] = r
                    else x = x + 1 end
                end
                open = now
            end
        end
    end
    shapes[id] = out
    return out
end

-- world to screen is linear: worked out once a frame from three points
local ox, oy, xx, xy, yx, yy, W, HT
local function frame(api, ui)
    W, HT = ui.width, ui.height
    ox, oy = api:worldToUIX(0, 0), api:worldToUIY(0, 0)
    xx, yx = (api:worldToUIX(10000, 0) - ox) / 10000, (api:worldToUIY(10000, 0) - oy) / 10000
    xy, yy = (api:worldToUIX(0, 10000) - ox) / 10000, (api:worldToUIY(0, 10000) - oy) / 10000
end
local function px(x, y) return ox + xx * x + xy * y, oy + yx * x + yy * y end
local function paint(ui, r, c, a)
    -- thousands of times a frame when zoomed out, so without calls and with as little arithmetic as possible
    local x, y, w, h = r[1], r[2], r[3] - r[1], r[4] - r[2]
    local ax, ay = ox + xx * x + xy * y, oy + yx * x + yy * y
    local ux, uy, vx, vy = xx * w, yx * w, xy * h, yy * h
    if ax > W and ax + ux > W and ax + vx > W or ay > HT and ay + uy > HT and ay + vy > HT then return end
    local cx, cy = ax + ux + vx, ay + uy + vy
    if cx < 0 and ax + ux < 0 and ax + vx < 0 and ax < 0 or cy < 0 and ay + uy < 0 and ay + vy < 0 and ay < 0 then return end
    ui:drawPolygon(nil, ax, ay, ax + ux, ay + uy, cx, cy, ax + vx, ay + vy, c[1], c[2], c[3], a)
end
local function fill(ui, id, c, a) for _, r in ipairs(PCap.shape(id)) do paint(ui, r, c, a) end end

-- ---------------------------------------------------------------- the land, cell by cell
-- Neighbouring land with the same look is drawn as one piece, coarser when zoomed out, and only a few cells are
-- worked out in one frame: owning the whole county must not slow the map down.
local LOOKS = {}
local BASE = { own = { 0.15, 0.75, 0.25, 0.35 }, block = { 1.0, 0.8, 0.1, 0.36 }, lot = { 1.0, 0.8, 0.1, 0.36 }, road = { 0.25, 0.55, 1.0, 0.45 }, wood = { 0.6, 0.45, 0.2, 0.26 } }
for k, c in pairs(BASE) do
    for shade = 0, 2 do                                                    -- three shades, to tell deeds next to each other apart
        LOOKS[k .. shade] = { c[1], c[2], c[3], c[4] * (1 - shade * 0.18) }
        LOOKS[k .. shade .. "poor"] = { c[1], c[2], c[3], c[4] * (0.5 - shade * 0.09) }
    end
end
local looks, looksFor, pieces = {}, nil, { [1] = {}, [2] = {}, [4] = {}, [8] = {}, [16] = {} }
-- another world, maybe with other maps (PCap.useMaps)
function PCap.forgetMap() shapes, looks, looksFor, pieces = {}, {}, nil, { [1] = {}, [2] = {}, [4] = {}, [8] = {}, [16] = {} } end
local function look(id)
    local l = looks[id]
    if l == nil then l = PCap.isOwned(id) and LOOKS.own0 or false; looks[id] = l end
    return l
end
local function newLooks(rev)
    looks, looksFor = {}, rev
    local balance = PCap.state().balance
    for _, d in ipairs(PCap.listForSale()) do looks[d.id] = LOOKS[PCap.info(d.id).kind .. d.id % 3 .. (d.price > balance and "poor" or "")] end
end
local NOTHING = {}
local function cellPieces(cx, cy, step)
    local x0, y0 = cx * 256, cy * 256
    local coded = PCapData.cells[cx * 100 + cy]
    local ids = coded and coded[2] or { -(cx * 100 + cy + 1) }
    local first, same, any = look(ids[1]), true, false
    for _, id in ipairs(ids) do local l = look(id); if l ~= first then same = false end; if l then any = true end end
    if not any then return NOTHING end
    if same then return { { x0, y0, x0 + 256, y0 + 256, first } } end
    local g = PCap.grid(cx, cy)                                            -- only now: decoding a cell takes time
    local out, open, half = {}, {}, math.floor(step / 2)
    for y = 0, 63, step do
        local now, x = {}, 0
        local r0 = (y + half) * 64 + half + 1
        while x < 64 do
            local l, a = look(g[r0 + x]), x
            x = x + step
            while x < 64 and look(g[r0 + x]) == l do x = x + step end
            if l then
                local k = a * 100 + x
                local r = open[k]
                if r and r[5] == l then r[4] = y0 + (y + step) * 4
                else r = { x0 + a * 4, y0 + y * 4, x0 + x * 4, y0 + (y + step) * 4, l }; table.insert(out, r) end
                now[k] = r
            end
        end
        open = now
    end
    return out
end
-- true: some cells are still to be worked out, in the next frames
function PCap.drawLand(ui, api, budget)
    local rev = PCap.rev .. ":" .. PCap.state().balance
    if looksFor ~= rev then newLooks(rev) end
    local size, step = (math.abs(xx) + math.abs(yx)) * 4, 1                -- pixels for one square of 4x4 tiles
    while size * step < 3.2 and step < 16 do step = step * 2 end
    local store = pieces[step]
    local x1, y1, x2, y2 = 1e9, 1e9, -1e9, -1e9
    for _, c in ipairs({ { 0, 0 }, { ui.width, 0 }, { 0, ui.height }, { ui.width, ui.height } }) do
        local x, y = api:uiToWorldX(c[1], c[2]), api:uiToWorldY(c[1], c[2])
        x1, y1, x2, y2 = math.min(x1, x), math.min(y1, y), math.max(x2, x), math.max(y2, y)
    end
    local spent, late = 0, false                                           -- working out counts, painting does not
    local south = PCapData.box and math.max(62, PCapData.box[4]) or 62
    for cx = math.max(0, math.floor(x1 / 256)), math.min(77, math.floor(x2 / 256)) do
        local last = south > 62 and not PCap.onMap(cx, south) and 62 or south          -- a map mod may reach further south
        for cy = math.max(0, math.floor(y1 / 256)), math.min(last, math.floor(y2 / 256)) do
            local key = cx * 100 + cy
            local c = store[key]
            if (not c or c.rev ~= rev) and not late then
                local t = getTimestampMs()
                c = { rev = rev, list = cellPieces(cx, cy, step) }; store[key] = c
                spent = spent + getTimestampMs() - t
                late = spent >= (budget or 8)
            end
            if c then for _, r in ipairs(c.list) do paint(ui, r, r[5], r[5][4]) end end
        end
    end
    return late
end

function PCap.drawMap(ui)
    local api = ui.mapAPI
    frame(api, ui)
    PCap.drawLand(ui, api)
    local hover
    if ui:isMouseOver() then hover = PCap.sectionAt(api:uiToWorldX(ui:getMouseX(), ui:getMouseY()), api:uiToWorldY(ui:getMouseX(), ui:getMouseY())) end
    if PCap.highlight then fill(ui, PCap.highlight, { 1, 0.3, 0.1 }, 0.5) end
    local st = PCap.state().station
    if st then
        local x, y = px(st[1], st[2])
        ui:drawRect(x - 9, y - 9, 18, 18, 0.9, 0.1, 0.1, 0.1)
        ui:drawTextCentre("H", x, y - getTextManager():getFontHeight(UIFont.Small) / 2, 1, 1, 1, 1, UIFont.Small)
    end
    if not hover then return end
    fill(ui, hover, { 1, 1, 1 }, 0.25)
    local i, tm = PCap.info(hover), getTextManager()
    local lines = { PCap.name(hover), (i.town or getText("IGUI_PC_Country")) .. (i.tiles > 0 and (", " .. getText("IGUI_PC_Tiles", tostring(i.tiles))) or "") }
    if PCap.isOwned(hover) then table.insert(lines, getText("IGUI_PC_Yours"))
    else table.insert(lines, PCap.money(PCap.price(hover)) .. "  " .. getText(PCap.forSale(hover) and "IGUI_PC_ForSale" or "IGUI_PC_NotForSale")) end
    local w, fh = 0, tm:getFontHeight(UIFont.Medium)
    for _, l in ipairs(lines) do w = math.max(w, tm:MeasureStringX(UIFont.Medium, l)) end
    local x = ui.width / 2
    ui:drawRect(x - w / 2 - 12, 46, w + 24, fh * #lines + 12, 0.75, 0, 0, 0)
    for n, l in ipairs(lines) do ui:drawTextCentre(l, x, 52 + (n - 1) * fh, 1, 1, n == 1 and 1 or 0.7, 1, UIFont.Medium) end
end

local before = ISWorldMap.prerender
function ISWorldMap:prerender()
    before(self)
    if not PCap.on() or not PCap.showMap or not self.mapAPI or not getPlayer() then return end
    local ok, err = pcall(PCap.drawMap, self)
    if not ok and not PCap.mapError then PCap.mapError = true; print("ProjectCapitalism: map error: " .. tostring(err)) end
end
local close = ISWorldMap.close
function ISWorldMap:close() PCap.highlight = nil; return close(self) end
