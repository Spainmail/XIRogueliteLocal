using System;
using System.IO;
using System.Linq;
using System.Text;

namespace Roguelite
{
    /// <summary>
    /// Ranks for the game's own trait list, such as "Defense Bonus II". The server can switch on 256 traits, of which the game names about 135.
    /// The others get the name of a trait with its rank, and the same icon. Which ones comes with the server, in launcher\trait_ranks.txt.
    /// </summary>
    static class TraitText
    {
        const string Names = "ROM/181/72.DAT", Data = "ROM/118/114.DAT";
        const int FirstTrait = 1536, FirstFree = 139, Known = FirstTrait + 4;       // Defense Bonus
        public static readonly string[] All = { Names, Data };

        // The game keeps the shots of Quick Draw waiting until level 40, because it counts their charges by the level.
        // With a timer of their own that never runs they can always be chosen, and the server still checks the charges.
        const int FirstShot = 512 + 125, Shots = 8, TimerAt = 8, QuickDraw = 195, NoTimer = 200;

        static readonly string[] Numerals = { "", "", " II", " III+" };       // The last one stands for every higher rank too

        class Rank { public int Trait, Number, Id; }

        public static void Apply(string ffxi, string server, string backup, Reporter to)
        {
            var list = Path.Combine(server, "launcher", "trait_ranks.txt");
            if (!File.Exists(list)) return;
            Rank[] ranks;
            try
            {
                ranks = ItemText.Numbers(list).Where(n => n.Length >= 3 && n[2] >= FirstFree && n[2] < 256 && n[1] < Numerals.Length).Select(n => new Rank { Trait = n[0], Number = n[1], Id = n[2] }).ToArray();
            }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException || e is FormatException) { to.Say("The ranks of traits could not be read. " + e.Message); return; }
            Try(ffxi, backup, Names, file => SetNames(file, ranks), ranks.Length, to);
            var shots = 0;
            Try(ffxi, backup, Data, file => SetData(file, ranks, out shots), ranks.Length, to);
            to.Say($"  {Data}: {shots} of {Shots} Quick Draw shots can be used early.");
        }

