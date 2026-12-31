using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;

namespace Roguelite
{
    /// <summary>Ashita: installing it, its boot file, its start-up script and its add-ons.</summary>
    public class Ashita
    {
        public const string Boot = "roguelite.ini", Script = "roguelite.txt", RunWindow = "roguelite", AutoLogin = "autologin";
        const string Begin = "# >>> launcher: the add-ons ticked on the ADD-ONS page. Lines between these marks are rewritten.", End = "# <<< launcher";
        readonly Install install;
        public Ashita(Install install) { this.install = install; }
        Config Config => install.Config;
        string At(params string[] parts) => Path.Combine(new[] { install.Ashita }.Concat(parts).ToArray());

        public bool Installed => File.Exists(At("Ashita-cli.exe")) && Config.AshitaVersion != "" && File.Exists(At("bootloader", "xiloader.exe"));

        // ---- installing ----
        public void Download(Reporter to, bool newest = false)
        {
            var source = Components.Current.ashita;
            var commit = source.commit;
            if (newest)
            {
                to.Say("Looking up the newest Ashita...");
                commit = Regex.Match(Net.Text($"https://github.com/{source.repo}/info/refs?service=git-upload-pack", to), "([0-9a-f]{40}) refs/heads/" + Regex.Escape(source.branch)).Groups[1].Value;
                if (commit == "") throw new PlayerException("GitHub did not say which Ashita version is the newest. Try again later.");
                if (commit == Config.AshitaVersion) { to.Say("Ashita is already the newest version."); return; }
            }
            else if (Config.AshitaVersion != "" && File.Exists(At("Ashita-cli.exe"))) return;
            var zip = Net.File($"https://codeload.github.com/{source.repo}/zip/{commit}", Path.Combine(install.Downloads, "ashita-" + commit.Substring(0, 10) + ".zip"), "", to);
            to.Say("Unpacking Ashita...");
            Zip.Extract(zip, install.Ashita, name =>
            {
                var rel = Zip.DropTop(name);
                if (string.IsNullOrEmpty(rel)) return null;
                // the player's settings stay; Ashita's own data files (offsets for the current game version) are replaced
                var settings = rel.StartsWith("config/", StringComparison.OrdinalIgnoreCase) || rel.StartsWith("scripts/", StringComparison.OrdinalIgnoreCase);
                var data = rel.StartsWith("config/ashita/ashita.", StringComparison.OrdinalIgnoreCase) || rel.EndsWith("sandbox.registry.ini", StringComparison.OrdinalIgnoreCase);
                return settings && !data && File.Exists(Files.Inside(install.Ashita, rel)) ? null : rel;
            }, to);
            File.Delete(zip);
            Config.AshitaVersion = commit;
            install.Save();
        }

        public void DownloadLoader(Reporter to)
        {
            var loader = Components.Current.xiloader;
            var target = At("bootloader", "xiloader.exe");
            if (File.Exists(target) && Config.LoaderVersion == loader.version) return;
            var file = Net.File(loader.url, Path.Combine(install.Downloads, "xiloader.exe"), loader.sha256, to);
            Directory.CreateDirectory(Path.GetDirectoryName(target));
            File.Copy(file, target, true);
            File.Delete(file);
            Config.LoaderVersion = loader.version;
            install.Save();
        }

