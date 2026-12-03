-- Nuqe Train - generator sprite'ow (Aseprite, tryb batch)
-- Uruchomienie (z dowolnego folderu):
--   Aseprite.exe -b --script-param out=<folder_na_png>/ --script-param src=<folder_na_aseprite>/ --script generate_sprites.lua
-- Kazdy sprite zapisuje sie jako .aseprite (zrodlo do dalszej edycji) i .png (dla Godota).

local OUT = app.params["out"] or "./"
local SRC = app.params["src"] or "./"
local pc = app.pixelColor
math.randomseed(1337)

local function hex(h)
  return pc.rgba(tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16), 255)
end
local CLEAR = pc.rgba(0, 0, 0, 0)

local C = {
  outline = hex("1a1620"), dark = hex("2a2630"), black = hex("16131a"),
  metalD = hex("3b3f4a"), metal = hex("5d6472"), metalL = hex("8d95a3"), shine = hex("c3cad4"),
  rustD = hex("5e2f1e"), rust = hex("8b4a2b"), rustL = hex("b8693a"),
  wood = hex("4a3426"), woodL = hex("6b4c34"), plank = hex("7a5a3a"), plankD = hex("5f452c"),
  glass = hex("f0c75e"), glassL = hex("fff0b0"), glassD = hex("2c3442"),
  ghoul = hex("8ea36a"), ghoulD = hex("5e6f45"), ghoulL = hex("b4c98a"), glow = hex("b8ff4a"),
  glowD = hex("7fd43a"),
  red = hex("c23b3b"), yellow = hex("e8c83a"), white = hex("e8e0d0"),
  dirt = hex("5a4636"), dirtD = hex("47372b"), dirtL = hex("6f5843"),
  mount = hex("4b3f5c"), mountL = hex("625278"), ruin = hex("33283a"), ruinD = hex("241c2a"),
  concrete = hex("6a6470"), concreteD = hex("4a4550"), concreteL = hex("8a8490"),
  wall = hex("c9b38a"), wallD = hex("b09a74"), roof = hex("a83a32"), roofD = hex("7a2a26"),
  sign = hex("2d4a7a"), platform = hex("6e6a64"), platformL = hex("9a958c"),
  skin = hex("d9a57a"), fire = hex("e0913a"), fireD = hex("c0702a"),
}

-- ---------- pomocnicze ----------
local function new(w, h)
  local img = Image(w, h, ColorMode.RGB)
  img:clear(CLEAR)
  return img
end

local function px(img, x, y, c)
  if x >= 0 and y >= 0 and x < img.width and y < img.height then img:drawPixel(x, y, c) end
end

local function rect(img, x, y, w, h, c)
  for j = y, y + h - 1 do
    for i = x, x + w - 1 do px(img, i, j, c) end
  end
end

local function hline(img, x, y, len, c) rect(img, x, y, len, 1, c) end
local function vline(img, x, y, len, c) rect(img, x, y, 1, len, c) end

local function circle(img, cx, cy, r, c)
  for j = -r, r do
    for i = -r, r do
      if i * i + j * j <= r * r + r then px(img, cx + i, cy + j, c) end
    end
  end
end

local function alpha(img, x, y)
  if x < 0 or y < 0 or x >= img.width or y >= img.height then return 0 end
  return pc.rgbaA(img:getPixel(x, y))
end

local function outline(img, c)
  local src = img:clone()
  for y = 0, img.height - 1 do
    for x = 0, img.width - 1 do
      if alpha(src, x, y) == 0 and (alpha(src, x - 1, y) > 0 or alpha(src, x + 1, y) > 0
          or alpha(src, x, y - 1) > 0 or alpha(src, x, y + 1) > 0) then
        img:drawPixel(x, y, c)
      end
    end
  end
end

local function save(name, img)
  local spr = Sprite(img.width, img.height, ColorMode.RGB)
  spr:newCel(spr.layers[1], 1, img, Point(0, 0))
  spr:saveAs(SRC .. name .. ".aseprite")
  spr:saveCopyAs(OUT .. name .. ".png")
  spr:close()
  print("ok " .. name)
