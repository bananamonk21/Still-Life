local Players = game:GetService("Players")
local Run = game:GetService("RunService")

local RS = game:GetService("ReplicatedStorage")
local R = require(RS:WaitForChild("Rules"))
local signal = RS:WaitForChild("GallerySignal")

local hall = workspace:WaitForChild("Museum")
local works = {hall.Canvas1, hall.Canvas2, hall.Canvas3}
local door, spawnPad = hall.Exit, hall.SpawnLocation
local actors, players, inputs = {}, {}, {}
local phase, order, done, elapsed, began, endingAt, serial
local random = Random.new()
local lastTick = 0
local victimId
local attacker, previewAt, previewing = 1, nil, false
local seats = {}
local difficulty = R.Difficulty
local shuffle = R.Shuffle == true
local offer = nil
local revision = 0
local lastMenu = -100
local storage = game:GetService("ServerStorage")
local echo = hall:FindFirstChild("Echo")
local plinth = hall:FindFirstChild("PlinthEcho")
local hasEcho = echo ~= nil and plinth ~= nil

local function register(model, second)
    local home = model:GetPivot()
    table.insert(actors, {model = model, home = home, pos = home.Position,
        second = second, stare = 0, state = "Idle", near = false, travel = 0})
end
register(hall.Statue, false)
local function setEcho(enabled)
    local old = actors[2]
    if old then
        old.model:PivotTo(old.home)
        actors[2] = nil
    end
    local parent = enabled and hasEcho and hall or storage
    if echo then echo.Parent = parent end
    if plinth then plinth.Parent = parent end
    if enabled and hasEcho then
        register(echo, true)
    end
end
local function cue(name, index)
    for _, p in ipairs(players) do signal:FireClient(p, "cue", name, index) end
end
local function restore(a)
    a.pos, a.stare, a.state, a.near, a.travel = a.home.Position, 0, "Idle", false, 0
    a.model:PivotTo(a.home)
end