        // ---- the boot file ----
        /// <summary>config\boot\roguelite.ini, made from Ashita's own private-server example at every start.</summary>
        public void WriteBoot()
        {
            var ini = new Ini(File.ReadAllText(At("config", "boot", "example-privateserver.ini")));
            ini.Set("ashita.launcher", "name", App.Name);
            ini.Set("ashita.boot", "file", @".\\bootloader\\xiloader.exe");
            ini.Set("ashita.boot", "command", $"--server 127.0.0.1 --user {Config.Login} --pass {Config.Password} --lang {Config.Language} --profileport {Server.ProfilePort} --hide");
            ini.Set("ashita.boot", "script", Script);
            ini.Set("ashita.language", "playonline", Config.Language == "JP" ? "1" : Config.Language == "EU" ? "3" : "2");
            string width = Config.Width.ToString(), height = Config.Height.ToString(), back = Config.Background.ToString();
            foreach (var pair in new Dictionary<string, string> { { "0001", width }, { "0002", height }, { "0037", width }, { "0038", height }, { "0003", back }, { "0004", back }, { "0034", Config.WindowMode.ToString() }, { "0042", Config.FfxiDir } })
                ini.Set("ffxi.registry", pair.Key, pair.Value);
            if (Config.UseCopy)
            {
                // Ashita's Sandbox answers the game's registry questions with these folders, so the copy runs without touching Windows' registry
                ini.Set("ashita.polplugins", "sandbox", "1");
                var common = Environment.GetFolderPath(Environment.SpecialFolder.CommonProgramFilesX86);
                ini.Set("sandbox.paths", "common", common == "" ? @"C:\Program Files (x86)\Common Files" : common);
                ini.Set("sandbox.paths", "pol", Config.ViewerDir);
                ini.Set("sandbox.paths", "ffxi", Config.FfxiDir);
                ini.Set("sandbox.paths", "tetra", Path.Combine(Path.GetDirectoryName(Config.FfxiDir), "TetraMaster"));
                foreach (var pair in Game.Controller(Config.Language)) ini.Set("ffxi.registry", pair.Key, pair.Value);
                if (Config.Language == "JP")
                {
                    var path = At("config", "sandbox", "sandbox.ini");
                    var text = File.Exists(path) ? File.ReadAllText(path) : "";
                    if (!text.Contains("Language=dword:00000000")) Files.WriteSafely(path, text.TrimEnd() + "\r\n\r\n" + @"[(PlayOnline|PlayOnlineUS|PlayOnlineEU)\\(Square|SquareEnix)\\PlayOnlineViewer\\Settings$]" + "\r\nLanguage=dword:00000000\r\n");
                }
            }
            Files.WriteSafely(At("config", "boot", Boot), "; Rewritten by the launcher at every start. Change screen settings on its OPTIONS page.\r\n" + ini);
        }

        // ---- the start-up script ----
        static readonly string[] SwitchedOnOnce = { "recast" }, PluginsOnOnce = { "minimap" };
        static readonly Regex Load = new Regex(@"^\s*/(?:(addon)\s+)?load\s+(\S+)", RegexOptions.IgnoreCase);

        /// <summary>The run window comes with the server, so that the two always fit together. Servers before it have none.</summary>
        void CopyRunWindow()
        {
            var from = Path.Combine(install.Server, "launcher", "addons", RunWindow);
            if (!Directory.Exists(from) || !Directory.Exists(At("addons"))) return;
            Directory.CreateDirectory(At("addons", RunWindow));
            foreach (var file in Directory.GetFiles(from)) File.Copy(file, At("addons", RunWindow, Path.GetFileName(file)), true);
        }

