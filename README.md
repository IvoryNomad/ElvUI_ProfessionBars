# ElvUI Profession Bars (v0.4.2)

A movable ElvUI panel with one status bar per row. Each bar shows any ElvUI datatext
on top, with a profession's skill progress filling the bar behind it.
It's made to work with **ElvUI Profession Datatexts**, and works without it too.

## Install
Unzip to `World of Warcraft/_forever_/Interface/AddOns/ElvUI_ProfessionBars/`, then `/reload`.
Install ElvUI_ProfessionDatatexts as well to get the profession datatexts.

## Use
- `/pbars config` (or ElvUI config > Profession Bars) opens the options.
- `/moveui` and look for "Profession Bars" to move the panel.
- **Layout tab:** "Match DataBar Height" copies the height of one of ElvUI's DataBars (Experience, Reputation...) and follows it.
- **Bars & Text tab:** turn off "Show Text" for bars only; tooltips and clicks still work.
- **Rows tab:** pick a datatext for each row. "Bar Shows" set to Automatic fills the bar
  from the datatext's profession (e.g. `Professions: Cooking` fills it with Cooking).
  You can also choose a profession by hand, which lets you put any datatext (Gold, Time...) on a profession's bar.

## Troubleshooting (what to send when something looks wrong)
1. Turn on Lua error display once: `/console scriptErrors 1`.
   Better still, install the **BugSack** and **BugGrabber** addons, which collect every error so you can copy it.
2. `/pbars` prints a status report: version, client, where profession data comes from, and what each row shows.
3. `/pbars debug` toggles debug messages, which print what the plugin does as it does it.
   This setting is shared by all characters. `/pdt` and `/pdt debug` do the same for the datatexts plugin.

## How it works (for learning)
- `ElvUI_ProfessionBars.toc` tells WoW which files to load, in order. `OptionalDeps` makes the
  datatexts plugin load first when it's installed.
- `Core.lua`
  - `P.professionBars` holds the profile defaults. ElvUI copies them into `E.db.professionBars` (your saved settings).
  - Each row is a `StatusBar` that is also registered as an ElvUI datatext panel with one slot
    (`DT:RegisterPanel`). That's how any datatext can appear on a bar: ElvUI places the datatext's
    text button on top of our bar.
  - Profession data comes from the datatexts plugin's shared API (`_G.ElvUI_ProfessionDatatexts`).
    It calls us back after each update (`RegisterCallback`). If it isn't loaded, we scan professions ourselves.
  - `PB:UpdateLayout()` is the full rebuild (rows, sizes, datatexts). `PB:UpdateValues()` is the
    cheap refresh that runs when a skill goes up.
- `Options.lua` builds the options panel with ElvUI's option helpers (`E.Libs.ACH`).

## License
MIT. See [LICENSE](LICENSE). This plugin needs ElvUI, which is a separate project under its own license; no ElvUI code is included here.
