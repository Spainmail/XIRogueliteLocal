-----------------------------------
-- xi.effect.DIVINE_CARESS_I and xi.effect.DIVINE_CARESS_II
-- I is on the caster. The next ailment it cures with a spell gives the target II, which stops that ailment once.
-- The power of II is the ailment. Handled in CStatusEffectContainer::AddStatusEffect.
-- https://www.bg-wiki.com/ffxi/Divine_Caress
-----------------------------------
---@type TEffect
local effectObject = {}

effectObject.onEffectGain = function(target, effect)
    if effect:getEffectType() ~= xi.effect.DIVINE_CARESS_I then
        return
    end

    target:addListener('MAGIC_USE', 'DIVINE_CARESS', function(caster, spellTarget, spell, action)
        local targetId = spellTarget:getID()
        if action:getMsg(targetId) ~= xi.msg.basic.MAGIC_REMOVE_EFFECT then
            return
        end

        spellTarget:addStatusEffect(xi.effect.DIVINE_CARESS_II, { power = action:getParam(targetId), duration = 180, origin = caster })
        caster:delStatusEffect(xi.effect.DIVINE_CARESS_I)
    end)
end

effectObject.onEffectTick = function(target, effect)
end

effectObject.onEffectLose = function(target, effect)
    if effect:getEffectType() == xi.effect.DIVINE_CARESS_I then
        target:removeListener('DIVINE_CARESS')
    end
end

return effectObject