local function positionPlayer(p, char)
    local hum = char:WaitForChild("Humanoid", 8)
    local root = char:WaitForChild("HumanoidRootPart", 8)
    if not hum or not root or p.Character ~= char or not inputs[p] then return end
    if phase ~= "Playing" or not table.find(players, p) then return end
    root.Anchored = false
    hum.AutoRotate = true
    hum.WalkSpeed = 11
    hum.JumpPower, hum.JumpHeight = 0, 0
    local offset = table.find(players, p) == 2 and 2 or (#players == 2 and -2 or 0)
    local point = spawnPad.Position + Vector3.new(offset, 3.4, 0)
    root.AssemblyLinearVelocity = Vector3.zero
    char:PivotTo(CFrame.lookAt(point, point + Vector3.new(0, 0, -1)))
end

local function reset()
    serial = (serial or 0) + 1
    victimId = nil
    attacker, previewAt, previewing = 1, nil, false
    phase, done, elapsed, began, endingAt = "Playing", 0, 0, nil, nil
    order = R.order(shuffle and random:NextInteger(1, 2) == 2)
    for _, a in ipairs(actors) do restore(a) end
    for _, p in ipairs(players) do
        inputs[p].held, inputs[p].last = false, -100
        if p.Character then task.spawn(positionPlayer, p, p.Character) end
    end
end

-- Only the server reads or writes player records. Studio stays local.
local sessionOnly = Run:IsStudio() or not R.SavePB
local pendingSaves = 0

local function pbStore()
    return game:GetService("DataStoreService"):GetDataStore("StillLifePB_v1")
end

local function validBest(value)
    return type(value) == "number" and value >= 0 and value < math.huge
end

-- Older versions saved one time per route. Keep the better of those two records.
local function readTime(store, key)
    local value = store:GetAsync(key)
    if value ~= nil and not validBest(value) then error("Invalid stored PB") end
    return value
end

local function legacyBest(store, key)
    local a = readTime(store, key .. "_123")
    local b = readTime(store, key .. "_213")
    if a and b then return math.min(a, b) end
    return a or b
end

local function loadBest(p, s, mode)
    local entry = s.records[mode]
    if entry and (not entry.retryAt or os.clock() < entry.retryAt) then return end
    entry = {value = "loading"}
    s.records[mode] = entry
    if sessionOnly then
        entry.value = "empty"
        return
    end
    task.spawn(function()
        local ok, value = pcall(function()
            local store = pbStore()
            local key = tostring(p.UserId) .. "_" .. mode
            return readTime(store, key) or legacyBest(store, key)
        end)
        -- A save may have replaced this entry while the read was in flight.
        if s.records[mode] ~= entry then return end
        if ok and (value == nil or validBest(value)) then
            entry.value = value or "empty"
        else
            entry.value = "offline"
            entry.retryAt = os.clock() + 30
            warn("Personal best could not be loaded")
        end
    end)
end

local function selectBest(p, s, data, now)
    if type(data) ~= "table" or data.version ~= revision then return end
    if not R.validChoice(data.mode, data.difficulty, data.double) then return end
    if data.double and not hasEcho then return end
    if now < (s.nextBest or 0) then return end
    s.nextBest = now + 0.4
    local prefix = R.pbMode(data.difficulty, data.double, data.mode == "Co-op")
    s.selection = prefix
    loadBest(p, s, prefix)
end

local function menuBest(s)
    local key = s.selection
    if not key then return nil end
    local entry = s.records[key]
    return {
        mode = key, session = sessionOnly,
        best = entry and entry.value,
    }
end

local function recordEscape(p, s, seconds, mode)
    local old = s.records[mode]
    local entry = {value = "saving"}
    s.records[mode] = entry
    local card = {time = seconds, session = sessionOnly, status = "saving"}
    s.card = card

    local function finishSave(previous, best)
        entry.value = best
        card.previous, card.best = previous, best
        card.status = (not previous or seconds < previous) and "record" or "saved"
    end

    if sessionOnly then
        local previous = old and validBest(old.value) and old.value or nil
        finishSave(previous, R.best(previous, seconds))
        return
    end

    pendingSaves = pendingSaves + 1
    task.spawn(function()
        local previous
        local ok, value = pcall(function()
            local store = pbStore()
            local key = tostring(p.UserId) .. "_" .. mode
            local cached = old and old.value
            local fallback
            if validBest(cached) then
                fallback = cached
            elseif cached ~= "empty" then
                -- A player can start before the menu finishes loading.
                fallback = legacyBest(store, key)
            end
            return store:UpdateAsync(key, function(current)
                -- UpdateAsync can repeat this callback. Use the final comparison.
                if current ~= nil and not validBest(current) then return nil end
                previous = current or fallback
                return R.best(previous, seconds)
            end)
        end)
        pendingSaves = pendingSaves - 1
        if ok and validBest(value) then
            finishSave(previous, value)
        else
            card.status = "failed"
            entry.value = "offline"
            entry.retryAt = os.clock() + 30
            warn("Personal best save could not be confirmed")
        end
    end)
end

if not sessionOnly then
    game:BindToClose(function()
        local deadline = os.clock() + 22
        while pendingSaves > 0 and os.clock() < deadline do task.wait(0.1) end
    end)
end
local Http = game:GetService("HttpService")
local endpoint = "https://YOUR_PROJECT_REF.supabase.co/functions/v1/log-round"

local function sendRound(roundNo, result, scanned, seconds, mode)
    local body = Http:JSONEncode({
        event_id = Http:GenerateGUID(false),
        round_no = roundNo,
        result = result,
        scanned = scanned,
        seconds = seconds,
        mode = mode,
        source = Run:IsStudio() and "studio" or "live",
    })

    for attempt = 1, 3 do
        local ok, response = pcall(function()
            return Http:RequestAsync({
                Url = endpoint,
                Method = "POST",
                Headers = {
                    ["Content-Type"] = "application/json",
                    ["x-still-life-key"] = Http:GetSecret("STILL_LIFE_KEY"),
                },
                Body = body,
            })
        end)

        if ok and response.Success then
            if Run:IsStudio() then print("Round logged", response.StatusCode) end
            return
        end

        if ok then
            local status = response.StatusCode
            if status < 500 and status ~= 429 and status ~= 408 then
                warn("Round log rejected. HTTP", status)
                return
            end
        end
        if attempt < 3 then task.wait(2 ^ (attempt - 1)) end
    end

    warn("Round log failed. Check HTTP, endpoint, secret and function logs.")
end

local function finish(result, index)
    if phase ~= "Playing" then return end
    phase, endingAt, attacker = result, os.clock(), index or 1
    -- Freeze player bodies. Only the cinematic camera crosses the physical threshold.
    for _, p in ipairs(players) do
        local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
        if root then root.Anchored = true end
    end
    local seconds = math.floor((endingAt - (began or endingAt)) * 100 + 0.5) / 100
    local pbMode = R.pbMode(difficulty, #actors == 2, #players == 2)
    local mode = pbMode .. "_" .. table.concat(order)
    if R.Telemetry and not previewing then
        task.spawn(sendRound, serial, result, done, seconds, mode)
    end
    for _, p in ipairs(players) do
        inputs[p].held = false
        inputs[p].card = nil
        if result == "Escaped" and not previewing then
            recordEscape(p, inputs[p], seconds, pbMode)
        end
    end
end
local function alive(p)
    local char = p.Character
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    return hum ~= nil and hum.Health > 0
        and char:FindFirstChild("Head") ~= nil
        and char:FindFirstChild("HumanoidRootPart") ~= nil
end

local function park(p, char)
    local root = char:WaitForChild("HumanoidRootPart", 8)
    local seat = table.find(seats, p)
    if not seat or not root or char ~= p.Character then return end
    if table.find(players, p) then return end
    root.Anchored = true
    root.AssemblyLinearVelocity = Vector3.zero
    char:PivotTo(CFrame.new(spawnPad.Position + Vector3.new(seat * 8, 35, 0)))
end

local function toMenu()
    phase, endingAt, began = "Menu", nil, nil
    offer = nil
    revision = revision + 1
    players = {}
    for _, a in ipairs(actors) do restore(a) end
    setEcho(false)
    for _, p in ipairs(seats) do
        inputs[p].held, inputs[p].last = false, -100
        if p.Character then task.spawn(park, p, p.Character) end
    end
end

local function startRound(choice)
    for _, p in ipairs(seats) do
        if not alive(p) then return end
    end
    difficulty = choice.difficulty
    shuffle = choice.shuffle
    setEcho(choice.double)
    offer = nil
    players = table.clone(seats)
    reset()
end

toMenu()
local function join(p)
    if inputs[p] then return end
    if #seats >= 2 then
        p:SetAttribute("GalleryFull", true)
        return
    end
    table.insert(seats, p)
    revision = revision + 1
    inputs[p] = {
        records = {},
        held = false, last = -100, received = -100,
        command = -100, look = Vector3.zero,
    }
    p.CharacterAdded:Connect(function(char)
        if not inputs[p] then return end
        if table.find(players, p) then
            toMenu()
        else
            park(p, char)
        end
    end)
    if p.Character then task.spawn(park, p, p.Character) end
end

Players.PlayerAdded:Connect(join)
Players.PlayerRemoving:Connect(function(p)
    local index = table.find(seats, p)
    if not index then return end
    local active = table.find(players, p) ~= nil
    table.remove(seats, index)
    inputs[p] = nil
    revision = revision + 1
    if active or phase == "Menu" then toMenu() end
end)
for _, p in ipairs(Players:GetPlayers()) do join(p) end
local function choose(p, action, data)
    if type(data) ~= "table" or data.version ~= revision then return end
    if action == "cancel" and offer then
        offer = nil
        revision = revision + 1
        return
    end
    if action == "accept" then
        if p == seats[2] and offer then startRound(offer) end
        return
    end
    if action ~= "start" or p ~= seats[1] or offer then return end
    if not R.validChoice(data.mode, data.difficulty, data.double) then return end
    if data.double and not hasEcho then return end

    if type(data.shuffle) ~= "boolean" then return end
    local choice = {
        difficulty = data.difficulty, double = data.double, shuffle = data.shuffle,
    }
    if data.mode == "Solo" then
        if #seats == 1 then startRound(choice) end
    else
        offer = choice
        revision = revision + 1
    end
end
signal.OnServerEvent:Connect(function(p, action, value, held)
    local s, now = inputs[p], os.clock()
    if not s then return end

    if action == "pb" then
        if phase == "Menu" then selectBest(p, s, value, now) end
        return
    end

    if action == "aim" then
        if phase ~= "Playing" or not table.find(players, p) then return end
        if now - s.received < 0.025 then return end
        s.received = now
        if typeof(value) ~= "Vector3" or not R.validLength(value.Magnitude)
            or type(held) ~= "boolean" then return end
        s.look, s.held, s.last = value.Unit, held, now
        return
    end

    if now - s.command < 0.10 then return end
    s.command = now
    if phase == "Menu" then
        choose(p, action, value)
        return
    end
    if not table.find(players, p) or value ~= serial then return end
    local ready = endingAt and R.canRetry(phase, now - endingAt)
    if action == "menu" and (phase == "Playing" or ready) then
        toMenu()
    elseif action == "retry" and ready then
        reset()
    end
end)
local function sees(v, target, threshold, limit, filter)
    if not v.fresh then return false end
    local delta = target - v.eye
    local dist = delta.Magnitude
    if dist < 0.001 or dist > limit or v.look:Dot(delta.Unit) < threshold then return false end
    return workspace:Raycast(v.eye, delta * ((dist - 0.001) / dist), filter) == nil
end
local function viewers()
    local list, ignore = {}, {}
    for _, a in ipairs(actors) do table.insert(ignore, a.model) end
    for _, w in ipairs(works) do table.insert(ignore, w) end
    for _, p in ipairs(Players:GetPlayers()) do
        if p.Character then table.insert(ignore, p.Character) end
    end
    local now = os.clock()
    for _, p in ipairs(players) do
        local c, s = p.Character, inputs[p]
        local head = c and c:FindFirstChild("Head")
        local hum = c and c:FindFirstChildOfClass("Humanoid")
        if head and hum and hum.Health > 0 then
            table.insert(list, {p = p, eye = head.Position, look = s.look,
                fresh = now - s.last < R.Fresh, held = s.held})
        end
    end
    local filter = RaycastParams.new()
    filter.FilterType = Enum.RaycastFilterType.Exclude
    filter.FilterDescendantsInstances = ignore
    return list, filter
end
local function flat(vec) return Vector3.new(vec.X, 0, vec.Z) end

local function updateActor(a, i, list, filter, dt)
    local dist, delta, seen, nearest = math.huge, Vector3.zero, 0, nil
    for _, v in ipairs(list) do
        local d = flat(v.eye - a.pos)
        if d.Magnitude < dist then dist, delta, nearest = d.Magnitude, d, v.p end
        if sees(v, a.pos + Vector3.new(0, 1.25, 0), R.WatchDot, 100, filter) then
            seen = seen + 1
        end
    end
    local watched = R.allWatching(seen, #list)
    local speed = R.speed(done, a.second, difficulty)
    local state, hold, step = R.enemy(dist, watched, a.stare, dt, speed)

    a.state, a.stare = state, hold
    if state == "Caught" then
        victimId = nearest and nearest.UserId
        finish("Caught", i)
        return
    end
    if state == "Reset" then
        restore(a)
        cue("Seal", i)
        return
    end
    if step > 0 and dist > 0 then
        a.pos = a.pos + delta.Unit * step
        a.model:PivotTo(CFrame.lookAt(a.pos, a.pos + delta.Unit))
        a.travel = a.travel + step
        if a.travel >= 3.5 then a.travel = a.travel - 3.5 cue("Step", i) end
    end
    local near = dist - step <= R.Near
    if near and not a.near then cue("Warning", i) end
    a.near = near
end

local function sendMenus()
    local now = os.clock()
    if now - lastMenu < 0.20 then return end
    lastMenu = now
    for _, p in ipairs(seats) do
        if not table.find(players, p) then
            signal:FireClient(p, "lobby", {
                host = p == seats[1], count = #seats,
                version = revision, busy = phase ~= "Menu",
                available = hasEcho, offer = offer,
                pb = menuBest(inputs[p]),
                ready = alive(p) and alive(seats[1]),
            })
        end
    end
end
local function tickRound(dt)
    sendMenus()
    if phase == "Menu" then return end
    if #players == 0 then return end
    local list, filter = viewers()
    if #list == 0 then return end
    if Run:IsStudio() and R.FilmSeconds[R.Preview] and phase == "Playing" then
        if inputs[list[1].p].last > -100 then
            previewAt = previewAt or os.clock() + 3
        end
        if previewAt and os.clock() >= previewAt then
            previewing = true
            if R.Preview == "Escaped" then
                done = #works
            else
                victimId = list[1].p.UserId
            end
            finish(R.Preview, 1)
        end
    end
    local n, pressing = order[done + 1], false
    local target = n and works[n]
    for _, v in ipairs(list) do
        v.aim = target and sees(v, target.Position, R.AimDot, R.Reach, filter) or false
        if v.aim and v.held then
            pressing = true
        end
    end
    if phase == "Playing" then
        if done > 0 and target then
            for i, a in ipairs(actors) do
                updateActor(a, i, list, filter, dt)
                if phase ~= "Playing" then break end
            end
        end
    end
    if phase == "Playing" and target then
        if pressing and not began then began = os.clock() end
        local complete
        done, elapsed, complete = R.scan(done, elapsed, pressing, dt)
        if complete then
            cue("Seal", 0)
            if done == #works then
                for _, a in ipairs(actors) do restore(a) end
            end
        end
    end
    if phase == "Playing" and not target then
        local count = 0
        for _, v in ipairs(list) do
            if flat(v.eye - door.Position).Magnitude <= 5 then
                count = count + 1
            end
        end
        if count == #players then finish("Escaped") end
    end
    local danger, hold = false, 0
    for _, a in ipairs(actors) do
        danger = danger or a.near
        hold = math.max(hold, a.stare / R.Hold)
    end
    for _, v in ipairs(list) do
        signal:FireClient(v.p, "frame", {
            pb = phase == "Escaped" and inputs[v.p].card or nil,
            phase = phase, done = done, next = order[done + 1] or 0,
            ratio = elapsed / (R.ScanTimes[done + 1] or 1),
            aim = v.aim and n == order[done + 1], near = danger, hold = hold,
            duo = #players == 2, round = serial, attacker = attacker, victimId = victimId,
            waiting = #seats > #players,
            dragA = R.moving(phase, done, actors[1].state),
            dragB = actors[2] ~= nil and R.moving(phase, done, actors[2].state),
            threat = actors[2] and actors[2].near and not actors[1].near and 2 or 1,
        })
    end
end
Run.Heartbeat:Connect(function(dt)
    lastTick = lastTick + dt
    if lastTick < 0.05 then return end
    local step = math.min(lastTick, 0.1)
    lastTick = 0
    tickRound(step)
end)
