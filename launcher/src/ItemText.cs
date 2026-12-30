using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text;

namespace Roguelite
{
    /// <summary>
    /// Shows the growing defense of the run's armor in the item descriptions of the game: "DEF:12" becomes "DEF:13~25", with a line for its best levels.
    /// The numbers come with the server, in launcher\item_text.txt. The changed files keep their size and date, and the originals are in the backup folder.
    /// </summary>
    public static class ItemText
    {
        const int Record = 0x1400, TextEnd = 0x280;       // Each item has its data and text, then its icon
        const int Head = 0x1C;                            // Before the letters of each text
        const string Failed = "The item descriptions in the game could not be changed, so they show the usual defense. ";

        // The armor files, in English and in Japanese
        static readonly string[] Armor = { "ROM/118/109.DAT", "ROM/286/73.DAT", "ROM/0/7.DAT", "ROM/286/72.DAT" };

        // The weapon files, which hold the ammunition too, and so the jugs of beastmasters
        static readonly string[] Weapons = { "ROM/118/108.DAT", "ROM/0/6.DAT" };
        const int Ammunition = 8;
        static readonly int[] LevelAt = { 0x10, 0x0E };       // The level, with the slots after it: in the game of today, and in older ones

        static readonly byte[] English = Encoding.ASCII.GetBytes("DEF:"), Japanese = { 0x96, 0x68 }, Wave = { 0x81, 0x60 };      // Shift JIS, as in the game

        class Line { public int Low, High, First, Last; }

        /// <summary>Puts the numbers of this server into the game. Says what went wrong instead of throwing, because the game works without them.</summary>
        public static void Apply(string ffxi, string server, string backup, Reporter to)
        {
            try
            {
                var list = Path.Combine(server, "launcher", "item_text.txt");
                if (!File.Exists(list)) { to.Say(Failed + list + " is missing."); return; }
                var lines = Read(list);
                to.Say("Item descriptions of the game in " + ffxi + ":");
                int changed = 0, found = 0;
                foreach (var rel in Armor)
                {
                    var file = Files.Inside(ffxi, rel);
                    if (!File.Exists(file)) to.Say($"  {rel} is missing.");
                    else changed += ApplyTo(file, Files.Inside(backup, rel), lines, ref found, to);
                }
                if (changed > 0) to.Say($"Updated {changed} item descriptions in the game.");
                else if (found == 0) to.Say(Failed + "The armor was not found in the game's files.");
            }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException || e is FormatException || e is PlayerException) { to.Say(Failed + e.Message); }