        /// <summary>scripts\roguelite.txt: Ashita's default script (key bindings and so on) with our list of add-ons in it.</summary>
        /// <param name="place">Where the player's character is in the game's list, to go straight to it. -1: stop at the title screen.</param>
        public void WriteScript(int place = -1)
        {
            CopyRunWindow();
            var path = At("scripts", Script);
            var lines = File.ReadAllLines(File.Exists(path) ? path : At("scripts", "default.txt")).ToList();
            var at = lines.IndexOf(Begin);
            var end = lines.IndexOf(End);
            if (at >= 0 && end > at) lines.RemoveRange(at, end - at + 1);
            else
            {
                at = lines.FindIndex(l => Load.IsMatch(l));
                if (!Config.ScriptMade)                       // the first time, start from what Ashita itself loads
                {
                    foreach (var match in lines.Select(l => Load.Match(l)).Where(m => m.Success)) Switch(match.Groups[2].Value, !match.Groups[1].Success, true);
                    Config.ScriptMade = true;
                }
                lines.RemoveAll(l => Load.IsMatch(l));
                if (at < 0) at = 0;
            }
            foreach (var name in SwitchedOnOnce.Where(n => !Config.Offered.Contains(n) && FindMain(n) != null))
            {
                Switch(name, false, true);
                Config.Offered.Add(name);
            }

            foreach (var name in PluginsOnOnce.Where(n => !Config.Offered.Contains(n) && File.Exists(At("plugins", n + ".dll"))))
            {
                Switch(name, true, true);
                Config.Offered.Add(name);
            }

            var ours = new List<string> { Begin };
            ours.AddRange(Config.Plugins.Where(p => File.Exists(At("plugins", p + ".dll"))).Select(p => "/load " + p));
            if (FindMain(RunWindow) != null) ours.Add($"/addon load {RunWindow} {Config.Music} {Config.Effects}");
            ours.AddRange(Config.Addons.Where(a => a != RunWindow && (a != AutoLogin || place < 0) && FindMain(a) != null).Select(a => "/addon load " + a));
            if (place >= 0 && FindMain(AutoLogin) != null) ours.Add($"/addon load {AutoLogin} {place}");
            ours.Add(End);
            lines.InsertRange(Math.Min(at, lines.Count), ours);
            Files.WriteSafely(path, string.Join("\r\n", lines) + "\r\n");
            install.Save();
        }

        void Switch(string name, bool plugin, bool on)
        {
            var list = plugin ? Config.Plugins : Config.Addons;
            list.RemoveAll(n => n.Equals(name, StringComparison.OrdinalIgnoreCase));
            if (on) list.Add(name.ToLowerInvariant());
        }

        // ---- add-ons ----
        public class Extension
        {
            public string Name, Author = "", Description = "", Version = "";
            public bool Plugin, On, Installed, Needed;
            public Entry Catalog;
        }
        public class Entry
        {
            public string id, name, author, license, description, homepage, version, url, sha256; public bool plugin;
            /// <summary>What the add-on needs beside its own download: folder in the add-on -> zip.</summary>
            public Dictionary<string, string> parts;
            /// <summary>A setting it starts with: file in the add-on, what to look for, what to put there.</summary>
            public string[] change;
        }

        static List<Entry> catalog;
        public static List<Entry> Catalog => catalog ?? (catalog = Json.Read<List<Entry>>(App.Resource("catalog.json")));
        static readonly Regex Named = new Regex(@"(?m)^\s*addon\.name\s*=\s*['""]([^'""]+)");

        /// <summary>addons\name\name.lua, whatever its capitals, or null.</summary>
        string FindMain(string name)
        {
            var folder = At("addons", name);
            if (!Directory.Exists(folder)) folder = Directory.Exists(At("addons")) ? Directory.GetDirectories(At("addons")).FirstOrDefault(d => Path.GetFileName(d).Equals(name, StringComparison.OrdinalIgnoreCase)) : null;
            return folder == null ? null : Directory.GetFiles(folder, "*.lua").FirstOrDefault(f => Path.GetFileNameWithoutExtension(f).Equals(Path.GetFileName(folder), StringComparison.OrdinalIgnoreCase));
        }

