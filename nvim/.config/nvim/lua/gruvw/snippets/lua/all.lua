-- ~/.config/nvim/lua/gruvw/snippets/lua/all.lua

local ls = require("luasnip")
local s = ls.snippet
local f = ls.function_node

return
{
    s("date", {
        f(function()
            return os.date("%Y_%m_%d-")
        end, {}),
    }),
},
-- Automatic
{

}
