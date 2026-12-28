using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;

namespace Roguelite
{
    /// <summary>One companion as chosen here. The server makes the character for it when the player logs in.</summary>
    public class Companion
    {
        public static readonly string[] Races = { "Hume, male", "Hume, female", "Elvaan, male", "Elvaan, female", "Tarutaru, male", "Tarutaru, female", "Mithra", "Galka" };
        public static readonly string[] Faces = Enumerable.Range(0, 16).Select(i => $"{i / 2 + 1}{(i % 2 == 0 ? "A" : "B")}").ToArray();   // as character creation names them

        public int Id, Race = 1, Face, Job = 1;               // Race counts from 1
        public int Position;                                  // 0 stays home, 1 to 5 is the order in the party
        public long Character;                                // 0 until the server has made it
        public string Name = "";
    }

    /// <summary>Everyone who can come along, kept in the world's database. Only changes while the world is stopped, because the server reads it at login.</summary>
    public class Party
    {
        const int Me = Database.Account;
        public const int Most = 10;

        readonly Database database;
        readonly Progress progress;
        readonly Func<bool> running;
        public List<Companion> All { get; private set; } = new List<Companion>();
        public bool Supported { get; private set; }           // false: the server is from before this table

        public Party(Database database, Progress progress, Func<bool> running) { this.database = database; this.progress = progress; this.running = running; }

        public bool Locked => running();
        /// <summary>The player included.</summary>
        public int Size { get { var upgrade = progress.Rules.MeritUpgrades.FirstOrDefault(u => u.id == "party_size"); return upgrade == null ? 3 : upgrade.start + upgrade.perRank * progress.Rank(upgrade); } }
        public int Along => All.Count(c => c.Position > 0);
        public bool Full => Along >= Size - 1;
        public IEnumerable<Job> Jobs => progress.Rules.Jobs.Where(progress.Unlocked);

        public void Read()
        {
            Supported = database.Query("SHOW TABLES LIKE 'roguelite\\_party';") != "";
            if (!Supported) return;
            if (!Locked) Match();
            Load();
        }

        void Load()
        {
            All = database.Query($"SELECT id, name, race, face, job, position, charid FROM roguelite_party WHERE accid = {Me} ORDER BY position = 0, position, id;")
                .Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries).Select(line => line.Split('\t'))
                .Select(p => new Companion { Id = int.Parse(p[0]), Name = p[1], Race = int.Parse(p[2]), Face = int.Parse(p[3]), Job = int.Parse(p[4]), Position = int.Parse(p[5]), Character = long.Parse(p[6]) }).ToList();
        }

