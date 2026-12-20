-- Run from the repository root using Lua 5.4.
-- Supply only the module lookup used by the Studio test script.
local rules = dofile("src/ReplicatedStorage/Rules.luau")
local storage = {}
function storage:WaitForChild(name)
    assert(name == "Rules", "Unexpected module " .. name)
    return rules
end

local game = {}
function game:GetService(name)
    assert(name == "ReplicatedStorage", "Unexpected service " .. name)
    return storage
end

local env = setmetatable({
    game = game,
    require = function(module)
        assert(module == rules)
        return module
    end,
}, {__index = _G})
local run = assert(loadfile("src/ServerScriptService/RuleChecks.server.luau", "t", env))
run()
