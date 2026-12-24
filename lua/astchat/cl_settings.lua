-- AstChat settings tabs: Look, Presets, Tags (only without Aster) and Filter.
-- With Aster they are added to Aster's Settings (Aster.AddSettingsTab). Without Aster,
-- !astchat opens Aster Chat's own window with the same tabs.
local C=AstChat

-- A small UI kit with the same names as Aster's, for the window used without Aster.
local kit={ink=Color(17,21,30),panel=Color(26,32,44),tile=Color(43,53,70),accent=Color(111,220,207),
    muted=Color(165,180,201),white=Color(239,244,251),red=Color(255,154,149),selected=Color(31,67,73)}
for key,size in pairs({Title=22,Body=16,Small=14}) do
    surface.CreateFont("AstChatUI_"..key,{font="Roboto",size=size,weight=key=="Small" and 500 or 650,extended=true})
end
function kit.text(value,x,y,color,f,align)
    draw.SimpleText(tostring(value),"AstChatUI_"..(f or "Body"),x,y,color or kit.white,align or TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
end
function kit.fill(c,w,h) draw.RoundedBox(5,0,0,w,h,c) end
function kit.widget(kind,parent,x,y,w,h)
    local o=vgui.Create(kind,parent)
    o:SetPos(x,y) o:SetSize(w,h)
    return o
end
function kit.input(parent,x,y,w,hint)
    local o=kit.widget("DTextEntry",parent,x,y,w,34)
    o:SetFont("AstChatUI_Body")
    o.Paint=function(self,cw,ch)
        kit.fill(kit.ink,cw,ch)
        if self:GetValue()=="" and not self:HasFocus() then kit.text(hint,8,ch/2,kit.muted,"Small") end
        self:DrawTextEntryText(kit.white,kit.selected,kit.white)
    end
    return o
end
function kit.button(parent,x,y,w,h,caption,color,click)
    local b=kit.widget("DButton",parent,x,y,w,h)
    b:SetText("")
    b.Paint=function(self,cw,ch)
        kit.fill(self:IsHovered() and kit.selected or kit.tile,cw,ch)
        kit.text(caption,cw/2,ch/2,color,"Body",TEXT_ALIGN_CENTER)
    end
    b.DoClick=click
    return b
end
function kit.line(parent,height,paint,click)
    local row=vgui.Create(click and "DButton" or "DPanel",parent)
    row:Dock(TOP) row:SetTall(height) row:DockMargin(10,4,10,0)
    if click then row:SetText("") row.DoClick=click end
    row.Paint=paint
    return row
end
function kit.heading(view,title,subtitle)
    kit.line(view,52,function()
        kit.text(title,4,16,kit.white,"Title")
        kit.text(subtitle,4,40,kit.muted,"Small")
    end)
end

local function save(section,value)
    local data=util.Compress(util.TableToJSON(value))
    net.Start("astchat_settings")
    net.WriteString(section)
    net.WriteUInt(#data,16)
    net.WriteData(data,#data)
    net.SendToServer()
end
-- Draws a styled text (tag or name) at x,y, animated like in chat. Returns its width.
local function drawStyled(text,styleText,x,y,f)
    local style=C.ParseStyle(styleText) or C.ParseStyle("ffffff")
    local letters=C.Letters(text)
    surface.SetFont(f)
    for i,letter in ipairs(letters) do
        local c,lift=C.LetterColor(style,i,#letters,RealTime(),true)
        draw.SimpleText(letter,f,x,y-lift,c,TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER)
        x=x+surface.GetTextSize(letter)
    end
    return x
end
local STYLE_HELP="Colour e74c3c  /  gradient g:7a0000:ff5555  /  rainbow  /  per letter p:e74c3c,f1c40f  -  add |pulse |wave |shimmer |bounce"
local EXAMPLES={{"Gold","f1c40f"},{"Gold shimmer","f1c40f|shimmer"},{"Rainbow wave","rainbow|wave"},
    {"Fire","g:7a0000:ff9f43|wave"},{"Red pulse","e74c3c|pulse"},{"Ice bounce","g:5dade2:ffffff|bounce"}}

---------------------------------------------------------------- Look
local function lookTab(page,u)
    local function redraw()
        page:Clear()
        local t=table.Copy(C.Config.theme)
        u.heading(page,"Chat look","How the chat box looks for everyone. Players can still change their own font size.")
        local fields={{"background","Background colour (hex)"},{"accent","Accent colour (hex)"},{"text","Text colour (hex)"},
            {"opacity","Background opacity (0-255)"},{"fontSize","Font size (12-30)"},{"width","Width (360-1200)"},{"height","Height (160-800)"}}
        for _,f in ipairs(fields) do
            local row=u.line(page,54,function(_,cw,ch)
                u.fill(u.ink,cw,ch)
                u.text(f[2],14,27,u.white)
                if f[1]=="background" or f[1]=="accent" or f[1]=="text" then
                    draw.RoundedBox(4,cw-150,15,24,24,C.Hex(t[f[1]]))
                end
            end)
            local box=u.input(row,0,10,110,"")
            box:SetText(tostring(t[f[1]]))
            box.OnChange=function(self)
                local v=self:GetValue()
                t[f[1]]=(f[1]=="background" or f[1]=="accent" or f[1]=="text") and v:gsub("#","") or tonumber(v) or t[f[1]]
            end
            row.PerformLayout=function(_,cw) box:SetPos(cw-120,10) end
        end
        local bar=u.line(page,50,function() end)
        u.button(bar,4,8,130,34,"Save",u.accent,function() save("theme",t) end)
        u.button(bar,142,8,170,34,"Reset to default",u.white,function() save("theme",{}) end)
    end
    return redraw
end

---------------------------------------------------------------- Presets
local function presetsTab(page,u)
    local new={name="",kind="name",value="f1c40f|shimmer"}
    local function redraw()
        page:Clear()
        u.heading(page,"Style presets","Each preset is a permission (\"Aster Chat: name\"). Give it to ranks in your admin mod.")
        local presets=table.Copy(C.Config.presets or {})
        if #presets==0 then u.line(page,32,function() u.text("No presets yet. Make one below.",8,16,u.muted,"Small") end) end
        for i,p in ipairs(presets) do
            local row=u.line(page,46,function(_,cw,ch)
                u.fill(u.ink,cw,ch)
                local kindName=p.kind=="name" and "Name style" or p.kind=="message" and "Message colour" or "Chat icon"
                u.text(p.name,14,15,u.white)
                u.text(kindName.."   /   permission: Aster Chat: "..p.name,14,33,u.muted,"Small")
                if p.kind=="name" then drawStyled(LocalPlayer():Nick(),p.value,cw-330,23,"AstChatUI_Body")
                elseif p.kind=="message" then u.text("Hello there!",cw-330,23,C.Hex(p.value))
                else
                    surface.SetDrawColor(255,255,255)
                    surface.SetMaterial(Material(p.value))
                    surface.DrawTexturedRect(cw-330,15,16,16)
                end
            end)
            local remove=u.button(row,0,6,90,34,"Remove",u.red,function()
                table.remove(presets,i)
                save("presets",presets)
            end)
            row.PerformLayout=function(_,cw) remove:SetPos(cw-100,6) end
        end
        -- New preset.
        u.line(page,34,function() u.text("New preset",6,17,u.accent) end)
        local nameRow=u.line(page,54,function(_,cw,ch) u.fill(u.ink,cw,ch) u.text("Name",14,27) end)
        local name=u.input(nameRow,120,10,260,"e.g. Gold name")
        name:SetText(new.name)
        name.OnChange=function(self) new.name=self:GetValue() end
        local kindRow=u.line(page,54,function(_,cw,ch) u.fill(u.ink,cw,ch) u.text("Type",14,27) end)
        local kinds={{"name","Name style"},{"message","Message colour"},{"icon","Chat icon"}}
        for i,k in ipairs(kinds) do
            local b=u.button(kindRow,120+(i-1)*150,10,144,34,"",u.white,function()
                if new.kind==k[1] then return end
                new.kind=k[1]
                new.value=k[1]=="name" and "f1c40f|shimmer" or k[1]=="message" and "f1c40f" or "icon16/star.png"
                redraw()
            end)
            b.Paint=function(self,cw,ch)
                local on=new.kind==k[1]
                u.fill(on and u.selected or self:IsHovered() and u.tile or u.panel,cw,ch)
                u.text(k[2],cw/2,ch/2,on and u.accent or u.white,"Small",TEXT_ALIGN_CENTER)
            end
        end
        if new.kind=="icon" then
            local holder=u.line(page,230,function(_,cw,ch) u.fill(u.ink,cw,ch) end)
            local browser=vgui.Create("DIconBrowser",holder)
            browser:Dock(FILL)
            browser:DockMargin(6,6,6,6)
            browser:SelectIcon(new.value)
            browser.OnChange=function(self) new.value=self:GetSelectedIcon() end
        else
            local valueRow=u.line(page,54,function(_,cw,ch)
                u.fill(u.ink,cw,ch)
                u.text(new.kind=="name" and "Style" or "Colour",14,27)
                if new.kind=="name" then drawStyled(LocalPlayer():Nick(),new.value,cw-230,27,"AstChatUI_Body")
                else u.text("Hello there!",cw-230,27,C.Hex(new.value)) end
            end)
            local value=u.input(valueRow,120,10,300,new.kind=="name" and "f1c40f|shimmer" or "f1c40f")
            value:SetText(new.value)
            value.OnChange=function(self) new.value=self:GetValue():lower():gsub("#","") end
            if new.kind=="name" then
                u.line(page,24,function() u.text(STYLE_HELP,8,12,u.muted,"Small") end)
                local examples=u.line(page,42,function() end)
                for i,e in ipairs(EXAMPLES) do
                    u.button(examples,(i-1)*124,4,120,32,e[1],u.white,function() new.value=e[2] redraw() end)
                end
            end
        end
        local bar=u.line(page,50,function() end)
        u.button(bar,4,8,160,34,"Add preset",u.accent,function()
            if string.Trim(new.name)=="" then return end
            presets[#presets+1]={name=new.name,kind=new.kind,value=new.value}
            new.name=""
            save("presets",presets)
        end)
    end
    return redraw
end

---------------------------------------------------------------- Tags (without Aster)
local function tagsTab(page,u)
    local function redraw()
        page:Clear()
        u.heading(page,"Rank tags","The tag each group shows in chat. With Aster these are set in Groups instead.")
        local tags=table.Copy(C.Config.groupTags or {})
        local groups={}
        for name in pairs(CAMI.GetUsergroups()) do groups[#groups+1]=name end
        table.sort(groups)
        for _,group in ipairs(groups) do
            local t=tags[group] or {tag="",style="ffffff"}
            tags[group]=t
            local row=u.line(page,54,function(_,cw,ch)
                u.fill(u.ink,cw,ch)
                u.text(group,14,27,u.white)
                if t.tag~="" then drawStyled("["..t.tag.."]",t.style,cw-170,27,"AstChatUI_Body") end
            end)
            local tag=u.input(row,170,10,150,"Tag, e.g. VIP")
            tag:SetText(t.tag)
            tag.OnChange=function(self) t.tag=self:GetValue() end
            local style=u.input(row,330,10,220,"Style, e.g. rainbow|wave")
            style:SetText(t.style)
            style.OnChange=function(self) t.style=self:GetValue():lower() end
        end
        u.line(page,24,function() u.text(STYLE_HELP,8,12,u.muted,"Small") end)
        local bar=u.line(page,50,function() end)
        u.button(bar,4,8,130,34,"Save",u.accent,function()
            for group,t in pairs(tags) do if string.Trim(t.tag)=="" then tags[group]=nil end end
            save("groupTags",tags)
        end)
    end
    return redraw
end

---------------------------------------------------------------- Filter and anti-spam
local function filterTab(page,u)
    local function redraw()
        page:Clear()
        u.heading(page,"Word filter and anti-spam","Blocked words show as ***. Spam is stopped before anyone sees it.")
        local holder=u.line(page,200,function(_,cw,ch) u.fill(u.ink,cw,ch) end)
        local words=vgui.Create("DTextEntry",holder)
        words:Dock(FILL) words:DockMargin(6,6,6,6)
        words:SetMultiline(true)
        words:SetFont("AstChatUI_Body")
        words:SetText(table.concat(C.Config.filter or {},"\n"))
        u.line(page,24,function() u.text("One blocked word per line.",8,12,u.muted,"Small") end)
        local spam=table.Copy(C.Config.spam or {})
        for _,f in ipairs({{"repeatSeconds","Same message again within (seconds, 0 = allow)"},
            {"burst","Most messages in a row (0 = no limit)"},{"burstSeconds","...within this many seconds"}}) do
            local row=u.line(page,54,function(_,cw,ch) u.fill(u.ink,cw,ch) u.text(f[2],14,27) end)
            local box=u.input(row,0,10,90,"")
            box:SetText(tostring(spam[f[1]] or 0))
            box.OnChange=function(self) spam[f[1]]=tonumber(self:GetValue()) or spam[f[1]] end
            row.PerformLayout=function(_,cw) box:SetPos(cw-100,10) end
        end
        local bar=u.line(page,50,function() end)
        u.button(bar,4,8,130,34,"Save",u.accent,function()
            local list={}
            for word in (words:GetValue().."\n"):gmatch("([^\n]*)\n") do
                if string.Trim(word)~="" then list[#list+1]=string.Trim(word) end
            end
            save("filter",list)
            save("spam",spam)
        end)
    end
    return redraw
end

---------------------------------------------------------------- where the tabs go
local TABS={{"Chat look",lookTab},{"Chat presets",presetsTab},{"Chat tags",tagsTab,true},{"Chat filter",filterTab}}
-- Redraw open tabs when new settings arrive.
local redraws={}
local oldOnConfig=C.OnConfig
C.OnConfig=function()
    if oldOnConfig then oldOnConfig() end
    for page,fn in pairs(redraws) do if IsValid(page) and page:IsVisible() then fn() end end
end
local function addToAster()
    if not (Aster and Aster.AddSettingsTab) then return false end
    for _,tab in ipairs(TABS) do
        if not tab[3] then
            Aster.AddSettingsTab({id="astchat_"..tab[1],title=tab[1],permissions={"Aster Chat Settings"},scroll=true,
                build=function(page,u)
                    local redraw=tab[2](page,u)
                    redraws[page]=redraw
                    redraw()
                    return redraw
                end})
        end
    end
    return true
end
timer.Simple(0,addToAster)

-- !astchat: own window (used without Aster).
local frame
net.Receive("astchat_open",function()
    local canSettings=net.ReadBool()
    if Aster and Aster.AddSettingsTab then
        chat.AddText(kit.accent,"[Aster Chat] ",kit.white,"Aster Chat's settings are in the Aster menu: Settings.")
        return
    end
    if not canSettings then
        chat.AddText(kit.accent,"[Aster Chat] ",kit.white,"You cannot change Aster Chat's settings. Use the ⚙ in the chat box for your own options.")
        return
    end
    if IsValid(frame) then frame:Remove() end
    local w,h=math.min(900,ScrW()-40),math.min(640,ScrH()-40)
    frame=vgui.Create("EditablePanel")
    frame:SetSize(w,h) frame:Center() frame:MakePopup()
    frame.Paint=function(_,cw,ch) kit.fill(kit.ink,cw,ch) kit.text("ASTER CHAT",16,25,kit.accent,"Title") end
    kit.button(frame,w-46,9,34,30,"×",kit.white,function() frame:Remove() end)
    local pages,active={},nil
    for i,tab in ipairs(TABS) do
        local page=kit.widget("DScrollPanel",frame,0,52,w,h-52)
        page:SetVisible(false)
        local redraw=tab[2](page,kit)
        redraws[page]=redraw
        pages[i]=page
        local b=kit.button(frame,140+(i-1)*150,9,144,32,tab[1],kit.white,function()
            for _,p in ipairs(pages) do p:SetVisible(false) end
            page:SetVisible(true)
            active=i
            redraw()
        end)
        b.Paint=function(self,cw,ch)
            if active==i or self:IsHovered() then kit.fill(kit.tile,cw,ch) end
            if active==i then draw.RoundedBox(1,6,ch-3,cw-12,3,kit.accent) end
            kit.text(tab[1],cw/2,16,active==i and kit.accent or kit.white,"Body",TEXT_ALIGN_CENTER)
        end
        if i==1 then b:DoClick() end
    end
end)
hook.Add("OnPauseMenuShow","AstChat.Settings",function() if IsValid(frame) then frame:Remove() return false end end)
