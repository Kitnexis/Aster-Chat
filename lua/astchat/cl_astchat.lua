-- AstChat client: the chat box. It replaces Garry's Mod's chat box, catches every chat line
-- (chat.AddText, player chat, join messages) and draws it itself, so tags can animate.
local C=AstChat
C.Config=C.Config or {theme={background="11151e",opacity=225,accent="6fdccf",text="eff4fb",fontSize=17,width=560,height=290},
    presets={},groupTags={},filter={},spam={}}

---------------------------------------------------------------- player options (saved on this PC)
local function option(key,default) return cookie.GetNumber("astchat_"..key,default) end
C.Options={
    {key="font",title="Font size",values={0,-2,2,4},names={"Normal","Smaller","Bigger","Biggest"}},
    {key="time",title="Timestamps",values={1,0},names={"On","Off"}},
    {key="sound",title="Mention sound",values={1,0},names={"On","Off"}},
    {key="anim",title="Animations",values={1,0},names={"On","Off"}},
}
local function fontSize() return math.Clamp(C.Config.theme.fontSize+option("font",0),10,34) end
local fonts={}
local function font()
    local size=fontSize()
    if not fonts[size] then
        surface.CreateFont("AstChat_"..size,{font="Roboto",size=size,weight=600,extended=true,shadow=true})
        fonts[size]=true
    end
    return "AstChat_"..size
end
local function theme(key) return C.Hex(C.Config.theme[key]) end

---------------------------------------------------------------- settings from the server
net.Receive("astchat_config",function()
    local data=net.ReadData(net.ReadUInt(16))
    local config=util.JSONToTable(util.Decompress(data) or "")
    if config then C.Config=config end
    if C.OnConfig then C.OnConfig() end
end)

---------------------------------------------------------------- messages
-- A message is a list of parts: {text=, color=} or {text=, style=} (letters coloured by a style),
-- {icon=Material}, {link=url}. channels says which tabs show it.
local CHANNELS={"all","team","staff","pm","rp","cmd"}
local TITLES={all="All",team="Team",staff="Staff",pm="Private",rp="RP",cmd="CMD"}
local messages={}
for _,ch in ipairs(CHANNELS) do messages[ch]={} end
local active="all"
local unread={}
local scroll=0