        static void Try(string ffxi, string backup, string rel, Func<byte[], byte[]> change, int count, Reporter to)
        {
            try
            {
                string file = Files.Inside(ffxi, rel), saved = Files.Inside(backup, rel);
                var original = ItemText.Original(file, saved);
                var made = change((byte[])original.Clone());
                if (!made.SequenceEqual(File.ReadAllBytes(file))) ItemText.Store(file, saved, original, made);
                to.Say($"  {rel}: {count} ranks of traits are in the game.");
            }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException || e is FormatException || e is ArgumentException || e is IndexOutOfRangeException) { to.Say($"The ranks of traits could not be written to {rel}, so the game doesn't name them. {e.Message}"); }
        }

        /// <summary>
        /// A list of texts: a head of 64 bytes, then either the place and length of each entry or entries of one size.
        /// An entry has its number of fields, the place and kind of each, and 28 bytes before the letters. Everything after the head can be stored inverted.
        /// </summary>
        static byte[] SetNames(byte[] file, Rank[] ranks)
        {
            if (Encoding.ASCII.GetString(file, 0, 5) != "d_msg") throw new FormatException("It is not a list of texts.");
            int head = BitConverter.ToInt32(file, 24), table = BitConverter.ToInt32(file, 28), size = BitConverter.ToInt32(file, 32), count = BitConverter.ToInt32(file, 40);
            if (head != 64 || count <= FirstTrait + 255 || table != (size == 0 ? count * 8 : 0)) throw new FormatException($"Unknown layout: head {head}, table {table}, size {size}, count {count}.");
            if (file[10] != 0) for (var i = head; i < file.Length; i++) file[i] = (byte)~file[i];

            var data = head + table;
            var entries = Enumerable.Range(0, count).Select(i =>
            {
                var place = size == 0 ? BitConverter.ToInt32(file, head + i * 8) : i * size;
                var length = size == 0 ? BitConverter.ToInt32(file, head + i * 8 + 4) : size;
                var entry = new byte[length];
                Array.Copy(file, data + place, entry, 0, length);
                return entry;
            }).ToArray();

            int Letters(byte[] entry) => BitConverter.ToInt32(entry, 4) + 28;
            string Name(byte[] entry) => Encoding.ASCII.GetString(entry, Letters(entry), entry.Length - Letters(entry)).TrimEnd('\0');
            if (Name(entries[Known]) != "Defense Bonus") throw new FormatException("Trait 4 is \"" + Name(entries[Known]) + "\".");
            foreach (var one in ranks)
            {
                var model = entries[FirstTrait + one.Trait];
                var name = Name(model) + Numerals[one.Number];
                var bytes = model.Take(Letters(model)).Concat(Encoding.ASCII.GetBytes(name)).ToArray();
                if (size != 0 && bytes.Length == size && name.EndsWith("+")) bytes = bytes.Take(size - 1).ToArray();       // better without the + than without a name
                var length = size == 0 ? bytes.Length / 4 * 4 + 4 : size;
                if (bytes.Length >= length) throw new FormatException($"There is no room for \"{name}\" in {size} bytes.");
                Array.Resize(ref bytes, length);
                entries[FirstTrait + one.Id] = bytes;
            }

            var made = new MemoryStream();
            made.Write(file, 0, head);
            var at = 0;
            if (size == 0)
                foreach (var entry in entries)
                {
                    made.Write(BitConverter.GetBytes(at), 0, 4);
                    made.Write(BitConverter.GetBytes(entry.Length), 0, 4);
                    at += entry.Length;
                }
            foreach (var entry in entries) made.Write(entry, 0, entry.Length);
            var all = made.ToArray();
            BitConverter.GetBytes(all.Length).CopyTo(all, 20);
            BitConverter.GetBytes(all.Length - data).CopyTo(all, 36);
            if (all[10] != 0) for (var i = head; i < all.Length; i++) all[i] = (byte)~all[i];
            return all;
        }

        /// <summary>The icon and kind of each ability and trait: 48 bytes in the block of kind 0x53, at the place of its number.</summary>
        static byte[] SetData(byte[] file, Rank[] ranks, out int shots)
        {
            shots = 0;
            const int Record = 0x30;
            for (var at = 0; at + 16 <= file.Length;)
            {
                var head = BitConverter.ToInt32(file, at + 4);
                var size = head >> 3 & ~0xF;
                if (size < 16) break;
                if ((head & 0x7F) == 0x53)
                {
                    var first = at + 16;
                    byte[] Data(int number) => Turn(file.Skip(first + number * Record).Take(Record).ToArray(), true);
                    if (size - 16 < (FirstTrait + 256) * Record || BitConverter.ToInt16(Data(Known), 0) != Known) throw new FormatException("Trait 4 is not at its place.");
                    foreach (var one in ranks)
                    {
                        var data = Data(FirstTrait + one.Trait);
                        BitConverter.GetBytes((short)(FirstTrait + one.Id)).CopyTo(data, 0);
                        Turn(data, false).CopyTo(file, first + (FirstTrait + one.Id) * Record);
                    }
                    for (var number = FirstShot; number < FirstShot + Shots; number++)
                    {
                        var data = Data(number);
                        if (BitConverter.ToInt16(data, 0) != number || BitConverter.ToInt16(data, TimerAt) != QuickDraw) continue;
                        BitConverter.GetBytes((short)NoTimer).CopyTo(data, TimerAt);
                        Turn(data, false).CopyTo(file, first + number * Record);
                        shots++;
                    }
                    return file;
                }
                at += size;
            }
            throw new FormatException("The abilities were not found.");
        }

        /// <summary>The bits of a record are turned by a number that comes from three of its bytes, which stay as they are.</summary>
        static byte[] Turn(byte[] record, bool read)
        {
            int Bits(byte b) => Enumerable.Range(0, 8).Count(i => (b >> i & 1) != 0);
            var turn = new[] { 7, 1, 6, 2, 5 }[Math.Abs(Bits(record[2]) - Bits(record[11]) + Bits(record[12])) % 5];
            if (!read) turn = 8 - turn;
            for (var i = 0; i < record.Length; i++)
                if (i != 2 && i != 11 && i != 12) record[i] = (byte)(record[i] >> turn | record[i] << (8 - turn));
            return record;
        }
    }
}