end

local function wheel(img, x, y)
  circle(img, x, y, 5, C.dark)
  circle(img, x, y, 3, C.metal)
  circle(img, x, y, 1, C.metalL)
end

-- ---------- LOKOMOTYWA (78x40, kola dotykaja dolu) ----------
do
  local img = new(78, 40)
  -- dach kabiny
  rect(img, 2, 3, 24, 3, C.metalD); hline(img, 2, 3, 24, C.metal)
  -- kabina
  rect(img, 4, 6, 20, 22, C.rust)
  hline(img, 4, 6, 20, C.rustL)
  rect(img, 4, 6, 2, 22, C.rustD)
  rect(img, 8, 9, 11, 9, C.rustD)
  rect(img, 9, 10, 9, 7, C.glass)
  px(img, 10, 11, C.glassL); px(img, 11, 11, C.glassL); px(img, 10, 12, C.glassL)
  vline(img, 21, 10, 17, C.rustD)
  for y = 20, 26, 3 do px(img, 8, y, C.rustL); px(img, 18, y, C.rustL) end
  -- kociol
  rect(img, 24, 12, 40, 16, C.metal)
  rect(img, 24, 12, 40, 2, C.metalL)
  hline(img, 26, 13, 30, C.shine)
  rect(img, 24, 25, 40, 3, C.metalD)
  for _, bx in ipairs({ 32, 46, 58 }) do
    rect(img, bx, 12, 2, 16, C.metalD)
    px(img, bx, 15, C.metalL); px(img, bx, 19, C.metalL); px(img, bx, 23, C.metalL)
  end
  for i = 1, 22 do
    px(img, 25 + math.random(0, 37), 16 + math.random(0, 8), (i % 3 == 0) and C.rustL or C.rust)
  end
  -- kopula
  circle(img, 40, 11, 3, C.metalL); px(img, 39, 9, C.shine)
  -- komin
  rect(img, 49, 1, 8, 2, C.metal)
  rect(img, 50, 3, 6, 9, C.metalD)
  hline(img, 51, 1, 4, C.black)
  -- wiezyczka na "czole" (tu montuje sie dzialko)
  rect(img, 58, 6, 8, 6, C.rustD)
  hline(img, 58, 6, 8, C.rustL)
  -- dymnica + lampa
  rect(img, 64, 11, 4, 17, C.metalD)
  rect(img, 68, 14, 2, 3, C.glass); px(img, 68, 14, C.glassL)
  -- rama
  rect(img, 2, 28, 68, 3, C.dark); hline(img, 2, 28, 68, C.metalD)
  -- zgarniacz
  for r = 0, 8 do
    rect(img, 66, 29 + r, 2 + math.floor(r * 0.9), 1, (r % 2 == 0) and C.metalD or C.metal)
  end
  for _, wx in ipairs({ 12, 28, 44, 58 }) do wheel(img, wx, 33) end
  hline(img, 28, 33, 17, C.metalL)
  outline(img, C.outline)
  save("locomotive", img)
end

-- ---------- WAGON (58x40) ----------
do
  local img = new(58, 40)
  rect(img, 1, 5, 56, 3, C.metalD); hline(img, 1, 5, 56, C.metal)
  rect(img, 3, 8, 52, 20, C.plank)
  for y = 12, 26, 4 do hline(img, 3, y, 52, C.plankD) end
  hline(img, 3, 8, 52, C.woodL)
  for _, wx in ipairs({ 8, 36 }) do
    rect(img, wx, 10, 14, 12, C.wood)
    rect(img, wx + 1, 11, 12, 10, C.glassD)
  end
  rect(img, 3, 28, 52, 3, C.dark); hline(img, 3, 28, 52, C.metalD)
  rect(img, 0, 26, 3, 2, C.metalD); rect(img, 55, 26, 3, 2, C.metalD)
  wheel(img, 13, 33); wheel(img, 45, 33)
  outline(img, C.outline)
  save("wagon", img)
end

