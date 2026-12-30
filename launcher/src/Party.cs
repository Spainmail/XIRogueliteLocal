using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;

namespace Roguelite
{
    /// <summary>One member of the party as chosen here.</summary>
    public class Member
    {
        public static readonly string[] Races = { "Hume, male", "Hume, female", "Elvaan, male", "Elvaan, female", "Tarutaru, male", "Tarutaru, female", "Mithra", "Galka" };
        public static readonly string[] Faces = Enumerable.Range(0, 16).Select(i => $"{i / 2 + 1}{(i % 2 == 0 ? "A" : "B")}").ToArray();   // as character creation names them
        public static readonly string[] Sizes = { "Small", "Medium", "Large" };

        public int Id;                                        // the row in roguelite_party. 0: the player
        public int Race = 1, Face, Job = 1, SubJob;           // Race counts from 1. SubJob 0: none
        public int Position;                                  // 1 to 5 is the order in the party, 0 waits for a free place
        public long Character;                                // 0 until the server has made it
        public string Name = "";
    }

    /// <summary>
    /// The player and who comes along. The companions are kept in the world's database, where the server reads them at login, and
    /// the player's own character in launcher.json, because it is made anew for every start of the game. Only jobs change while the world runs, for the next run.
    /// </summary>
    public class Party
    {
        const int Me = Database.Account;
        const int Most = 6;
        const string Marker = "[Run]Character";               // a character variable: this is the one we make, never touch another
        const string NextJobs = "[Run]Jobs";                  // the same name as in scripts/globals/roguelite.lua: main job + 256 * support job
        const string StartRun = "[Run]Start";                 // the same name as in scripts/globals/roguelite.lua
        static readonly string[] Names = { "Aldwin", "Brisa", "Corvan", "Delmira", "Edric", "Fenna", "Garrick", "Hesper", "Ivo", "Junia" };
        static readonly string[] FirstJobs = { "WHM", "THF", "BLM", "RDM", "MNK", "WAR" };

        readonly Database database;
        readonly Progress progress;
        readonly Install install;
        readonly Func<bool> running;
        List<Member> companions = new List<Member>();
        public bool Supported { get; private set; }           // false: the server is from before this table

        public Party(Database database, Progress progress, Install install, Func<bool> running) { this.database = database; this.progress = progress; this.install = install; this.running = running; }

        Config Config => install.Config;
        public bool Locked => running();
        /// <summary>The player included.</summary>
        public int Size { get { var upgrade = progress.Rules.MeritUpgrades.FirstOrDefault(u => u.id == "party_size"); return upgrade == null ? 3 : Math.Min(Most, upgrade.start + upgrade.perRank * progress.Rank(upgrade)); } }
        public IEnumerable<Job> Jobs => progress.Rules.Jobs.Where(progress.Unlocked);
        public static string Upgrade(bool player) => player ? "support_job" : "companion_support_jobs";
        /// <summary>Whether support jobs were purchased, for the player or for everyone else.</summary>
        public bool Support(bool player) { var upgrade = progress.Rules.MeritUpgrades.FirstOrDefault(u => u.id == Upgrade(player)); return upgrade != null && progress.Rank(upgrade) > 0; }

        /// <summary>The support jobs to choose from: every unlocked job once support jobs were purchased, and those won from masters in a run.</summary>
        public IEnumerable<Job> SupportJobs(bool player) => progress.Rules.Jobs.Where(j => progress.WonSupport(j) || Support(player) && progress.Unlocked(j));

        public Member Player => new Member { Name = Config.MyName, Race = Config.MyRace, Face = Config.MyFace, Job = Config.MyJob, SubJob = Config.MySubJob };
        /// <summary>One for each place in the party. The first is the player, and null is a place that stays empty.</summary>
        public List<Member> Places => new[] { Player }.Concat(Enumerable.Range(1, Size - 1).Select(At)).ToList();
        Member At(int place) => companions.FirstOrDefault(c => c.Position == place);

