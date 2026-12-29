using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;

namespace Roguelite
{
    /// <summary>
    /// The macros of each job. The game only knows one set of files for each character, so the launcher keeps a copy for each job in macros\,
    /// puts the right one in place before the game starts, and takes it back afterwards. The files themselves are never changed.
    /// </summary>
    public class Macros
    {
        public class Macro { public string Key, Name; public List<string> Lines; }
        public class Set { public int Book, Number; public string BookName = ""; public List<Macro> Macros; }

        const int Header = 24, MacroSize = 380, LineSize = 61, NameSize = 10, TitleSize = 16, TitlesPerFile = 20;
        static readonly Regex Ours = new Regex(@"^mcr(\d{0,3}\.dat|(_\d)?\.ttl)$", RegexOptions.IgnoreCase);
        static readonly Encoding Japanese = Encoding.GetEncoding(932);
        readonly Install install;

        public Macros(Install install) { this.install = install; }

        string Kept(string job) => install.At("macros", job);
        static IEnumerable<string> Files(string folder) => Directory.Exists(folder) ? Directory.GetFiles(folder).Where(f => Ours.IsMatch(Path.GetFileName(f))) : Enumerable.Empty<string>();

        /// <summary>The game's folder of this character. It is named after the character's number, in hexadecimal.</summary>
        string Folder(long character)
        {
            var user = Path.Combine(install.Config.FfxiDir, "USER");
            return !Directory.Exists(user) ? null : Directory.GetDirectories(user).FirstOrDefault(d => long.TryParse(Path.GetFileName(d), NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture, out var id) && id == character);
        }

        /// <summary>Before the game starts.</summary>
        public void Load(long character, string job, Reporter to)
        {
            if (install.Config.MacroCharacter != character) install.Config.MacroJob = Files(Kept(job)).Any() ? "before-" + character.ToString("x") : job;   // whatever is there now was never kept
            if (install.Config.MacroJob != "") Keep(character, to);   // also when the launcher was closed before it could
            install.Config.MacroCharacter = character;
            install.Config.MacroJob = job;
            install.Save();
            var folder = Folder(character);
            if (folder == null) { if (Files(Kept(job)).Any()) to.Say("The game has no folder for your character yet, so its macros come back at the next start."); return; }
            foreach (var file in Files(folder).ToList()) File.Delete(file);
            foreach (var file in Files(Kept(job))) File.Copy(file, Path.Combine(folder, Path.GetFileName(file)), true);
        }

        /// <summary>After the game was closed.</summary>
        public void Keep(long character, Reporter to)
        {
            var job = install.Config.MacroJob;
            if (job == "") return;
            var folder = Folder(character);
            var files = folder == null ? new List<string>() : Files(folder).ToList();
            if (files.Count == 0)
            {
                var user = Path.Combine(install.Config.FfxiDir, "USER");
                to.Say($"No macros were found for character {character:x}. Folders there: " + (Directory.Exists(user) ? string.Join(", ", Directory.GetDirectories(user).Select(Path.GetFileName)) : "none"));
                return;
            }
            Directory.CreateDirectory(Kept(job));
            foreach (var old in Files(Kept(job)).Where(f => !files.Any(n => Path.GetFileName(n).Equals(Path.GetFileName(f), StringComparison.OrdinalIgnoreCase))).ToList()) File.Delete(old);
            foreach (var file in files) File.Copy(file, Path.Combine(Kept(job), Path.GetFileName(file)), true);
            install.Config.MacroJob = "";
            install.Save();
        }

        // ---- reading ----
        /// <summary>Every set of a job that has something in it, in the game's order.</summary>
        public List<Set> Read(string job)
        {
            var sets = new List<Set>();
            foreach (var file in Files(Kept(job)).Where(f => f.EndsWith(".dat", StringComparison.OrdinalIgnoreCase)))
            {
                var data = File.ReadAllBytes(file);
                if (data.Length != Header + 20 * MacroSize) continue;
                var number = Path.GetFileNameWithoutExtension(file).Substring(3);
                var index = number == "" ? 0 : int.Parse(number);
                var macros = Enumerable.Range(0, 20).Select(i =>
                {
                    var at = Header + i * MacroSize + 4;
                    var lines = Enumerable.Range(0, 6).Select(l => Text(data, at + l * LineSize, LineSize)).ToList();
                    while (lines.Count > 0 && lines[lines.Count - 1] == "") lines.RemoveAt(lines.Count - 1);
                    return new Macro { Key = (i < 10 ? "Ctrl " : "Alt ") + (i + 1) % 10, Name = Text(data, at + 6 * LineSize, NameSize), Lines = lines };
                }).Where(m => m.Name != "" || m.Lines.Count > 0).ToList();
                if (macros.Count > 0) sets.Add(new Set { Book = index / 10 + 1, Number = index % 10 + 1, Macros = macros, BookName = Title(job, index / 10) });
            }
            return sets.OrderBy(s => s.Book).ThenBy(s => s.Number).ToList();
        }

        string Title(string job, int book)
        {
            var file = Path.Combine(Kept(job), book < TitlesPerFile ? "mcr.ttl" : "mcr_2.ttl");
            var data = File.Exists(file) ? File.ReadAllBytes(file) : new byte[0];
            var at = Header + book % TitlesPerFile * TitleSize;
            return data.Length < at + TitleSize ? "" : Text(data, at, TitleSize);
        }

        /// <summary>The game's text: Shift-JIS, with auto-translated phrases as six bytes from FD to FD.</summary>
        static string Text(byte[] data, int at, int size)
        {
            var text = new StringBuilder();
            var plain = new List<byte>();
            void Flush() { text.Append(Japanese.GetString(plain.ToArray())); plain.Clear(); }
            for (var i = at; i < at + size && data[i] != 0; i++)
            {
                if (data[i] == 0xFD && i + 5 < at + size && data[i + 5] == 0xFD) { Flush(); text.Append("{phrase}"); i += 5; }
                else if (data[i] == 0xEF && i + 1 < at + size && data[i + 1] >= 0x1F && data[i + 1] <= 0x28) { Flush(); i++; }
                else
                {
                    plain.Add(data[i]);
                    var pair = data[i] >= 0x81 && data[i] <= 0x9F || data[i] >= 0xE0 && data[i] <= 0xFC;
                    if (pair && i + 1 < at + size && data[i + 1] != 0) plain.Add(data[++i]);
                }
            }
            Flush();
            return text.ToString();
        }
    }
}
