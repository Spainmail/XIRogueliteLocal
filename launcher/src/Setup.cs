using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;

namespace Roguelite
{
    /// <summary>The whole of an installation, and playing on it.</summary>
    public class World
    {
        public readonly Install Install;
        public readonly Database Database;
        public readonly Server Server;
        public readonly Ashita Ashita;
        public readonly Macros Macros;
        public Progress Progress { get; private set; }        // null until a page or PLAY needs it
        public Party Party { get; private set; }

        public World(Install install)
        {
            Install = install;
            Database = new Database(install);
            Server = new Server(install);
            Ashita = new Ashita(install);
            Macros = new Macros(install);
        }

        Config Config => Install.Config;

        // ---- setup ----
        public class Step { public string Name, State; public bool Done; }

        /// <summary>What the SETUP page shows.</summary>
        public List<Step> Status()
        {
            Step Make(string name, bool done, string state = null) => new Step { Name = name, Done = done, State = state ?? (done ? "ready" : "missing") };
            var game = Game.IsGame(Config.FfxiDir);
            var old = game ? Game.TooOld(Config.FfxiDir, Server.ClientVersion) : null;
            var built = game ? Game.Build(Config.FfxiDir) : null;
            return new List<Step>
            {
                Make("FINAL FANTASY XI", game && old == null, !game ? null : (Config.UseCopy ? "separate copy" : "your installed game") + (built == null ? "" : built.Value.ToString(", MMM yyyy", System.Globalization.CultureInfo.InvariantCulture)) + (old == null ? "" : " - too old")),
                Make("Ashita and xiloader", Ashita.Installed),
                Make("Microsoft runtimes", Runtimes().Count == 0),
                Make("MariaDB database", Database.Installed && Directory.Exists(Install.DbData)),
                Make("Game server", Server.Installed, Server.Installed ? Server.Version + (Server.Differs == null ? "" : " - not the same version as the launcher") : null),
                Make("World and account", Config.DbReady && !Config.DbUpdatePending, Config.DbReady && Config.DbUpdatePending ? "update waiting" : null)
            };
        }

        public bool Ready => Game.IsGame(Config.FfxiDir) && Ashita.Installed && Database.Installed && Server.Installed && Config.DbReady;

        /// <summary>Does every step that is still missing. Safe to press again after a failure.</summary>
        public void Setup(string gameFolder, bool copy, string serverZip, Reporter to)
        {
            if (Install.Root.Any(c => c > 126)) throw new PlayerException("Please install into a folder with only plain English letters in its path. The game's tools cannot read others.\n" + Install.Root);
            var source = Game.Pick(gameFolder);
            to.Say("Game folder: " + source.Ffxi);
            if (Ashita.GameRunning) throw new PlayerException("Close FINAL FANTASY XI first.");

            to.Say("[1/6] FINAL FANTASY XI");
            var isCopy = string.Equals(source.Ffxi, Path.Combine(Install.GameCopy, "FINAL FANTASY XI"), StringComparison.OrdinalIgnoreCase);
            if (Server.Installed && !isCopy) { var early = Game.TooOld(source.Ffxi, Server.ClientVersion); if (early != null) throw new PlayerException(early); }   // before copying many gigabytes
            var game = copy && !isCopy ? Game.Copy(source, Install.GameCopy, Config.SourceFfxi, to) : source;
            Config.UseCopy = copy || isCopy;
            if (!isCopy) { Config.SourceFfxi = source.Ffxi; Config.SourceViewer = source.Viewer; Config.Language = source.Language; }   // a copy is in no registry: keep the language it was made with
            Config.FfxiDir = game.Ffxi;
            Config.ViewerDir = game.Viewer;
            Install.Save();

            to.Say("[2/6] Ashita and xiloader");
            Ashita.Download(to);
            Ashita.DownloadLoader(to);

            to.Say("[3/6] Microsoft runtimes");
            foreach (var kind in Runtimes()) InstallRuntime(kind, to);

            to.Say("[4/6] MariaDB");
            Database.Download(to);

            to.Say("[5/6] Game server");
            if (!string.IsNullOrEmpty(serverZip)) Server.InstallPackage(serverZip, to);
            else if (!Server.Installed) Server.Download(to);
            var old = Game.TooOld(game.Ffxi, Server.ClientVersion);
            if (old != null) throw new PlayerException(old);

            to.Say("[6/6] World and account");
            try { PrepareWorld(to); } finally { Database.Stop(); }
            Ashita.WriteBoot();
            Ashita.WriteScript();
            to.Progress(0);
            to.Say("Everything is installed. Press PLAY.");
        }

