using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using Microsoft.Win32;

namespace Roguelite
{
    /// <summary>Finds, checks and copies the player's own FINAL FANTASY XI. Nothing here downloads or changes it.</summary>
    public static class Game
    {
        public class Found { public string Ffxi, Viewer, Language; }

        static readonly Dictionary<string, string> Keys = new Dictionary<string, string>
            { { "US", "PlayOnlineUS" }, { "EU", "PlayOnlineEU" }, { "JP", "PlayOnline" } };

        public static Found Find()
        {
            foreach (var key in Keys)
            {
                var ffxi = Registered(key.Value, "0001");
                if (IsGame(ffxi)) return Describe(ffxi);
            }
            var programs = Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86);
            foreach (var rel in new[] { @"PlayOnline\SquareEnix", "SquareEnix", @"Steam\steamapps\common\FFXINA\SquareEnix", @"Steam\steamapps\common\FFXIEU\SquareEnix" })
            {
                var path = Path.Combine(programs, rel, "FINAL FANTASY XI");
                if (IsGame(path)) return Describe(path);
            }
            return null;
        }

        /// <summary>Accepts the FINAL FANTASY XI folder or a folder above it, as people tend to pick.</summary>
        public static Found Pick(string folder)
        {
            if (string.IsNullOrWhiteSpace(folder)) throw new PlayerException("Choose your FINAL FANTASY XI folder first.");
            foreach (var path in new[] { folder, Path.Combine(folder, "FINAL FANTASY XI"), Path.Combine(folder, "SquareEnix", "FINAL FANTASY XI") })
                if (IsGame(path)) return Describe(path);
            throw new PlayerException("There is no FINAL FANTASY XI in " + folder + ".\nPick the folder that contains FFXiMain.dll.");
        }

        static Found Describe(string ffxi)
        {
            ffxi = Path.GetFullPath(ffxi).TrimEnd('\\', '/');
            var language = Keys.Where(k => Same(Registered(k.Value, "0001"), ffxi)).Select(k => k.Key).FirstOrDefault() ?? "US";
            var viewer = Path.Combine(Path.GetDirectoryName(ffxi), "PlayOnlineViewer");
            if (!IsViewer(viewer)) viewer = Registered(Keys[language], "1000");
            if (!IsViewer(viewer)) throw new PlayerException("PlayOnlineViewer was not found next to " + ffxi + ".\nBoth folders are needed. They normally sit side by side in SquareEnix.");
            return new Found { Ffxi = ffxi, Viewer = Path.GetFullPath(viewer).TrimEnd('\\', '/'), Language = language };
        }

        public static bool IsGame(string path) => !string.IsNullOrEmpty(path) && File.Exists(Path.Combine(path, "FFXiMain.dll")) && Directory.Exists(Path.Combine(path, "ROM"));
        static bool IsViewer(string path) => !string.IsNullOrEmpty(path) && File.Exists(Path.Combine(path, "pol.exe"));
        static bool Same(string a, string b) => !string.IsNullOrEmpty(a) && string.Equals(Path.GetFullPath(a).TrimEnd('\\', '/'), Path.GetFullPath(b).TrimEnd('\\', '/'), StringComparison.OrdinalIgnoreCase);