            try
            {
                // The game greys out what its own files have a higher level for
                var list = Path.Combine(server, "launcher", "item_levels.txt");
                if (!File.Exists(list)) return;
                var levels = Numbers(list).Where(n => n.Length >= 3).ToDictionary(n => n[0], n => n);
                foreach (var rel in Weapons)
                {
                    var file = Files.Inside(ffxi, rel);
                    if (File.Exists(file)) SetLevels(file, Files.Inside(backup, rel), rel, levels, to);
                    else to.Say($"  {rel} is missing.");
                }
            }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException || e is FormatException || e is PlayerException) { to.Say(Failed + e.Message); }
        }

        /// <summary>Puts the original files back. A file that a game update has replaced since then stays as it is.</summary>
        public static void Restore(string ffxi, string backup, Reporter to)
        {
            try
            {
                var restored = 0;
                foreach (var rel in Armor.Concat(Weapons).Concat(TraitText.All))
                {
                    string file = Files.Inside(ffxi, rel), saved = Files.Inside(backup, rel);
                    if (!File.Exists(saved)) continue;
                    if (File.Exists(file) && Marks(saved).Contains(Hash(File.ReadAllBytes(file))))
                    {
                        Swap(file, File.ReadAllBytes(saved));
                        restored++;
                    }
                    File.Delete(MarkFile(saved));
                    File.Delete(saved);
                }
                to.Say(restored > 0 ? "The original item descriptions are back." : "The item descriptions were already the original ones.");
            }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { to.Say("The original item descriptions could not be put back. " + e.Message); }
        }

        internal static IEnumerable<int[]> Numbers(string list) => File.ReadAllLines(list)
            .Where(l => l.Trim() != "" && l[0] != '#')
            .Select(l => l.Split(' ').Select(int.Parse).ToArray());

        /// <summary>Only changes ammunition that has the level we expect, so an unknown layout stays as it is.</summary>
        static void SetLevels(string file, string saved, string rel, Dictionary<int, int[]> levels, Reporter to)
        {
            var original = Original(file, saved);
            var made = (byte[])original.Clone();
            var done = 0;
            string odd = null;
            for (var at = 0; at + Record <= made.Length; at += Record)
            {
                int Number(int place) => Turn(made[at + place], 5) | Turn(made[at + place + 1], 5) << 8;
                if (!levels.TryGetValue(Number(0), out var level)) continue;
                var place = LevelAt.FirstOrDefault(p => Number(p) == level[1] && Number(p + 2) == Ammunition);
                if (place == 0) { odd = odd ?? $" Item {level[0]} looks different: {string.Join(" ", Enumerable.Range(0, 16).Select(i => Number(2 * i)))}"; continue; }
                made[at + place] = Turn((byte)level[2], 3);
                done++;
            }
            var same = made.SequenceEqual(File.ReadAllBytes(file));
            to.Say($"  {rel}: {done} of {levels.Count} jugs have the run's level{(same && done > 0 ? " already" : "")}.{odd}");
            if (done > 0 && !same) Store(file, saved, original, made);
        }

        static Dictionary<int, Line> Read(string list) => Numbers(list)
            .Where(n => n.Length >= 5)
            .ToDictionary(n => n[0], n => new Line { Low = n[1], High = n[2], First = n[3], Last = n[4] });

        static int ApplyTo(string file, string saved, Dictionary<int, Line> lines, ref int found, Reporter to)
        {
            var original = Original(file, saved);
            var made = (byte[])original.Clone();
            if (made.Length % Record != 0) { to.Say(Failed + file + " is not laid out as expected."); return 0; }

            int done = 0, odd = 0;
            string why = null;
            for (var at = 0; at < made.Length; at += Record)
            {
                var id = Turn(made[at], 5) | Turn(made[at + 1], 5) << 8;
                if (!lines.TryGetValue(id, out var line)) continue;
                var problem = Change(made, at, line);
                if (problem == null) done++;
                else { odd++; why = why ?? $"item {id}, {problem}"; }
            }
            found += done + odd;
            if (done + odd == 0) return 0;
            var same = made.SequenceEqual(File.ReadAllBytes(file));
            to.Say($"  {file.Substring(file.IndexOf("ROM", StringComparison.Ordinal))}: {done} show the run's defense{(same ? " already" : "")}, {odd} could not be changed.{(why == null ? "" : " The first one: " + why)}");
            if (done == 0 || same) return 0;
            Store(file, saved, original, made);
            return done;
        }

        /// <summary>The file as the game had it: from the backup if we made this one, or as it is, perhaps from a game update.</summary>
        internal static byte[] Original(string file, string saved)
        {
            var now = File.ReadAllBytes(file);
            return File.Exists(saved) && Marks(saved).Contains(Hash(now)) ? File.ReadAllBytes(saved) : now;
        }

        /// <summary>Puts a changed file into the game, and the original into the backup.</summary>
        internal static void Store(string file, string saved, byte[] original, byte[] made)
        {
            var marks = File.Exists(saved) ? Marks(saved) : new List<string>();
            var ours = marks.Contains(Hash(File.ReadAllBytes(file)));

            // In this order, a crash at any point leaves a file that the next start recognizes
            Directory.CreateDirectory(Path.GetDirectoryName(saved));
            if (!ours) { marks.Clear(); File.Delete(MarkFile(saved)); Write(saved, original); }
            marks.Add(Hash(made));
            Files.WriteSafely(MarkFile(saved), string.Join("\r\n", marks.Distinct()));
            Swap(file, made);
        }

        /// <summary>Changes the description of the item that starts there, or nothing if it doesn't look as expected. Returns what is wrong, or null.</summary>
        static string Change(byte[] data, int start, Line line)
        {
            var item = new byte[TextEnd];
            for (var i = 0; i < TextEnd; i++) item[i] = Turn(data[start + i], 5);

            var letters = FindDescription(item);
            if (letters < 0) return "no description found";
            var end = Array.IndexOf(item, (byte)0, letters);
            if (end < 0 || item.Skip(end).Any(b => b != 0)) return "something follows the description";          // It has to be the last text, to have room to grow

            var text = item.Skip(letters).Take(end - letters).ToArray();
            var english = Find(text, English);
            var number = english >= 0 ? english + English.Length : Find(text, Japanese) + Japanese.Length;
            var shown = "its description is: " + Encoding.ASCII.GetString(text).Replace('\n', ' ');
            if (english < 0 && number < Japanese.Length) return shown;
            var after = number;
            while (after < text.Length && text[after] >= '0' && text[after] <= '9') after++;
            if (after == number || Find(text, Wave, after) == after) return shown;

            var fresh = text.Take(number).Concat(Encoding.ASCII.GetBytes(line.Low.ToString())).Concat(Wave).Concat(Encoding.ASCII.GetBytes(line.High.ToString())).Concat(text.Skip(after)).ToList();
            var best = Encoding.ASCII.GetBytes($"\nOptimal Lv.{line.First}-{line.Last}");
            if (english >= 0 && letters + fresh.Count + best.Length < TextEnd) fresh.AddRange(best);
            if (letters + fresh.Count >= TextEnd) return "no room";

            fresh.CopyTo(item, letters);
            for (var i = letters; i < TextEnd; i++) data[start + i] = Turn(item[i], 3);
            return null;
        }

        /// <summary>Where the letters of the last text begin. The table of texts has their number (English 5, Japanese 2), then the place and kind of each.</summary>
        static int FindDescription(byte[] item)
        {
            for (var table = 0x20; table < 0x60; table += 4)
            {
                var count = BitConverter.ToInt32(item, table);
                if (count != 5 && count != 2 || BitConverter.ToInt32(item, table + 4) != 4 + 8 * count || BitConverter.ToInt32(item, table + 8) != 0) continue;
                var place = BitConverter.ToInt32(item, table + 4 + 8 * (count - 1));
                if (place < 4 + 8 * count || place > TextEnd - table - Head - 1 || BitConverter.ToInt32(item, table + 8 * count) != 0) return -1;
                var text = table + place;
                return BitConverter.ToInt32(item, text) == 1 && item.Skip(text + 4).Take(Head - 4).All(b => b == 0) ? text + Head : -1;
            }
            return -1;
        }

        static int Find(byte[] text, byte[] what, int from = 0)
        {
            for (var i = from; i + what.Length <= text.Length; i++)
                if (what.Select((b, k) => text[i + k] == b).All(same => same)) return i;
            return -1;
        }

        /// <summary>The game stores items with the bits of each byte turned: 5 to the right reads them, and 3 more makes it whole again.</summary>
        static byte Turn(byte value, int bits) => (byte)(value >> bits | value << (8 - bits));

        static string MarkFile(string saved) => saved + ".changed.txt";

        /// <summary>The hashes of the files we made from this backup.</summary>
        static List<string> Marks(string saved) => File.Exists(MarkFile(saved)) ? File.ReadAllLines(MarkFile(saved)).Where(l => l != "").ToList() : new List<string>();

        static string Hash(byte[] data) { using (var sha = SHA256.Create()) return BitConverter.ToString(sha.ComputeHash(data)).Replace("-", ""); }

        static void Write(string path, byte[] data)
        {
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            var temp = path + ".tmp";
            File.WriteAllBytes(temp, data);
            if (File.Exists(path)) File.Replace(temp, path, null); else File.Move(temp, path);
        }

        /// <summary>Replaces a file of the game. It keeps its date, so the launcher still sees when a game update has a newer one.</summary>
        static void Swap(string path, byte[] data)
        {
            var date = File.GetLastWriteTimeUtc(path);
            if ((File.GetAttributes(path) & FileAttributes.ReadOnly) != 0) File.SetAttributes(path, FileAttributes.Normal);
            Write(path, data);
            File.SetLastWriteTimeUtc(path, date);
        }
    }
}
