-----------------------------------
-- A small room of a roguelite run, see scripts/globals/roguelite.lua
-----------------------------------
local instanceObject = {}

instanceObject.onInstanceCreated = function(instance)
end

instanceObject.onInstanceCreatedCallback = function(player, instance)
    xi.roguelite.onInstanceCreatedCallback(player, instance)
end

instanceObject.onInstanceTimeUpdate = function(instance, elapsed)
end

instanceObject.onInstanceFailure = function(instance)
end

instanceObject.onInstanceProgressUpdate = function(instance, progress)
end

instanceObject.onInstanceComplete = function(instance)
end

return instanceObject
