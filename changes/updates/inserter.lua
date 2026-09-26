
local util = require 'util'

local valid_fast_replaceable_groups = {
    ['inserter'] = true,
    ['long-handed-inserter'] = true,
}

---@param bb BoundingBox?
---@return boolean
local function is_1x1(bb)

    if not bb then return false end

    -- cspell:ignore ltx lty rbx rby

    local rb = bb[2] or bb.right_bottom --[[@as data.MapPosition ]]
    local rbx = rb[1] or rb.x --[[@as number]]
    local rby = rb[2] or rb.y --[[@as number]]

    local lt = bb[1] or bb.left_top --[[@as data.MapPosition ]]
    local ltx = lt[1] or lt.x --[[@as number]]
    local lty = lt[2] or lt.y --[[@as number]]

    local width = math.abs(rbx - ltx)
    local height = math.abs(lty - rby)

    return (0 < width and width < 1) and (0 < height and height < 1)
end

for _, inserter in pairs(data.raw.inserter) do
    inserter.allow_custom_vectors = true
    inserter.allow_burner_leech = true

    inserter.filter_count = 4
    inserter.use_easter_egg = true

    if inserter.energy_source.type == 'electric' then

        local rotations = 5
        local frequency = inserter.rotation_speed * second -- Hz
        local time = rotations / frequency

        local upkeep = util.parse_energy(inserter.energy_source.drain or '0W') * second * time -- J

        local rotate = util.parse_energy(inserter.energy_per_rotation or '0J') * rotations -- J

        inserter.energy_source.buffer_capacity = 
            (upkeep + rotate) / 1000 .. 'kJ'
    end

    if not valid_fast_replaceable_groups[inserter.fast_replaceable_group] then
        goto continue
    end

    if not is_1x1(inserter.collision_box --[[@as BoundingBox?]]) then
        goto continue
    end
    
    inserter.pickup_position = { 0, -1 }
    inserter.insert_position = { 0, 1.2 }
    inserter.starting_distance = 0.85

    if inserter.extension_speed >= 0.05 then
        inserter.fast_replaceable_group = 'long-handed-inserter'
        inserter.hand_size = 1.3
    else
        inserter.fast_replaceable_group = 'inserter'
    end

    ::continue::
end

local energy_source_hierarchy = {
    burner = 1,
    fluid = 2,
    heat = 3,
    electric = 4,
    void = 5
}

---@param ins data.InserterPrototype
---@return data.ItemGroupID
local function item_group(ins)
    if not data.raw.item[ins.name] then return 'other' end
    if not data.raw.item[ins.name].subgroup then return 'other' end
    return data.raw['item-subgroup'][data.raw.item[ins.name].subgroup].group or 'other'
end

---@param ins1 data.InserterPrototype
---@param ins2 data.InserterPrototype
---@return boolean
local function inserter_same_hierarchy(ins1, ins2)
    return ins1.fast_replaceable_group == ins2.fast_replaceable_group
       and item_group(ins1) == item_group(ins2)
end

---@param ins1 data.InserterPrototype
---@param ins2 data.InserterPrototype
---@return boolean?
local function inserter_partial_ordering(ins1, ins2)
    -- If ins1 rotates faster, it does NOT come before ins2
    if ins1.rotation_speed > ins2.rotation_speed then return false end

    -- If ins1 extends faster, it does NOT come before ins2
    if ins1.extension_speed > ins2.extension_speed then return false end

    -- If ins1 is bulk but ins2 is not, it does NOT come before ins2
    if ins1.bulk and not ins2.bulk then return false end

    -- If ins1 can drop bigger stacks than ins2, it does NOT come before ins2
    if (ins1.max_belt_stack_size or 1) > (ins2.max_belt_stack_size or 1) then return false end

    -- If ins1 has a better energy source than ins2, it does NOT come before ins2
    if energy_source_hierarchy[ins1.energy_source.type] > energy_source_hierarchy[ins2.energy_source.type] then
        return false
    end

    if 
        ins1.rotation_speed == ins2.rotation_speed
        and ins1.extension_speed == ins2.extension_speed 
        and ins1.bulk == ins2.bulk
        and (ins1.max_belt_stack_size or 1) == (ins2.max_belt_stack_size or 1)
        and ins1.energy_source.type == ins2.energy_source.type
    then
        -- Not comparable
        return nil
    end 

    -- Less!
    return true
end

local function inserter_total_ordering(ins1, ins2)
    local ord = inserter_partial_ordering(ins1, ins2)
    -- Tie break on name
    if ord == nil then return ins1.name < ins2.name end
    return ord
end

---@param ins1 data.InserterPrototype
local function assign_upgrade(ins1)

    if not valid_fast_replaceable_groups[ins1.fast_replaceable_group] then return end

    ---@type data.InserterPrototype[]
    local betters = {}

    for _, ins2 in pairs(data.raw.inserter) do
        if inserter_same_hierarchy(ins1, ins2) and inserter_partial_ordering(ins1, ins2) == true then
            table.insert(betters, ins2)
        end
    end

    table.sort(betters, inserter_total_ordering)

    if betters[1] then
        ins1.next_upgrade = betters[1].name
    else
        ins1.next_upgrade = nil
    end
end

for _, ins1 in pairs(data.raw.inserter) do
    assign_upgrade(ins1)
end

for _, loader in pairs(data.raw.loader or {}) do loader.filter_count = 4 end
for _, loader in pairs(data.raw['1x1-loader'] or {}) do loader.filter_count = 4 end