
local util = require 'util'
local math2d = require 'math2d'
local yasilib = require 'scripts.yasilib'

local manual_rotate = false

script.on_event({'yasi-rotate-inserter', 'yasi-reverse-rotate-inserter'},
---@param event EventData.CustomInputEvent
function(event)

    manual_rotate = false

    if not event.selected_prototype then return end

    ---@type LuaPlayer
    local player
    
    if event.selected_prototype.derived_type == 'inserter' then
        player = game.players[event.player_index]
        manual_rotate = player.is_cursor_empty()
    elseif event.selected_prototype.derived_type == 'entity-ghost' then
        player = game.players[event.player_index]

        ---@diagnostic disable-next-line: need-check-nil
        if player.selected.ghost_type == 'inserter' then
            manual_rotate =  player.is_cursor_empty()
        end
    end
end
)

script.on_event('yasi-reset-inserter-arm',
---@param event EventData.CustomInputEvent
function(event)
    local inserter = yasilib.locate_inserter(event)
    if not inserter then return end
    yasilib.set_pickup_dropoff(inserter, inserter.direction, util.oppositedirection(inserter.direction), 2)
end)

script.on_event('yasi-extend-inserter-arm',
---@param event EventData.CustomInputEvent
function(event)
    yasilib.adjust_inserter_extension(yasilib.locate_inserter(event), 1)
end)

script.on_event('yasi-retract-inserter-arm',
---@param event EventData.CustomInputEvent
function(event)
    local inserter = yasilib.locate_inserter(event)
    yasilib.adjust_inserter_extension(yasilib.locate_inserter(event), -1)
end)

script.on_event('yasi-rotate-inserter-pickup-sunwise',
---@param event EventData.CustomInputEvent
function(event)
local player = game.get_player(event.player_index) --[[@as LuaPlayer]]
    ---@diagnostic disable-next-line: undefined-field
    local turn = defines.direction.northeast --[[@as defines.direction]]
    ---@diagnostic disable-next-line: undefined-field
    if not player.mod_settings['yasi-8-way-rotation'].value then turn = defines.direction.east end
    yasilib.rotate_inserter_pickup(yasilib.locate_inserter(event), turn)
end)

script.on_event('yasi-rotate-inserter-pickup-widdershins',
---@param event EventData.CustomInputEvent
function(event)
    local player = game.get_player(event.player_index) --[[@as LuaPlayer]]
    ---@diagnostic disable-next-line: undefined-field
    local turn = defines.direction.northwest --[[@as defines.direction]]
    ---@diagnostic disable-next-line: undefined-field
    if not player.mod_settings['yasi-8-way-rotation'].value then turn = defines.direction.west end
    yasilib.rotate_inserter_pickup(yasilib.locate_inserter(event), turn)
end)

script.on_event('yasi-toggle-paste-inserter-directions', function(event)
    ---@cast event EventData.CustomInputEvent
    local player = game.get_player(event.player_index) --[[@as LuaPlayer]]

    player.mod_settings['yasi-paste-inserter-directions'] = { value = not player.mod_settings['yasi-paste-inserter-directions'].value }

    if player.mod_settings['yasi-paste-inserter-directions-notify'].value then
        if player.mod_settings['yasi-paste-inserter-directions'].value then
            player.print{'mod-setting-change.yasi-paster-inserter-directions-on'}
        else
            player.print{'mod-setting-change.yasi-paster-inserter-directions-off'}
        end
    end
end)

---@param player_index uint32
local function get_saved_directions_for_player(player_index)
    storage.saved = storage.saved or {}
    storage.saved[player_index] = storage.saved[player_index] or {}
    return storage.saved[player_index]
end

---@diagnostic disable-next-line: undefined-field
script.on_event(defines.events.on_pre_entity_settings_pasted,
---@param event EventData.on_pre_entity_settings_pasted
function(event)
    local player = game.get_player(event.player_index) --[[@as LuaPlayer]]
    if player.mod_settings['yasi-paste-inserter-directions'].value then return end

    if not yasilib.is_inserter(event.destination) then return end

    
    local saved = {
        yasilib.get_pickup_direction(event.destination),
        yasilib.get_dropoff_direction(event.destination),
        yasilib.get_extension_level(event.destination),
    }

    get_saved_directions_for_player(event.player_index)[event.destination.unit_number] = saved
end)

---@diagnostic disable-next-line: undefined-field
script.on_event(defines.events.on_entity_settings_pasted,
---@param event EventData.on_entity_settings_pasted
function(event)
    if not yasilib.is_inserter(event.destination) then return end

    local player = game.get_player(event.player_index) --[[@as LuaPlayer]]
    if not player then return end

    if player.mod_settings['yasi-paste-inserter-directions'].value then
        
        yasilib.adjust_inserter_extension(event.destination, 0)
        
        if yasilib.is_inserter(event.source) then
            event.destination.mirroring = event.source.mirroring
        end

        return
    end

    storage.saved = storage.saved or {}
    storage.saved[event.player_index] = storage.saved[event.player_index] or {}
    local saved = get_saved_directions_for_player(event.player_index)[event.destination.unit_number]
    get_saved_directions_for_player(event.player_index)[event.destination.unit_number] = nil

    if saved then
        yasilib.set_pickup_dropoff(event.destination, table.unpack(saved))
    end
end)

---@diagnostic disable-next-line: undefined-field
script.on_event(defines.events.on_player_rotated_entity,
---@param event EventData.on_player_rotated_entity
function(event)
    local is_manual = manual_rotate
    manual_rotate = false
    
    local inserter = event.entity

    local player = game.get_player(event.player_index) --[[@as LuaPlayer]]
    if not player.mod_settings['yasi-8-way-rotation'].value then return end
    
    if not yasilib.is_inserter(inserter) then return end

    if not is_manual then return end

    if event.previous_mirroring ~= inserter.mirroring then return end

    ---@diagnostic disable-next-line: undefined-field
    local turn = defines.direction.northwest --[[@as defines.direction]]
    ---@diagnostic disable-next-line: undefined-field
    if yasilib.add_direction(event.previous_direction, defines.direction.east) == inserter.direction then
    ---@diagnostic disable-next-line: undefined-field
        turn = defines.direction.northeast
    end
    inserter.direction = event.previous_direction
    yasilib.rotate_inserter(inserter, turn)
end)