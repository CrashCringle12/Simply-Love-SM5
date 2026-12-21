# Simply Love Modules
If one wants to write code that needs to run on specific screens, Simply Love defines this notion of "modules". This is useful if one wants to incorporate third-party code into the theme without needing to edit the Simply Love files directly.

## Inner Workings
When StepMania loads, we load the Lua files and supported folder entry points in the `/Modules` directory. These modules must define and return a table where each screen entry is a mapping from ScreenName to a single Actor/ActorFrame. These Actors will later get accumulated and added as child ActorFrames of ScreenSystemLayer. Every Actor must at least have a `ModuleCommand`. This is what gets executed whenever we load into a new screen.

When defining variables, remember to not have globals as they may pollute the global namespace.

For example, a module may look like the following:

```lua
local t = {}

t["ScreenSelectMusic"] = Def.ActorFrame {
    ModuleCommand=function(self)
        SCREENMAN:SystemMessage("hello from ScreenSelectMusic")
    end
}

t[Branch.GameplayScreen()] = Def.ActorFrame {
    ModuleCommand=function(self)
        SCREENMAN:SystemMessage("hello from ScreenGameplay")
    end
}

return t
```

## Evaluation panes

Listen for `EvaluationPanes` to change the ordered list before panes load:

```lua
t.ScreenEvaluationStage = Def.ActorFrame{
    ModuleCommand=function(self) end,
    EvaluationPanesMessageCommand=function(self, params)
        table.insert(params.Panes, {
            Name="MyModuleScores",
            Load=function(args) return LoadActor("/"..THEME:GetCurrentThemeDirectory().."Modules/MyModule/Scores.lua", args) end
        })
    end
}
```

Each definition needs a unique `Name` and a `Load` function. `args` contains
the player, controller side, and optional shared computed data. Return `nil`
to omit a pane. The theme handles horizontal placement and Left/Right navigation.

For a popup with its own input callback, call `DirectInputToModuleOverlay`
on evaluation's `ScreenEval Common` actor before opening it. Call
`DirectInputFromModuleOverlay` after closing it. These commands pause the
theme's pane/event input handlers and restore them afterward. Check that
the commands exist when supporting themes without these hooks.

## Module information

Modules can include a `ModuleInfo` table alongside their screen actors:

```lua
t.ModuleInfo = {
    Name = "My Module",
    Description = "Shows additional information during gameplay.",
    Author = "Your name",
    Version = "1.0",
    Updated = "2026-10-24",
    RequiredHosts = { "api.example.com", "chat.example.com" }
}
```

The module browser displays these fields. Use literal strings, including
Lua long strings for multiline descriptions, so the browser can read them
without executing the module. Missing fields display as Unknown; the list
uses the filename when Name is missing. The loader also exposes installed
metadata through `SL.ModuleInfo[filename]` (or the folder name for folder modules).

`Requirements` and `Incompatible` accept `Modules`, `Game`, `MinGameVersion`,
and `MaxGameVersion`. Requirements must be satisfied to install a module.
An installed module listed in `Incompatible.Modules` blocks installation.
The game and version fields together describe an incompatible version range;
both bounds are inclusive. Either type of conflict shows an X and its reason.

```lua
Incompatible = {
    Modules = { "OtherModule.lua" },
    Game = "ITGmania",
    MaxGameVersion = "1.2.0"
}
```

`RequiredHosts` lists the hosts the module may contact. These declarations
are shown with an exclamation mark. Installing or loading a module also adds
these hosts to Network Permissions.
Registration does not grant permission; approve hosts in the operator menu.
The browser also lists directly referenced engine managers, excluding comments
and strings. Local folder modules are scanned across all Lua files, including
subfolders. Online listings scan the entry point; installation scans the
remaining Lua files from the existing downloads.
The scan does not resolve aliases or generated hostnames. A reference to
`NETWORK` without declared hosts is marked as missing host information.

Modules may be a single Lua file or a folder containing `default.lua` or a
Lua file with the same name as the folder. Supporting files stay in that
folder. Newly installed modules load on the next theme reload or game restart.

## Catalog provider

The browser's `Provider.lua` lists installed modules through `Local.lua` first,
then reads the default online catalog through `GitHub.lua`. Replace the online provider when
moving the catalog to another host; the screen and installer are independent
of GitHub.

Modules can append providers through `ModuleProvidersMessageCommand`, using
`params.Providers`. `GitHub.lua` accepts `Name`, `Repository`, `Branch`, and `Directory`
options. The browser combines their catalogs and uses each module's provider
for downloads. Installed modules appear once, using their local metadata.
Module IDs match by filename or folder name, ignoring case.

The default catalog takes priority when providers list the same module.
Other providers' entries are tinted amber and show their source. If multiple
additional providers list the same ID without a default catalog entry, the
browser shows a conflict and blocks installation until one provider is disabled.
Matching a catalog entry does not verify the contents of an installed module.

Providers return a table with an optional display `Name` and two functions:

- `List(callback, force)`: calls `callback(modules, errorKey, detail, refreshAt)`. Each module
  contains `Id`, `EntryPoint` (relative to Modules), `Files` (tables with a
  relative `Path`), and `Info` (the metadata above). Optional `Usage` contains
  `Managers` (a list of names), `UsesNetwork` (a boolean), and `Complete`
  (whether all Lua files were scanned) from a source scan.
- `Download(module, onFile, callback)`: downloads the selected module, calls
  `onFile(path, temporaryFile, index, total)` for each file, then calls
  `callback(success, errorKey, detail)`. Stop if `onFile` returns false.

Both functions return an operation with `Cancel()`. Providers pass requests
through `NETWORK` so the engine handles host permission. Browsing must not
execute module code.

The GitHub provider reads the branch reference and file tree through the API,
then reads module metadata from `raw.githubusercontent.com`. Browsing does not
download module assets or archives. Installation downloads only the selected
module's files from the same commit through `raw.githubusercontent.com`.
Catalogs are cached for one hour during the game session, including when
reopening the browser. Ctrl+R forces a refresh; an open browser refreshes when
the cache expires. A failed refresh keeps the cached list and shows the error.
Files are staged under `Save/ModuleBrowser/`; supporting files are copied
before the entry point. Installed modules are not overwritten.
Newly installed modules load when you leave the module browser.

In the above example, we will simply SystemMessage a string once we load `ScreenSelectMusic` and `ScreenGameplay` respectively.