-- Splits URLs out of a text part so they can be clicked.
local function withLinks(text,color,out)
    local pos=1
    while true do
        local s,e=text:find("https?://[%w%-%._~:/%?#%[%]@!%$&'%(%)%*%+,;=%%]+",pos)
        if not s then s,e=text:find("www%.[%w%-%._~:/%?#%[%]@!%$&'%(%)%*%+,;=%%]+",pos) end
        if not s then break end
        if s>pos then out[#out+1]={text=text:sub(pos,s-1),color=color} end
        local url=text:sub(s,e)
        out[#out+1]={text=url,color=Color(110,180,255),link=url:find("^https?://") and url or "http://"..url}
        pos=e+1
    end
    if pos<=#text then out[#out+1]={text=text:sub(pos),color=color} end
end
-- Word filter: blocked words become ***.
local function filtered(text)
    for _,word in ipairs(C.Config.filter or {}) do
        text=text:gsub("[^%s]*"..word:gsub("%W","%%%0").."[^%s]*",function(found)
            if found:lower():find(word,1,true) then return string.rep("*",math.min(#found,8)) end
        end)
    end
    return text
end
-- Adds a message. channels: a channel name or a set {all=true, team=true}.
function C.AddParts(channels,parts,extra)
    if isstring(channels) then channels={[channels]=true} end
    local m={parts=parts,stamp=os.time(),born=RealTime(),mention=extra and extra.mention}
    for ch in pairs(channels) do
        local list=messages[ch]
        if list then
            list[#list+1]=m
            if #list>200 then table.remove(list,1) end
            if ch~=active then unread[ch]=true end
        end
    end
    -- Keep the console log like normal chat.
    local plain={}
    for _,p in ipairs(parts) do if p.text then plain[#plain+1]=p.text end end
    MsgC(Color(200,200,200),table.concat(plain).."\n")
end
-- chat.AddText-style arguments (colours, strings, players) -> parts.
local function partsFrom(args)
    local parts,color={},theme("text")
    for _,v in ipairs(args) do
        if IsColor(v) or (istable(v) and v.r and v.g and v.b) then color=Color(v.r,v.g,v.b)
        elseif isentity(v) and IsValid(v) and v:IsPlayer() then parts[#parts+1]={text=v:Nick(),color=team.GetColor(v:Team())}
        elseif v~=nil then withLinks(tostring(v),color,parts) end
    end
    return parts
end
-- For Aster and other addons: AstChat.Add("staff", {Color, "text", ...})
function C.Add(channel,args)
    local set={all=true}
    if channel and channel~="all" then set[channel]=true end
    C.AddParts(set,partsFrom(args))
end

-- Every chat.AddText (other addons, the gamemode) lands in All.
C.OriginalAddText=C.OriginalAddText or chat.AddText
function chat.AddText(...)
    C.AddParts("all",partsFrom({...}))
end
hook.Add("ChatText","AstChat",function(_,_,text,kind)
    if kind=="joinleave" or kind=="none" or kind=="servermsg" or kind=="namechange" or kind=="teamchange" then
        C.AddParts("all",partsFrom({Color(160,200,255),text}))
        return true
    end
end)

---------------------------------------------------------------- player chat
-- The player's rank tag: Aster's tags, or the ones set in AstChat when Aster is not installed.
local function rankTag(ply)
    local group=ply:GetUserGroup()
    if Aster and Aster.GetRanks then
        local r=Aster.GetRanks()[group]
        if r and r.tag and r.tag~="" then return r.tag,r.tagColor end
        return
    end
    local t=(C.Config.groupTags or {})[group]
    if t and t.tag~="" then return t.tag,t.style end
end
-- The presets a player has (the server decides by permission).
local function presetsOf(ply)
    local have={}
    for id in (ply:GetNWString("AstChat.Presets","")..","):gmatch("([^,]*),") do if id~="" then have[id]=true end end
    local result={}
    for _,p in ipairs(C.Config.presets or {}) do
        if have[p.id] and not result[p.kind] then result[p.kind]=p end
    end
    return result
end
local function isMention(text)
    local me=LocalPlayer():Nick():lower()
    for word in text:gmatch("@([^%s,.!?:;]+)") do
        word=word:lower()
        if #word>=3 and me:find(word,1,true)==1 then return true end
    end
    return false
end
-- DarkRP and similar gamemodes add a prefix like "(OOC)": those go to the RP tab too.
local function rpChannel(prefix)
    if not isstring(prefix) or prefix=="" then return false end
    local p=prefix:lower()
    return p:find("ooc",1,true) or p:find("advert",1,true) or p:find("radio",1,true) or p:find("yell",1,true)
        or p:find("whisper",1,true) or p:find("broadcast",1,true) or p:find("(",1,true)==1
end
hook.Add("OnPlayerChat","AstChat",function(ply,text,teamOnly,dead,prefix,prefixColor,textColor)
    local parts={}
    if dead then parts[#parts+1]={text="*DEAD* ",color=Color(255,60,60)} end
    if teamOnly then parts[#parts+1]={text="(TEAM) ",color=Color(60,190,80)} end
    if IsValid(ply) then
        local presets=presetsOf(ply)
        local tag,tagStyle=rankTag(ply)
        if tag then
            local style=C.ParseStyle(tagStyle) or C.ParseStyle("ffffff")
            parts[#parts+1]={text="["..tag.."]",style=style}
            parts[#parts+1]={text=" ",color=color_white}
        end
        if presets.icon then parts[#parts+1]={icon=Material(presets.icon.value)} end
        if isstring(prefix) and prefix~="" then
            parts[#parts+1]={text=prefix,color=IsColor(prefixColor) and prefixColor or team.GetColor(ply:Team())}
        elseif presets.name then
            parts[#parts+1]={text=ply:Nick(),style=C.ParseStyle(presets.name.value)}
        else
            parts[#parts+1]={text=ply:Nick(),color=team.GetColor(ply:Team())}
        end
        local body=presets.message and C.Hex(presets.message.value) or IsColor(textColor) and textColor or theme("text")
        withLinks(": "..filtered(text),body,parts)
    else
        parts[#parts+1]={text="Console",color=Color(160,160,160)}
        withLinks(": "..filtered(text),theme("text"),parts)
    end
    local channels={all=true}
    if teamOnly then channels.team=true end
    if rpChannel(prefix) then channels.rp=true end
    local mention=IsValid(ply) and ply~=LocalPlayer() and isMention(text)
    if mention and option("sound",1)==1 then surface.PlaySound("buttons/blip1.wav") end
    C.AddParts(channels,parts,{mention=mention})
    return true
end)
net.Receive("astchat_cmdout",function()
    C.AddParts("cmd",partsFrom({theme("accent"),"> ",theme("text"),net.ReadString()}))
end)

---------------------------------------------------------------- layout and drawing
-- Turns a message into lines of pieces that fit the width. Styled parts keep their letters
-- together so the style flows across them.
local function layout(m,width)
    local f=font()
    if m.cacheWidth==width and m.cacheFont==f and m.cacheTime==option("time",1) then return m.lines end
    surface.SetFont(f)
    local _,lineHeight=surface.GetTextSize("Ay")
    local lines,line,x={},{},0
    local function newLine() lines[#lines+1]=line line,x={},0 end
    local function place(piece,w)
        if x+w>width and x>0 then newLine() end
        piece.x=x
        line[#line+1]=piece
        x=x+w
    end
    local parts=m.parts
    if option("time",1)==1 then
        parts={{text=os.date("%H:%M ",m.stamp),color=Color(140,150,165)}}
        for _,p in ipairs(m.parts) do parts[#parts+1]=p end
    end
    for _,p in ipairs(parts) do
        if p.icon then
            place({icon=p.icon},lineHeight+2)
        elseif p.style then
            local letters=C.Letters(p.text)
            local w=surface.GetTextSize(p.text)
            place({text=p.text,style=p.style,letters=letters},w)
        else
            -- Normal text wraps word by word.
            for word in p.text:gmatch("%S*%s*") do
                if word~="" then
                    local w=surface.GetTextSize(word)
                    place({text=word,color=p.color,link=p.link},w)
                end
            end
        end
    end
    if #line>0 then newLine() end
    m.lines,m.cacheWidth,m.cacheFont,m.lineHeight=lines,width,f,lineHeight
    m.cacheTime=option("time",1)
    return lines
end
local links={}
local function drawPiece(piece,x,y,alpha,t)
    if piece.icon then
        surface.SetDrawColor(255,255,255,alpha)
        surface.SetMaterial(piece.icon)
        surface.DrawTexturedRect(x+piece.x,y+2,16,16)
    elseif piece.style then
        local cx=x+piece.x
        local n=#piece.letters
        for i,letter in ipairs(piece.letters) do
            local c,lift=C.LetterColor(piece.style,i,n,t,option("anim",1)==1)
            draw.SimpleText(letter,font(),cx,y-lift,Color(c.r,c.g,c.b,alpha))
            cx=cx+surface.GetTextSize(letter)
        end
    else
        local c=piece.color or color_white
        draw.SimpleText(piece.text,font(),x+piece.x,y,Color(c.r,c.g,c.b,alpha))
        if piece.link then
            local w,h=surface.GetTextSize(piece.text)
            surface.SetDrawColor(c.r,c.g,c.b,alpha)
            surface.DrawLine(x+piece.x,y+h-1,x+piece.x+w,y+h-1)
            links[#links+1]={x=x+piece.x,y=y,w=w,h=h,url=piece.link}
        end
    end
end
-- Draws the chat lines from the bottom up. open: the chat box is open (no fading).
local function drawMessages(w,h,open,top)
    links={}
    local list=messages[open and active or "all"]
    local t=RealTime()
    surface.SetFont(font())
    local y=top+h+(open and scroll or 0)
    for index=#list,1,-1 do
        local m=list[index]
        local age=t-m.born
        local alpha=open and 255 or math.Clamp((12-age)*255/2,0,255)
        if alpha<=0 and not open then break end
        local lines=layout(m,w-16)
        local height=#lines*m.lineHeight
        y=y-height-2
        if y+height<top then break end
        if y<top+h then
            if m.mention then
                surface.SetDrawColor(theme("accent").r,theme("accent").g,theme("accent").b,math.min(alpha,45))
                surface.DrawRect(2,y,w-4,height+2)
            end
            for li,line in ipairs(lines) do
                for _,piece in ipairs(line) do drawPiece(piece,8,y+(li-1)*m.lineHeight,alpha,t) end
            end
        end
    end
end

---------------------------------------------------------------- the chat box
local box,entry,isOpen
local history,historyIndex={},0
local function canSee(ch)
    if ch=="staff" then return LocalPlayer():GetNWBool("AstChat.Staff",false) end
    if ch=="cmd" then return LocalPlayer():GetNWBool("AstChat.CMD",false) end
    if ch=="rp" then return DarkRP~=nil end
    return true
end
-- What typing in each tab does.
local function submit(text)
    text=string.Trim(text)
    if text=="" then return end
    table.insert(history,1,text)
    if #history>50 then table.remove(history) end
    if active=="cmd" then
        C.AddParts("cmd",partsFrom({theme("accent"),"$ ",theme("text"),text}))
        net.Start("astchat_cmd")
        net.WriteString(text)
        net.SendToServer()
    elseif active=="team" then RunConsoleCommand("say_team",text)
    elseif active=="staff" then RunConsoleCommand("say","@"..text)
    elseif active=="pm" then RunConsoleCommand("say","!psay "..text)
    else RunConsoleCommand("say",text) end
end
local function close()
    if not IsValid(box) then return end
    isOpen=false
    box:SetMouseInputEnabled(false)
    box:SetKeyboardInputEnabled(false)
    entry:SetText("")
    entry:SetVisible(false)
    scroll=0
    hook.Run("FinishChat")
    hook.Run("ChatTextChanged","")
end
local function build()
    if IsValid(box) then box:Remove() end
    local th=C.Config.theme
    box=vgui.Create("EditablePanel")
    box:SetSize(th.width,th.height)
    box:SetPos(30,ScrH()-th.height-190)
    box:ParentToHUD()
    -- Tabs along the top (only when open).
    local tabs={}
    local options=vgui.Create("DButton",box)
    options:SetText("")
    options:SetSize(26,24)
    options.Paint=function(self,w,h)
        if not isOpen then return end
        draw.RoundedBox(5,0,0,w,h,self:IsHovered() and Color(60,70,90) or Color(40,48,62))
        draw.SimpleText("⚙",font(),w/2,h/2,color_white,TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER)
    end
    options.DoClick=function()
        local menu=DermaMenu()
        for _,o in ipairs(C.Options) do
            local sub=menu:AddSubMenu(o.title)
            for i,v in ipairs(o.values) do
                local opt=sub:AddOption(o.names[i],function()
                    cookie.Set("astchat_"..o.key,v)
                    for _,ch in ipairs(CHANNELS) do for _,m in ipairs(messages[ch]) do m.cacheWidth=nil end end
                end)
                if option(o.key,o.values[1])==v then opt:SetIcon("icon16/tick.png") end
            end
        end
        menu:Open()
    end
    for _,ch in ipairs(CHANNELS) do
        local b=vgui.Create("DButton",box)
        b:SetText("")
        b.channel=ch
        b.Paint=function(self,w,h)
            if not isOpen or not self:IsVisible() then return end
            local on=active==ch
            draw.RoundedBox(5,0,0,w,h,on and Color(43,53,70) or self:IsHovered() and Color(35,43,57) or Color(24,29,40))
            if on then draw.RoundedBox(1,5,h-3,w-10,3,theme("accent")) end
            draw.SimpleText(TITLES[ch]..(unread[ch] and " •" or ""),"DermaDefaultBold",w/2,h/2,on and theme("accent") or color_white,
                TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER)
        end
        b.DoClick=function()
            active=ch
            unread[ch]=nil
            scroll=0
            entry:RequestFocus()
        end
        tabs[#tabs+1]=b
    end
    entry=vgui.Create("DTextEntry",box)
    entry:SetFont(font())
    entry:SetVisible(false)
    entry:SetHistoryEnabled(false)
    entry.Paint=function(self,w,h)
        draw.RoundedBox(5,0,0,w,h,Color(10,13,19,230))
        if self:GetValue()=="" then
            local hint=({team="Team message",staff="Message the staff",pm="name message  (private)",
                rp="Say something (/ooc, /advert...)",cmd="Admin command, e.g. slay bob"})[active] or "Say something"
            draw.SimpleText(hint,font(),6,h/2,Color(140,150,165),TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
        end
        self:DrawTextEntryText(color_white,theme("accent"),color_white)
    end
    entry.OnKeyCodeTyped=function(self,code)
        if code==KEY_ESCAPE then close() return true
        elseif code==KEY_ENTER or code==KEY_PAD_ENTER then
            local wasCMD=active=="cmd"
            submit(self:GetValue())
            -- The CMD tab stays open so you see the reply; other tabs close like normal chat.
            if wasCMD and string.Trim(self:GetValue())~="" then
                self:SetText("")
                historyIndex=0
                scroll=0
            else
                close()
            end
            return true
        elseif code==KEY_UP or code==KEY_DOWN then
            historyIndex=math.Clamp(historyIndex+(code==KEY_UP and 1 or -1),0,#history)
            self:SetText(history[historyIndex] or "")
            self:SetCaretPos(#self:GetValue())
            return true
        elseif code==KEY_TAB then
            -- Tab switches to the next tab you can see.
            local visible={}
            for _,ch in ipairs(CHANNELS) do if canSee(ch) then visible[#visible+1]=ch end end
            for i,ch in ipairs(visible) do
                if ch==active then active=visible[i%#visible+1] break end
            end
            unread[active]=nil
            return true
        end
    end
    entry.OnTextChanged=function(self) hook.Run("ChatTextChanged",self:GetValue()) end
    box.PerformLayout=function(_,w,h)
        local x=4
        for _,b in ipairs(tabs) do
            local show=canSee(b.channel)
            b:SetVisible(show and isOpen)
            if show then b:SetPos(x,4) b:SetSize(64,24) x=x+66 end
        end
        options:SetPos(w-30,4)
        entry:SetPos(4,h-32)
        entry:SetSize(w-8,28)
    end
    box.Paint=function(self,w,h)
        local bg=theme("background")
        if isOpen then
            draw.RoundedBox(8,0,0,w,h,Color(bg.r,bg.g,bg.b,C.Config.theme.opacity))
            -- Keep tab visibility right while open (permissions can change).
            self:InvalidateLayout()
        end
        local top,bottom=isOpen and 32 or 0,isOpen and 36 or 0
        local x,y=self:LocalToScreen(0,top)
        render.SetScissorRect(x,y,x+w,y+h-top-bottom,true)
        local ok,err=pcall(drawMessages,w,h-top-bottom,isOpen,top)
        render.SetScissorRect(0,0,0,0,false)
        if not ok then ErrorNoHalt("[Aster Chat] "..tostring(err).."\n") end
        if isOpen and #(messages[active])==0 then
            draw.SimpleText(active=="cmd" and "Type an admin command below. Only you see this tab." or "No messages yet.",
                font(),w/2,h/2,Color(140,150,165),TEXT_ALIGN_CENTER,TEXT_ALIGN_CENTER)
        end
    end
    -- While open, typing always goes to the chat field, even after clicking a tab or outside the box.
    box.Think=function()
        if not isOpen or entry:HasFocus() or input.IsMouseDown(MOUSE_LEFT) or input.IsMouseDown(MOUSE_RIGHT) then return end
        local focus=vgui.GetKeyboardFocus()
        if IsValid(focus) and focus~=entry and focus:GetClassName()=="TextEntry" then return end
        entry:RequestFocus()
    end
    box.OnMouseWheeled=function(_,delta)
        if not isOpen then return end
        scroll=math.max(0,scroll+delta*40)
    end
    box.OnMousePressed=function(self,code)
        local mx,my=self:CursorPos()
        for _,l in ipairs(links) do
            if mx>=l.x and mx<=l.x+l.w and my>=l.y and my<=l.y+l.h then
                if code==MOUSE_LEFT then gui.OpenURL(l.url) else SetClipboardText(l.url) end
                return
            end
        end
    end
end
local function open(teamOnly)
    if not IsValid(box) then build() end
    isOpen=true
    historyIndex=0
    if teamOnly then active="team" elseif active=="team" then active="all" end
    if not canSee(active) then active="all" end
    unread[active]=nil
    box:MakePopup()
    box:SetKeyboardInputEnabled(true)
    entry:SetVisible(true)
    entry:RequestFocus()
    box:InvalidateLayout(true)
    hook.Run("StartChat",teamOnly)
end
C.Open,C.Close=open,close
C.OnConfig=function() if IsValid(box) and not isOpen then build() end end

hook.Add("PlayerBindPress","AstChat",function(_,bind,pressed)
    if not pressed then return end
    if bind:find("messagemode2",1,true) then open(true) return true end
    if bind:find("messagemode",1,true) then open(false) return true end
end)
hook.Add("HUDShouldDraw","AstChat",function(name) if name=="CHudChat" then return false end end)
hook.Add("InitPostEntity","AstChat",function() build() end)
if IsValid(LocalPlayer()) then timer.Simple(0,build) end
-- ESC (game menu) closes the chat first.
hook.Add("OnPauseMenuShow","AstChat",function() if isOpen then close() return false end end)
-- chat.GetChatBoxPos/Size for addons that place things next to the chat.
function chat.GetChatBoxPos() if IsValid(box) then return box:GetPos() end return 30,ScrH()-480 end
function chat.GetChatBoxSize() if IsValid(box) then return box:GetSize() end return 560,290 end
function chat.Open(mode) open(mode==0) end
function chat.Close() close() end
