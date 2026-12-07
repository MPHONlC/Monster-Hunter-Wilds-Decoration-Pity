local CONF = "decoration_pity.json"
local DATA = json.load_file(CONF) or {}
if type(DATA.sett) ~= "table" then DATA.sett = {} end
if type(DATA.history) ~= "table" then DATA.history = {} end
local S = DATA.sett

local function default(key, value)
    if S[key] == nil then S[key] = value end
end
default("enabled", true)
default("threshold", 3)
default("window_hours", 24)
default("arm_seconds", 600)
default("own_limit", 10)
default("meld_counts", true)
default("match_slot", true)
default("match_type", true)

local HISTORY_LIMIT = 2000
local HISTORY_MAX_AGE = 14 * 24 * 3600
local HISTORY_VERSION = 2
local POLL_ARMED = 0.5
local POLL_IDLE = 5
local NUM_CAP = 999
local REWARD_TAIL = 60
local MASS_KINDS = 6
local MASS_COPIES = 15
local MELD_TAIL = 15
local CHOSEN_TAIL = 3
local SCREEN_CHECK = 0.5
local SCREEN_RESOLVE = 2
local SCREEN_MELD = "app.GUI090700"
local SCREEN_MELD_RESULT = "app.GUI090002"
local SCREEN_CHOSEN = "app.GUI090701"
local CLEAR_REPEAT = 30

math.randomseed(os.time())

local config_dirty = false
local config_save_at = 0
local function markDirty()
    config_dirty = true
    config_save_at = os.clock() + 0.6
end

if DATA.history_version ~= HISTORY_VERSION then
    DATA.history = {}
    DATA.history_version = HISTORY_VERSION
    markDirty()
end

local SlotMethod, TypeMethod, NameMethod, GetMsg = nil, nil, nil, nil
pcall(function()
    SlotMethod = sdk.find_type_definition("app.EquipDef"):get_method("SlotLevelAcc(app.EquipDef.ACCESSORY_ID)")
end)
pcall(function()
    TypeMethod = sdk.find_type_definition("app.EquipDef"):get_method("AccessoryType(app.EquipDef.ACCESSORY_ID)")
end)
pcall(function()
    NameMethod = sdk.find_type_definition("app.EquipDef"):get_method("Name(app.EquipDef.ACCESSORY_ID)")
end)
pcall(function()
    GetMsg = sdk.find_type_definition("via.gui.message"):get_method("get(System.Guid)")
end)

local function struct_to_number(r)
    if type(r) == "number" then return r end
    if type(r) == "userdata" then
        local okd, def = pcall(function() return r:get_type_definition() end)
        if okd and def then
            for _, f in ipairs(def:get_fields()) do
                if not f:is_static() then
                    local okv, v = pcall(function() return f:get_data(r) end)
                    if okv and type(v) == "number" then return v end
                end
            end
        end
    end
    return nil
end

local function call_static(method, id)
    if not method then return nil end
    local ok, r = pcall(function() return method:call(nil, id) end)
    if not ok then return nil end
    if type(r) == "number" then return r end
    return struct_to_number(r)
end

local name_cache = {}
local function decoName(id)
    if name_cache[id] ~= nil then return name_cache[id] or nil end
    local result = false
    if NameMethod and GetMsg then
        local ok, guid = pcall(function() return NameMethod:call(nil, id) end)
        if ok and guid ~= nil then
            local okn, name = pcall(function() return GetMsg:call(nil, guid) end)
            if okn and type(name) == "string" and name ~= "" then result = name end
        end
    end
    name_cache[id] = result
    return result or nil
end

local valid_cache = {}
local function isValidDeco(id)
    if valid_cache[id] ~= nil then return valid_cache[id] end
    local valid = false
    if NameMethod and GetMsg then
        local name = decoName(id)
        if name and not (name:sub(1, 8) == "[INVALID" or name:find("Rejected", 1, true) or name:find("---", 1, true)) then
            valid = true
        end
    else
        valid = true
    end
    valid_cache[id] = valid
    return valid
