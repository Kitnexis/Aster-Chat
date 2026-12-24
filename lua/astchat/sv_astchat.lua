-- AstChat server: settings (data/astchat/config.json), style presets as permissions,
-- anti-spam, the chat log and the CMD tab.
util.AddNetworkString("astchat_config")
util.AddNetworkString("astchat_settings")
util.AddNetworkString("astchat_cmd")
util.AddNetworkString("astchat_cmdout")
util.AddNetworkString("astchat_open")
file.CreateDir("astchat")
file.CreateDir("astchat/logs")
local PATH="astchat/config.json"
local C=AstChat

-- Everything admins can set. Missing parts fall back to these defaults.
local DEFAULTS={
    theme={background="11151e",opacity=225,accent="6fdccf",text="eff4fb",fontSize=17,width=560,height=290},
    presets={},      -- {id, name, kind="name"|"message"|"icon", value=style text, colour or icon path}
    groupTags={},    -- group -> {tag=, style=}; only used without Aster (Aster has its own tags)
    filter={},       -- blocked words, shown as ***
    spam={repeatSeconds=3,burst=5,burstSeconds=5},
}
local function load()
    local saved=util.JSONToTable(file.Read(PATH,"DATA") or "") or {}
    local config=table.Copy(DEFAULTS)
    for key,value in pairs(saved) do
        if istable(value) and istable(config[key]) and key~="presets" and key~="filter" and key~="groupTags" then
            table.Merge(config[key],value)
        elseif config[key]~=nil then config[key]=value end
    end
    return config
end
C.Config=load()

function C.Can(p,privilege)
    if not IsValid(p) then return true end
    local answer=false
    CAMI.PlayerHasAccess(p,privilege,function(ok) answer=ok==true end)
    return answer
end

---------------------------------------------------------------- presets
-- Every preset is a permission ("Aster Chat: Gold name"). Ranks get it in Aster or ULX.
local function privilegeOf(preset) return "Aster Chat: "..preset.name end
local function registerPresets()
    for _,preset in ipairs(C.Config.presets) do
        if not CAMI.GetPrivilege(privilegeOf(preset)) then
            CAMI.RegisterPrivilege({Name=privilegeOf(preset),MinAccess="superadmin",
                Description="Aster Chat style preset ("..preset.kind.."): "..preset.name})
        end
    end
