local script = arg and arg[0] or "tests/smoke_ui.lua"
local dir = script:match("^(.*)[/\\][^/\\]+$") or "."

local function loadChunk(path)
    local chunk, err = loadfile(path)
    assert(chunk, path .. ": " .. tostring(err))
    return chunk
end

local harness = loadChunk(dir .. "/smoke/harness.lua")
local env = harness()

local chunks = {
    "01_core.lua",
    "02_auction.lua",
    "03_buyout.lua",
    "04_scan_market.lua",
    "05_plugins_deals.lua",
    "06_cancel_owned.lua",
    "07_auctionator_panels.lua",
    "08_gamepad_contracts.lua",
    "09_blizzard_shield.lua",
    "10_mouse_focus_keys.lua",
}

for _, name in ipairs(chunks) do
    local chunk = loadChunk(dir .. "/smoke/" .. name)
    setfenv(chunk, env)
    chunk()
end

io.write("smoke_ui: ", env.count, " checks passed\n")
