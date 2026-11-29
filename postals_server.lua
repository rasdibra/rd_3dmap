-- Load local postal data first; fetch the public dataset once if absent.
local data, fetching = nil, false
local waiting, lastRequest = {}, {}
local function valid(raw)
    if type(raw) ~= 'string' or #raw > 1000000 then return false end
    local ok, rows = pcall(json.decode, raw)
    if not ok or type(rows) ~= 'table' or #rows < 1 then return false end
    for _,v in ipairs(rows) do
        if type(v) ~= 'table' or not tonumber(v.x) or not tonumber(v.y) or not v.code then return false end
    end
    return true
end
local function send(src)
    if GetPlayerName(src) and data then TriggerLatentClientEvent('rd_3dmap:postals:data', src, 25000, data) end
end
local function load()
    if data or fetching or not Config.Postals.Enabled then return end
    local cfg=Config.Postals
    local raw=LoadResourceFile(GetCurrentResourceName(),'postals.json')
    if not valid(raw) then raw=LoadResourceFile(cfg.Resource,cfg.File) end
    if valid(raw) then data=raw; for src in pairs(waiting) do send(src) end; waiting={}; return end
    fetching=true
    PerformHttpRequest('https://raw.githubusercontent.com/DevBlocky/nearest-postal/master/new-postals.json', function(status,body)
        fetching=false
        if status ~= 200 or not valid(body) then print('[rd_3dmap] Postal download failed: '..tostring(status)); return end
        data=body
        print("[rd_3dmap] Postal dataset downloaded successfully")
        SaveResourceFile(GetCurrentResourceName(),'postals.json',body,#body)
        for src in pairs(waiting) do send(src) end
        waiting={}
    end,'GET','',{})
end
RegisterNetEvent('rd_3dmap:postals:request',function()
    local src=source
    if not Config.Postals.Enabled then return end
    local now=GetGameTimer()
    if lastRequest[src] and now-lastRequest[src]<10000 then return end
    lastRequest[src]=now
    if data then send(src) else waiting[src]=true; load() end
end)
AddEventHandler('playerDropped',function() waiting[source]=nil; lastRequest[source]=nil end)
CreateThread(load)
