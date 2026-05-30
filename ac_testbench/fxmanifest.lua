fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'ac_testbench'
author 'Pack-simulator (private test server)'
description 'Server-authoritative admin test bench for verifying anti-cheat / server-event hardening on a private FiveM test server. Every action is ACL-gated, validated server-side and logged. NOT a cheat: contains no injection, no anti-cheat evasion and nothing that works without server cooperation.'
version '1.0.0'

-- Shared
shared_script 'config.lua'

-- Server
server_scripts {
    'server/logger.lua',
    'server/main.lua',
}

-- Client
client_scripts {
    'client/main.lua',
}

-- NUI
ui_page 'html/index.html'
files {
    'html/index.html',
    'html/style.css',
    'html/app.js',
}
