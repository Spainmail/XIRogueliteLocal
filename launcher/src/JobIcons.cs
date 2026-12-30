using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;

namespace Roguelite
{
    /// <summary>
    /// The picture of each job is the icon of its artifact hat, read from the player's own game at every start. The launcher brings no pictures of the game.
    /// Without them, for example after a game update with another layout, the pages show only the names.
    /// </summary>
    static class JobIcons
    {
        const int Record = 0x1400, Icon = 0x280;              // Each item has its data and text, then the size of its icon and the icon

        /// <summary>In place of a job: Maat's Cap, for the merits.</summary>
        public const int Merits = 23;

        // In the order of the jobs, from Warrior to Rune Fencer, and then Maat's Cap
        static readonly int[] Hats =
        {
            12511, 12512, 13855, 13856, 12513, 12514, 12515, 12516, 12517, 13857, 12518,
            13868, 13869, 12519, 12520, 15265, 15266, 15267, 16138, 16140, 27786, 27787, 15194,
        };

        static readonly string[] Armor = { "ROM/118/109.DAT", "ROM/286/73.DAT" };
        static Dictionary<int, Bitmap> all = new Dictionary<int, Bitmap>();
        static string from;

        /// <summary>The icon of a job, 32 by 32, or null.</summary>
        public static Bitmap Of(int job) => all.TryGetValue(job, out var icon) ? icon : null;

        public static void Load(string ffxi, Reporter to)
        {
            if (from == ffxi) return;
            from = ffxi;
            var found = new Dictionary<int, Bitmap>();
            string problem = null;
            foreach (var rel in Armor)
            {
                try
                {
                    var file = File.ReadAllBytes(Files.Inside(ffxi, rel));
                    for (var at = 0; at + Record <= file.Length; at += Record)
                    {
                        var id = Turn(file[at]) | Turn(file[at + 1]) << 8;
                        var job = Array.IndexOf(Hats, id) + 1;
                        if (job == 0 || found.ContainsKey(job)) continue;
                        try { found[job] = Draw(file.Skip(at + Icon).Take(Record - Icon).Select(Turn).ToArray()); }
                        catch (Exception e) when (e is FormatException || e is ArgumentException || e is IndexOutOfRangeException) { problem = problem ?? $"Item {id}: {e.Message}"; }
                    }
                }
                catch (Exception e) when (e is IOException || e is UnauthorizedAccessException || e is ArgumentException || e is PlayerException) { problem = problem ?? rel + ": " + e.Message; }
            }
            all = found;
            to.Say($"Job icons: {found.Count} of {Hats.Length} read from the game.{(problem == null ? "" : " " + problem)}");
            to.Say("Ready.");
        }

        /// <summary>A size, a kind, 16 letters and a bitmap head of 40 bytes. Then 256 colors and a byte for each dot, or a color for each dot. The lowest line comes first.</summary>
        static Bitmap Draw(byte[] data)
        {
            const int Head = 4 + 1 + 16;
            int kind = data[4], width = BitConverter.ToInt32(data, Head + 4), height = BitConverter.ToInt32(data, Head + 8), bits = BitConverter.ToInt16(data, Head + 14);
            if (kind != 0x91 && kind != 0xB1 || BitConverter.ToInt32(data, Head) != 40 || width != 32 || height != 32 || bits != 8 && bits != 32) throw new FormatException($"Unknown icon, kind {kind:X2}, {width}x{height}, {bits} bits.");

            var colors = Head + 40 + (kind == 0xB1 ? 4 : 0);
            var icon = new Bitmap(width, height, System.Drawing.Imaging.PixelFormat.Format32bppArgb);
            for (var i = 0; i < width * height; i++)
            {
                var at = colors + 4 * (bits == 8 ? data[colors + 4 * 256 + i] : i);
                icon.SetPixel(i % width, height - 1 - i / width, Color.FromArgb(Math.Min(255, data[at + 3] * 2), data[at + 2], data[at + 1], data[at]));      // 128 is solid
            }
            return icon;
        }

        static byte Turn(byte value) => (byte)(value >> 5 | value << 3);
    }
}