        void PrepareWorld(Reporter to)
        {
            Database.Create(to);
            Database.Start(to);
            Database.Fill(Install.Server, to);
            Database.Update(Install.Server, to);
        }

        public void UpdateServer(string zip, Reporter to)
        {
            RequireStopped();
            if (string.IsNullOrEmpty(zip)) Server.Download(to); else Server.InstallPackage(zip, to);
            try { PrepareWorld(to); } finally { Database.Stop(); }
            to.Say("The server is up to date: " + Server.Version);
        }

        public void Backup(Reporter to) { WithDatabase(to, () => to.Say("Saved " + Database.Backup("manual", to))); }
        public void Restore(string file, Reporter to)
        {
            RequireStopped();
            file = Path.GetFullPath(file);                    // the database program runs in another folder
            WithDatabase(to, () => { Database.Restore(file, to); Database.Update(Install.Server, to); });
            to.Say("Restored. The world as it was before is in the backups folder too.");
        }

        void WithDatabase(Reporter to, Action work)
        {
            var mine = !Database.Running;
            Database.Start(to);
            try { work(); } finally { if (mine) Database.Stop(); }
        }

        /// <summary>Reads currencies and purchases. The database stays open until the launcher closes, so buying does not wait for it.</summary>
        public void OpenProgress(Reporter to)
        {
            if (!Server.Installed || !Config.DbReady) throw new PlayerException("Press INSTALL on the SETUP page first.");
            var rules = Rules.Load(Install.Server);
            JobIcons.Load(Config.FfxiDir, to);
            OpenDatabase(to);
            var progress = new Progress(Database, rules);
            progress.Read();
            var party = new Party(Database, progress, Install, () => Server.AnyRunning || Ashita.GameRunning);
            party.Read();
            progress.Bought = Ashita.Announce;
            Progress = progress;
            Party = party;
        }

        /// <summary>Playing ends with stopping the database, so everything that needs it asks here first.</summary>
        public void OpenDatabase(Reporter to)
        {
            if (Database.Running) return;
            if (Config.DbUpdatePending) PrepareWorld(to); else Database.Start(to);
            to.Say("Ready.");
        }

        public void ResetProgress(Reporter to)
        {
            RequireStopped();
            OpenProgress(to);
            var file = Database.Backup("before-reset", to);
            Progress.Reset();
            Party.Read();
            to.Say("All progress is back at the start. " + Path.GetFileName(file) + " in the backups folder has the world from before.");
        }

        void RequireStopped() { if (Server.AnyRunning || Ashita.GameRunning) throw new PlayerException("Close the game and stop the server first."); }

        // ---- Microsoft's C++ runtimes ----
        static List<string> Runtimes()
        {
            var missing = new List<string>();
            if (!App.IsWindows) return missing;
            foreach (var pair in new Dictionary<string, Environment.SpecialFolder> { { "x64", Environment.SpecialFolder.System }, { "x86", Environment.SpecialFolder.SystemX86 } })
            {
                var dll = Path.Combine(Environment.GetFolderPath(pair.Value), "msvcp140.dll");
                var info = File.Exists(dll) ? FileVersionInfo.GetVersionInfo(dll) : null;
                if (info == null || new Version(info.FileMajorPart, info.FileMinorPart) < new Version(Components.Current.vcredist.minimum)) missing.Add(pair.Key);
            }
            return missing;
        }

