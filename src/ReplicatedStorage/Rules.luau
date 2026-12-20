local R = {
    Kill = 3,
    Near = 10,
    Hold = 1.5,

    FilmSeconds = {Caught = 14.5, Escaped = 10.5},

    ScanTimes = {2.5, 7, 8.5},
    Speeds = {0, 5, 6},
    Preview = "",
    Audio = {Drag = "", Impact = "", Warning = "", Seal = ""},
    DragVolume = 0.56,
    ScareVolume = 0.58,
    Voice = true,
    SavePB = true,
    Shuffle = false,
    Difficulty = "Normal",
    Telemetry = false,
    Double = false,
    Coop = false,
    Reach = 10,
    Fresh = 0.4,
    WatchDot = math.cos(math.rad(47)),
    AimDot = math.cos(math.rad(22))
}

function R.enemy(distance, watched, stare, dt, speed)
    if distance <= R.Kill then
        return "Caught", 0, 0
    elseif watched == false then
        local step = math.min(speed * dt, distance - R.Kill)
        if step >= distance - R.Kill then
            return "Caught", 0, step
        end

        return "Approach", 0, math.min(speed * dt, distance - R.Kill)
    elseif distance > R.Near then
        return "Frozen", 0, 0
    else
        local held = stare + dt
        if held >= R.Hold - 1e-7 then return "Reset", 0, 0 end
        return "Vulnerable", held, 0
    end
end

function R.canRetry(phase, elapsed)
    local duration = R.FilmSeconds[phase]
    return duration ~= nil and elapsed >= duration
end

function R.scan(done, elapsed, active, dt)
    local need = R.ScanTimes[done + 1]
    if not need or not active then
        return done, elapsed, false
    end
    if elapsed + dt >= need - 1e-7 then
        return done + 1, 0, true
    end
    return done, elapsed + dt, false
end
local factors = {Gentle = 0.72, Normal = 1, Hard = 1.2}
function R.validChoice(mode, difficulty, double)
    return (mode == "Solo" or mode == "Co-op")
        and type(difficulty) == "string"
        and factors[difficulty] ~= nil
        and type(double) == "boolean"
end

function R.speed(done, second, difficulty)
    local factor = factors[difficulty or R.Difficulty] or 1
    local base = R.Speeds[done + 1] or 0
    return base * factor * (second and 0.72 or 1)
end
function R.moving(phase,done,state)
    return phase == "Playing" and done > 0 and done < #R.ScanTimes and state == "Approach"
end
-- Build a single PB key for both portrait orders.
function R.pbMode(difficulty, double, duo)
    return difficulty .. (double and "_pair" or "_one") .. (duo and "_duo" or "_solo")
end

function R.pbTime(seconds)
    local ticks = math.floor(seconds * 100 + 0.5)
    return string.format("%d:%02d.%02d", math.floor(ticks / 6000), math.floor(ticks / 100) % 60, ticks % 100)
end

function R.best(old, seconds)
    if type(old) ~= "number" then return seconds end
    return math.min(old, seconds)
end
function R.order(swap)
    if swap then return {2, 1, 3} end
    return {1, 2, 3}
end
function R.validLength(length)
    return length == length and length > 0.95 and length < 1.05
end
function R.allWatching(seen, count)
    return count > 0 and seen == count
end
return R
