-----------------------------------
-- xi.effect.UNLEASH
-- Charm, Sic, Ready and Call Beast look for it: https://www.bg-wiki.com/ffxi/Unleash
-----------------------------------
---@type TEffect
local effectObject = {}

-- Sic and Ready take no TP from the pet
effectObject.onEffectGain = function(target, effect)
    local pet = target:getPet()
    if pet then
        pet:setTP(3000)
    end
end

effectObject.onEffectTick = function(target, effect)
    local pet = target:getPet()
    if pet then
        pet:setTP(3000)
    end
end

effectObject.onEffectLose = function(target, effect)
end

return effectObject