end

local function label(id)
    return decoName(id) or ("Decoration #" .. tostring(id))
end

local slot_cache, type_cache = {}, {}
local function slotOf(id)
    local v = slot_cache[id]
    if v == nil then
        v = call_static(SlotMethod, id) or false
        slot_cache[id] = v
    end
    return v or nil
end

local function typeOf(id)
    local v = type_cache[id]
    if v == nil then
        v = call_static(TypeMethod, id) or false
        type_cache[id] = v
    end
    return v or nil
end

local all_ids = nil
local function allAccessoryIds()
    if all_ids then return all_ids end
    all_ids = {}
    local def = sdk.find_type_definition("app.EquipDef.ACCESSORY_ID")
    if not def then return all_ids end
    for _, f in ipairs(def:get_fields()) do
        if f:is_static() then
            local up = f:get_name():upper()
            if up ~= "VALUE__" and up ~= "MAX" and up ~= "INVALID" and up ~= "NONE" then
                local ok, v = pcall(function() return f:get_data(nil) end)
                if ok and type(v) == "number" and v >= 0 then all_ids[#all_ids + 1] = v end
            end
        end
    end
    return all_ids
end

local function getEquip()
    local mgr = sdk.get_managed_singleton("app.SaveDataManager")
    if not mgr then return nil end
    local ok, ep = pcall(function() return mgr:getCurrentUserSaveData()._Equip end)
    return ok and ep or nil
end

local function getBox(ep)
    local box
    pcall(function() box = ep._AccessoryBox end)
    return box
end

local function snapshot(box)
    local snap = {}
    local n = 0
    pcall(function() n = box:get_Count() end)
    for i = 0, n - 1 do
        local w
        pcall(function() w = box:get_Item(i) end)
        if w then
            local id, num
            pcall(function()
                id = w.ID
                num = w.Num
            end)
            if id and id >= 0 and num and num > 0 then
                snap[id] = (snap[id] or 0) + num
            end
        end
    end
    return snap
end

local SlotField = nil
local slot_fixed = false
local fixed_to_id = {}
do
    local work_def = sdk.find_type_definition("app.savedata.cEquipWork")
    SlotField = work_def and work_def:get_field("EquipmentAccessoryIdArray")
    local type_name = ""
    pcall(function() type_name = SlotField:get_type():get_full_name() end)
    if type_name:find("_Fixed", 1, true) then
        slot_fixed = true
        local plain = sdk.find_type_definition("app.EquipDef.ACCESSORY_ID")
        local fixed = sdk.find_type_definition("app.EquipDef.ACCESSORY_ID_Fixed")
        local by_name = {}
        for _, def in ipairs({ plain, fixed }) do
            for _, f in ipairs(def and def:get_fields() or {}) do
                if f:is_static() then
                    local ok, v = pcall(function() return f:get_data(nil) end)
                    if ok and type(v) == "number" then
                        if def == plain then
                            by_name[f:get_name()] = v
                        elseif by_name[f:get_name()] then
                            fixed_to_id[v] = by_name[f:get_name()]
                        end
                    end
                end
            end
        end
        if next(fixed_to_id) == nil then SlotField = nil end
    end
end

local function arrayValues(arr)
    local out = {}
    local ok, elems = pcall(function() return arr:get_elements() end)
    if ok and type(elems) == "table" then
        for i = 1, #elems do out[#out + 1] = struct_to_number(elems[i]) end
        return out
    end
    local oks, n = pcall(function() return arr:get_size() end)
    if not oks or type(n) ~= "number" then return nil end
    for i = 0, n - 1 do
        local okv, v = pcall(function() return arr[i] end)
        if okv then out[#out + 1] = struct_to_number(v) end
    end
    return out
end

local function slottedCounts(ep)
    if not SlotField then return nil end
    local equip
    pcall(function() equip = ep._EquipBox end)
    if not equip then return nil end
    local okn, n = pcall(function() return equip:get_Count() end)
    if not okn or type(n) ~= "number" then return nil end
    local counts, read = {}, n == 0
    for i = 0, n - 1 do
        local arr
        pcall(function() arr = equip:get_Item(i).EquipmentAccessoryIdArray end)
        local values = arr and arrayValues(arr)
        if values then
            read = true
            for _, v in ipairs(values) do
                local id = v
                if slot_fixed then id = fixed_to_id[v] end
                if id and id >= 0 then counts[id] = (counts[id] or 0) + 1 end
            end
        end
    end
    if not read then return nil end
    return counts
end

local function entrySnapshot(box)
    local out = {}
    local n = 0
    pcall(function() n = box:get_Count() end)
    for i = 0, n - 1 do
        local w
        pcall(function() w = box:get_Item(i) end)
        local id, num = -1, 0
        if w then
            pcall(function()
                id = w.ID
                num = w.Num
            end)
        end
        out[i] = { w = w, id = id or -1, num = num or 0 }
    end
    return out
end

local function writeEntry(w, id, num)
    return pcall(function()
        if num <= 0 then
            w.Num = 0
            w.ID = -1
        else
            w.ID = id
            w.Num = num
        end
    end)
end

local function restoreEntries(taken)
    for i = #taken, 1, -1 do
        writeEntry(taken[i].w, taken[i].id, taken[i].num)
    end
end

local function removeCopies(box, id, count, before)
    local plan = {}
    for i, e in pairs(entrySnapshot(box)) do
        if e.w and e.id == id and e.num > 0 then
            local b = before and before[i]
            local grown = e.num - ((b and b.id == id) and b.num or 0)
            plan[#plan + 1] = { e = e, grown = grown > 0 and grown or 0 }
        end
    end
    table.sort(plan, function(a, b) return a.grown > b.grown end)
    local left, taken = count, {}
    for _, p in ipairs(plan) do
        if left <= 0 then break end
        local take = math.min(left, p.e.num)
        if not writeEntry(p.e.w, id, p.e.num - take) then
            return false, taken
        end
        taken[#taken + 1] = { w = p.e.w, id = id, num = p.e.num }
        left = left - take
    end
    return left == 0, taken
end

local function windowStart()
    local hours = tonumber(S.window_hours) or 24
    if hours <= 0 then
        local d = os.date("*t")
        d.hour, d.min, d.sec = 0, 0, 0
        return os.time(d)
    end
    return os.time() - hours * 3600
end

local function seenCounts()
    local since = windowStart()
    local seen = {}
    for _, h in ipairs(DATA.history) do
        if h.t >= since and h.id ~= nil then seen[h.id] = (seen[h.id] or 0) + (h.n or 1) end
    end
    return seen
end

local function ownedCounts(current, slotted)
    local owned = {}
    for id, n in pairs(current) do owned[id] = n end
    for id, n in pairs(slotted or {}) do owned[id] = (owned[id] or 0) + n end
    return owned
end

local function record(id, n, swapped)
    DATA.history[#DATA.history + 1] = { id = id, n = n, t = os.time(), swapped = swapped or false }
    local cutoff = os.time() - HISTORY_MAX_AGE
    local kept = {}
    for _, h in ipairs(DATA.history) do
        if h.t >= cutoff then kept[#kept + 1] = h end
    end
    while #kept > HISTORY_LIMIT do table.remove(kept, 1) end
    DATA.history = kept
    markDirty()
end

local function pickReplacement(id, owned, seen)
    local slot, dtype = slotOf(id), typeOf(id)
    local limit = owned[id] or 0
    local best, best_owned, best_seen = {}, math.huge, math.huge
    for _, cid in ipairs(allAccessoryIds()) do
        local have = owned[cid] or 0
        if cid ~= id and have < limit and have < NUM_CAP and isValidDeco(cid)
            and not (S.match_slot and slot ~= nil and slotOf(cid) ~= slot)
            and not (S.match_type and dtype ~= nil and typeOf(cid) ~= dtype) then
            local n = seen[cid] or 0
            if have < best_owned or (have == best_owned and n < best_seen) then
                best, best_owned, best_seen = { cid }, have, n
            elseif have == best_owned and n == best_seen then
                best[#best + 1] = cid
            end
        end
    end
    if #best == 0 then return nil, nil end
    local how = best_owned == 0 and "not owned" or string.format("you own %d", best_owned)
    return best[math.random(#best)], how
end

local swap_log = {}
local function logSwap(msg)
    table.insert(swap_log, 1, os.date("%H:%M:%S") .. "  " .. msg)
    while #swap_log > 30 do table.remove(swap_log) end
    log.info("[DecoPity] " .. msg)
end

local function swapReason(id, gain, owned, seen)
    local times = seen[id] or 0
    if times >= math.max(1, tonumber(S.threshold) or 3) then
        return string.format("seen %d in window", times)
    end
    local limit = tonumber(S.own_limit) or 0
    local had = (owned[id] or 0) - gain
    if limit > 0 and had >= limit then
        return string.format("you already own %d", had)
    end
    return nil
end

local function handleGain(ep, box, id, gain, owned, seen, before)
    local why = S.enabled and swapReason(id, gain, owned, seen)
    if not why then
        record(id, gain, false)
        seen[id] = (seen[id] or 0) + gain
        return
    end

    local repl, how = pickReplacement(id, owned, seen)
    if not repl then
        logSwap(string.format("%s x%d %s, but no gem of the same slot/type is owned less", label(id), gain, why))
        record(id, gain, false)
        seen[id] = (seen[id] or 0) + gain
        return
    end

    local start = snapshot(box)
    local ok, taken = removeCopies(box, id, gain, before)
    if not ok then
        restoreEntries(taken)
        logSwap(string.format("%s x%d swap FAILED, could not edit the box, nothing changed", label(id), gain))
        record(id, gain, false)
        return
    end

    local added = pcall(function() ep:call("addAccessoryBox", repl, gain) end)
    local after = snapshot(box)
    if added and (after[repl] or 0) == (start[repl] or 0) + gain and (after[id] or 0) == (start[id] or 0) - gain then
        logSwap(string.format("%s x%d (%s)  ->  %s x%d (%s)", label(id), gain, why, label(repl), gain, how))
        record(repl, gain, true)
        owned[id] = (owned[id] or 0) - gain
        owned[repl] = (owned[repl] or 0) + gain
        seen[repl] = (seen[repl] or 0) + gain
        return
    end

    restoreEntries(taken)
    local extra = (snapshot(box)[repl] or 0) - (start[repl] or 0)
    if extra > 0 then
        local _, extra_taken = removeCopies(box, repl, extra, nil)
        if (snapshot(box)[repl] or 0) ~= (start[repl] or 0) then restoreEntries(extra_taken) end
    end
    logSwap(string.format("%s x%d swap FAILED, the reward was kept", label(id), gain))
    record(id, gain, false)
end

local baseline = nil
local entry_baseline = nil
local slot_baseline = nil
local slots_readable = SlotField ~= nil
local armed = false
local armed_until = 0
local arm_end = 0
local next_poll = 0
local last_box_id = nil
local meld_armed = false
local melding = false
local choosing = false
local chosen_until = 0
local screens = {}
local screens_next = 0
local screens_seen = false
local screen_check_at = 0
local screen_error = nil

local function resolveScreens(now)
    if now < screens_next then return end
    screens_next = now + SCREEN_RESOLVE
    local gm = sdk.get_managed_singleton("app.GUIManager")
    local all = gm and gm:get_field("_AllGUI")
    if not all then return end
    local found = {}
    for i = 0, all:get_size() - 1 do
        local gui = all:get_element(i)
        local def = gui and gui:get_type_definition()
        local name = def and def:get_full_name()
        if name == SCREEN_MELD or name == SCREEN_MELD_RESULT or name == SCREEN_CHOSEN then
            found[name] = gui
            screens_seen = true
        end
    end
    screens = found
end

local function visible(name)
    local gui = screens[name]
    return gui ~= nil and gui:call("get_IsVisible") == true
end

local function updateScreens(now)
    resolveScreens(now)
    if visible(SCREEN_CHOSEN) then chosen_until = now + CHOSEN_TAIL end
    choosing = now < chosen_until
    melding = S.meld_counts and not choosing and (visible(SCREEN_MELD) or visible(SCREEN_MELD_RESULT))
end

local function boxId(box)
    local ok, addr = pcall(function() return box:get_address() end)
    if ok and addr then return addr end
    return tostring(box)
end

local function sameCounts(a, b)
    for id, num in pairs(a) do
        if b[id] ~= num then return false end
    end
    for id in pairs(b) do
        if a[id] == nil then return false end
    end
    return true
end

local function rebase(ep, box, current)
    current = current or snapshot(box)
    if baseline == nil or slot_baseline == nil or not sameCounts(current, baseline) then
        slot_baseline = slottedCounts(ep)
        slots_readable = slot_baseline ~= nil
    end
    baseline = current
    entry_baseline = entrySnapshot(box)
end

local function poll(ep, box)
    local current = snapshot(box)
    if baseline == nil or sameCounts(current, baseline) then
        rebase(ep, box, current)
        return
    end
    local slotted = slottedCounts(ep)
    slots_readable = slotted ~= nil
    if slotted and slot_baseline then
        local gains, total = {}, 0
        for id, num in pairs(current) do
            local slot_diff = (slotted[id] or 0) - (slot_baseline[id] or 0)
            local diff = num - (baseline[id] or 0) + math.min(0, slot_diff)
            if diff > 0 and isValidDeco(id) then
                gains[#gains + 1] = { id = id, n = diff }
                total = total + diff
            end
        end
        if choosing then
            if total > 0 then logSwap(string.format("%d gems you picked at the Melding Pot were left alone", total)) end
        elseif not meld_armed and (#gains > MASS_KINDS or total > MASS_COPIES) then
            logSwap(string.format("%d gems of %d kinds arrived at once, so nothing was swapped or counted (a box reload or a big move)", total, #gains))
        elseif #gains > 0 then
            table.sort(gains, function(a, b) return a.id < b.id end)
            local owned = ownedCounts(current, slotted)
            local seen = seenCounts()
            for _, g in ipairs(gains) do
                handleGain(ep, box, g.id, g.n, owned, seen, entry_baseline)
            end
            armed_until = math.min(arm_end, os.clock() + REWARD_TAIL)
        end
    end
    slot_baseline = slotted
    baseline = snapshot(box)
    entry_baseline = entrySnapshot(box)
end

local last_clear = nil

local function arm()
    if not S.enabled then return end
    local now = os.clock()
    if armed and last_clear and now - last_clear < CLEAR_REPEAT then return end
    last_clear = now
    armed = true
    arm_end = now + (tonumber(S.arm_seconds) or 600)
    armed_until = arm_end
    next_poll = 0
end

local function armMelding(now)
    if not armed then next_poll = 0 end
    armed = true
    meld_armed = true
    arm_end = math.max(arm_end, now + MELD_TAIL)
    armed_until = math.max(armed_until, now + MELD_TAIL)
end

local function hookClear(type_name, method_name)
    local def = sdk.find_type_definition(type_name)
    local method = def and def:get_method(method_name)
    if not method then return false end
    sdk.hook(method, function(args) end, function(retval)
        arm()
        return retval
    end)
    return true
end

local hooked_music = hookClear("app.MissionMusicManager.QuestMusicManager", "onQuestClear")
local hooked_state = hookClear("app.cQuestClear", "enter()")
local hooked = hooked_music or hooked_state

re.on_frame(function()
    local now = os.clock()
    if config_dirty and now >= config_save_at then
        config_dirty = false
        json.dump_file(CONF, DATA)
    end
    if not S.enabled then return end

    local ep = getEquip()
    local box = ep and getBox(ep)
    if not box then
        baseline = nil
        return
    end
    local id = boxId(box)
    if id ~= last_box_id then
        last_box_id = id
        baseline = nil
        armed = false
        meld_armed = false
    end

    if now >= screen_check_at then
        screen_check_at = now + SCREEN_CHECK
        local ok, err = pcall(updateScreens, now)
        if not ok then
            melding, choosing = false, false
            if screen_error == nil then log.error("[DecoPity] Melding Pot screens could not be read: " .. tostring(err)) end
            screen_error = tostring(err)
        end
        if melding then armMelding(now) end
        if choosing and not armed then rebase(ep, box) end
    end

    if armed then
        if now >= next_poll then
            next_poll = now + POLL_ARMED
            local ok, err = pcall(poll, ep, box)
            if not ok then log.error("[DecoPity] poll failed: " .. tostring(err)) end
        end
        if now > armed_until then
            armed = false
            meld_armed = false
        end
    elseif now >= next_poll then
        next_poll = now + POLL_IDLE
        rebase(ep, box)
    end
end)

re.on_draw_ui(function()
    if not imgui.tree_node("Decoration Pity") then return end
    local changed

    changed, S.enabled = imgui.checkbox("Enable", S.enabled)
    if changed then markDirty() end

    changed, S.threshold = imgui.slider_int("Swap after this many copies in window", S.threshold, 1, 20)
    if changed then markDirty() end

    changed, S.window_hours = imgui.slider_int("Window in hours (0 = today)", S.window_hours, 0, 168)
    if changed then markDirty() end

    changed, S.arm_seconds = imgui.slider_int("Watch seconds after quest clear", S.arm_seconds, 30, 1800)
    if changed then markDirty() end

    changed, S.own_limit = imgui.slider_int("Also swap when you already own this many (0 = off)", S.own_limit, 0, 99)
    if changed then markDirty() end

    changed, S.meld_counts = imgui.checkbox("Count melded gems (random melding at the Melding Pot)", S.meld_counts)
    if changed then markDirty() end

    changed, S.match_slot = imgui.checkbox("Replacement keeps the slot level", S.match_slot)
    if changed then markDirty() end

    changed, S.match_type = imgui.checkbox("Replacement keeps the type (weapon / armor)", S.match_type)
    if changed then markDirty() end

    imgui.text("The replacement is a gem you do not own, or own the fewest of. Gems you already had are never changed.")
    imgui.text("Gems you pick yourself at the Melding Pot are never touched.")
    if hooked_music and hooked_state then
        imgui.text("Quest clear hooks: both active (quests and field surveys)")
    elseif hooked then
        imgui.text("Quest clear hooks: 1 of 2 active, quest rewards are still watched")
    else
        imgui.text("Quest clear hooks: NOT found, nothing is swapped until the script is updated")
    end
    imgui.text(slots_readable and "Gems on your gear: read" or "Gems on your gear: NOT readable, nothing is counted")
    if screen_error then
        imgui.text("Melding Pot: screens NOT readable, melded gems are not counted")
    elseif choosing then
        imgui.text("Melding Pot: picking a chosen gem, left alone")
    elseif melding then
        imgui.text("Melding Pot: random melding open, results are watched")
    elseif screens_seen then
        imgui.text("Melding Pot: closed")
    else
        imgui.text("Melding Pot: not opened yet this session")
    end
    imgui.text(meld_armed and "Status: watching melding results" or armed and "Status: watching for quest rewards" or "Status: idle")

    local since, total = windowStart(), 0
    for _, h in ipairs(DATA.history) do
        if h.t >= since then total = total + (h.n or 1) end
    end
    imgui.text(string.format("Decorations received in window: %d   Logged entries: %d", total, #DATA.history))

    if imgui.button("Clear history") then
        DATA.history = {}
        markDirty()
    end

    if imgui.tree_node("Recent swaps (this session)") then
        if #swap_log == 0 then imgui.text("None yet") end
        for _, line in ipairs(swap_log) do imgui.text(line) end
        imgui.tree_pop()
    end

    imgui.tree_pop()
end)
