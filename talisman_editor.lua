local re = re
local sdk = sdk
local imgui = imgui
local log = log
local string = string
local tostring = tostring
local tonumber = tonumber
local pairs = pairs
local ipairs = ipairs
local pcall = pcall
local next = next
local table = table
local math = math
local os = os

local Core = require("_CatLib")
local Browser = require("_CatLib.equipbox_browser")

local mod = Core.NewMod("Talisman Editor")
mod.EnableCJKFont(18)

local TALISMAN_CATEGORY = 2
local SKILL_COUNT = 3
local SKILL_ID_SCAN_MAX = 999
local MAX_SKILL_LEVEL = 5
local REFRESH_SECONDS = 2
local ORANGE = Core.ReverseRGB(0xffff8000)
local GREEN = Core.ReverseRGB(0xff44dd44)
local RED = Core.ReverseRGB(0xffff5555)
local EMPTY = {}

local BrowserState = Browser.NewState()

local function SafeBrowser(fn, ...)
    if not fn then
        return
    end
    local ok, err = pcall(fn, ...)
    if not ok then
        log.warn("[Talisman Editor] Browser helper failed: " .. tostring(err))
    end
end

local Get_SkillNameGuid = Core.TypeMethod("app.MessageUtil", "getHunterSkillName(app.HunterDef.Skill)")

local SkillNames = { [0] = "(None)" }
local SkillDataInited = false

local function ResolveSkillName(id)
    local ok, name = pcall(function()
        if Get_SkillNameGuid then
            return Core.GetLocalizedText(Get_SkillNameGuid:call(nil, id))
        end
        return nil
    end)
    if ok and name and Core.IsValidName(name) then
        return name
    end

    ok, name = pcall(Core.GetSkillName, id)
    if ok and name and Core.IsValidName(name) then
        return name
    end
    return nil
end

local function InitSkillNames()
    if SkillDataInited then
        return
    end
    SkillDataInited = true

    local seen = {}
    for id = 1, SKILL_ID_SCAN_MAX do
        local name = ResolveSkillName(id)

        if name and not seen[name] then
            seen[name] = true
            SkillNames[id] = name
        end
    end
end

local SkillFilter = ""
local FilteredSkillNames = SkillNames
local FilteredFor = nil

local function GetFilteredSkillNames()
    if FilteredFor == SkillFilter then
        return FilteredSkillNames
    end
    FilteredFor = SkillFilter

    if SkillFilter == "" then
        FilteredSkillNames = SkillNames
        return FilteredSkillNames
    end

    local needle = SkillFilter:lower()
    local result = { [0] = SkillNames[0] }
    for id, name in pairs(SkillNames) do
        if id ~= 0 and name:lower():find(needle, 1, true) then
            result[id] = name
        end
    end
    FilteredSkillNames = result
    return result
end

local function SkillNamesWithCurrent(currentId)
    local names = GetFilteredSkillNames()
    if names[currentId] then
        return names
    end

    local copy = {}
    for k, v in pairs(names) do
        copy[k] = v
    end
    copy[currentId] = SkillNames[currentId] or string.format("Unknown skill (%d)", currentId)
    return copy
end

local function SkillLabel(id)
    return SkillNames[id] or string.format("Unknown skill (%d)", id)
end

local function DecodeSkill(raw)
    raw = raw or 0
    return math.floor(raw / 1000), raw % 1000
end

local function EncodeSkill(level, id)
    if id == 0 then
        return 0
    end
    return level * 1000 + id
end

local function DecodeSlots(value)
    value = value or 0
    return {
        math.floor(value / 1000) % 10,
        math.floor(value / 100) % 10,
        math.floor(value / 10) % 10,
    }, value % 10
end

local function SlotText(value)
    if (value or 0) == 0 then
        return "No slots"
    end
    local digits, flag = DecodeSlots(value)
    if flag == 1 then
        return string.format("Weapon %d + Armor %d-%d", digits[1], digits[2], digits[3])
    elseif flag == 3 then
        return string.format("Weapon %d", digits[1])
    end
    return string.format("Armor %d-%d-%d", digits[1], digits[2], digits[3])
end

local function SetCustomValue(list, index, value)
    local ok = pcall(function()
        list:set_Item(index, value)
    end)
    if not ok then
        local ok2, err = pcall(function()
            list[index] = value
        end)
        if not ok2 then
            log.warn("[Talisman Editor] Could not write value: " .. tostring(err))
            return false
        end
    end
    return true
end

local IncludeIncomplete = false
local TextFilter = ""

