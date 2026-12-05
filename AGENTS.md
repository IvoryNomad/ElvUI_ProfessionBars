# AGENTS.md

Guidance for AI coding agents (and humans) working on **ElvUI_ProfessionBars**.
Read this before changing code. If something here conflicts with what the maintainer says in an issue or PR, follow the maintainer.

## What this is
An ElvUI plugin that adds a movable panel of status bars. Each row is a bar filled by a profession's skill progress, with any ElvUI datatext shown on top. It is built to **consume** the datatexts and API of [ElvUI_ProfessionDatatexts](https://github.com/IvoryNomad/ElvUI_ProfessionDatatexts), and still works without it.

## Target client
- **WoW Forever** (Blizzard's "World of Warcraft: Forever"): classic-era content on a modern client.
- Use the **retail-style API** (e.g. `GetProfessions`, `GetProfessionInfo`, `C_TradeSkillUI`, `C_SkillInfo`). ElvUI flags this client as `E.Forever`, and `E.Modern` is true on it.
- TOC `## Interface:` lists `16001` (Forever) first. `11509` and `120107` are listed too so the addon isn't marked out of date elsewhere, but Forever is the only tested client.
- Guard any API that may be missing (`local X = _G.X`, then check for nil) and fall back gracefully. Never assume a retail-only feature (specializations, crafting orders) exists.

## Licensing and ElvUI code
- This repo is MIT licensed (see `LICENSE`).
- ElvUI is a separate project with its own restrictive license, including limits on AI tools using its source. **Do not copy, paste or closely paraphrase ElvUI source code into this repo**, and don't feed ElvUI's repository content to AI tools. Use ElvUI only through its public plugin API at runtime (`E`, `L`, `V`, `P`, `G`, `E:NewModule`, `E.Libs.EP`, `E.Libs.ACH`, `E:GetModule('DataTexts')`, ...).

## Conventions
- Lua 5.1 (WoW). Tabs for indentation, single-quoted strings, upvalue locals for globals at the top of each file.
- Plugins must register with `E.Libs.EP:RegisterPlugin` or they won't show under ElvUI > Plugins.
- Profile settings live in `P.<key>` (copied to `E.db.<key>`); account-wide settings in `G.<key>` (`E.global.<key>`).
- **Debug mode is required and must stay toggleable.** Each plugin has `<Module>:IsDebug()` and `<Module>:Debug(fmt, ...)`, which only prints when `E.global.<key>.debug` is on. The slash command with no argument prints a status report (version, client, data source); `debug` toggles debug output. The same toggle is in the options panel. Add `Debug` calls when adding behaviour that could fail silently.
- The maintainer is learning addon development: keep code readable, comment *why* rather than *what*, and explain changes in plain language in PR descriptions.
- Keep `README.md` in sync with user-visible changes (commands, options, datatext names).

## Versioning and releases
- Semantic versioning. The version lives in the TOC (`## Version:`) and the README heading; bump both together.
- Tag releases `vX.Y.Z` on `main`.
- Release zips are named `<AddonName>_<semver>.zip` (e.g. `ElvUI_ProfessionBars_1.2.3.zip`). Inside the zip, the folder is **unversioned** (`ElvUI_ProfessionBars/`) so it unzips straight into `Interface/AddOns/`. The folder name must match the `.toc` file name.
- Build a zip with: `git archive --format=zip --prefix=ElvUI_ProfessionBars/ -o ElvUI_ProfessionBars_X.Y.Z.zip vX.Y.Z` (files marked `export-ignore` in `.gitattributes` are left out).
- Attach the zip to a GitHub Release for the tag. Zips are never committed.
- Step-by-step guide: [docs/RELEASING.md](docs/RELEASING.md).

## Workflow
- The repo root is the addon folder: it can be cloned directly into `Interface/AddOns/ElvUI_ProfessionBars`.
- Changes go through pull requests against `main`; don't push to `main` directly.
- There is no automated test suite. Verify in game: `/reload`, check for Lua errors (BugSack/BugGrabber or `/console scriptErrors 1`), and use the slash command's status report and debug output.

## Files
- `ElvUI_ProfessionBars.toc`: load order and metadata. `OptionalDeps: ElvUI_ProfessionDatatexts` makes the datatexts plugin load first.
- `Core.lua`: the panel, rows, layout, data hookup and the slash command `/pbars`.
- `Options.lua`: the ElvUI options page (Layout, Bars & Text, Rows tabs).

## How it uses ElvUI_ProfessionDatatexts
- Each row is a `StatusBar` registered as a one-slot ElvUI datatext panel (`DT:RegisterPanel`), so any datatext can sit on a bar. The default row datatexts are the datatexts plugin's `Professions` / `Profession_<key>`.
- Profession data comes from `_G.ElvUI_ProfessionDatatexts` (`GetProfession`, `RegisterCallback`). Check `API_VERSION` (or that the function exists) before relying on newer API.
- If the datatexts plugin is missing, the bars fall back to their own profession scan. Keep that fallback working.
- Prefer adding shared profession logic to the datatexts plugin's API over duplicating it here.

## Performance
- `PB:UpdateLayout()` is the full rebuild (rows, sizes, datatexts): call it only when settings change.
- `PB:UpdateValues()` is the cheap refresh used when skills change. Keep it cheap.

## Debug
- `/pbars` prints a status report (including where profession data comes from and what each row shows); `/pbars debug` toggles debug output (`E.global.professionBars.debug`); `/pbars config` opens the options.