        /// <summary>Everything installed, then what the catalog still offers.</summary>
        public List<Extension> List()
        {
            var found = new List<Extension>();
            if (Directory.Exists(At("addons")))
                foreach (var folder in Directory.GetDirectories(At("addons")))
                {
                    var name = Path.GetFileName(folder).ToLowerInvariant();
                    var main = FindMain(name);
                    if (main == null) continue;                // libs
                    var head = Head(main);
                    string Field(string field) => Regex.Match(head, @"(?m)^\s*addon\." + field + @"\s*=\s*(['""])((?:\\.|(?!\1).)*)\1").Groups[2].Value.Replace("\\'", "'").Replace("\\\"", "\"");
                    found.Add(new Extension { Name = name, Author = Field("author"), Description = Field("desc"), Version = Field("version"), Installed = true, On = name == RunWindow || Config.Addons.Contains(name), Needed = name == RunWindow });
                }
            if (Directory.Exists(At("plugins")))
                foreach (var file in Directory.GetFiles(At("plugins"), "*.dll"))
                {
                    var name = Path.GetFileNameWithoutExtension(file).ToLowerInvariant();
                    found.Add(new Extension { Name = name, Plugin = true, Installed = true, On = Config.Plugins.Contains(name), Needed = name == "addons", Description = name == "addons" ? "Runs every add-on. Always on." : "Ashita plugin" });
                }
            foreach (var entry in Catalog)
            {
                var have = found.FirstOrDefault(e => e.Plugin == entry.plugin && e.Name == entry.id);
                if (have != null) { have.Catalog = entry; if (entry.plugin) have.Description = entry.description; }
                else if (entry.url != "") found.Add(new Extension { Name = entry.id, Author = entry.author, Description = entry.description, Version = entry.version, Plugin = entry.plugin, Catalog = entry });
            }
            return found.OrderByDescending(e => e.On).ThenByDescending(e => e.Installed).ThenBy(e => e.Name, StringComparer.Ordinal).ToList();
        }

        static string Head(string path)
        {
            var buffer = new char[8192];
            using (var reader = new StreamReader(path)) return new string(buffer, 0, reader.ReadBlock(buffer, 0, buffer.Length));
        }

        public void Turn(Extension extension, bool on)
        {
            Switch(extension.Name, extension.Plugin, on || extension.Needed);
            WriteScript();
        }

        public List<string> InstallEntry(Entry entry, Reporter to)
        {
            var zip = Net.File(entry.url, Path.Combine(install.Downloads, entry.id + "-" + entry.version.Replace(' ', '-') + ".zip"), entry.sha256, to);
            try { return InstallZip(zip, to); } finally { File.Delete(zip); }
        }

        /// <summary>Adds the parts an installed add-on still misses. Without them it stops with an error when the game loads it.</summary>
        void Complete(Entry entry, Reporter to)
        {
            var main = entry.plugin || entry.parts == null ? null : FindMain(entry.id);
            if (main == null) return;
            var folder = Path.GetDirectoryName(main);
            foreach (var part in entry.parts.Where(p => !Directory.Exists(Path.Combine(folder, p.Key))))
            {
                var zip = Net.File(part.Value, Path.Combine(install.Downloads, entry.id + "-" + part.Key + ".zip"), "", to);
                var half = Path.Combine(folder, part.Key + ".new");
                if (Directory.Exists(half)) Directory.Delete(half, true);
                try { Zip.Extract(zip, half, Zip.DropTop, to); } finally { File.Delete(zip); }
                Directory.Move(half, Path.Combine(folder, part.Key));
            }
            if (entry.change == null) return;
            var path = Path.Combine(folder, entry.change[0]);
            var text = File.Exists(path) ? File.ReadAllText(path) : "";
            var changed = Regex.Replace(text, entry.change[1], entry.change[2]);
            if (changed != text) Files.WriteSafely(path, changed);
        }

        /// <summary>The same for every add-on that is on, before the game starts. One that can't be completed doesn't stop the game.</summary>
        void CompleteAll(Reporter to)
        {
            foreach (var entry in Catalog.Where(e => Config.Addons.Contains(e.id)))
            {
                try { Complete(entry, to); }
                catch (Exception e) when (e is PlayerException || e is IOException || e is UnauthorizedAccessException) { to.Say(entry.name + " still misses a part and won't work: " + e.Message); }
            }
        }

