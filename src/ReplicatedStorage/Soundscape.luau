-- Two filtered, spatial layers make one continuous stone scrape per moving actor.
-- Empty custom IDs deliberately select the bundled Roblox sound files.
local R = require(script.Parent:WaitForChild("Rules"))
local SoundService = game:GetService("SoundService")
local S = {}
local loops, effects, voices = {}, {}, {}
local builtIn = "rbxasset://sounds/"
local air = builtIn .. "action_falling.ogg"
local sole = builtIn .. "action_footsteps_plastic.mp3"
local thud = builtIn .. "action_jump_land.mp3"
local function sound(name, parent, asset, gain, rate, looped)
    local s = Instance.new("Sound")
    s.Name, s.SoundId, s.Looped = name, asset, looped
    s.Volume, s.PlaybackSpeed = gain, rate
    s.RollOffMinDistance, s.RollOffMaxDistance = 12, 61
    s.RollOffMode = Enum.RollOffMode.Linear
    s.Parent = parent
    return s
end
local function effect(s, class, settings)
    local obj = Instance.new(class)
    for k,v in pairs(settings) do obj[k] = v end
    obj.Parent = s
end
local function createLoop(index)
    local hall = workspace:FindFirstChild("Museum")
    local actor = hall and hall:FindFirstChild(index == 2 and "Echo" or "Statue")
    local core = actor and actor:FindFirstChild("Core")
    if not core then return nil end
    local custom = R.Audio.Drag ~= ""
    local scrape = sound("Stone drag", core, custom and R.Audio.Drag or air, 0,
        custom and 1 or 0.53, true)
    local grit
    if not custom then
        effect(scrape,"EqualizerSoundEffect",{LowGain=3,MidGain=6,HighGain=-8})
        effect(scrape,"DistortionSoundEffect",{Level=0.17})
        grit = sound("Stone grit",core,sole,0,0.39,true)
        effect(grit,"EqualizerSoundEffect",{LowGain=2,MidGain=4,HighGain=-11})
        effect(grit,"ReverbSoundEffect",{DecayTime=0.48, WetLevel=-10, DryLevel=-1})
    end
    local loop = {main=scrape, grit=grit, moving=false, gain=0, custom=custom}
    loops[index] = loop
    return loop
end
function S.moving(index, on)
    local group = loops[index] or (on and createLoop(index))
    if not group or group.moving == on then return end
    group.moving = on
    if on then
        if not group.main.IsPlaying then group.main:Play() end
        if group.grit and not group.grit.IsPlaying then group.grit:Play() end
    end
end
function S.update(dt,now)
    for _, l in pairs(loops) do
        local weight = 1 - math.exp(-32*dt)
        l.gain = l.gain + ((l.moving and 1 or 0) - l.gain) * weight
        local swell = 0.79 + 0.14 * math.sin(8.6*now) + 0.07 * math.sin(23*now)
        l.main.Volume = R.DragVolume * l.gain * swell
        if l.grit then
            l.grit.Volume = R.DragVolume * l.gain * 0.62
            l.grit.PlaybackSpeed = 0.38 + 0.045 * math.sin(7*now)
        end
        if not l.moving and l.gain < 0.012 and l.gain > 0 then
            l.gain = 0
            l.main:Stop()
            if l.grit then l.grit:Stop() end
        end
    end
end
local function choose(id, fallback)
    if id and id ~= "" then return id end
    return fallback
end
function S.init()
    createLoop(1)
    if R.Double then createLoop(2) end
    effects.Impact = sound("Marble strike",SoundService,choose(R.Audio.Impact,thud),
        R.ScareVolume,R.Audio.Impact ~= "" and 1 or 0.52,false)
    effect(effects.Impact,"ReverbSoundEffect",{DecayTime=.5,WetLevel=-9,DryLevel=0})
    effects.Break = sound("Fracture",SoundService,builtIn.."impact_water.mp3",R.ScareVolume*.55,1.85,false)
    effect(effects.Break,"DistortionSoundEffect",{Level=.29})
    effects.Warning = sound("Proximity", SoundService, choose(R.Audio.Warning,builtIn.."action_get_up.mp3"),
        .36,R.Audio.Warning ~= "" and 1 or .62,false)
    effects.Seal = sound("Shutter", SoundService,choose(R.Audio.Seal,thud),.26,R.Audio.Seal ~= "" and 1 or 1.85,false)
    effects.Door = sound("Sliding tracks",SoundService,sole,.35,.44,true)
    if not R.Voice then return end
    -- Service availability can differ by account. Text captions always work independently.
    task.spawn(function()
        local ok = pcall(function()
            local output = Instance.new("AudioDeviceOutput")
            output.Name = "Museum PA"
            output.Parent = SoundService
            for key, sentence in pairs(S.lines) do
                local tts = Instance.new("AudioTextToSpeech")
                tts.Name, tts.VoiceId, tts.Text = key, "2", sentence
                tts.Volume = 0.55
                tts.Parent = SoundService
                local wire = Instance.new("Wire")
                wire.SourceInstance, wire.TargetInstance = tts, output
                wire.Parent = output
                voices[key] = tts
            end
        end)
        if not ok then warn("Museum voice unavailable. Subtitles remain enabled.") end
    end)
end
S.lines = {Caught = "The collection is now complete.",
    Escaped = "Thank you for your service. Your replacement has been notified."}
function S.say(key)
    if voices[key] then pcall(function() voices[key].TimePosition = 0 voices[key]:Play() end) end
end
function S.cue(key)
    if effects[key] then effects[key]:Play() end
    if key == "Impact" and R.Audio.Impact == "" then effects.Break:Play() end
end
function S.closeDoorSound()
    if effects.Door then effects.Door:Stop() end
end
function S.quiet()
    local echoLoop = loops[2]
    if echoLoop then
        echoLoop.main:Destroy()
        if echoLoop.grit then echoLoop.grit:Destroy() end
        loops[2] = nil
    end
    for _,l in pairs(loops) do
        l.moving, l.gain = false,0
        l.main.Volume = 0
        l.main:Stop()
        if l.grit then l.grit.Volume = 0 l.grit:Stop() end
    end
    for _,s in pairs(effects) do s:Stop() end
    for _,v in pairs(voices) do pcall(function()v:Pause() v.TimePosition=0 end) end
end
return S
