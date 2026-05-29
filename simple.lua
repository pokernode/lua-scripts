-- Basic preflop strategy based on Sklansky-Malmuth hand groups.
-- Postflop: check or call with decent hands, fold weak ones.

-- Sklansky-Malmuth groups (1 = strongest, 9 = weakest):
--   1: AA, KK, AKs
--   2: QQ, JJ, AK, AQs, AJs, KQs
--   3: TT, AQ, ATs, KJs, QJs, JTs
--   4: 99, 88, AJ, AT, KQ, KTs, QTs, J9s, T9s, 98s
--   5: 77, 66, A9s-A2s, KJ, KT, QJ, QT, JT, 87s, 76s, 65s
--   6: 55, 44, 33, 22, K9s-K2s, J8s, T8s, 97s, 86s, 75s, 54s
--   7: Q9s, J9, T9, 98, 64s, 53s, 43s
--   8: everything else playable
--   9: trash

function pot_odds(ctx)
    if ctx.amount_to_call == 0 then return 0 end
    return ctx.amount_to_call / (ctx.pot + ctx.amount_to_call)
end

function spr(ctx)
    if ctx.pot == 0 then return 999 end
    return ctx.stack / ctx.pot
end

function bb_stack(ctx)
    if ctx.stake_bb == 0 then return 999 end
    return ctx.stack / ctx.stake_bb
end

function raise_to(ctx, multiplier)
    local amount = math.floor(ctx.stake_bb * multiplier)
    if ctx.raise_min and amount < ctx.raise_min then
        amount = ctx.raise_min
    end
    if ctx.raise_max and amount > ctx.raise_max then
        amount = ctx.raise_max
    end
    return { action = "raise", amount = amount }
end

-- Preflop decision based on hand group, position, and action
function preflop(ctx)
    local g = ctx.hand_group
    local bbs = bb_stack(ctx)
    local facing_raise = ctx.amount_to_call > ctx.stake_bb

    -- Group 1-2: premium hands — always raise/re-raise
    if g <= 2 then
        if bbs < 15 then
            return { action = "raise", amount = ctx.raise_max or ctx.stack }
        end
        return raise_to(ctx, facing_raise and 10 or 3)
    end

    -- Group 3-4: strong hands — raise if open, call a raise
    if g <= 4 then
        if facing_raise then
            if ctx.amount_to_call > ctx.stack * 0.25 then
                return { action = "fold" }
            end
            return { action = "call" }
        end
        return raise_to(ctx, 2.5)
    end

    -- Group 5-6: playable hands — open-raise in late position, call small raises
    if g <= 6 then
        local pos = ctx.position
        local late = (pos == "BTN" or pos == "CO" or pos == "SB")

        if facing_raise then
            if pot_odds(ctx) < 0.2 then
                return { action = "call" }
            end
            return { action = "fold" }
        end

        if late then
            return raise_to(ctx, 2.5)
        end

        if ctx.can_check then
            return { action = "check" }
        end
        return { action = "fold" }
    end

    -- Group 7-8: marginal — limp on button, fold to raises
    if g <= 8 then
        if facing_raise then
            return { action = "fold" }
        end

        if ctx.position == "BTN" then
            if ctx.can_check then
                return { action = "check" }
            end
            return { action = "call" }
        end

        if ctx.can_check then
            return { action = "check" }
        end
        return { action = "fold" }
    end

    -- Group 9: trash
    if ctx.can_check then
        return { action = "check" }
    end
    return { action = "fold" }
end

-- Simple postflop: check when possible, call small bets with decent hands
function postflop(ctx)
    if ctx.can_check then
        return { action = "check" }
    end

    local odds = pot_odds(ctx)
    local g = ctx.hand_group

    -- With strong preflop hands, call reasonable bets
    if g <= 3 and odds < 0.35 then
        return { action = "call" }
    end

    -- With medium hands, call only cheap bets
    if g <= 5 and odds < 0.2 then
        return { action = "call" }
    end

    return { action = "fold" }
end

function decide(ctx)
    if ctx.street == "preflop" then
        return preflop(ctx)
    end
    return postflop(ctx)
end
