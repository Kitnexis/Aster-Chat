# Aster Chat

A modern chat box for Garry's Mod with tabs, animated rank tags and style presets. Works on its own, with [Aster Admin](https://github.com/Kitnexis/Aster-Admin) or with ULX.

**Steam Workshop:** https://steamcommunity.com/sharedfiles/filedetails/?id=3862238008

## Install

**Workshop (easiest):** subscribe, or add it to your server's Workshop collection.

**Raw (from GitHub):**
1. Click **Code → Download ZIP** and unzip it.
2. Rename the folder to `astchat` (lowercase, no spaces).
3. Put it in `garrysmod/addons/` on your server.
4. Restart the server.

Use either the Workshop version or this one, not both.

## Usage

- It replaces the default chat box. Open it with your normal chat key.
- Press **Tab** while typing to switch tabs.
- Click the **⚙** in the chat box for your own options.
- Admins change the settings in the Aster menu, or with `!astchat` without Aster.

## Tabs

| Tab | What |
|---|---|
| All / Team | Like normal chat |
| Staff | Private admin chat, only for staff |
| Private | Your private messages in one place |
| RP | DarkRP OOC, adverts and radio (DarkRP only) |
| CMD | Staff type admin commands without `!` (e.g. `slay bob`). Only you see the command and the reply |

## Tags and styles

- **Rank tags** like [Owner] or [Admin]: taken from Aster's groups, or set per group in Aster Chat.
- **Colours**: solid, gradient, rainbow or a colour per letter.
- **Animations**: pulse, wave, shimmer and bounce.
- **Style presets**: a name style, message colour or chat icon (built-in Garry's Mod icons), given to ranks. Each preset is its own permission.

Style text format (used for tags and name presets):

| Style | Example |
|---|---|
| Solid | `e74c3c` |
| Gradient | `g:7a0000:ff5555` |
| Rainbow | `rainbow` |
| Per letter | `p:e74c3c,f1c40f,2ecc71` |
| With animation | `rainbow\|wave`, `f1c40f\|shimmer` |

## Features

- **@mentions**: type @name and that player gets a highlight and a sound.
- **Clickable links**: left-click opens, right-click copies.
- **Timestamps**, **message history** (up and down arrows) and a **word filter** (blocked words show as ***).
- **Anti-spam**: stops repeated messages and message floods.
- **Chat log**: saved per day in `data/astchat/logs`, and in Aster's Logs tab with Aster.
- **Look**: admins set colours, opacity, font size and chat box size. Players pick their own font size and turn timestamps, mention sound and animations on or off.

## Permissions

Uses CAMI, so you set these in your admin mod (Aster, ULX and others):

| Permission | Does | Default |
|---|---|---|
| Aster Chat Settings | Change Aster Chat's settings | superadmin |
| Aster Chat Staff | See and use the Staff tab | admin |
| Aster Chat CMD | Use the CMD tab | admin |
| Aster Chat: \<preset\> | One for each style preset | superadmin |

## For developers

Client: `AstChat.Add(channel, {Color, "text", ...})` adds a line to a tab (`"all"`, `"staff"`, `"pm"`, `"cmd"`...). `chat.AddText` keeps working as normal.

## Also by Kitnexis

- [Aster Admin](https://github.com/Kitnexis/Aster-Admin) – admin mod ([Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3862235406))
- [Aster Warning](https://github.com/Kitnexis/Aster-Warning) – warning system ([Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3862237027))

## License

You may use and change Aster Chat on your own servers, but not republish it. See [LICENSE](LICENSE). Official copies are only on this GitHub account and the Steam Workshop page above.

Bugs and ideas: open an issue. Please include any red console errors.