        public void Read()
        {
            Supported = database.Query("SHOW TABLES LIKE 'roguelite\\_party';") != "" && database.Query("SHOW COLUMNS FROM roguelite_party LIKE 'subjob';") != "";
            if (!Supported) return;
            if (!Locked) Match();
            Load();
            if (!Locked) Tidy();
        }

        void Load()
        {
            companions = database.Query($"SELECT id, name, race, face, job, subjob, position, charid FROM roguelite_party WHERE accid = {Me} ORDER BY position = 0, position, id;")
                .Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries).Select(line => line.Split('\t'))
                .Select(p => new Member { Id = int.Parse(p[0]), Name = p[1], Race = int.Parse(p[2]), Face = int.Parse(p[3]), Job = int.Parse(p[4]), SubJob = int.Parse(p[5]), Position = int.Parse(p[6]), Character = long.Parse(p[7]) }).ToList();
        }

        /// <summary>Brings the list in line with the characters, some of which may have been made or removed in the game.</summary>
        void Match()
        {
            database.Query($@"
UPDATE roguelite_party AS p LEFT JOIN chars AS c ON c.charid = p.charid LEFT JOIN accounts AS a ON a.id = c.accid AND a.login LIKE 'CMP\_%' SET p.charid = 0 WHERE p.accid = {Me} AND p.charid <> 0 AND a.id IS NULL;
UPDATE roguelite_party AS p INNER JOIN chars AS c ON c.charname = p.name INNER JOIN char_companions AS m ON m.charid = c.charid SET p.charid = c.charid WHERE p.accid = {Me} AND p.charid = 0;");
        }

        /// <summary>Gives every place somebody, and takes away jobs that are not unlocked, which a reset of the progress can cause.</summary>
        void Tidy()
        {
            var jobs = Jobs.Select(j => j.id).ToList();
            var first = jobs.Min();
            if (!jobs.Contains(Config.MyJob)) Config.MyJob = first;
            if (!Allowed(true, Config.MyJob, Config.MySubJob)) Config.MySubJob = 0;
            if (Config.MyName == "" || Taken(Config.MyName, 0)) Config.MyName = FreeName("Adventurer");
            install.Save();
            foreach (var one in companions)
            {
                var job = jobs.Contains(one.Job) ? one.Job : first;
                var sub = Allowed(false, job, one.SubJob) ? one.SubJob : 0;
                if (job != one.Job || sub != one.SubJob) database.Query($"UPDATE roguelite_party SET job = {job}, subjob = {sub} WHERE id = {one.Id};");
            }
            for (var place = 1; place < Size; place++)
                if (At(place) == null && !Config.EmptyPlaces.Contains(place)) Fill(place, 0);
            Load();
        }

        bool Allowed(bool player, int job, int sub) => sub == 0 || sub != job && SupportJobs(player).Any(j => j.id == sub);

        /// <summary>Whoever waits for a place comes first, then somebody new.</summary>
        void Fill(int place, int job)
        {
            var waiting = companions.FirstOrDefault(c => c.Position == 0);
            if (waiting != null) database.Query($"UPDATE roguelite_party SET position = {place}{(job == 0 ? "" : $", job = {job}, subjob = 0")} WHERE id = {waiting.Id};");
            else
            {
                if (job == 0)
                {
                    var there = Places.Where(m => m != null).Select(m => m.Job).ToList();
                    job = FirstJobs.Select(name => Jobs.First(j => j.job == name).id).Where(id => !there.Contains(id)).DefaultIfEmpty(1).First();
                }
                var name = FreeName(Names[place - 1]);
                database.Query($"INSERT INTO roguelite_party (accid, name, race, face, job, position) VALUES ({Me}, {Database.Text(name)}, {(place * 3 - 1) % 8 + 1}, {AnyFace(name)}, {job}, {place});");
            }
            Load();
        }

        static int AnyFace(string name) => name.Sum(letter => letter) % 16;

        /// <summary>Whether somebody else has this name. Id 0: the player.</summary>
        bool Taken(string name, int id) =>
            id != 0 && string.Equals(name, Config.MyName, StringComparison.OrdinalIgnoreCase)
            || database.Query($@"SELECT (SELECT COUNT(*) FROM roguelite_party WHERE name = {Database.Text(name)} AND id <> {id})
+ (SELECT COUNT(*) FROM chars AS c WHERE c.charname = {Database.Text(name)} AND c.charid <> (SELECT COALESCE(MAX(p.charid), 0) FROM roguelite_party AS p WHERE p.id = {id})
AND NOT EXISTS (SELECT 1 FROM char_vars AS v WHERE v.charid = c.charid AND v.varname = '{Marker}'));") != "0";

        string FreeName(string wanted) => new[] { wanted }.Concat(Names).Concat(Enumerable.Range(0, 26).Select(i => wanted + (char)('a' + i))).First(n => !Taken(n, 0) && !string.Equals(n, Config.MyName, StringComparison.OrdinalIgnoreCase));

        // ---- changing ----
        Member Check(int place, bool whileOpen = false)
        {
            if (Locked && !whileOpen) throw new PlayerException("Close the game first. While it is open, only jobs can change.");
            if (place >= Size) throw new PlayerException("Your party has no place for this yet.");
            Load();
            return place == 0 ? Player : At(place);
        }

        Member Someone(int place, bool whileOpen = false) => Check(place, whileOpen) ?? throw new PlayerException("Nobody is in this place. Choose a job first.");

        public void SetName(int place, string name)
        {
            var one = Someone(place);
            name = (name ?? "").Trim();
            if (!Regex.IsMatch(name, "^[A-Za-z]{3,15}$")) throw new PlayerException("A name has 3 to 15 letters, without spaces or accents.");
            name = name.Substring(0, 1).ToUpperInvariant() + name.Substring(1).ToLowerInvariant();
            if (name == one.Name) return;
            if (Taken(name, one.Id)) throw new PlayerException("Someone is already named " + name + ".");
            if (place == 0) { Config.MyName = name; install.Save(); }
            else Remake(one, $"name = {Database.Text(name)}, face = {AnyFace(name)}");
        }

        public void SetRace(int place, int race)
        {
            var one = Someone(place);
            if (race < 1 || race > Member.Races.Length) throw new PlayerException("There is no such race.");
            if (race == one.Race) return;
            if (place == 0) { Config.MyRace = race; install.Save(); }
            else Remake(one, $"race = {race}");
        }

        /// <summary>The server reads this at the start of the next run, and then removes it. Without the world, the launch of the game does it all.</summary>
        void ForNextRun(int place)
        {
            if (!Locked) return;
            var one = place == 0 ? Player : At(place);
            var character = place == 0 ? Find() : one.Character == 0 ? "" : one.Character.ToString();
            if (character != "") database.Query($"REPLACE INTO char_vars (charid, varname, value, expiry) VALUES ({character}, '{NextJobs}', {one.Job + 256 * one.SubJob}, 0);");
        }

        /// <summary>Job 0 leaves the place empty.</summary>
        public void SetJob(int place, int job)
        {
            var one = Check(place, job != 0);
            if (Locked && one == null) throw new PlayerException("Close the game first. Nobody can join while it is open.");
            if (job != 0 && Jobs.All(j => j.id != job)) throw new PlayerException("This job is not unlocked yet.");
            if (place == 0)
            {
                if (job == 0) throw new PlayerException("You are always in your own party.");
                if (Config.MySubJob == job) Config.MySubJob = 0;
                Config.MyJob = job;
                install.Save();
                ForNextRun(0);
                return;
            }
            Config.EmptyPlaces.RemoveAll(p => p == place);
            if (job == 0) Config.EmptyPlaces.Add(place);
            install.Save();
            if (one == null) { if (job != 0) Fill(place, job); return; }
            database.Query(job == 0 ? $"UPDATE roguelite_party SET position = 0 WHERE id = {one.Id};" : $"UPDATE roguelite_party SET job = {job}, subjob = IF(subjob = {job}, 0, subjob) WHERE id = {one.Id};");
            Load();
            if (job != 0) ForNextRun(place);
        }

        public void SetSubJob(int place, int job)
        {
            var one = Someone(place, true);
            if (job != 0 && !SupportJobs(place == 0).Any()) throw new PlayerException("Support jobs " + (place == 0 ? "for yourself" : "for companions") + " are not purchased yet. They are on the UPGRADES page, under Merits.");
            if (!Allowed(place == 0, one.Job, job)) throw new PlayerException(job == one.Job ? "A support job has to be another job." : "This job is not unlocked yet.");
            if (place == 0) { Config.MySubJob = job; install.Save(); ForNextRun(0); return; }
            database.Query($"UPDATE roguelite_party SET subjob = {job} WHERE id = {one.Id};");
            Load();
            ForNextRun(place);
        }

        /// <summary>A character keeps its name and looks, so the old one goes and the server makes another.</summary>
        void Remake(Member one, string change)
        {
            // triggers on accounts and chars remove the rest of the character, so the statements cannot join those tables
            var character = one.Character == 0 ? "" : $@"
SET @accid = (SELECT accid FROM chars WHERE charid = {one.Character});
DELETE FROM accounts WHERE id = @accid AND login LIKE 'CMP\_%';";
            database.Query($"START TRANSACTION;{character} UPDATE roguelite_party SET {change}, charid = 0 WHERE id = {one.Id}; COMMIT;");
            Load();
        }

        // ---- the player's character ----
        string Find() => database.Query($"SELECT c.charid FROM chars AS c INNER JOIN char_vars AS v ON v.charid = c.charid AND v.varname = '{Marker}' WHERE c.accid = {Me} ORDER BY c.charid LIMIT 1;").Trim();

        /// <summary>
        /// Makes the player's character anew. It keeps its number, because the game keeps macros and settings in a folder named after it.
        /// The account's other characters stay as they are. Returns the place in the game's character list, from 0.
        /// </summary>
        public int MakePlayer(Reporter to)
        {
            var me = Player;
            var found = Find();
            if (found == "") database.Backup("before-first-character", to);
            var id = found != "" ? long.Parse(found) : long.Parse(database.Query("SELECT COALESCE(MAX(charid), 0) + 1 FROM chars;"));
            var unlocked = Jobs.Union(SupportJobs(true)).ToList();
            var bits = unlocked.Aggregate(SupportJobs(true).Any() ? 1 : 0, (all, j) => all | 1 << j.id);
            const string Home = "243, 192, 0, 2, 50";         // Ru'Lude Gardens, in front of the palace, away from the home points
            database.Query($@"START TRANSACTION;
DELETE FROM accounts_sessions WHERE charid = {id};
DELETE FROM char_vars WHERE varname = '{NextJobs}';
DELETE FROM chars WHERE charid = {id} AND accid = {Me};
INSERT INTO chars (charid, accid, charname, nation, pos_prevzone, pos_zone, pos_rot, pos_x, pos_y, pos_z, home_zone, home_rot, home_x, home_y, home_z) VALUES ({id}, {Me}, {Database.Text(me.Name)}, 0, 243, {Home}, {Home});
INSERT INTO char_look (charid, face, race, size) VALUES ({id}, {me.Face}, {me.Race}, {Config.MySize});
INSERT INTO char_stats (charid, mjob, sjob, mlvl, slvl, hp, mp) VALUES ({id}, {me.Job}, {me.SubJob}, 1, {(me.SubJob == 0 ? 0 : 1)}, 9999, 9999);
REPLACE INTO char_flags (charid) VALUES ({id});
UPDATE char_jobs SET unlocked = {bits}, genkai = 75, {string.Join(", ", unlocked.Select(j => $"`{j.job.ToLowerInvariant()}` = 1"))} WHERE charid = {id};
INSERT INTO char_vars (charid, varname, value) VALUES ({id}, '{Marker}', 1){(Config.StartRun ? $", ({id}, '{StartRun}', 1)" : "")};
COMMIT;");
            Character = id;
            if (Find() != id.ToString()) throw new PlayerException("Your character could not be made. The LOG page may say more.");
            return int.Parse(database.Query($"SELECT COUNT(*) FROM chars WHERE accid = {Me} AND charid < {id};"));
        }

        /// <summary>The number of the player's character, once it was made.</summary>
        public long Character { get; private set; }
    }
}
