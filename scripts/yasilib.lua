
local yasilib = {}

local util = require 'util'
local math2d = require 'math2d'

---@diagnostic disable-next-line: undefined-field
yasilib.number_of_directions = table_size(defines.direction)

---@param direction defines.direction
---@param turn defines.direction
---@return defines.direction
function yasilib.add_direction(direction, turn)
    return ((direction + turn) % yasilib.number_of_directions) --[[@as defines.direction]]
end

---@param direction defines.direction
---@return boolean
function yasilib.is_orthogonal(direction)
    ---@diagnostic disable-next-line: undefined-field
    return direction % defines.direction.east == 0
end

---@param v1 Vector.struct
---@param v2 Vector.struct
---@return number
function yasilib.dot_product(v1, v2)
    return v1.x * v2.x + v1.y * v2.y
end

---@alias ExtensionLevel (1|2|3|4)

---@class InserterDistances
---@field orthogonal {[ExtensionLevel]:number}
---@field diagonal {[ExtensionLevel]:number}

---@type InserterDistances
yasilib.pickup_distances = {
    ---@type {[ExtensionLevel]:number}
    orthogonal = { 1, 1, 2, 2 },
    ---@type {[ExtensionLevel]:number}
    diagonal = { 1.1, 1.1, 2.2, 2.2 },
}

---@type InserterDistances
yasilib.dropoff_distances = {
    ---@type {[ExtensionLevel]:number}
    orthogonal = { 0.7, 1.2, 1.7, 2.2 },
    ---@type {[ExtensionLevel]:number}
    diagonal = { 0.8, 1.3, 1.9, 2.4 },
}

---@type table<defines.direction, Vector.struct>
yasilib.normalised_direction_vectors = {}

for _, dir in pairs{ 'north', 'northeast', 'east', 'southeast', 'south', 'southwest', 'west', 'northwest' } do
    ---@diagnostic disable-next-line: undefined-field
    dir = defines.direction[dir] --[[@as any]]
    yasilib.normalised_direction_vectors[dir] = math2d.position.get_normalised(util.direction_vectors[dir]) --[[@as Vector.struct]]
end

---@param inserter LuaEntity
---@return Vector.struct
function yasilib.get_drop_offset(inserter)
    return math2d.position.subtract(inserter.drop_position, inserter.position) --[[@as Vector.struct]]
end

---@param inserter LuaEntity
---@return Vector.struct
function yasilib.get_pickup_offset(inserter)
    return math2d.position.subtract(inserter.pickup_position, inserter.position) --[[@as Vector.struct]]
end

--- cSpell:ignore exsin
local exsin_22_5 = 1 - math.sin(3 * math.pi / 8)

---@param vector Vector.struct
---@return defines.direction
function yasilib.vector_to_direction(vector)
    local length = math.sqrt(yasilib.dot_product(vector, vector))
    local min = length - exsin_22_5
    local max = length + 0.01
    for dir, normal in pairs(yasilib.normalised_direction_vectors) do
        local proj = yasilib.dot_product(vector, normal)
        if min < proj and proj < max then return dir end
    end
    return nil --[[@as defines.direction]]
end

---@param inserter LuaEntity
---@return defines.direction
function yasilib.get_pickup_direction(inserter)
    return yasilib.vector_to_direction(yasilib.get_pickup_offset(inserter))
        or inserter.direction
end

---@param inserter LuaEntity
---@return defines.direction
function yasilib.get_dropoff_direction(inserter)
    return yasilib.vector_to_direction(yasilib.get_drop_offset(inserter))
        or util.oppositedirection(inserter.direction)
end

---@generic N: number
---@param number number
---@param points {[N]:number}
---@return N
function yasilib.arg_min_diff(number, points)
    for i=1, #points-1 do
        ---@diagnostic disable-next-line: need-check-nil
        local mid = (points[i+1] - points[i]) / 2 + points[i]
        if number < mid then return i end
    end
    return #points
end


---@param inserter LuaEntity
---@return ExtensionLevel
function yasilib.get_extension_level(inserter)
    local offset = yasilib.get_drop_offset(inserter)
    local direction = yasilib.vector_to_direction(offset)
    local distance = math.sqrt(yasilib.dot_product(offset, offset))
    
    if yasilib.is_orthogonal(direction) then
        return yasilib.arg_min_diff(distance, yasilib.dropoff_distances.orthogonal)
    else
        return yasilib.arg_min_diff(distance, yasilib.dropoff_distances.orthogonal)
    end
end

---@type table<string, ExtensionLevel>
local memo = {}

---@param inserter LuaEntity
---@return ExtensionLevel
function yasilib.get_max_extension_level(inserter)
    if inserter.type == 'entity-ghost' then
        if memo[inserter.ghost_name] then return memo[inserter.ghost_name] end
        ---@cast inserter.ghost_prototype LuaEntityPrototype
        local speed = inserter.ghost_prototype.get_inserter_extension_speed('normal')
        memo[inserter.ghost_name] = speed >= 0.05 and 4 or 2
        return memo[inserter.ghost_name]
    else
        if memo[inserter.name] then return memo[inserter.name] end
        local speed = inserter.prototype.get_inserter_extension_speed('normal')
        memo[inserter.name] = speed >= 0.05 and 4 or 2
        return memo[inserter.name]
    end
