-- AstChat: a chat box with tabs (All, Team, Staff, Private, RP, CMD), animated rank tags,
-- style presets, mentions, links, timestamps, word filter, anti-spam and a chat log.
-- Works with any admin mod that supports CAMI (Aster, ULX, others). Permissions:
--   "Aster Chat Settings"  change Aster Chat's settings          (default: superadmin and up)
--   "Aster Chat Staff"     see and use the Staff tab           (default: admin and up)
--   "Aster Chat CMD"       use the CMD tab for admin commands  (default: admin and up)
--   "Aster Chat: <preset>" one per style preset made in the settings (default: superadmin and up)
-- In Aster these show in the Groups tab, so each rank can be given them. ULX lists them too.
AstChat=AstChat or {}
AstChat.Version="1.0.0"
if SERVER then
    for _,f in ipairs({"cami","sh_style","cl_astchat","cl_settings"}) do AddCSLuaFile("astchat/"..f..".lua") end
end
include("astchat/cami.lua")
include("astchat/sh_style.lua")
for _,p in ipairs({
    {Name="Aster Chat Settings",MinAccess="superadmin",Description="Change Aster Chat settings: look, presets, tags, word filter, anti-spam."},
    {Name="Aster Chat Staff",MinAccess="admin",Description="See and write in Aster Chat's Staff tab (admin chat)."},
    {Name="Aster Chat CMD",MinAccess="admin",Description="Use Aster Chat's CMD tab to run admin commands privately."},
}) do CAMI.RegisterPrivilege(p) end
if SERVER then
    include("astchat/sv_astchat.lua")
else
    include("astchat/cl_astchat.lua")
    include("astchat/cl_settings.lua")
end