local Entries = {}
local EntriesDirty = true
local EntriesBuiltAt = -math.huge
local EntriesBuiltCount = -1

local EquipBox = nil
local SaveDataAddress = nil
local EquipBoxAddress = nil

local function AddressOf(obj)
    if obj == nil then
        return nil
    end
    local ok, address = pcall(function()
        return obj:get_address()
    end)
    if ok then
        return address
    end
    return nil
end

local function GetSaveDataManager()
    if Core.GetSaveDataManager then
        local ok, mgr = pcall(Core.GetSaveDataManager)
        if ok and mgr then
            return mgr
        end
    end
    return sdk.get_managed_singleton("app.SaveDataManager")
end

local function SyncSaveData()
    local save = nil
    local box = nil
    local mgr = GetSaveDataManager()
    if mgr then
        local ok, current = pcall(function()
            return mgr:getCurrentUserSaveData()
        end)
        if ok then
            save = current
        end
    end
    if save then
        local ok, current = pcall(function()
            return save._Equip._EquipBox
        end)
        if ok then
            box = current
        end
    end

    local saveAddress = AddressOf(save)
    local boxAddress = AddressOf(box)
    if saveAddress ~= SaveDataAddress or boxAddress ~= EquipBoxAddress then
        SaveDataAddress = saveAddress
        EquipBoxAddress = boxAddress
        EquipBox = box
        Entries = {}
        EntriesDirty = true
        EntriesBuiltCount = -1
        BrowserState = Browser.NewState()
    end
end

local function Now()
    if os and os.clock then
        return os.clock()
    end
    return math.huge
end