        /// <summary>Brings the list in line with the characters: some were made in the game, and some went away with their player's character.</summary>
        void Match()
        {
            database.Query($@"
UPDATE roguelite_party AS p LEFT JOIN char_companions AS c ON c.charid = p.charid SET p.charid = 0 WHERE p.accid = {Me} AND p.charid <> 0 AND c.charid IS NULL;
UPDATE roguelite_party AS p INNER JOIN chars AS c ON c.charname = p.name INNER JOIN char_companions AS m ON m.charid = c.charid SET p.charid = c.charid WHERE p.accid = {Me} AND p.charid = 0;
INSERT INTO roguelite_party (accid, name, race, face, job, charid)
SELECT {Me}, c.charname, l.race, l.face, s.mjob, c.charid FROM char_companions AS m
INNER JOIN chars AS o ON o.charid = m.ownerid AND o.accid = {Me}
INNER JOIN chars AS c ON c.charid = m.charid INNER JOIN char_look AS l ON l.charid = c.charid INNER JOIN char_stats AS s ON s.charid = c.charid
WHERE NOT EXISTS (SELECT 1 FROM roguelite_party AS p WHERE p.charid = c.charid OR p.name = c.charname) ORDER BY c.charid;");
        }

        void Check()
        {
            if (Locked) throw new PlayerException("Close the game first. The party can only change while the world is stopped.");
            Load();
        }

        Companion Current(Companion one) => All.FirstOrDefault(c => c.Id == one.Id) ?? throw new PlayerException("This companion is gone. Open the PARTY page again.");

        /// <summary>Adds a new companion (Id 0) or changes one.</summary>
        public void Save(Companion one)
        {
            Check();
            if (Jobs.All(j => j.id != one.Job)) throw new PlayerException("This job is not unlocked yet.");
            if (one.Id != 0 && Current(one).Character != 0)   // the server only follows a new job
            {
                database.Query($"UPDATE roguelite_party SET job = {one.Job} WHERE id = {one.Id};");
                Load();
                return;
            }
            var name = one.Name.Trim();
            if (!Regex.IsMatch(name, "^[A-Za-z]{3,15}$")) throw new PlayerException("A name has 3 to 15 letters, without spaces or accents.");
            name = name.Substring(0, 1).ToUpperInvariant() + name.Substring(1).ToLowerInvariant();
            if (database.Query($"SELECT (SELECT COUNT(*) FROM chars WHERE charname = {Database.Text(name)}) + (SELECT COUNT(*) FROM roguelite_party WHERE name = {Database.Text(name)} AND id <> {one.Id});") != "0")
                throw new PlayerException("Someone is already named " + name + ".");
            if (one.Id == 0)
            {
                if (All.Count >= Most) throw new PlayerException($"You can have {Most} companions. Delete one first.");
                database.Query($"INSERT INTO roguelite_party (accid, name, race, face, job, position) VALUES ({Me}, {Database.Text(name)}, {one.Race}, {one.Face}, {one.Job}, {(Full ? 0 : NextPosition)});");
            }
            else database.Query($"UPDATE roguelite_party SET name = {Database.Text(name)}, race = {one.Race}, face = {one.Face}, job = {one.Job} WHERE id = {one.Id};");
            Load();
            one.Name = name;
            one.Id = All.First(c => c.Name == name).Id;
        }

        int NextPosition => Enumerable.Range(1, 5).First(i => All.All(c => c.Position != i));

        public void Move(Companion one, bool along)
        {
            Check();
            one = Current(one);
            if (along == one.Position > 0) return;
            if (along && Full) throw new PlayerException($"Your party is full: {Size} with you included. Leave someone at home, or purchase Party size on the UPGRADES page.");
            database.Query($"UPDATE roguelite_party SET position = {(along ? NextPosition : 0)} WHERE id = {one.Id};");
            Load();
        }

        /// <summary>After a reset: who no longer fits stays home, and who has a locked job goes back to the first one.</summary>
        public void Shrink()
        {
            if (!Supported) return;
            Check();
            var jobs = Jobs.Select(j => j.id).OrderBy(id => id).ToList();
            foreach (var one in All.Where(c => !jobs.Contains(c.Job))) database.Query($"UPDATE roguelite_party SET job = {jobs[0]} WHERE id = {one.Id};");
            foreach (var one in All.Where(c => c.Position > 0).Skip(Size - 1)) database.Query($"UPDATE roguelite_party SET position = 0 WHERE id = {one.Id};");
            Load();
        }

        public void Delete(Companion one)
        {
            Check();
            one = Current(one);
            // triggers on accounts and chars remove the rest of the character, so the statements cannot join those tables
            var character = one.Character == 0 ? "" : $@"
SET @charid = (SELECT charid FROM char_companions WHERE charid = {one.Character});
SET @accid = (SELECT accid FROM chars WHERE charid = @charid);
DELETE FROM accounts WHERE id = @accid AND login LIKE 'CMP\_%';
DELETE FROM chars WHERE charid = @charid;";
            database.Query($"START TRANSACTION;{character} DELETE FROM roguelite_party WHERE id = {one.Id}; COMMIT;");
            Load();
        }
    }
}
