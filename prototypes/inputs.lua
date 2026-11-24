data:extend{{
    type = 'custom-input',
    name = 'yasi-extend-inserter-arm',
    consuming = 'game-only',
    order = 'az',
    key_sequence = 'ALT + mouse-wheel-up',
},{
    type = 'custom-input',
    name = 'yasi-retract-inserter-arm',
    consuming = 'game-only',
    order = 'b',
    key_sequence = 'ALT + mouse-wheel-down',
},{
    type = 'custom-input',
    name = 'yasi-rotate-inserter-pickup-widdershins',
    consuming = 'game-only',
    order = 'd',
    key_sequence = 'CONTROL + SHIFT + R',
},{
    type = 'custom-input',
    name = 'yasi-rotate-inserter-pickup-sunwise',
    consuming = 'game-only',
    order = 'c',
    key_sequence = 'CONTROL + R',
},{
    type = 'custom-input',
    name = 'yasi-reset-inserter-arm',
    consuming = 'game-only',
    order = 'aa',
    key_sequence = 'ALT + mouse-button-3',
},{
    type = 'custom-input',
    name = 'yasi-toggle-paste-inserter-directions',
    consuming = 'game-only',
    order = 'e',
    key_sequence = 'ALT + SHIFT + P'
},{
    type = 'custom-input',
    name = 'yasi-rotate-inserter',
    linked_game_control = 'rotate',
    include_selected_prototype = true,
    key_sequence = "",
},{
    type = 'custom-input',
    name = 'yasi-reverse-rotate-inserter',
    linked_game_control = 'reverse-rotate',
    include_selected_prototype = true,
    key_sequence = "",
}}