-- ---------- PASAZEROWIE (8x9, siedza w oknie wagonu) ----------
local function passenger(name, hair, shirt, mask)
  local img = new(8, 9)
  rect(img, 1, 6, 6, 3, shirt)
  if mask then
    circle(img, 4, 3, 2, C.metal)
    px(img, 3, 3, C.glow); px(img, 5, 3, C.glow)
    hline(img, 3, 5, 3, C.metalD)
  else
    circle(img, 4, 3, 2, C.skin)
    rect(img, 2, 0, 5, 2, hair)
    px(img, 3, 3, C.black); px(img, 5, 3, C.black)
  end
  save(name, img)
end
passenger("passenger_1", hex("3a2a1a"), hex("4a6a8a"), false)
passenger("passenger_2", hex("c8b060"), hex("8a3a3a"), false)
passenger("passenger_3", C.black, hex("5a6a3a"), true)

-- ---------- DZIALKA (pivot: lewa krawedz, srodek wysokosci) ----------
do -- Pukawka
  local img = new(20, 8)
  rect(img, 1, 2, 6, 5, C.metalD)
  rect(img, 7, 3, 10, 2, C.metal); hline(img, 7, 3, 10, C.metalL)
  rect(img, 16, 2, 2, 4, C.metalD)
  outline(img, C.outline)
  save("gun_basic", img)
end
do -- Dluga Zoska
  local img = new(32, 8)
  rect(img, 1, 2, 7, 5, C.wood)
  rect(img, 8, 3, 21, 2, C.metalL); hline(img, 8, 3, 21, C.shine)
  rect(img, 3, 1, 5, 1, C.black)
  rect(img, 28, 2, 2, 4, C.metalD)
  outline(img, C.outline)
  save("gun_long", img)
end
do -- Nitownica
  local img = new(24, 10)
  rect(img, 1, 1, 8, 8, C.rust); px(img, 2, 2, C.rustL); px(img, 7, 2, C.rustL); px(img, 2, 7, C.rustL); px(img, 7, 7, C.rustL)
  rect(img, 9, 2, 12, 2, C.metal); rect(img, 9, 6, 12, 2, C.metal)
  hline(img, 9, 2, 12, C.metalL); hline(img, 9, 6, 12, C.metalL)
  rect(img, 20, 1, 2, 8, C.metalD)
  outline(img, C.outline)
  save("gun_rivet", img)
end
do -- Siekacz
  local img = new(26, 12)
  rect(img, 1, 1, 8, 10, C.metalD)
  for _, y in ipairs({ 2, 5, 8 }) do rect(img, 9, y, 14, 2, C.metal); hline(img, 9, y, 14, C.metalL) end
  rect(img, 12, 1, 2, 10, C.dark); rect(img, 20, 1, 2, 10, C.dark)
  outline(img, C.outline)
  save("gun_gatling", img)
end
do -- Kaliber 88
  local img = new(30, 14)
  rect(img, 1, 1, 11, 12, C.rust)
  hline(img, 1, 1, 11, C.rustL)
  for _, p in ipairs({ { 3, 3 }, { 9, 3 }, { 3, 10 }, { 9, 10 } }) do px(img, p[1], p[2], C.rustL) end
  rect(img, 12, 4, 14, 6, C.metal); hline(img, 12, 4, 14, C.metalL); hline(img, 12, 9, 14, C.metalD)
  rect(img, 25, 3, 4, 8, C.metalD); vline(img, 26, 3, 8, C.dark)
  outline(img, C.outline)
  save("gun_cannon", img)
end

-- ---------- POCISKI ----------
do
  local img = new(7, 4)
  rect(img, 1, 1, 4, 2, C.glass); px(img, 5, 1, C.glassL); px(img, 5, 2, C.glassL)
  save("bullet", img)
end
do
  local img = new(11, 6)
  rect(img, 1, 1, 6, 4, C.metalL); hline(img, 1, 1, 6, C.shine)
  rect(img, 7, 2, 2, 2, C.metalL); px(img, 9, 2, C.metal)
  outline(img, C.outline)
  save("shell", img)
end

