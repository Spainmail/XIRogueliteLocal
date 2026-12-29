using System;
using System.IO;
using System.Linq;
using System.Text;

namespace Roguelite
{
    /// <summary>
    /// A test: can the game's own trait list show ranks, such as "Defense Bonus II"? Its names are in one file, and the server can switch on 256 traits,
    /// of which the game names about 135. This names four of the free ones. The run window's add-on switches them on, with /roguelite traits.
    /// Two of them also get the data that real traits have, to see whether the list needs it.
    /// </summary>
    static class TraitText
    {
        const string Names = "ROM/181/72.DAT", Data = "ROM/118/114.DAT";
        const int FirstTrait = 1536, Model = FirstTrait + 4;       // Defense Bonus
        public static readonly string[] All = { Names, Data };

        static readonly (int Trait, string Name, bool WithData)[] Test =
        {
            (26, "Defense Bonus II", true), (27, "Defense Bonus III", false), (139, "Defense Bonus IV", true), (200, "Defense Bonus V", false),
        };

        public static void Apply(string ffxi, string backup, Reporter to)
        {
            Try(ffxi, backup, Names, SetNames, to);
            Try(ffxi, backup, Data, SetData, to);
        }

        static void Try(string ffxi, string backup, string rel, Func<byte[], byte[]> change, Reporter to)
        {
            try
            {
                string file = Files.Inside(ffxi, rel), saved = Files.Inside(backup, rel);
                var original = ItemText.Original(file, saved);
                var made = change((byte[])original.Clone());
                if (!made.SequenceEqual(File.ReadAllBytes(file))) ItemText.Store(file, saved, original, made);
                to.Say($"Trait test: {rel} is ready.");
            }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException || e is FormatException || e is ArgumentException || e is IndexOutOfRangeException) { to.Say($"Trait test: {rel} could not be changed. {e.Message}"); }
        }

        /// <summary>
        /// A list of texts: a head of 64 bytes, then either the place and length of each entry or entries of one size.
        /// An entry has its number of fields, the place and kind of each, and 28 bytes before the letters. Everything after the head can be stored inverted.
        /// </summary>
        static byte[] SetNames(byte[] file)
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

            var model = entries[Model];
            var text = BitConverter.ToInt32(model, 4) + 28;
            var name = Encoding.ASCII.GetString(model, text, model.Length - text).TrimEnd('\0');
            if (name != "Defense Bonus") throw new FormatException("Trait 4 is \"" + name + "\".");
            foreach (var one in Test)
            {
                var bytes = model.Take(text).Concat(Encoding.ASCII.GetBytes(one.Name)).ToArray();
                var length = size == 0 ? bytes.Length / 4 * 4 + 4 : size;
                if (bytes.Length >= length) throw new FormatException($"There is no room for \"{one.Name}\" in {size} bytes.");
                Array.Resize(ref bytes, length);
                entries[FirstTrait + one.Trait] = bytes;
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
        static byte[] SetData(byte[] file)
        {
            const int Record = 0x30;
            for (var at = 0; at + 16 <= file.Length;)
            {
                var head = BitConverter.ToInt32(file, at + 4);
                var size = head >> 3 & ~0xF;
                if (size < 16) break;
                if ((head & 0x7F) == 0x53)
                {
                    var first = at + 16;
                    var model = Turn(file.Skip(first + Model * Record).Take(Record).ToArray(), true);
                    if (size - 16 < (FirstTrait + 256) * Record || BitConverter.ToInt16(model, 0) != Model) throw new FormatException("Trait 4 is not at its place.");
                    foreach (var one in Test.Where(t => t.WithData))
                    {
                        BitConverter.GetBytes((short)(FirstTrait + one.Trait)).CopyTo(model, 0);
                        Turn((byte[])model.Clone(), false).CopyTo(file, first + (FirstTrait + one.Trait) * Record);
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
