local _, ns = ...

-- Mision solo de una clase (las de varias, como los conjuntos, no cuentan)
function ns.IsClassQuest(q)
    return q ~= nil and q.classes ~= nil and #q.classes == 1
end

-- Misiones de tu clase que se ven: la faccion del selector, tu raza y el buscador. Cada cadena
-- seguida y en su orden, por el nivel de su primera mision; las completadas y las que ya no se
-- pueden hacer (previas opcionales que te has saltado), al final.
function ns.ClassQuestList(faction, search)
    search = search and search ~= "" and search:lower() or nil
    local list, key = {}, {}
    for id, q in pairs(ns.Quests) do
        if ns.IsClassQuest(q) and ns.IsForMe(q) and not q.unavailable and ns.MatchesFaction(q, faction)
            and (not search or ns.QuestTitle(id):lower():find(search, 1, true)) then
            local chain = type(q.chain) == "table" and q.chain or { id }
            local pos, level, first = 0, 99, true
            for i, step in ipairs(chain) do
                first = first and (ns.Quests[step] or {}).breadcrumb
                if step == id then pos = first and -99 or i - #chain end
                level = math.min(level, (ns.Quests[step] or {}).minLevel or 99)
            end
            -- Por la ultima de la cadena y contando desde ella: las que solo cambian en el principio
            -- (cada faccion, las previas opcionales de delante) van juntas y en orden
            local past = ns.QuestStatus(id) == ns.STATUS_COMPLETED or ns.IsQuestLost(id)
            key[id] = { past and 1 or 0, level, chain[#chain], pos, id }
            list[#list + 1] = id
        end
    end
    table.sort(list, function(a, b)
        for i, v in ipairs(key[a]) do
            if v ~= key[b][i] then return v < key[b][i] end
        end
        return false
    end)
    return list
end