end

---@param direction defines.direction
---@param level ExtensionLevel
---@param distances InserterDistances
---@return MapPosition
function yasilib.offset_from_direction_level(direction, level, distances)
    return
    math2d.position.add(
        { x = 1/128, y = 1/128 },
        math2d.position.multiply_scalar(
            yasilib.normalised_direction_vectors[direction],
            yasilib.is_orthogonal(direction) and distances.orthogonal[level] or distances.diagonal[level]
        )
    ) --[[@as MapPosition]]
end

---@param inserter LuaEntity
---@param pickup_direction defines.direction?
---@param dropoff_direction defines.direction?
---@param level ExtensionLevel?
function yasilib.set_pickup_dropoff(inserter, pickup_direction, dropoff_direction, level)

    if not inserter or not inserter.rotatable then return end

    if level == nil then
        level = yasilib.get_extension_level(inserter)
    end

    pickup_direction = pickup_direction or yasilib.get_pickup_direction(inserter)
    dropoff_direction = dropoff_direction or yasilib.get_dropoff_direction(inserter)

    local max_level = yasilib.get_max_extension_level(inserter)
    if max_level == nil then error(serpent.line{name=inserter.name,type=inserter.type,ghost_name=inserter.ghost_name,ghost_type=inserter.ghost_type}) end
    
    level = util.clamp(level, 1, max_level)

    pickup_direction = (pickup_direction - pickup_direction % 2) --[[@as defines.direction]]
    local pickup = yasilib.offset_from_direction_level(pickup_direction, level, yasilib.pickup_distances)
    inserter.pickup_position = math2d.position.add(inserter.position, pickup) --[[@as MapPosition]]

    dropoff_direction = (dropoff_direction - dropoff_direction % 2) --[[@as defines.direction]]
    local dropoff = yasilib.offset_from_direction_level(dropoff_direction, level, yasilib.dropoff_distances)
    inserter.drop_position = math2d.position.add(inserter.position, dropoff) --[[@as MapPosition]]
end

---@param inserter LuaEntity?
---@param adjustment number
function yasilib.adjust_inserter_extension(inserter, adjustment)
    if not inserter or not inserter.rotatable then return end
    local level = yasilib.get_extension_level(inserter)
    level = (level + adjustment) --[[@as ExtensionLevel]]
    yasilib.set_pickup_dropoff(inserter, nil, nil, level)
end

---@param inserter LuaEntity?
---@param turn defines.direction
function yasilib.rotate_inserter_pickup(inserter, turn)
    if not inserter or not inserter.rotatable then return end
    local pickup = yasilib.add_direction(yasilib.get_pickup_direction(inserter), turn)
    yasilib.set_pickup_dropoff(inserter, pickup, nil, nil)
end

---@type table<defines.direction, boolean>
yasilib.cardinals = {
    ---@diagnostic disable-next-line: undefined-field
    [defines.direction.north] = true,
    ---@diagnostic disable-next-line: undefined-field
    [defines.direction.east] = true,
    ---@diagnostic disable-next-line: undefined-field
    [defines.direction.south] = true,
    ---@diagnostic disable-next-line: undefined-field
    [defines.direction.west] = true,
}

---@param inserter LuaEntity
---@param turn defines.direction
function yasilib.rotate_inserter(inserter, turn)
    if not inserter or not inserter.rotatable then return end
    local pickup = yasilib.add_direction(yasilib.get_pickup_direction(inserter), turn)
    local dropoff = yasilib.add_direction(yasilib.get_dropoff_direction(inserter), turn)
    if yasilib.cardinals[dropoff] then inserter.direction = util.oppositedirection(dropoff) end
    yasilib.set_pickup_dropoff(inserter, pickup, dropoff, nil)
end

---@param inserter LuaEntity
function yasilib.reset_inserter(inserter)
    if not inserter or not inserter.rotatable then return end
    yasilib.set_pickup_dropoff(inserter, inserter.direction, util.oppositedirection(inserter.direction), 2)
end

---@class LuaBoundingBox
---@field left_top data.MapPosition.struct
---@field right_bottom data.MapPosition.struct
---@field real_orientation number?


---@param inserter LuaEntity?
---@return boolean
function yasilib.is_1x1(inserter)
    if not inserter then return false end
    local bb = inserter.bounding_box --[[@as LuaBoundingBox]]
    local width = math.abs(bb.right_bottom.x - bb.left_top.x)
    local height = math.abs(bb.right_bottom.y - bb.left_top.y)
    return width < 1 and height < 1
end

function yasilib.is_inserter(inserter)
    return inserter and (inserter.type == 'inserter' or inserter.type == 'entity-ghost' and inserter.ghost_type == 'inserter') and yasilib.is_1x1(inserter)
end

---@param event EventData.CustomInputEvent
---@return LuaEntity?
function yasilib.locate_inserter(event)
    local player = game.get_player(event.player_index) --[[@as LuaPlayer]]
    if yasilib.is_inserter(player.selected) then return player.selected end
end

setmetatable(yasilib, {
    __tostring = function() return 'yasilib' end,
    __index = function(_, k) error('no such key yasilib.' .. k) end,
    __newindex = function(_, k) error('no such key yasilib.' .. k) end,
})

return yasilib