end
-- Which presets a player has, stored on the player for every client to read.
local function refreshPlayer(p)
    if not IsValid(p) then return end
    local ids={}
    for _,preset in ipairs(C.Config.presets) do
        if C.Can(p,privilegeOf(preset)) then ids[#ids+1]=preset.id end
    end
    p:SetNWString("AstChat.Presets",table.concat(ids,","))
    p:SetNWBool("AstChat.Staff",C.Can(p,"Aster Chat Staff"))
    p:SetNWBool("AstChat.CMD",C.Can(p,"Aster Chat CMD"))
end
local function refreshAll() for _,p in ipairs(player.GetAll()) do refreshPlayer(p) end end
hook.Add("PlayerInitialSpawn","AstChat",function(p) timer.Simple(3,function() refreshPlayer(p) end) end)
hook.Add("CAMI.PlayerUsergroupChanged","AstChat",function(p) timer.Simple(0.5,function() refreshPlayer(p) end) end)
timer.Create("AstChat.Presets",30,0,refreshAll)

---------------------------------------------------------------- sending settings to players
local function send(target)
    local data=util.Compress(util.TableToJSON(C.Config))
    net.Start("astchat_config")
    net.WriteUInt(#data,16)
    net.WriteData(data,#data)
    if target then net.Send(target) else net.Broadcast() end
end
hook.Add("PlayerInitialSpawn","AstChat.Config",function(p) timer.Simple(1,function() if IsValid(p) then send(p) end end) end)
registerPresets()

---------------------------------------------------------------- changing settings
local function clean(section,value)
    if section=="theme" and istable(value) then
        local t=table.Copy(DEFAULTS.theme)
        for _,key in ipairs({"background","accent","text"}) do
            if isstring(value[key]) and value[key]:match("^%x%x%x%x%x%x$") then t[key]=value[key]:lower() end
        end
        t.opacity=math.Clamp(math.floor(tonumber(value.opacity) or t.opacity),0,255)
        t.fontSize=math.Clamp(math.floor(tonumber(value.fontSize) or t.fontSize),12,30)
        t.width=math.Clamp(math.floor(tonumber(value.width) or t.width),360,1200)
        t.height=math.Clamp(math.floor(tonumber(value.height) or t.height),160,800)
        return t
    elseif section=="presets" and istable(value) then
        local out,seen={},{}
        for _,p in ipairs(value) do
            local name=isstring(p.name) and string.Trim(p.name):sub(1,32) or ""
            local kind=p.kind
            local ok=name~="" and not seen[name:lower()] and (kind=="name" or kind=="message" or kind=="icon")
            if ok and kind=="name" and not C.ParseStyle(p.value) then ok=false end
            if ok and kind=="message" and not tostring(p.value):match("^%x%x%x%x%x%x$") then ok=false end
            if ok and kind=="icon" and not tostring(p.value):match("^icon16/[%w_]+%.png$") then ok=false end
            if ok then
                seen[name:lower()]=true
                out[#out+1]={id=isstring(p.id) and p.id:match("^%w+$") and p.id or util.CRC(name..os.time()),name=name,kind=kind,value=p.value}
            end
            if #out>=64 then break end
        end
        return out
    elseif section=="groupTags" and istable(value) then
        local out={}
        for group,t in pairs(value) do
            if isstring(group) and istable(t) and isstring(t.tag) and C.ParseStyle(t.style) then
                out[group:sub(1,32)]={tag=string.Trim(t.tag):sub(1,32),style=t.style:sub(1,240)}
                if table.Count(out)>=64 then break end
            end
        end
        return out
    elseif section=="filter" and istable(value) then
        local out={}
        for _,word in ipairs(value) do
            if isstring(word) and string.Trim(word)~="" then out[#out+1]=string.Trim(word):lower():sub(1,40) end
            if #out>=300 then break end
        end
        return out
    elseif section=="spam" and istable(value) then
        return {repeatSeconds=math.Clamp(tonumber(value.repeatSeconds) or 3,0,60),
            burst=math.Clamp(math.floor(tonumber(value.burst) or 5),0,50),
            burstSeconds=math.Clamp(tonumber(value.burstSeconds) or 5,1,60)}
    end
end
local wait=setmetatable({},{__mode="k"})
net.Receive("astchat_settings",function(len,p)
    if len>60000*8 or not IsValid(p) or (wait[p] or 0)>CurTime() then return end
    wait[p]=CurTime()+0.3
    if not C.Can(p,"Aster Chat Settings") then return end
    local section=net.ReadString()
    local value=util.JSONToTable(util.Decompress(net.ReadData(net.ReadUInt(16))) or "")
    local cleaned=clean(section,value)
    if cleaned==nil then return end
    C.Config[section]=cleaned
    file.Write(PATH,util.TableToJSON(C.Config,true))
    if section=="presets" then registerPresets() timer.Simple(0.5,refreshAll) end
    send()
    if Aster and Aster.Log then Aster.Log("server","settings",p:Nick(),p:SteamID64(),"Aster Chat","","Changed Aster Chat "..section) end
end)

---------------------------------------------------------------- anti-spam and chat log
local recent=setmetatable({},{__mode="k"})
hook.Add("PlayerSay","AstChat.Spam",function(p,text)
    local s=C.Config.spam
    local now=CurTime()
    local r=recent[p] or {times={}}
    recent[p]=r
    if s.repeatSeconds>0 and r.last==text and now-(r.lastTime or 0)<s.repeatSeconds then
        p:ChatPrint("[Aster Chat] Please do not repeat the same message.")
        return ""
    end
    if s.burst>0 then
        local kept={}
        for _,t in ipairs(r.times) do if now-t<s.burstSeconds then kept[#kept+1]=t end end
        r.times=kept
        if #kept>=s.burst then
            p:ChatPrint("[Aster Chat] You are sending messages too fast.")
            return ""
        end
        kept[#kept+1]=now
    end
    r.last,r.lastTime=text,now
end)
-- Every message goes to data/astchat/logs/<date>.txt, and with Aster also to its Logs tab (Chat).
hook.Add("PlayerSay","AstChat.Log",function(p,text,teamOnly)
    -- Never keep passwords or tokens typed in chat commands (e.g. !ast rcon rcon_password ...).
    text=text:gsub("([Rr][Cc][Oo][Nn]_[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]%s+)%S+","%1***"):gsub("([Ss][Vv]_[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]%s+)%S+","%1***")
        :gsub("([Ss][Vv]_[Ss][Ee][Tt][Ss][Tt][Ee][Aa][Mm][Aa][Cc][Cc][Oo][Uu][Nn][Tt]%s+)%S+","%1***")
    local line=os.date("%H:%M:%S").."  "..p:Nick().." ("..p:SteamID()..")"..(teamOnly and " [team]" or "")..": "..text
    file.Append("astchat/logs/"..os.date("%Y-%m-%d")..".txt",line.."\n")
    if Aster and Aster.Log then Aster.Log("chat",teamOnly and "team chat" or "chat",p:Nick(),p:SteamID64(),"","",text) end
end)

---------------------------------------------------------------- CMD tab
-- Runs an admin command privately. With Aster its replies come back to the CMD tab only.
local function out(p,text)
    net.Start("astchat_cmdout")
    net.WriteString(text)
    net.Send(p)
end
hook.Add("Aster.Redirect","AstChat",function(p,text)
    if IsValid(p) and p.AstChatCMD then out(p,text) return true end
end)
net.Receive("astchat_cmd",function(_,p)
    if not IsValid(p) or (wait[p] or 0)>CurTime() then return end
    wait[p]=CurTime()+0.3
    local line=string.Trim(net.ReadString()):gsub("^[!/]",""):sub(1,240)
    if line=="" then return end
    if not C.Can(p,"Aster Chat CMD") then return out(p,"You cannot use the CMD tab.") end
    if Aster and Aster.RunCommand then
        p.AstChatCMD=true
        local ok,err=pcall(Aster.RunCommand,p,line)
        p.AstChatCMD=nil
        if not ok then out(p,"Error: "..tostring(err)) end
    elseif ULib and ulx then
        -- No ; or line breaks: they would chain extra console commands.
        p:ConCommand("ulx "..line:gsub("[;%c\"]"," "))
        out(p,"Sent to ULX. Its reply shows in the chat.")
    else
        out(p,"No admin mod found (Aster or ULX).")
    end
end)

---------------------------------------------------------------- settings window
-- !astchat opens the settings window (only used without Aster; with Aster it is in Aster's Settings).
hook.Add("PlayerSay","AstChat.Open",function(p,text)
    local t=string.Trim(text):lower()
    if t=="!astchat" or t=="/astchat" then
        net.Start("astchat_open")
        net.WriteBool(C.Can(p,"Aster Chat Settings"))
        net.Send(p)
        return ""
    end
end)