-- ---------- GHUL (44x54, patrzy w lewo) ----------
do
  local img = new(44, 54)
  for i = 0, 15 do rect(img, 30 + math.floor(i / 5), 22 + i, 4, 1, C.ghoulD) end   -- tylna reka
  rect(img, 19, 40, 4, 11, C.ghoulD); rect(img, 27, 40, 4, 11, C.ghoulD)           -- nogi
  rect(img, 15, 50, 8, 2, C.ghoulD); rect(img, 24, 50, 8, 2, C.ghoulD)
  rect(img, 17, 22, 16, 16, C.ghoul)                                                -- tulow
  circle(img, 26, 23, 7, C.ghoul)
  hline(img, 22, 16, 7, C.ghoulL)
  for _, y in ipairs({ 26, 29, 32 }) do hline(img, 20, y, 9, C.ghoulD) end
  rect(img, 17, 36, 16, 6, C.wood)                                                  -- lachmany
  for x = 17, 32, 2 do px(img, x, 42, C.wood) end
  circle(img, 15, 17, 6, C.ghoul)                                                   -- glowa
  hline(img, 12, 11, 6, C.ghoulL)
  rect(img, 9, 19, 8, 4, C.ghoulD)
  for x = 10, 16, 2 do px(img, x, 20, C.white) end
  px(img, 11, 15, C.glow); px(img, 12, 15, C.glow); px(img, 16, 15, C.glow); px(img, 17, 15, C.glow)
  for x = 13, 19, 3 do px(img, x, 10, C.dark) end
  for i = 0, 16 do rect(img, 19 - math.floor(i / 2), 22 + i, 4, 1, C.ghoul) end    -- przednia reka
  px(img, 10, 39, C.white); px(img, 12, 40, C.white); px(img, 14, 39, C.white)     -- pazury
  for _, p in ipairs({ { 22, 24 }, { 29, 30 }, { 24, 34 }, { 20, 46 }, { 28, 44 }, { 14, 18 } }) do
    px(img, p[1], p[2], C.glow)
  end
  outline(img, C.outline)
  save("ghoul", img)
end

-- ---------- KAFELKI TLA ----------
do -- tory 32x12 (szyna na y=2)
  local img = new(32, 12)
  for _, sx in ipairs({ 3, 19 }) do rect(img, sx, 4, 10, 6, C.wood); hline(img, sx, 4, 10, C.woodL) end
  rect(img, 0, 2, 32, 3, C.metal); hline(img, 0, 2, 32, C.shine); hline(img, 0, 4, 32, C.metalD)
  for i = 1, 24 do px(img, math.random(0, 31), math.random(9, 11), (i % 2 == 0) and C.dirtL or C.dirtD) end
  save("tile_rails", img)
end
do -- ziemia 32x80
  local img = new(32, 80)
  rect(img, 0, 0, 32, 80, C.dirt)
  hline(img, 0, 0, 32, C.dirtL)
  for i = 1, 140 do
    local y = math.random(1, 79)
    px(img, math.random(0, 31), y, (i % 3 == 0) and C.dirtL or C.dirtD)
  end
  save("tile_ground", img)
end
do -- gory 160x70
  local img = new(160, 70)
  for x = 0, 159 do
    local t = x / 160 * 2 * math.pi
    local h = 34 + 12 * math.sin(t) + 7 * math.sin(3 * t + 1.3) + 3 * math.sin(7 * t + 0.4)
    local top = math.floor(70 - h)
    vline(img, x, top, 70 - top, C.mount)
    px(img, x, top, C.mountL)
  end
  save("bg_mountains", img)
