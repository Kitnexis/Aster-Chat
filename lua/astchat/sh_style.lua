-- Styles for tags and names. The same short text format Aster uses for rank tags:
--   "e74c3c"               solid colour
--   "g:7a0000:ff5555"      gradient from the first colour to the second
--   "rainbow"              every letter a different colour
--   "p:e74c3c,f1c40f,..."  one colour per letter (the last one repeats)
-- and optionally an animation at the end: "|pulse", "|wave", "|shimmer" or "|bounce".
local ANIMATIONS={pulse=true,wave=true,shimmer=true,bounce=true}
AstChat.Animations={"pulse","wave","shimmer","bounce"}

function AstChat.Hex(value)
    local r,g,b=tostring(value or ""):match("^#?(%x%x)(%x%x)(%x%x)$")
    if not r then return Color(255,255,255) end
    return Color(tonumber(r,16),tonumber(g,16),tonumber(b,16))
end
function AstChat.ToHex(c) return string.format("%02x%02x%02x",c.r,c.g,c.b) end

-- Text -> {kind="solid"|"gradient"|"rainbow"|"letters", colors={hex...}, anim=nil|"pulse"...}, nil if invalid.
function AstChat.ParseStyle(text)
    text=tostring(text or ""):lower()
    local base,anim=text:match("^(.-)|(%a+)$")
    if base then
        if not ANIMATIONS[anim] then return nil end
        local style=AstChat.ParseStyle(base)
        if style then style.anim=anim end
        return style
    end
    if text=="" then return {kind="solid",colors={"ffffff"}} end
    if text:match("^%x%x%x%x%x%x$") then return {kind="solid",colors={text}} end
    if text=="rainbow" then return {kind="rainbow",colors={}} end
    local a,b=text:match("^g:(%x%x%x%x%x%x):(%x%x%x%x%x%x)$")
    if a then return {kind="gradient",colors={a,b}} end
    local list=text:match("^p:(.+)$")
    if list then
        local colors={}
        for part in (list..","):gmatch("([^,]*),") do
            if not part:match("^%x%x%x%x%x%x$") or #colors>=32 then return nil end
            colors[#colors+1]=part
        end
        return {kind="letters",colors=colors}
    end
end
function AstChat.StyleText(style)
    local text
    if style.kind=="rainbow" then text="rainbow"
    elseif style.kind=="gradient" then text="g:"..style.colors[1]..":"..style.colors[2]
    elseif style.kind=="letters" then text="p:"..table.concat(style.colors,",")
    else text=style.colors[1] or "ffffff" end
    if style.anim then text=text.."|"..style.anim end
    return text
end

-- The letters of a text (works with any language, not only a-z).
function AstChat.Letters(text)
    local letters={}
    local ok=pcall(function()
        for _,code in utf8.codes(text) do letters[#letters+1]=utf8.char(code) end
    end)
    if not ok then
        -- Not valid UTF-8 (odd names): fall back to single bytes.
        letters={}
        for i=1,#text do letters[i]=text:sub(i,i) end
    end
    return letters
end

-- Colour of letter i of n at time t (seconds), and how far it moves up (bounce).
-- animate=false draws it still (players can turn animations off).
function AstChat.LetterColor(style,i,n,t,animate)
    n=math.max(n,1)
    local anim=animate~=false and style.anim or nil
    local shift=anim=="wave" and t*0.6 or 0
    local c
    if style.kind=="rainbow" then
        c=HSVToColor(((i-1)/n*330+shift*360)%360,0.75,1)
    elseif style.kind=="gradient" then
        local from,to=AstChat.Hex(style.colors[1]),AstChat.Hex(style.colors[2])
        local p=n>1 and (i-1)/(n-1) or 0
        if anim=="wave" then p=(math.sin((p+shift)*math.pi*2)+1)/2 end
        c=Color(Lerp(p,from.r,to.r),Lerp(p,from.g,to.g),Lerp(p,from.b,to.b))
    elseif style.kind=="letters" then
        local count=#style.colors
        local index=anim=="wave" and ((i-1+math.floor(shift*count))%count)+1 or math.min(i,count)
        c=AstChat.Hex(style.colors[index])
    else
        c=AstChat.Hex(style.colors[1])
    end
    c=Color(c.r,c.g,c.b)
    if anim=="pulse" then
        local k=0.55+0.45*(math.sin(t*4)+1)/2
        c.r,c.g,c.b=c.r*k,c.g*k,c.b*k
    elseif anim=="shimmer" then
        -- A white shine sweeps across every 2.5 seconds.
        local pos=(t%2.5)/1.2*(n+4)-2
        local k=math.max(0,1-math.abs(i-pos)/2)
        c.r,c.g,c.b=Lerp(k,c.r,255),Lerp(k,c.g,255),Lerp(k,c.b,255)
    end
    local lift=anim=="bounce" and math.sin(t*6-i*0.6)*2.5 or 0
    return c,lift
end
