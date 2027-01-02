fx_version 'cerulean'
game 'gta5'
name 'rsg-arcade'
author 'RexShack'
version '1.4.0'
repository 'https://github.com/Rexshack-FiveM/rsg-arcade'
description 'RSG arcades for FiveM for GTA V Enhanced: six player owned arcades with cabinets, visitors, staff and a safe, and four machines that players use: claw crane with plushies, strength test, love meter and fortune teller'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua', 'shared/places.lua' }
client_scripts { 'client/main.lua', 'client/page.lua', 'client/inside.lua', 'client/claw.lua', 'client/axe.lua', 'client/machines.lua', 'client/doors.lua', 'client/plush.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@rsg-core/shared/economy.lua', 'server/main.lua', 'server/room.lua', 'server/company.lua', 'server/machines.lua', 'server/plush.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json' }
dependencies { 'rsg-core', 'rsg-inventory', 'oxmysql' }