local function BuildTalismanName(list)
    local parts = {}
    for s = 0, SKILL_COUNT - 1 do
        local level, id = DecodeSkill(list:get_Item(s))
        if id ~= 0 then
            parts[#parts + 1] = string.format("%s Lv%d", SkillLabel(id), level)
        end
    end
    local skills = #parts > 0 and table.concat(parts, ", ") or "(no skills)"
    return string.format("%s | %s", skills, SlotText(list:get_Item(3)))
end

local function CollectEntries(count)
    local result = {}
    for j = 0, count - 1 do
        local work = EquipBox:get_Item(j)
        if work and work:get_Category() == TALISMAN_CATEGORY then
            local list = work.BowgunCustomizeId
            if list then
                local skillCount = 0
                for s = 0, SKILL_COUNT - 1 do
                    if list:get_Item(s) ~= 0 then
                        skillCount = skillCount + 1
                    end
                end

                if IncludeIncomplete or skillCount >= 2 then
                    result[#result + 1] = {
                        idx = j,
                        work = work,
                        list = list,
                        name = BuildTalismanName(list),
                    }
                end
            end
        end
    end
    return result
end

local function RefreshEntries(count)
    local now = Now()
    if EntriesDirty or count ~= EntriesBuiltCount or now - EntriesBuiltAt >= REFRESH_SECONDS then
        Entries = CollectEntries(count)
        EntriesDirty = false
        EntriesBuiltAt = now
        EntriesBuiltCount = count

        if BrowserState.LastEditedIdx then
            for _, e in ipairs(Entries) do
                if e.idx == BrowserState.LastEditedIdx then
                    BrowserState.LastEditedName = e.name
                end
            end
        end
    end
end

local function FilterEntries()
    if TextFilter == "" then
        return Entries
    end
    local needle = TextFilter:lower()
    local result = {}
    for _, e in ipairs(Entries) do
        if e.name:lower():find(needle, 1, true) then
            result[#result + 1] = e
        end
    end
    return result
end

local function MarkEdited(entry)
    EntriesDirty = true
    SafeBrowser(Browser.MarkEdited, BrowserState, entry.idx, entry.name)
end

local Rules = nil
local RulesError = nil
local FitOnly = true
local Pending = {}

local function AddToSet(map, key, member)
    local set = map[key]
    if not set then
        set = {}
        map[key] = set
    end
    set[member] = true
end

local function SlotValueFromTable(types, levels)
    if levels[1] == 0 then
        return 0
    end
    local value = levels[1] * 1000 + levels[2] * 100 + levels[3] * 10
    if types[1] == 0 then
        if levels[2] == 0 and levels[3] == 0 then
            value = value + 3
        else
            value = value + 1
        end
    end
    return value
end

local function BuildRules()
    if not Core.FixedToEnum or not Core.ForEach then
        return nil, "_CatLib is older than this script needs, update it"
    end
    local mgr = Core.GetVariousDataManager and Core.GetVariousDataManager() or sdk.get_managed_singleton("app.VariousDataManager")
    local settings = mgr and mgr._Setting
    if not settings or not settings._RandomAmuletPtTable or not settings._RandomAmuletLotSkillTable or not settings._RandomAmuletAccSlot then
        return nil, "the game's talisman tables are not loaded yet"
    end
    local rules = {
        combos = {},
        skillPoints = { [0] = { [0] = true } },
        skillLevels = {},
        slotPoints = {},
        slotValues = {},
        topLevel = MAX_SKILL_LEVEL,
    }
    Core.ForEach(settings._RandomAmuletPtTable._Values, function(data)
        local amuletType = Core.FixedToEnum("app.ArmorDef.AmuletType", data._AmuletType._Value)
        local list = rules.combos[amuletType]
        if not list then
            list = {}
            rules.combos[amuletType] = list
        end
        list[#list + 1] = { data._SkillPt_01, data._SkillPt_02, data._SkillPt_03, data._SlotPt }
    end)
    Core.ForEach(settings._RandomAmuletLotSkillTable._Values, function(data)
        local id = Core.FixedToEnum("app.HunterDef.Skill", data._SkillType)
        local level = data._SkillLv
        AddToSet(rules.skillPoints, EncodeSkill(level, id), data._SkillPt)
        AddToSet(rules.skillLevels, id, level)
        if level > rules.topLevel then
            rules.topLevel = level
        end
    end)
    Core.ForEach(settings._RandomAmuletAccSlot._Values, function(data)
        local types = {
            Core.FixedToEnum("app.EquipDef.ACCESSORY_TYPE", data._SlotType01),
            Core.FixedToEnum("app.EquipDef.ACCESSORY_TYPE", data._SlotType02),
            Core.FixedToEnum("app.EquipDef.ACCESSORY_TYPE", data._SlotType03),
        }
        local levels = {
            Core.FixedToEnum("app.EquipDef.SlotLevel", data._SlotLevel01),
            Core.FixedToEnum("app.EquipDef.SlotLevel", data._SlotLevel02),
            Core.FixedToEnum("app.EquipDef.SlotLevel", data._SlotLevel03),
        }
        local value = SlotValueFromTable(types, levels)
        if not rules.slotPoints[value] then
            rules.slotValues[#rules.slotValues + 1] = value
        end
        AddToSet(rules.slotPoints, value, data._SlotPt)
    end)
    table.sort(rules.slotValues)
    if next(rules.combos) == nil or #rules.slotValues == 0 or next(rules.skillLevels) == nil then
        return nil, "the game's talisman tables came back empty"
    end
    return rules
end

local function EnsureRules()
    if Rules or RulesError then
        return Rules
    end
    local ok, rules, reason = pcall(BuildRules)
    if ok and rules then
        Rules = rules
    else
        RulesError = ok and reason or tostring(rules)
        log.warn("[Talisman Editor] Talisman tables could not be read: " .. tostring(RulesError))
    end
    return Rules
end

local function PointsOf(map, value)
    return map[value] or EMPTY
end

local function Overlaps(set, allowed)
    for point in pairs(set) do
        if allowed[point] then
            return true
        end
    end
    return false
end

local function CheckTalisman(amuletType, skills, slot)
    local combos = Rules.combos[amuletType]
    if not combos then
        return false, "this is a fixed talisman."
    end
    local seen = {}
    for s = 1, SKILL_COUNT do
        local level, id = DecodeSkill(skills[s])
        if id ~= 0 then
            if seen[id] then
                return false, string.format("%s is on it more than once.", SkillLabel(id))
            end
            seen[id] = true
            if not Rules.skillPoints[skills[s]] then
                if Rules.skillLevels[id] then
                    return false, string.format("%s never rolls at level %d.", SkillLabel(id), level)
                end
                return false, string.format("%s never rolls on a talisman.", SkillLabel(id))
            end
        end
    end
    if not Rules.slotPoints[slot] then
        return false, "the game never rolls this slot layout."
    end
    local p1 = PointsOf(Rules.skillPoints, skills[1])
    local p2 = PointsOf(Rules.skillPoints, skills[2])
    local p3 = PointsOf(Rules.skillPoints, skills[3])
    local ps = PointsOf(Rules.slotPoints, slot)
    for _, c in ipairs(combos) do
        if p1[c[1]] and p2[c[2]] and p3[c[3]] and ps[c[4]] then
            return true
        end
    end
    return false, "this rarity never rolls these skills together with these slots."
end

local function AllowedPoints(amuletType, skills, slot, position)
    local combos = Rules.combos[amuletType] or EMPTY
    local sets = {
        PointsOf(Rules.skillPoints, skills[1]),
        PointsOf(Rules.skillPoints, skills[2]),
        PointsOf(Rules.skillPoints, skills[3]),
        PointsOf(Rules.slotPoints, slot),
    }
    local allowed, found = {}, false
    for _, c in ipairs(combos) do
        local fits = true
        for j = 1, 4 do
            if j ~= position and not sets[j][c[j]] then
                fits = false
                break
            end
        end
        if fits then
            allowed[c[position]] = true
            found = true
        end
    end
    if not found then
        for _, c in ipairs(combos) do
            allowed[c[position]] = true
        end
    end
    return allowed
end

local function SkillFits(id, allowed)
    for level in pairs(Rules.skillLevels[id] or EMPTY) do
        if Overlaps(PointsOf(Rules.skillPoints, EncodeSkill(level, id)), allowed) then
            return true
        end
    end
    return false
end

local function SkillOptions(allowed, currentId)
    if not FitOnly then
        return SkillNamesWithCurrent(currentId)
    end
    local result = {}
    if allowed[0] then
        result[0] = SkillNames[0]
    end
    for id, name in pairs(GetFilteredSkillNames()) do
        if id ~= 0 and SkillFits(id, allowed) then
            result[id] = name
        end
    end
    if result[currentId] == nil then
        result[currentId] = SkillLabel(currentId)
    end
    return result
end

local function LevelOptions(id, allowed, current)
    local result = {}
    for level = 1, Rules.topLevel do
        local set = Rules.skillPoints[EncodeSkill(level, id)]
        if set and Overlaps(set, allowed) then
            result[level] = string.format("Level %d", level)
        elseif not FitOnly then
            result[level] = string.format("Level %d (never rolls here)", level)
        end
    end
    if result[current] == nil then
        result[current] = string.format("Level %d (never rolls here)", current)
    end
    return result
end

local function PickLevel(id, level, allowed)
    if id == 0 then
        return 0
    end
    local fallback = nil
    for candidate = 1, Rules.topLevel do
        local set = Rules.skillPoints[EncodeSkill(candidate, id)]
        if set then
            if Overlaps(set, allowed) then
                if candidate == level then
                    return level
                end
                fallback = fallback or candidate
            end
        end
    end
    return fallback or math.max(level, 1)
end

local function SlotOptions(allowed, current)
    local result = {}
    for _, value in ipairs(Rules.slotValues) do
        if not FitOnly or Overlaps(Rules.slotPoints[value], allowed) then
            result[value] = SlotText(value)
        end
    end
    if result[current] == nil then
        result[current] = SlotText(current) .. " (never rolls here)"
    end
    return result
end

local function AmuletTypeOf(work)
    return work.FreeVal0
end

local function StoredValues(list)
    return { list:get_Item(0), list:get_Item(1), list:get_Item(2), list:get_Item(3) }
end

local function PendingFor(entry)
    local stored = StoredValues(entry.list)
    local key = table.concat(stored, ":")
    local pending = Pending[entry.idx]
    if not pending or pending.base ~= key then
        pending = { base = key, stored = stored, skills = { stored[1], stored[2], stored[3] }, slot = stored[4] }
        Pending[entry.idx] = pending
    end
    return pending
end

local function WriteValues(list, values)
    local ok = true
    for index = 0, 3 do
        ok = SetCustomValue(list, index, values[index + 1]) and ok
    end
    return ok
end

local function ApplyPending(entry, pending)
    local values = { pending.skills[1], pending.skills[2], pending.skills[3], pending.slot }
    if WriteValues(entry.list, values) and table.concat(StoredValues(entry.list), ":") == table.concat(values, ":") then
        MarkEdited(entry)
        Pending[entry.idx] = nil
        return true
    end
    WriteValues(entry.list, pending.stored)
    log.warn("[Talisman Editor] A write did not stick, so the talisman was put back as it was")
    return false
end

local function RandomTalismanEditor(entry, amuletType)
    local pending = PendingFor(entry)
    local skills = pending.skills

    for s = 1, SKILL_COUNT do
        local level, id = DecodeSkill(skills[s])
        local allowed = AllowedPoints(amuletType, skills, pending.slot, s)
        local changed, newId = imgui.combo(
            string.format("Skill %d##TalismanSkill%d", s, s), id, SkillOptions(allowed, id))
        if changed and newId ~= id then
            id = newId
            level = PickLevel(id, level, allowed)
            skills[s] = EncodeSkill(level, id)
        end
        if id ~= 0 then
            local lvChanged, newLevel = imgui.combo(
                string.format("Level##TalismanLevel%d", s), level, LevelOptions(id, allowed, level))
            if lvChanged and newLevel ~= level then
                skills[s] = EncodeSkill(newLevel, id)
            end
        end
    end

    local slotAllowed = AllowedPoints(amuletType, skills, pending.slot, 4)
    local slotChanged, newSlot = imgui.combo("Slots##TalismanSlots", pending.slot, SlotOptions(slotAllowed, pending.slot))
    if slotChanged then
        pending.slot = newSlot
    end

    local valid, reason = CheckTalisman(amuletType, skills, pending.slot)
    local key = table.concat({ skills[1], skills[2], skills[3], pending.slot }, ":")
    local dirty = key ~= pending.base
    if valid then
        imgui.text_colored(dirty and "The game accepts this talisman. Press Apply to save it." or "The game accepts this talisman.", GREEN)
    else
        imgui.text_colored("The game would delete this talisman: " .. reason, RED)
    end
    if dirty then
        if valid then
            if imgui.button("Apply##TalismanApply") then
                ApplyPending(entry, pending)
            end
            imgui.same_line()
        end
        if imgui.button("Undo changes##TalismanUndo") then
            Pending[entry.idx] = nil
        end
    end
end

local function TalismanEditor(entry)
    local list = entry.list
    local i = entry.idx

    imgui.push_id(string.format("TalismanIdx%d", i))
    local open = imgui.tree_node(string.format("%s##TalismanIdx%d", entry.name, i))
    if open then
        local amuletType = AmuletTypeOf(entry.work)
        if mod.Config.Debug then
            imgui.text(string.format("EquipBox index %d, type %s", i, tostring(amuletType)))
            imgui.text(string.format("raw: %d, %d, %d | slots %d",
                list:get_Item(0), list:get_Item(1), list:get_Item(2), list:get_Item(3)))
        end

        if not Rules then
            imgui.text_colored("Editing is off because the game's talisman tables could not be read.", RED)
        elseif not Rules.combos[amuletType] then
            imgui.text_colored("This is a fixed talisman. Its skills come from the game's own list, so editing it would make it invalid.", ORANGE)
        else
            RandomTalismanEditor(entry, amuletType)
        end

        imgui.tree_pop()
    end
    imgui.pop_id()
end

local function TalismanBoxEditor()
    SyncSaveData()
    if not EquipBox then
        imgui.text("Equipment box not loaded yet. Load into the game first.")
        return
    end

    InitSkillNames()
    EnsureRules()

    imgui.text_colored("Back up your save before editing. Apply writes straight into the loaded save data.", ORANGE)
    if Rules then
        imgui.text_colored("Talisman rules: read from the game. Only talismans the game accepts can be saved.", GREEN)
    else
        imgui.text_colored("Talisman rules: could not be read (" .. tostring(RulesError) .. "). Editing is off.", RED)
        if imgui.button("Try again") then
            RulesError = nil
        end
    end

    local changed
    changed, TextFilter = imgui.input_text("Search talismans", TextFilter)
    changed, SkillFilter = imgui.input_text("Skill list filter", SkillFilter)
    changed, IncludeIncomplete = imgui.checkbox("Include talismans with fewer than 2 skills", IncludeIncomplete)
    if changed then
        EntriesDirty = true
    end
    changed, FitOnly = imgui.checkbox("Only list choices that fit", FitOnly)
    if imgui.button("Refresh list") then
        EntriesDirty = true
    end

    local count = EquipBox:get_Count()
    RefreshEntries(count)

    local filtered = FilterEntries()

    SafeBrowser(Browser.EditedBar, BrowserState, filtered)

    if #filtered == 0 then
        imgui.text("No matching talismans")
        return
    end

    imgui.text(string.format("Showing %d / %d talismans", #filtered, #Entries))
    if #filtered > 500 then
        imgui.text_colored("Too many results. Use search to narrow down.", ORANGE)
    end

    local listOpen = imgui.tree_node(string.format("EquipBox (%d)", count))
    imgui.same_line()
    imgui.text(string.format("talismans: %d, shown: %d", #Entries, #filtered))
    if listOpen then
        for _, e in ipairs(filtered) do
            SafeBrowser(Browser.BeginScroll, BrowserState, e.idx)
            TalismanEditor(e)
        end
        imgui.tree_pop()
    end
end

mod.Menu(function()
    TalismanBoxEditor()
end)
