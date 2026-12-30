


local W, H = 480, 720
local state = "menu" --menu, play, pause, over 
local ship, meteors, stars, sparks, bg
local score, best, spawnTimer, startTimer, shake, newBest
local sounds, music, muted = {}, nil, false
local fonts = {}

local function synth(seconds, fn)
  local rate = 22050
  local n = math.floor(seconds * rate)
  local data = love.sound.newSoundData(n, rate, 16, 1)
  for i = 0, n - 1 do
    local v = fn(i / rate, i / n)
    data:setSample(i,math.max(-1,math.min(1,v)))
  end
  return love.audio.newSource(data, "static")
end

local function makeAudio()
  sounds.star = synth(0.18, function(t, p)
    local f = p < 0.4 and 880 or 1320
    return math.sin(2 * math.pi * f * t) * (1 - p) * 0.35
  end)
  sounds.crash = synth(0.7, function(t, p)
    return (love.math.random() * 2 - 1) * (1 - p) * 0.3
  end)
  sounds.click = synth(0.08, function(t,p)
    return math.sin(2 * math.pi * 600 * t) * (1 -p) * 0.3 
  end)
  local notes = {110, 110, 165, 110, 131, 131, 196, 147}
  music = synth(#notes * 0.25, function(t)
    local f = notes[math.floor(t / 0.25) % #notes + 1]
    local env = 1 - (t % 0.25) / 0.25
    return math.sin(2 * math.pi * f * t) * env * 0.2
    end)
  music:setLooping(true)
  music:play()
end

local function play(name)
  sounds[name]:stop()
  sounds[name]:play()
end

local function reset()
  ship = { x = W / 2, y = H - 80, vx = 0, vy = 0, r = 13 }
  meteors, stars, sparks = {}, {}, {}
  score, spawnTimer, startTimer, shake, newBest = 0, 0.8, 2, 0, false
end


local function difficulty()
  return 1 + math.min(score / 150, 2.5)
end

local function spawnMeteor()
  local r = love.math.random(14,36)
  local m = {
     x = love.math.random(r, W - r), y = -r, r = r,
    vy = love.math.random(130,220) * difficulty(),
    vx = love.math.random(-30, 30),
    angle = 0, spin = love.math.random() * 4 - 2,
    shape = {}
  }
  for i = 0, 9 do
    local a = i / 10 * math.pi * 2
    local d = r * (0.8 + love.math.random() * 0.3)
    m.shape[#m.shape + 1] = math.cos(a) * d
    m.shape[#m.shape + 1] = math.sin(a) * d
  end
  meteors[#meteors + 1] = m
end


local function burst(x, y, count, color)
  for _ = 1, count do
    local a = love.math.random() * math.pi * 2
    local s = love.math.random(40,260)
    sparks[#sparks + 1] = {
      x = x, y = y, vx = math.cos(a) * s, vy = math.sin(a) * s,
      life = 0.4 + love.math.random() * 0.6, color = color
    }
  end
end

local function hit(a, b, br)
  local dx, dy = a.x - b.x, a.y - b.y
  local d = a.r + br
  return dx * dx + dy * dy < d * d 
end

local function gameOver()
  state = "over"
  shake = 0.5
  burst(ship.x, ship.y, 60, {1, 0.55, 0.15})
  play("crash")
  local final = math.floor(score)
  if final > best then
    best, newBest = final, true
    love.filesystem.write("best.txt", tostring(best))
  end
end

local function start()
  reset()
  state = "play"
  play("click")
end

function love.load()
  love.window.setTitle("Meteor Rush")
  love.window.setMode(W, H)
  love.filesystem.setIdentity("meteor_rush")
  fonts.big = love.graphics.newFont(52)
  fonts.mid = love.graphics.newFont(24)
  fonts.small = love.graphics.newFont(16)
  best = tonumber((love.filesystem.read("best.txt"))) or 0
  bg = {}
  for i = 1, 90 do 
    bg[i] = { x = love.math.random(0,W), y = love.math.random(0,H), speed = love.math.random(15, 90) }
  end
  makeAudio()
  reset()
end

local function down(a,b) 
  return love.keyboard.isDown(a, b) and 1 or 0
end

local function updateSparks(dt)
  for i = #sparks, 1, -1 do
    local p = sparks[i]
    p.x, p.y = p.x + p.vx * dt, p.y + p.vy * dt
    p.life = p.life - dt
    if p.life <= 0 then table.remove(sparks, i) end
  end
end

function love.update(dt)
  if state == "pause" then return end
  dt = math.min(dt, 1 / 30) 

  for _, s in ipairs(bg) do 
    s.y = s.y + s.speed * dt
    if s.y > H then s.y, s.x = 0, love.math.random(0, W) end
  end
  updateSparks(dt)
  shake = math.max(0, shake - dt)
  if state ~= "play" then return end

  local ix = down("right", "d") - down("left", "a")
  local iy = down("down", "s") - down("up", "w")
  if ix ~= 0 and iy ~= 0 then ix, iy = ix * 0.707, iy * 0.707 end
  local ease = math.min(1, 12 * dt)
  ship.vx = ship.vx + (ix * 340 - ship.vx) * ease
  ship.vy = ship.vy + (iy * 340 - ship.vy) * ease
  ship.x = math.max(18, math.min(W - 18, ship.x + ship.vx * dt))
  ship.y = math.max(22, math.min(H - 22, ship.y + ship.vy * dt))

  score = score + 5 * dt

  spawnTimer = spawnTimer - dt
  if spawnTimer <= 0 then 
    spawnMeteor()
    spawnTimer = 0.75 / difficulty()
  end

  startTimer = startTimer - dt
  if startTimer <= 0 then
    stars[#stars + 1] = { x = love.math.random(20, W - 20), y = -20, t = 0 }
    startTimer = love.math.random(2, 4)
  end

  for i = #stars, 1, -1 do
    local s = stars[i]
    s.y, s.t = s.y + 160 * dt, s.t + dt
    if hit(ship, s, 14) then 
      score = score  + 25
      burst(s.x, s.y, 18, {1, 0.9, 0.3})
      play("star")
      table.remove(stars, i)
    elseif s.y > H + 20 then 
      table.remove(stars, i)
    end
end

for i = #meteors, 1, -1 do
    local m = meteors[i]
    m.x, m.y = m.x + m.vx * dt, m.y + m.vy * dt
    m.angle = m.angle + m.spin * dt
    if hit(ship, m, m.r * 0.85) then
      gameOver()
      return
    elseif m.y > H + m.r then 
      table.remove(meteors, i)
    end
  end
end

local function drawShip()
    love.graphics.push()
    love.graphics.translate(ship.x, ship.y)
  local flame = 12 + love.math.random() * 10
  love.graphics.setColor(1, 0.6, 0.1)
  love.graphics.polygon("fill", -7, 14, 7, 14, 0, 14 + flame)
  love.graphics.setColor(0.25,0.65,1)
  love.graphics.polygon("fill", -6, 2, -20, 18, -6, 14)
  love.graphics.polygon("fill", 6, 2, 20, 18, 6, 14)
  love.graphics.setColor(0.85,0.9,1)
  love.graphics.polygon("fill", 0, -24, 10, 14, -10, 14)
  love.graphics.setColor(0.2,0.9,1)
  love.graphics.circle("fill", 0, -3, 4)
  love.graphics.pop()
end

local function drawStar(s)
  local pts = {}
  for i = 0, 9 do 
    local a = i / 10 * math.pi * 2 + s.t * 2
    local r = i % 2 == 0 and 14 or 6
    pts[#pts + 1] = s.x + math.cos(a) * r
    pts[#pts + 1] = s.y + math.sin(a) * r
  end
  love.graphics.setColor(1, 0.85, 0.2)
  -- as a star is concave so I spilt it into traingle her
  for _, tri in ipairs(love.math.triangulate(pts)) do
    love.graphics.polygon("fill", tri)
  end
end

local function center(text, y, font, r, g, b)
  love.graphics.setFont(font)
  love.graphics.setColor(r or 1, g or 1, b or 1)
  love.graphics.printf(text, 0, y, W, "center")
end

local function button(label)
  love.graphics.setColor(0.2, 0.55, 1)
  love.graphics.rectangle("fill", W / 2 - 90, 400, 180, 56,  12, 12)
  center(label, 414, fonts.mid)
end

function love.draw()
  love.graphics.clear(0.03, 0.03, 0.09)
  for _, s in pairs(bg) do
    love.graphics.setColor(1, 1, 1, s.speed / 110)
    love.graphics.circle("fill", s.x, s.y, s.speed / 55)
  end

  love.graphics.push()
  if shake > 0 then
    love.graphics.translate(love.math.random(-8,-8) * shake * 2, love.math.random(-8, 8) * shake * 2)
  end
  for _, s in ipairs(stars) do drawShip(s) end
  for _, m in ipairs(meteors) do 
    love.graphics.push()
    love.graphics.translate(m.x, m.y)
    love.graphics.rotate(m.angle)
    love.graphics.setColor(0.5, 0.33, 0.24)
    for _, tri in ipairs(love.math.triangulate(m.shape)) do
      love.graphics.polygon("fill", tri)
    end
    love.graphics.setColor(1, 0.5, 0.2)
    love.graphics.setLineWidth(2)
    love.graphics.polygon("line", m.shape)
    love.graphics.circle("fill", m.r * 0.25, -m.r * 0.2, m.r * 0.22)
    love.graphics.pop()
  end
  if state == "play" or state == "pause" then drawShip() end
  for _, p in ipairs(sparks) do
    love.graphics.setColor(p.color[1], p.color[2], p.color[3], math.min(1, p.life * 0.2))
    love.graphics.circle("fill", p.x, p.y, 3)
  end
  love.graphics.pop()
  
  if state == "menu" then
    center("METEOR\nRUSH", 150, fonts.big, 1, 0.6, 0.2)
    button("PLAY")
    center("Best: " ..best, 480, fonts.mid)
    center("Arrows / WASD to move\nP pause  M mute", 560, fonts.small, 0.7,  0.7, 0.8)
  else
    love.graphics.setFont(fonts.mid)
    love.graphics.setColor(1, 1, 1)
    love.graphics.print("Score: " ..math.floor(score),14, 12)
    love.graphics.printf("Best: " ..best, 0, 12, W - 14, "right")
  end
  if state == "pause" then
    center("PAUSED", 300, fonts.big)
  elseif state == "over" then
    center("GAME OVER", 200, fonts.big, 1, 0.35, 0.3)
    center("Score: " ..math.floor(score), 290, fonts.mid)
    if newBest then center("NEW BEST", 330, fonts.mid, 1, 0.85, 0.2) end
    button("RETRY")
    center("Enter to retry, ESC for menu", 480, fonts.small, 0.7, 0.7, 0.8)
  end
end


function love.keypressed(key)
  if (key == "return" or key == "space") and (state == "menu" or state == "over") then 
    start()
  elseif key == "p" and state == "play" then
    state = "pause"
  elseif key == "p" and state == "pause" then
    state = "play"
  elseif key == "m" then
    muted = not muted
    love.audio.setVolume(muted and 0 or 1)
    elseif key == "escape" then 
    if state == "menu" then love.event.quit() else reset(); state = "menu" end
  end
end


function love.mousepressed(x, y, btn)
  if btn == 1 and (state == "menu" or state == "over")
    and x >= W / 2 - 90 and x <= W / 2 + 90 and y >= 400 and y <= 456 then 
    start()
  end
end

function love.focus(focused)
  if not focused and state == "play" then state = "pause" end
end