end
do -- ruiny 192x60
  local img = new(192, 60)
  local blds = { { 4, 18, 34 }, { 26, 14, 46 }, { 44, 24, 28 }, { 82, 12, 40 }, { 98, 20, 52 },
    { 124, 16, 24 }, { 150, 22, 38 }, { 176, 10, 30 } }
  for _, b in ipairs(blds) do
    local x, w, h = b[1], b[2], b[3]
    local top = 60 - h
    rect(img, x, top, w, h, C.ruin)
    for i = 0, w - 1 do
      if math.random() < 0.35 then rect(img, x + i, top, 1, math.random(1, 4), CLEAR) end
    end
    for wy = top + 5, 54, 6 do
      for wx = x + 2, x + w - 4, 5 do
        local r = math.random()
        if r < 0.1 then rect(img, wx, wy, 2, 3, hex("4f6a34"))
        elseif r < 0.7 then rect(img, wx, wy, 2, 3, C.ruinD) end
      end
    end
  end
  for _, tx in ipairs({ 70, 142 }) do -- martwe drzewa
    vline(img, tx, 38, 22, C.ruinD)
    for i = 0, 4 do px(img, tx - 1 - i, 44 - i, C.ruinD); px(img, tx + 1 + i, 48 - i, C.ruinD) end
  end
  save("bg_ruins", img)
end

-- ---------- IKONY WYBORU (32x32) ----------
do -- warsztat: zebatka
  local img = new(32, 32)
  for k = 0, 7 do
    local a = k * math.pi / 4
    local cx = math.floor(16 + math.cos(a) * 11 + 0.5)
    local cy = math.floor(16 + math.sin(a) * 11 + 0.5)
    rect(img, cx - 2, cy - 2, 4, 4, C.metal)
  end
  circle(img, 16, 16, 9, C.metal)
  circle(img, 16, 16, 6, C.metalL)
  circle(img, 16, 16, 3, CLEAR)
  for i = 1, 8 do px(img, math.random(8, 24), math.random(8, 24), C.rust) end
  circle(img, 16, 16, 3, CLEAR)
  outline(img, C.outline)
  save("icon_workshop", img)
end
do -- radioaktywne miasto: znak radiacji
  local img = new(32, 32)
  circle(img, 16, 16, 14, C.yellow)
  for y = 0, 31 do
    for x = 0, 31 do
      local dx, dy = x - 16, y - 16
      local d = math.sqrt(dx * dx + dy * dy)
      if d >= 4 and d <= 11.5 then
        local a = (math.deg(math.atan(dy, dx)) + 90) % 360
        if (a + 30) % 120 < 60 then px(img, x, y, C.black) end
      end
    end
  end
  circle(img, 16, 16, 2, C.black)
  outline(img, C.outline)
  save("icon_city", img)
end
do -- stacja: domek
  local img = new(32, 32)
  for r = 0, 9 do rect(img, 15 - r, 4 + r, 2 + 2 * r, 1, (r % 3 == 0) and C.roofD or C.roof) end
  rect(img, 7, 14, 18, 14, C.wall)
  rect(img, 14, 20, 5, 8, C.wood)
  rect(img, 9, 17, 3, 3, C.glass); rect(img, 21, 17, 3, 3, C.glass)
  rect(img, 12, 15, 8, 3, C.sign)
  hline(img, 3, 28, 26, C.platform)
  outline(img, C.outline)
  save("icon_station", img)
end

-- ---------- MIEJSCA (budynki w tle przystankow) ----------
do -- warsztat 112x76
  local img = new(112, 76)
  rect(img, 6, 26, 100, 49, C.metal)
  for x = 6, 105, 3 do vline(img, x, 26, 49, C.metalD) end
  for i = 1, 70 do px(img, math.random(6, 105), math.random(26, 74), (i % 4 == 0) and C.rustL or C.rust) end
  for r = 0, 11 do rect(img, 14 - r, 14 + r, 84 + 2 * r, 1, (r % 3 == 0) and C.rustD or C.rust) end
  rect(img, 80, 2, 8, 2, C.metal); rect(img, 81, 4, 6, 10, C.metalD)
  rect(img, 34, 40, 44, 35, C.rustD)
  rect(img, 37, 43, 38, 32, C.fire)
  rect(img, 37, 60, 38, 15, C.fireD)
  rect(img, 46, 64, 12, 3, C.black); rect(img, 49, 67, 6, 8, C.black)
  for _, cx in ipairs({ 42, 68 }) do vline(img, cx, 43, 10, C.dark); px(img, cx - 1, 53, C.dark); px(img, cx + 1, 53, C.dark) end
  rect(img, 30, 29, 52, 9, C.wood); hline(img, 30, 29, 52, C.woodL)
  circle(img, 56, 33, 3, C.metalL); px(img, 56, 33, C.wood)
  for _, wx in ipairs({ 12, 86 }) do rect(img, wx - 1, 39, 16, 12, C.rustD); rect(img, wx, 40, 14, 10, C.glass); px(img, wx + 2, 41, C.glassL) end
  rect(img, 92, 60, 9, 15, C.rust); hline(img, 92, 63, 9, C.rustD); hline(img, 92, 70, 9, C.rustD)
  rect(img, 18, 66, 10, 9, C.metalD); hline(img, 18, 66, 10, C.metal)
  outline(img, C.outline)
  save("place_workshop", img)
