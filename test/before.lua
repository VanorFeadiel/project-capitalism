-- A stand-in for text on the screen: the game's client files ask for font heights while they load.
local tm = setmetatable({ MeasureStringX = function(_, _, t) return #tostring(t) * 7 end, MeasureStringY = function() return 14 end, getFontHeight = function() return 14 end, getFontFromEnum = function() return { getLineHeight = function() return 14 end } end },
  { __index = function() return function() return 14 end end })
getTextManager = function() return tm end