        static string Registered(string key, string name) => Value(@"SOFTWARE\" + key + @"\InstallFolder", name) as string;

        static object Value(string path, string name)
        {
            if (!App.IsWindows) return null;
            using (var root = RegistryKey.OpenBaseKey(RegistryHive.LocalMachine, RegistryView.Registry32))
            using (var key = root.OpenSubKey(path))
                return key?.GetValue(name);
        }

        /// <summary>The controller settings FINAL FANTASY XI Config saved, for the boot file of a separate copy.</summary>
        public static Dictionary<string, string> Controller(string language)
        {
            var found = new Dictionary<string, string>();
            foreach (var name in new[] { "padmode000", "padsin000", "padguid000" })
            {
                var value = Value(@"SOFTWARE\" + Keys[language] + @"\SquareEnix\FinalFantasyXI", name) as string;
                if (!string.IsNullOrWhiteSpace(value) && value.IndexOfAny(new[] { ';', '#', '\r', '\n' }) < 0) found[name] = value;
            }
            return found;
        }

        /// <summary>The day FFXiMain.dll was built. It moves with every PlayOnline version update.</summary>
        public static DateTime? Build(string ffxi)
        {
            try
            {
                using (var reader = new BinaryReader(File.OpenRead(Path.Combine(ffxi, "FFXiMain.dll"))))
                {
                    reader.BaseStream.Position = 0x3C;
                    var pe = reader.ReadInt32();
                    reader.BaseStream.Position = pe;
                    if (reader.ReadInt32() != 0x4550) return null;
                    reader.BaseStream.Position = pe + 8;
                    return new DateTime(1970, 1, 1, 0, 0, 0, DateTimeKind.Utc).AddSeconds(reader.ReadUInt32());
                }
            }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException || e is ArgumentException) { return null; }
        }

        /// <summary>The date in a client version such as 30261204_0 (4 December 2026).</summary>
        public static DateTime? VersionDate(string version)
        {
            return version != null && version.Length >= 8 && DateTime.TryParseExact("20" + version.Substring(2, 6), "yyyyMMdd",
                System.Globalization.CultureInfo.InvariantCulture, System.Globalization.DateTimeStyles.None, out var date) ? date : (DateTime?)null;
        }

        /// <summary>Why this game is too old for the server, or null. The game is built up to about two weeks before its version's date.</summary>
        public static string TooOld(string ffxi, string serverVersion)
        {
            var built = Build(ffxi); var wanted = VersionDate(serverVersion);
            if (built == null || wanted == null || built >= wanted.Value.AddDays(-14)) return null;
            return string.Format(System.Globalization.CultureInfo.InvariantCulture, "The game in this folder is from {0:MMMM yyyy}, but the server needs the {1:MMMM yyyy} version:\n{2}\nIf PlayOnline updates a game in another folder, pick that one on the SETUP page. If this is the right folder, update it (see \"Later game updates\" in INSTALL.md). Then press INSTALL.", built, wanted, ffxi);
        }

        /// <summary>Copies the game and PlayOnline next to the launcher. Only reads the original. Safe to run again: it copies what changed.
        /// "last" is the game the copy was made from before. After picking another one, newer files in the copy are replaced as well.</summary>
        public static Found Copy(Found source, string target, string last, Reporter to)
        {
            var copy = new Found { Ffxi = Path.Combine(target, "FINAL FANTASY XI"), Viewer = Path.Combine(target, "PlayOnlineViewer"), Language = source.Language };
            if (Same(source.Ffxi, copy.Ffxi)) return copy;
            to.Say("Comparing game files...");
            to.Progress(-1);
            var another = !Same(last, source.Ffxi);
            var jobs = new List<Tuple<FileInfo, string>>();
            foreach (var pair in new[] { Tuple.Create(source.Viewer, copy.Viewer), Tuple.Create(source.Ffxi, copy.Ffxi) })
                foreach (var file in new DirectoryInfo(pair.Item1).EnumerateFiles("*", SearchOption.AllDirectories))
                {
                    to.Cancel.ThrowIfCancellationRequested();
                    var rel = file.FullName.Substring(pair.Item1.Length).TrimStart('\\', '/');
                    if (rel.StartsWith("patchfiles", StringComparison.OrdinalIgnoreCase)) continue;   // PlayOnline's own temporary files
                    var there = new FileInfo(Path.Combine(pair.Item2, rel));
                    if (!there.Exists || there.Length != file.Length || there.LastWriteTimeUtc < file.LastWriteTimeUtc.AddSeconds(-2) || another && there.LastWriteTimeUtc > file.LastWriteTimeUtc.AddSeconds(2)) jobs.Add(Tuple.Create(file, there.FullName));
                }
            var total = jobs.Sum(j => j.Item1.Length);
            var free = new DriveInfo(Path.GetPathRoot(Path.GetFullPath(target))).AvailableFreeSpace;
            if (total + (1L << 30) > free) throw new PlayerException($"Not enough disk space for a separate copy of the game: it needs {Gigabytes(total + (1L << 30))} and {Gigabytes(free)} is free.");
            to.Say($"Copying {jobs.Count} game files ({Gigabytes(total)})...");
            long done = 0;
            foreach (var job in jobs)
            {
                to.Cancel.ThrowIfCancellationRequested();
                Directory.CreateDirectory(Path.GetDirectoryName(job.Item2));
                if (File.Exists(job.Item2)) File.SetAttributes(job.Item2, FileAttributes.Normal);
                // FFXiMain.dll marks a usable game, so a half copied file must never carry the final name
                var temp = job.Item2 + ".copying";
                job.Item1.CopyTo(temp, true);
                File.SetAttributes(temp, FileAttributes.Normal);
                File.Delete(job.Item2);
                File.Move(temp, job.Item2);
                done += job.Item1.Length;
                to.Progress(total == 0 ? 1 : (double)done / total);
            }
            to.Progress(0);
            return copy;
        }

        public static string Gigabytes(long bytes) => (bytes / (double)(1L << 30)).ToString("0.0", System.Globalization.CultureInfo.InvariantCulture) + " GB";
    }
}