        /// <summary>The download address behind what a player pastes: a GitHub project page, "owner/name", or a direct link to a zip.</summary>
        public static string Address(string pasted)
        {
            pasted = (pasted ?? "").Trim();
            var project = Regex.Match(pasted, @"^(?:https?://(?:www\.)?github\.com/)?([A-Za-z0-9-]+)/([A-Za-z0-9._-]+?)(?:\.git)?/?(?:/tree/([^?#]+?)/?)?$");
            if (project.Success) return $"https://codeload.github.com/{project.Groups[1]}/{project.Groups[2]}/zip/{(project.Groups[3].Success ? project.Groups[3].Value : "HEAD")}";
            if (Uri.TryCreate(pasted, UriKind.Absolute, out var uri) && uri.Scheme == "https" && uri.AbsolutePath.EndsWith(".zip", StringComparison.OrdinalIgnoreCase)) return pasted;
            throw new PlayerException("Paste a GitHub project page (https://github.com/owner/name) or an https link to a .zip file.");
        }

        public List<string> InstallAddress(string pasted, Reporter to)
        {
            var zip = Path.Combine(install.Downloads, "addon.zip");
            foreach (var old in new[] { zip, zip + ".part" }) if (File.Exists(old)) File.Delete(old);   // never carry on another add-on's download
            Net.File(Address(pasted), zip, "", to);
            try { return InstallZip(zip, to); } finally { File.Delete(zip); }
        }

        /// <summary>Finds the add-ons and plugins inside a zip, whatever its folder layout, installs them and switches them on.</summary>
        public List<string> InstallZip(string zip, Reporter to)
        {
            if (!Directory.Exists(At("addons"))) throw new PlayerException("Install Ashita first (SETUP page).");
            var roots = new Dictionary<string, string>();       // folder in the zip -> add-on name
            var names = new List<string>();
            var parents = new HashSet<string>();
            using (var archive = Zip.Open(zip))
            {
                foreach (var entry in archive.Entries.Where(e => e.Name.EndsWith(".lua", StringComparison.OrdinalIgnoreCase)))
                {
                    using (var reader = new StreamReader(entry.Open()))
                    {
                        var match = Named.Match(reader.ReadToEnd());
                        var file = Path.GetFileNameWithoutExtension(entry.Name);
                        if (!match.Success || !match.Groups[1].Value.Equals(file, StringComparison.OrdinalIgnoreCase) || !Regex.IsMatch(file, @"^[A-Za-z0-9_-]+$")) continue;
                        var full = entry.FullName.Replace('\\', '/');
                        var root = full.Substring(0, full.Length - entry.Name.Length);
                        if (roots.ContainsKey(root)) continue;
                        roots[root] = file.ToLowerInvariant();
                        var parent = Regex.Match(root, @"^(.*/)?addons/[^/]+/$", RegexOptions.IgnoreCase);
                        if (parent.Success) parents.Add(parent.Groups[1].Value);
                    }
                }
            }
            foreach (var inner in roots.Keys.Where(r => roots.Keys.Any(o => o != r && r.StartsWith(o, StringComparison.Ordinal))).ToList()) roots.Remove(inner);   // part of another add-on
            var plugin = new Regex(@"(?:^|/)plugins/([A-Za-z0-9_-]+)\.dll$", RegexOptions.IgnoreCase);
            var plugins = Zip.Names(zip).Select(n => plugin.Match(n)).Where(m => m.Success).Select(m => m.Groups[1].Value.ToLowerInvariant()).ToList();
            if (roots.Count == 0 && plugins.Count == 0) throw new PlayerException("No Ashita v4 add-on was found in that download. Windower and Ashita v3 add-ons do not work here.");
            to.Say("Installing " + string.Join(", ", roots.Values.Concat(plugins).Distinct()) + "...");
            Zip.Extract(zip, install.Ashita, name =>
            {
                var root = roots.Keys.Where(r => name.StartsWith(r, StringComparison.Ordinal)).OrderByDescending(r => r.Length).FirstOrDefault();
                if (root != null) return "addons/" + roots[root] + "/" + name.Substring(root.Length);
                var dll = plugin.Match(name);
                if (dll.Success) return "plugins/" + dll.Groups[1].Value + ".dll";
                // shared files that ship beside the add-on: only what is not there yet
                foreach (var parent in parents)
                    if (name.StartsWith(parent, StringComparison.Ordinal))
                    {
                        var rel = name.Substring(parent.Length);
                        if (Regex.IsMatch(rel, @"^(addons/libs|config)/", RegexOptions.IgnoreCase) && !File.Exists(Files.Inside(install.Ashita, rel))) return rel;
                    }
                return null;
            }, to);
            foreach (var name in plugins) Switch(name, true, true);
            foreach (var name in roots.Values) Switch(name, false, true);
            WriteScript();
            foreach (var entry in Catalog.Where(e => roots.ContainsValue(e.id))) Complete(entry, to);
            names.AddRange(roots.Values.Concat(plugins).Distinct());
            return names;
        }

