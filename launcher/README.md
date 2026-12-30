# FFXI Roguelite launcher

One small Windows program that installs and starts everything for offline play: the player's own FINAL FANTASY XI, Ashita,
xiloader, a private MariaDB and this repository's server. [INSTALL.md](INSTALL.md) is the guide for players.

It is a C# program for .NET Framework 4.8, which is part of Windows 10 and 11, so players install nothing to run it.

## Build

With the .NET 8 SDK or newer, on Windows or Linux:

```sh
dotnet build launcher -c Release -o launcher/dist/build
```

## Try it with a server you built yourself

Build the server first, with its submodules checked out. Then, on the SETUP page, choose
**A server I built myself** and pick the repository's folder. The launcher only adds `settings/zz_launcher.lua`
there, which git ignores.

Everything also works without the window, for example:

```sh
RogueliteLauncher.exe --cli status
```

Run it with only `--cli` to see every command. Set `ROGUELITE_ROOT` to use another installation folder.

## Release

Push to the `release` branch. Every build gets its own version: the first two numbers in `RogueliteLauncher.csproj` and the number of the run. The [Release workflow](../.github/workflows/release.yml) builds the server and the launcher,
packs them with [package_server.py](package_server.py), and puts them in a draft release that only people with write access
can see. Press **Publish release** on it to make it public. Launchers download the newest published release's
`roguelite-server-win64.zip` and check it against `roguelite-server-win64.zip.sha256`.

## Files

| File | What it holds |
| --- | --- |
| `data/components.json` | Pinned versions and addresses of what the launcher downloads |
| `data/catalog.json` | The add-ons on the ADD-ONS page |
| `addons/roguelite/` | The run window. It is in the server's package, and copied into Ashita at every start |
| `item_levels.txt` | Levels that `src/ItemText.cs` writes into the items of the game, so that its menu lets players equip them. Keep them the same as in `sql/item_equipment.sql` |
| `trait_ranks.txt` | The ranks that `src/TraitText.cs` names in the trait list of the game, such as Defense Bonus II |
| `item_text.txt` | The defense that `src/ItemText.cs` writes into the item descriptions of the game. A test makes it, see [the guide](../docs/roguelite_runs.md#armor) |
| `../data/roguelite/` | Prices and lists on the UPGRADES page, see [the guide](../docs/roguelite_upgrades.md) |
| `../tools/player_migrate.py` | Updates a player's database without git |

A player's own settings are in `launcher.json` next to the installed launcher. It has no EXP or drop rate settings on
purpose, because growing faster is part of the game's progression. Set the project's own rates in `settings/default`.

## What this repository must not contain

No Square Enix files: no game data, client patches made of game data, artwork, icons or music. Players bring their own
game from Square Enix, and only PlayOnline updates it. Square Enix's terms still apply to the player's game and account,
and they do not allow private servers.

## Credits and licenses

The launcher is under the GNU GPL v3, like the rest of this repository. It downloads these programs from their authors and
does not contain them:

- [LandSandBoat](https://github.com/LandSandBoat/server), the server this project is a fork of (GPL v3)
- [Ashita v4](https://github.com/AshitaXI/Ashita-v4beta) by atom0s and the Ashita team
- [xiloader](https://github.com/LandSandBoat/xiloader)
- [MariaDB](https://mariadb.org) (GPL v2)

Its font is made from [Outfit](https://github.com/Outfitio/Outfit-Fonts) by `fonts/make_font.py`, to look like the one of
the PlayOnline Viewer. It is under the SIL Open Font License, see `fonts/OFL.txt`.

[XI: Forever Offline](https://github.com/Hurami89/xi-forever-offline) (GPL v3) showed how an offline FFXI can be put
together. Each add-on in the catalog lists its own author and license.
