# Installing FFXI Roguelite

You install FINAL FANTASY XI from Square Enix and update it once through PlayOnline (part 1). After that, the launcher
sets up everything else (part 2) and you play offline.

**You need**

- Windows 10 or 11, 64-bit
- About 20 GB for the game, 3 GB for this project, and another 20 GB if you want a separate copy of the game
- An internet connection for the installation. Playing does not need one.
- A Square Enix account with FINAL FANTASY XI on it. The free trial is enough (step 2).

Do you already have FINAL FANTASY XI installed and updated since December 2026? Go to part 2.

## Part 1: Install and update the game, once

### 1. Install the game

1. Open [Square Enix's download page](https://www.playonline.com/ff11us/download/media/install_win.html), scroll to the
   end of the license agreement and press **Agree**. This downloads `FFXIDownloaderUS.exe`.
2. Run `FFXIDownloaderUS.exe`. It downloads the installation files into a folder named `FFXIFullSetup_US`.
3. Open that folder and run `FFXISetup.exe`. Tick **every** application, press **Install**, and follow each installer:
   DirectX, PlayOnline Viewer, then FINAL FANTASY XI. If it seems stuck on "Calculating required disk space", wait a few
   minutes.

### 2. Get an account that may update the game

Square Enix only updates the game for accounts that can log in to it.

- **You played before:** use that account. If its subscription has ended, use the free trial below or subscribe for a month.
- **You are new:** get the [free trial](https://na.store.square-enix-games.com/final-fantasy_-xi_-free-trial---digital). It
  costs nothing and has had no time limit since September 30, 2026.
  1. Order it in the store and copy the registration code from the email.
  2. Log in to the [account management page](https://secure.square-enix.com/account/app/svc/Login?cont=account), open the
     service accounts for PlayOnline / FINAL FANTASY XI, and add a new one with that code.
  3. Write down the **PlayOnline ID** it gives you: four letters and four numbers.

### 3. Turn on DirectPlay

1. Press the Windows key, type `Turn Windows features on or off` and open it.
2. Open **Legacy Components**, tick **DirectPlay**, and press **OK**.

### 4. Update PlayOnline and the game

1. Start **PlayOnline Viewer** from the Start menu. If it offers an update, press **Next**, then **Update**. It restarts by
   itself.
2. Choose the option for existing members, then enter any member name, your PlayOnline ID and your Square Enix ID. Press
   **Register**.
3. Pick that member, press **Log In**, and enter your Square Enix password. The first time, choose a handle name and
   accept the agreement.
4. Choose **FINAL FANTASY XI**, then **Play**. When it asks to update the game, press **Update**. This can take
   several hours, because it fetches files one at a time. You can continue later if it stops.
5. When the update is finished and the game shows its title screen, close it. You never have to log in to PlayOnline
   again to play FFXI Roguelite.

## Part 2: Install FFXI Roguelite

1. Download `RogueliteLauncher.exe` from the [newest release](https://github.com/Spainmail/XIRogueliteLocal/releases/latest)
   and run it. If Windows blocks it, see [below](#windows-blocks-a-program).
2. Choose a folder and press **NEXT**. Do not use `Program Files`. The folder's path may only have plain English letters.
3. On the **SETUP** page, check that your FINAL FANTASY XI folder was found. If not, press **Browse** and pick it. It is
   usually `C:\Program Files (x86)\PlayOnline\SquareEnix\FINAL FANTASY XI`.
4. Choose how to use the game:
   - **Separate copy** (recommended): your own installation is only read, never changed.
   - **Installed game as it is**: needs no extra disk space.
5. Press **INSTALL**. It downloads and sets up Ashita, xiloader, MariaDB and the server, and makes your account. Windows
   may ask permission for Microsoft's C++ runtime: choose **Yes**.
6. Press **PLAY**. Windows asks permission for Ashita every time: choose **Yes**. If the Windows firewall asks about a
   program named `xi_...`, you can press **Cancel**, because nothing outside your PC needs to reach it.
7. The game opens and goes through its title screen by itself. Don't press anything until you stand in the world. The
   first run starts a few seconds later.

The server stops by itself when you close the game. The first start takes about half a minute.

## Playing a run

On the **PLAY** page, choose your party. Your own character is the first row. Click a name, race, job or support job to
change it. Support jobs and more places are on the **UPGRADES** page, under Merits. Then press **PLAY**: a run starts a
few seconds after you enter the world. After it, a menu asks whether to run again or quit.

Your own character is made anew every time you press PLAY, so nothing you leave on it stays. Merits, job points and
upgrades do. Other characters you made before are not touched. A run has five zones for now. After each zone, touch the chest to pick a boon for your party, then the crystal to go on or
to end the run.

A window on the left shows the zone, its objectives, chests and your boons, which only last for this run. You can
choose boons and go on there too. Drag it where you like. The **-** button or `/roguelite` makes it small, and it can't be closed. You can
also type these in the game's chat:

| Command | What it does |
| --- | --- |
| `!run start` | Opens the menu to run again or quit, if you closed it |
| `!run` | Tells you what to do in this zone, and lists the boons your party has |
| `!run next` | Goes on after a completed zone. The crystal that appears does the same |
| `!run end` | Ends the run and keeps what you earned |

## Using the launcher

- **PLAY:** your party. It can only change while the game is closed. To leave a place empty, choose *(nobody)* as its job.
- **MACROS:** shows the macros of each job. Make them in the game as usual. Each job has its own: they are saved when you
  close the game, and are back when you play that job again.
- **UPGRADES:** spend merits on new jobs and general upgrades, and job points on each job's bonuses,
  skills and abilities. Pick one or more rows, then press **Purchase**. Runs pay for them.
  Most upgrades for merits already work in a run, and those for job points do not yet. To try the page, press
  **Add test points** on the OPTIONS page.
- **ADD-ONS:** click the box to turn an add-on on or off, or **INSTALL** to download one from the list. You can also
  install any Ashita v4 add-on from its GitHub page or a zip. Add-ons run as programs, so only install ones you trust.
- **OPTIONS:** screen size, window mode, the volume of music and sound effects, the name and looks of your character,
  backups, and restoring them. If you would rather stop at the title screen and start runs from the menu, turn off **PLAY goes straight into a run**.
  **Reset progress** removes all merits, job points, unlocked jobs and upgrades, after making a backup.
  With a separate copy of the game, the launcher also writes the growing defense of a run's armor into the item
  descriptions there. The last box under Screen turns that off, and the next PLAY puts the old texts back.
- **SETUP:** **Update server** and **Update Ashita**. Nothing updates by itself. The launcher backs up your characters
  before every server update.

## Later game updates

You only need this when the launcher says that your game is too old for a new server version.

1. In your normal `FINAL FANTASY XI` folder, delete the file `ROM\0\0.dat`.
2. Start PlayOnline Viewer and choose **Check Files** on the left. No login is needed.
3. Pick **FINAL FANTASY XI** in the list, not PlayOnline Viewer, and press **Check Files**.
4. It finds an error. Press **File Repair**, then **Yes**. This updates the whole game.
5. In the launcher, open **SETUP** and press **INSTALL** again. It only copies files that changed.

Keep your normal installation, even if you play on a separate copy. PlayOnline can only update that one.

## If something goes wrong

### Windows blocks a program

- **"Windows protected your PC"**: press **More info**, then **Run anyway**. It appears because this launcher is not
  signed with a paid certificate.
- **Smart App Control** in Windows 11 blocks unsigned programs without that choice. Ashita and the server are unsigned too,
  so they cannot run while it is on. It is under Windows Security, App and browser control. On some versions of Windows it
  cannot be turned on again without resetting the PC, so decide before you turn it off.
- **Your antivirus removes a file from Ashita or xiloader**: they change how the game runs, which looks suspicious to
  antivirus programs. If you trust them, allow the file in your antivirus program and press **INSTALL** again.

### Other problems

| Message or problem | What to do |
| --- | --- |
| "No complete FINAL FANTASY XI in this folder" | Pick the folder that has `FFXiMain.dll` in it. |
| "Too old for the server" | First check that SETUP shows the folder that PlayOnline updates, not one from another private server. Then follow [Later game updates](#later-game-updates). |
| "Network port ... is used by ..." | Close the program it names, often another FFXI server. |
| The game closes after a few seconds | Check that DirectPlay is on (part 1, step 3). Then try **Installed game as it is** on the SETUP page. |
| Anything else | Open the **LOG** page and press **Copy**. More logs are in the `logs` folder. |

## Removing it

Make a backup on the OPTIONS page if you want to keep your characters, then delete the launcher's folder and its desktop
shortcut. Your own FINAL FANTASY XI installation stays as it is.