        /// <summary>Moves an add-on out of Ashita into removed\, so a player's own files in it are not lost.</summary>
        public void Remove(Extension extension)
        {
            Switch(extension.Name, extension.Plugin, false);
            WriteScript();
            var from = extension.Plugin ? At("plugins", extension.Name + ".dll") : Path.GetDirectoryName(FindMain(extension.Name));
            var target = install.At("removed", extension.Name + "-" + DateTime.Now.ToString("yyyyMMdd-HHmmss"));
            Directory.CreateDirectory(Path.GetDirectoryName(target));
            if (extension.Plugin) File.Move(from, target + ".dll"); else Directory.Move(from, target);
        }

        // ---- starting the game ----
        /// <summary>What the run window's add-on says about the game it is in: its folder, and the description of one piece of armor.</summary>
        string GameReport => At("addons", RunWindow, "game.txt");
        bool reported;

        /// <summary>Called while the game runs. Says once whether it is the game that was set up, because a change of its files does nothing otherwise.</summary>
        public void SayGame(Reporter to)
        {
            if (reported || !File.Exists(GameReport)) return;
            string[] lines;
            try { lines = File.ReadAllLines(GameReport, Encoding.Default); } catch (IOException) { return; }   // still being written
            if (lines.Length < 2) return;
            reported = true;
            var folder = Path.GetDirectoryName(lines[0]);
            to.Say("The game runs from " + folder + ".");
            if (!Path.GetFullPath(folder).TrimEnd('\\', '/').Equals(Path.GetFullPath(Config.FfxiDir).TrimEnd('\\', '/'), StringComparison.OrdinalIgnoreCase))
                to.Say("That is not the folder that was set up: " + Config.FfxiDir + ". Please report this, with this page.");
            to.Say("Its description of the Hume Tunic: " + (lines[1] == "" ? "not found" : lines[1]));
        }

        // What the run window's add-on writes for the log: the player's notes, and when the game stood still.
        // Ashita writes it with higher rights, so it may not be ours to delete. The add-on starts it anew when it gets long.
        string GameNotes => At("addons", RunWindow, "log.txt");
        long notesRead;

