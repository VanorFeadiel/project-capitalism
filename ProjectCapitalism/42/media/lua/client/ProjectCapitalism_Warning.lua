-- Project Capitalism: a panel that stays on the screen as long as you are off your land. Drag it where you like.
require "ProjectCapitalism_Core"
require "ISUI/ISPanel"

-- what to show at a place: where you are, the warning, the deed (nil outside the map). Nothing at home.
function PCap.awayText(x, y)
    local id = PCap.sectionAt(x, y)
    if PCap.isOwned(id) then return nil end
    if not id then return getText("IGUI_PC_Country"), getText("IGUI_PC_Away"), nil end
    return PCap.name(id, true), getText("IGUI_PC_Away"),
        getText("IGUI_PC_AwayDeed", PCap.money(PCap.price(id)), getText(PCap.forSale(id) and "IGUI_PC_ForSale" or "IGUI_PC_NotForSale"))
end

PCapWarning = ISPanel:derive("PCapWarning")
local PAD = 10
function PCapWarning:refresh(player)
    local place, line, deed = PCap.awayText(player:getX(), player:getY())
    if not place then return false end
    self.place, self.line, self.deed = place, line, deed
    local tm, middle = getTextManager(), self.x + self.width / 2
    self.small, self.medium = tm:getFontHeight(UIFont.Small), tm:getFontHeight(UIFont.Medium)
    local w = math.max(tm:MeasureStringX(UIFont.Medium, line), tm:MeasureStringX(UIFont.Small, place), deed and tm:MeasureStringX(UIFont.Small, deed) or 0)
    self:setWidth(math.max(220, w + PAD * 2))
    self:setHeight(PAD * 2 + self.medium + self.small + 4 + (deed and self.small + 2 or 0))
    self:setX(middle - self.width / 2)                                     -- grows and shrinks around its middle
    return true
end
function PCapWarning:render()
    local x, y = self.width / 2, PAD
    self:drawTextCentre(self.line, x, y, 1, 0.35, 0.3, 1, UIFont.Medium); y = y + self.medium + 4
    self:drawTextCentre(self.place, x, y, 0.85, 0.85, 0.85, 1, UIFont.Small); y = y + self.small + 2
    if self.deed then self:drawTextCentre(self.deed, x, y, 1, 0.8, 0.3, 1, UIFont.Small) end
end
local function keep(self)                    -- the place is saved with the game
    self:setX(math.max(0, math.min(getCore():getScreenWidth() - self.width, self.x)))
    self:setY(math.max(0, math.min(getCore():getScreenHeight() - self.height, self.y)))
    local s = PCap.state()
    s.warnX, s.warnY = self.x + self.width / 2, self.y
end
function PCapWarning:onMouseUp(x, y) ISPanel.onMouseUp(self, x, y); keep(self) end
function PCapWarning:onMouseUpOutside(x, y) local moving = self.moving; ISPanel.onMouseUpOutside(self, x, y); if moving then keep(self) end end

local panel, section, nextLook
local function close() if panel then panel:removeFromUIManager(); panel = nil end; section = nil; PCap.warning = nil end
function PCap.syncWarning()
    local p = getSpecificPlayer(0)
    if not p or p:isDead() or not PCap.on() or not PCap.opt("ShowWarning", true) then close(); return end
    local id, now = PCap.sectionAt(p:getX(), p:getY()) or 0, getTimestampMs()
    if id == section and now < nextLook then return end                    -- the deed next door may be bought meanwhile: look twice a second
    section, nextLook = id, now + 500
    if not PCap.awayText(p:getX(), p:getY()) then if panel then panel:removeFromUIManager(); panel = nil; PCap.warning = nil end; return end
    if panel then panel:refresh(p); return end
    local s, wide = PCap.state(), getCore():getScreenWidth()
    panel = PCapWarning:new(math.max(110, math.min(wide - 110, s.warnX or wide / 2)) - 110, math.max(0, math.min(getCore():getScreenHeight() - 80, s.warnY or 60)), 220, 80)
    panel.moveWithMouse = true
    panel.backgroundColor = { r = 0.12, g = 0, b = 0, a = 0.7 }
    panel.borderColor = { r = 0.9, g = 0.25, b = 0.2, a = 0.9 }
    panel:initialise()
    panel:refresh(p)
    panel:addToUIManager()
    PCap.warning = panel
end
Events.OnTick.Add(PCap.syncWarning)
Events.OnGameStart.Add(close)