        void InstallRuntime(string kind, Reporter to)
        {
            var file = Net.File(kind == "x64" ? Components.Current.vcredist.x64 : Components.Current.vcredist.x86, Path.Combine(Install.Downloads, "vc_redist." + kind + ".exe"), "", to);
            to.Say("Installing Microsoft's C++ runtime (" + kind + "). Windows asks for permission: choose Yes.");
            to.Progress(-1);
            try
            {
                using (var setup = Process.Start(new ProcessStartInfo(file, "/install /passive /norestart") { UseShellExecute = true }))
                {
                    setup.WaitForExit();
                    if (setup.ExitCode == 3010) to.Say("Windows wants a restart to finish that. Restart before you play.");
                    else if (setup.ExitCode != 0 && setup.ExitCode != 1638) throw new PlayerException("Microsoft's runtime setup stopped with code " + setup.ExitCode + ".");   // 1638: a newer one is already there
                }
            }
            catch (System.ComponentModel.Win32Exception e) { throw new PlayerException("Microsoft's C++ runtime was not installed: " + e.Message, e); }
            File.Delete(file);
        }

        // ---- playing ----
        public void StartWorld(Reporter to)
        {
            if (Server.AnyRunning) return;
            if (Config.DbUpdatePending) PrepareWorld(to); else Database.Start(to);
            Server.Start(to);
            to.Say("The world is ready.");
        }

        /// <summary>From PLAY to the game closing. Always stops what it started, unless the player keeps the world running.</summary>
        public void Play(Reporter to)
        {
            if (!Ready) throw new PlayerException("The installation is not complete. Press INSTALL on the SETUP page.");
            if (Ashita.GameRunning) throw new PlayerException("A game started with xiloader is already open. Close it first.");
            var old = Game.TooOld(Config.FfxiDir, Server.ClientVersion);
            if (old != null) throw new PlayerException(old);
            if (Server.Differs != null) to.Say(Server.Differs.Replace("\n", " "));
            var keep = false;
            try
            {
                OpenProgress(to);
                var place = -1;
                if (Party.Supported)
                {
                    place = Party.MakePlayer(to);             // before the server starts, which gives numbers to new characters too
                    Macros.Load(Party.Character, Progress.Rules.Jobs.First(j => j.id == Party.Player.Job).job, to);
                }
                StartWorld(to);
                WriteItemTexts(to);
                Ashita.Launch(to, Config.StartRun ? place : -1);
                to.Say("The game is running. Have fun!");
                var clock = Stopwatch.StartNew();
                while (Ashita.GameRunning)
                {
                    Server.CheckAlive();
                    Ashita.SayGame(to);
                    Ashita.SayNotes(to);
                    Server.SayLags(to);
                    to.Cancel.WaitHandle.WaitOne(1000);
                    if (to.Cancel.IsCancellationRequested) return;
                }
                Ashita.SayNotes(to);
                if (clock.Elapsed.TotalSeconds < 45) to.Say("The game closed after a few seconds. The loader's log ends with:\n" + Ashita.LoaderLog());
                else to.Say("The game was closed.");
                if (Party.Supported) Macros.Keep(Party.Character, to);
                keep = Config.KeepWorldRunning;
            }
            finally { if (!keep) StopWorld(to); }
        }

        /// <summary>Only ever in the separate copy. At every start, because a server or game update can bring other numbers or files.</summary>
        void WriteItemTexts(Reporter to)
        {
            if (!Config.UseCopy) { if (Config.ItemTexts) to.Say("Item descriptions show the usual defense, because the game is not a separate copy (SETUP page)."); return; }
            var backup = Install.At("item-texts");
            if (Config.ItemTexts) { ItemText.Apply(Config.FfxiDir, Install.Server, backup, to); TraitText.Apply(Config.FfxiDir, Install.Server, backup, to); }
            else if (Directory.Exists(backup)) { ItemText.Restore(Config.FfxiDir, backup, to); Files.DeleteFolder(backup); }
        }

        public void StopWorld(Reporter to)
        {
            if (!Server.AnyRunning && !Database.Running) return;
            to.Say("Saving and stopping the world...");
            Server.Stop();
            Database.Stop();
            to.Say("Stopped.");
        }
    }
}