        /// <summary>Called while the game runs, and once after it. Says each line the game has written since the last time.</summary>
        public void SayNotes(Reporter to)
        {
            try
            {
                if (!File.Exists(GameNotes)) { notesRead = 0; return; }
                byte[] fresh;
                using (var stream = new FileStream(GameNotes, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
                {
                    if (stream.Length < notesRead) notesRead = 0;
                    if (stream.Length == notesRead) return;
                    stream.Position = notesRead;
                    using (var copy = new MemoryStream()) { stream.CopyTo(copy); fresh = copy.ToArray(); }
                }
                var end = Array.LastIndexOf(fresh, (byte)'\n') + 1;       // the rest is still being written
                notesRead += end;
                foreach (var line in Encoding.UTF8.GetString(fresh, 0, end).Split('\n').Select(l => l.Trim()).Where(l => l != "")) to.Say(line);
            }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { }      // the next second brings another try
        }

        static readonly string[] GameNames = { "xiloader" };
        public static bool GameRunning => GameNames.Any(n => { var all = Process.GetProcessesByName(n); foreach (var p in all) p.Dispose(); return all.Length > 0; });

        public void Launch(Reporter to, int place)
        {
            WriteBoot();
            WriteScript(place);
            CompleteAll(to);
            try { File.Delete(News); } catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { }
            // Ashita writes it with higher rights, so it may not be ours to delete
            try { File.Delete(GameReport); reported = false; }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { reported = true; to.Say("The report of the last game could not be removed: " + e.Message); }
            notesRead = File.Exists(GameNotes) ? new FileInfo(GameNotes).Length : 0;                 // the log has the ones of the last game
            to.Say("Starting the game. Windows asks for permission for Ashita: choose Yes.");
            try { Process.Start(new ProcessStartInfo(At("Ashita-cli.exe"), Boot) { UseShellExecute = true, WorkingDirectory = install.Ashita })?.Dispose(); }
            catch (System.ComponentModel.Win32Exception e)
            {
                if (e.NativeErrorCode == 1223) throw new PlayerException("The game was not started, because Windows' permission question was answered with No. Ashita needs it to attach to the game.", e);
                throw new PlayerException("Ashita could not start: " + e.Message + "\nIf your antivirus removed it, see \"Windows blocks a program\" in INSTALL.md.", e);
            }
            var clock = Stopwatch.StartNew();
            while (!GameRunning)
            {
                if (clock.Elapsed.TotalSeconds > 60) throw new PlayerException("The game did not start within a minute. Ashita's own log is in ashita\\logs.");
                to.Cancel.WaitHandle.WaitOne(250);
                to.Cancel.ThrowIfCancellationRequested();
            }
        }

        // What the player buys while the game runs, a line each. The run window's add-on shows them in the chat.
        string News => At("addons", RunWindow, "news.txt");

        public void Announce(string purchase)
        {
            if (!GameRunning) return;
            try { File.AppendAllText(News, "Purchased " + purchase + ". It counts from your next run.\r\n"); }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { }     // the purchase itself is done
        }

        /// <summary>What the loader wrote last, for when the game closes right after starting.</summary>
        public static string LoaderLog()
        {
            var folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "xiloader", "logs");
            var newest = Directory.Exists(folder) ? new DirectoryInfo(folder).GetFiles("*.log").OrderByDescending(f => f.LastWriteTimeUtc).FirstOrDefault() : null;
            return newest == null ? "" : Database.Tail(Database.ReadShared(newest.FullName), 8);
        }
    }

    /// <summary>Changes values in an ini file and leaves every other line, comments included, as it is.</summary>
    public class Ini
    {
        readonly List<string> lines;
        public Ini(string text) { lines = text.Replace("\r\n", "\n").TrimEnd('\n').Split('\n').ToList(); }

        public void Set(string section, string key, string value)
        {
            var at = lines.FindIndex(l => l.Trim().Equals("[" + section + "]", StringComparison.OrdinalIgnoreCase));
            if (at < 0) { lines.Add(""); lines.Add("[" + section + "]"); lines.Add(key + " = " + value); return; }
            var last = at;
            for (var i = at + 1; i < lines.Count && !lines[i].TrimStart().StartsWith("["); i++)
            {
                if (Regex.IsMatch(lines[i], @"^\s*" + Regex.Escape(key) + @"\s*=", RegexOptions.IgnoreCase)) { lines[i] = key + " = " + value; return; }
                if (lines[i].Trim() != "") last = i;
            }
            lines.Insert(last + 1, key + " = " + value);
        }

        public override string ToString() => string.Join("\r\n", lines) + "\r\n";
    }
}