end
do -- radioaktywne miasto 200x110
  local img = new(200, 110)
  local towers = { { 8, 32, 36 }, { 48, 10, 48 }, { 104, 40, 40 }, { 150, 58, 26 }, { 178, 74, 18 } }
  for _, t in ipairs(towers) do
    local x, top, w = t[1], t[2], t[3]
    rect(img, x, top, w, 110 - top, C.concreteD)
    vline(img, x, top, 110 - top, C.concrete)
    vline(img, x + 1, top, 110 - top, C.concrete)
    for wy = top + 8, 102, 8 do
      for wx = x + 4, x + w - 6, 6 do
        local r = math.random()
        if r < 0.2 then rect(img, wx, wy, 3, 4, C.glowD)
        elseif r < 0.75 then rect(img, wx, wy, 3, 4, C.black) end
      end
    end
    for i = 0, w - 1 do
      local d = math.random(0, 3)
      if (i // 4) % 3 == 0 then d = d + math.random(3, 9) end
      if d > 0 then rect(img, x + i, top, 1, d, CLEAR) end
    end
    local cx, cy = x + math.random(4, w - 4), top + 12
    for _ = 1, 14 do
      px(img, cx, cy, C.dark)
      cy = cy + 1; cx = cx + math.random(-1, 1)
    end
    vline(img, x + 5, top - 4, 6, C.metalL); vline(img, x + w - 6, top - 3, 5, C.metalL)
  end
  rect(img, 40, 106, 60, 3, C.glowD); rect(img, 130, 107, 40, 2, C.glowD)
  outline(img, C.outline)
  save("place_city", img)
end
do -- stacja 132x76
  local img = new(132, 76)
  rect(img, 0, 64, 132, 11, C.platform); hline(img, 0, 64, 132, C.platformL)
  rect(img, 18, 26, 96, 38, C.wall)
  for y = 30, 62, 4 do hline(img, 18, y, 96, C.wallD) end
  for r = 0, 9 do rect(img, 20 - r, 14 + r, 92 + 2 * r, 1, (r % 3 == 0) and C.roofD or C.roof) end
  rect(img, 4, 24, 124, 3, C.roofD)
  vline(img, 8, 27, 37, C.wood); vline(img, 123, 27, 37, C.wood)
  rect(img, 58, 40, 16, 24, C.wood); rect(img, 60, 42, 12, 22, C.woodL); px(img, 70, 52, C.glass)
  for _, wx in ipairs({ 28, 88 }) do
    rect(img, wx - 1, 35, 18, 16, C.wood); rect(img, wx, 36, 16, 14, C.glassD)
    vline(img, wx + 8, 36, 14, C.wood); px(img, wx + 2, 37, C.metalL)
  end
  rect(img, 44, 28, 44, 8, C.sign)
  for x = 47, 84, 3 do px(img, x, 31, C.white); px(img, x, 32, C.white) end
  rect(img, 64, 12, 4, 3, C.wood)
  circle(img, 66, 7, 5, C.white)
  vline(img, 66, 4, 4, C.black); hline(img, 66, 7, 3, C.black)
  rect(img, 96, 58, 16, 2, C.woodL); vline(img, 97, 60, 4, C.wood); vline(img, 110, 60, 4, C.wood)
  vline(img, 126, 34, 30, C.metalD); rect(img, 124, 30, 5, 4, C.glass)
  outline(img, C.outline)
  save("place_station", img)
end

print("Gotowe!")
