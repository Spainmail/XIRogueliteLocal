using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;

namespace Roguelite
{
    /// <summary>data\roguelite\rules.json: prices and merit upgrades. The server's package brings it, so both sides read the same numbers.</summary>
    public class Rules
    {
        public class PriceStep { public int upToLevel, price; }
        public class NewJobPrice { public int first, step; }
        public class MeritUpgrade
        {
            public string id, name, text = "";
            public List<int> prices;
            public string effect, unit = "";                  // what a rank changes, for upgrades whose ranks have a number
            public int perRank, start;                        // start: the value without any rank, if it is not 0

            string At(int rank) => effect == null || rank == 0 && start == 0 ? "" : $" ({effect}{(start == 0 ? Bonus.Signed(perRank * rank) : (start + perRank * rank).ToString())}{unit})";

            public string Describe(int rank)
            {
                var first = effect == null ? text : $"{effect}{Bonus.Signed(perRank)}{unit} per rank.";
                if (prices.Count == 1) return first;
                return $"{first}\nCurrent rank: {rank}{At(rank)}\n" + (rank < prices.Count ? $"Next rank: {rank + 1}{At(rank + 1)}" : "This is the highest rank.");
            }
        }
        public class MeritGroup
        {
            public string name;
            public bool nextRun;                              // used up when a run starts, then sold again
            public List<MeritUpgrade> upgrades;
        }
        public int supportMaxLevel;
        public List<PriceStep> bonusPrices;
        public NewJobPrice newJob;
        public List<MeritGroup> meritGroups;
        [System.Web.Script.Serialization.ScriptIgnore] public List<Job> Jobs;    // the jobs that can be played
        [System.Web.Script.Serialization.ScriptIgnore] public List<Job> AllJobs; // and the ones that have no file yet

        static readonly string[] JobNames =                   // in the order of the game's job ids, from 1
        {
            "Warrior", "Monk", "White Mage", "Black Mage", "Red Mage", "Thief", "Paladin", "Dark Knight", "Beastmaster", "Bard", "Ranger",
            "Samurai", "Ninja", "Dragoon", "Summoner", "Blue Mage", "Corsair", "Puppetmaster", "Dancer", "Scholar", "Geomancer", "Rune Fencer"
        };

        [System.Web.Script.Serialization.ScriptIgnore] public IEnumerable<MeritUpgrade> MeritUpgrades => meritGroups.SelectMany(g => g.upgrades);
        public MeritGroup GroupOf(MeritUpgrade upgrade) => meritGroups.First(g => g.upgrades.Contains(upgrade));
        public int Price(Bonus bonus) => bonusPrices.First(p => bonus.level <= p.upToLevel).price;

        public static Rules Load(string server)
        {
            var folder = Path.Combine(server, "data", "roguelite");
            if (!File.Exists(Path.Combine(folder, "rules.json"))) throw new PlayerException("This server is too old for upgrades. Press Update server on the SETUP page.");
            var rules = Read<Rules>(Path.Combine(folder, "rules.json"));
            rules.Jobs = Directory.GetFiles(Path.Combine(folder, "jobs"), "*.json").Select(Read<Job>).OrderBy(j => j.id).ToList();
            foreach (var job in rules.Jobs) job.Check();
            rules.AllJobs = JobNames.Select((name, i) => rules.Jobs.FirstOrDefault(j => j.id == i + 1) ?? new Job { id = i + 1, name = name }).ToList();
            return rules;
        }

        static T Read<T>(string file)
        {
            try { return Json.Read<T>(File.ReadAllText(file)); }
            catch (Exception e) when (e is ArgumentException || e is InvalidOperationException) { throw new PlayerException(Path.GetFileName(file) + " in the server's data folder is damaged: " + e.Message, e); }
        }
    }

    /// <summary>One file of data\roguelite\jobs.</summary>
    public class Job
    {
        public string job, name;
        public int id;
        public bool starter;
        public Dictionary<string, string> about;              // what a bonus with this name does, in a sentence
        public List<Skill> skills;
        public List<Ability> abilities;                       // learned for free at their level
        public List<Bonus> bonuses;

        public class Skill
        {
            public class Step { public string rank; public int price; }
            public string name, rank;
            public List<Step> steps;
            public string After(int steps) => steps == 0 ? rank : this.steps[steps - 1].rank;
        }

        public class Ability
        {
            public class Step { public int level, price; }
            public string name;
            public int level;
            public List<Step> steps;
            public int After(int steps) => steps == 0 ? level : this.steps[steps - 1].level;
        }

        public bool Playable => bonuses != null;              // false: its lists are not made yet

        public Bonus At(int level) => bonuses.FirstOrDefault(b => b.level == level);

        public void Check()
        {
            if (!bonuses.Select(b => b.level).SequenceEqual(Enumerable.Range(1, 75))) throw new PlayerException(name + "'s list needs one bonus for each level from 1 to 75, in order.");
            foreach (var bonus in bonuses)
            {
                if (bonus.Text == "") throw new PlayerException($"{name}'s bonus at level {bonus.level} is empty.");
                if (bonus.needs != 0 && (bonus.needs >= bonus.level || At(bonus.needs) == null)) throw new PlayerException($"{name}'s bonus at level {bonus.level} needs one that does not come before it.");
            }
        }
    }

    /// <summary>One level's entry: an ability, a trait, or numbers that add up.</summary>
    public class Bonus
    {
        public class Effect
        {
            public string name, unit = "";
            public int value;
            public string Text => name + " " + Signed(value) + unit;
        }

        public int level;
        public int needs;                                     // the level of the entry that must be bought first
        public string ability, trait;
        public string rank;                                   // the trait this is one more rank of
        public List<Effect> effects = new List<Effect>();
        public bool support = true;                           // false: it would do nothing on a support job

        public static string Signed(int value) => (value > 0 ? "+" : "") + value;
        public string Name => ability ?? trait ?? "";
        public string Text => ability != null ? ability + " (new ability)" : trait ?? string.Join(", ", effects.Select((e, i) => i > 0 && Topic(e) == Topic(effects[0]) ? e.Text.Substring(Topic(e).Length) : e.Text));

        /// <summary>The "Berserk": in front of what it changes, which a line with two changes says once.</summary>
        static string Topic(Effect effect) => effect.name.Contains(": ") ? effect.name.Substring(0, effect.name.IndexOf(": ") + 2) : "";
    }

    /// <summary>What the account owns: currencies, jobs and purchases. Kept in the world's database, where the server reads it and pays rewards.</summary>
    public class Progress
    {
        readonly Database database;
        public readonly Rules Rules;
        public Action<string> Bought = _ => { };              // told about each purchase
        public long Merits { get; private set; }
        readonly Dictionary<int, long> points = new Dictionary<int, long>();
        readonly HashSet<int> unlocked = new HashSet<int>();
        readonly HashSet<Tuple<int, int, bool>> bought = new HashSet<Tuple<int, int, bool>>();
        readonly Dictionary<string, int> ranks = new Dictionary<string, int>();
        readonly Dictionary<Tuple<int, string>, int> skills = new Dictionary<Tuple<int, string>, int>();
        readonly Dictionary<Tuple<int, string, bool>, int> abilities = new Dictionary<Tuple<int, string, bool>, int>();

        const int Me = Database.Account;

        public Progress(Database database, Rules rules) { this.database = database; Rules = rules; }

        public void Read()
        {
            if (database.Query("SHOW TABLES LIKE 'roguelite\\_%';").Split('\n').Length < 6) throw new PlayerException("The world's database has no tables for upgrades yet. If you built the server yourself, run tools\\dbtool.py update.");
            var answer = database.Query($@"
SELECT 'merits', merits, 0, 0 FROM roguelite_merits WHERE accid = {Me};
SELECT 'job', job, points, unlocked FROM roguelite_jobs WHERE accid = {Me};
SELECT 'bonus', job, level, support FROM roguelite_bonuses WHERE accid = {Me};
SELECT 'skill', job, skill, steps FROM roguelite_skills WHERE accid = {Me};
SELECT CONCAT('ability', support), job, ability, steps FROM roguelite_abilities WHERE accid = {Me};
SELECT 'upgrade', `upgrade`, `rank`, 0 FROM roguelite_upgrades WHERE accid = {Me};");
            Merits = 0;
            points.Clear(); unlocked.Clear(); bought.Clear(); ranks.Clear(); skills.Clear(); abilities.Clear();
            foreach (var line in answer.Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries))
            {
                var part = line.Split('\t');
                if (part[0] == "merits") Merits = long.Parse(part[1]);
                else if (part[0] == "job") { points[int.Parse(part[1])] = long.Parse(part[2]); if (part[3] == "1") unlocked.Add(int.Parse(part[1])); }
                else if (part[0] == "bonus") bought.Add(Tuple.Create(int.Parse(part[1]), int.Parse(part[2]), part[3] == "1"));
                else if (part[0] == "skill") skills[Tuple.Create(int.Parse(part[1]), part[2])] = int.Parse(part[3]);
                else if (part[0].StartsWith("ability")) abilities[Tuple.Create(int.Parse(part[1]), part[2], part[0] == "ability1")] = int.Parse(part[3]);
                else ranks[part[1]] = int.Parse(part[2]);
            }
        }

        // ---- reading ----
        public long Points(Job job) => points.TryGetValue(job.id, out var amount) ? amount : 0;
        public bool Unlocked(Job job) => job.starter || unlocked.Contains(job.id);
        /// <summary>Whether a master was beaten in a run, who teaches this job as a support job. The server saves it, see roguelite_masters.lua.</summary>
        public bool WonSupport(Job job) => ranks.ContainsKey("support_job_" + job.id);
        public bool Has(Job job, int level, bool support) => bought.Contains(Tuple.Create(job.id, level, support));
        public int Rank(Rules.MeritUpgrade upgrade) => ranks.TryGetValue(upgrade.id, out var rank) ? Math.Min(rank, upgrade.prices.Count) : 0;
        // never more than the data offers, in case a list got shorter in an update
        public int Steps(Job job, Job.Skill skill) => skills.TryGetValue(Tuple.Create(job.id, skill.name), out var steps) ? Math.Min(steps, skill.steps.Count) : 0;
        public int Steps(Job job, Job.Ability ability, bool support) => abilities.TryGetValue(Tuple.Create(job.id, ability.name, support), out var steps) ? Math.Min(steps, ability.steps.Count) : 0;
        public int NewJobPrice => Rules.newJob.first + Rules.newJob.step * Rules.Jobs.Count(j => !j.starter && unlocked.Contains(j.id));

        /// <summary>Why this bonus cannot be bought, apart from its price. Null: it can. "with" holds what is bought in the same go.</summary>
        public string Lock(Job job, Bonus bonus, bool support, ICollection<int> with = null)
        {
            if (!Unlocked(job)) return "Unlock " + job.name + " with merits first.";
            if (support && bonus.level > Rules.supportMaxLevel) return $"Only levels 1 to {Rules.supportMaxLevel} can work on a support job.";
            if (support && !bonus.support) return "Does nothing on a support job, because support jobs do not get this ability.";
            if (Has(job, bonus.level, support)) return "Already purchased.";
            if (support && !Has(job, bonus.level, false)) return "Purchase it for the main job first.";
            if (bonus.needs != 0 && !Has(job, bonus.needs, support) && (with == null || !with.Contains(bonus.needs)))
                return $"Needs {job.At(bonus.needs).Name.Split(':')[0]} (level {bonus.needs}){(support ? " for the support job" : "")}.";
            return null;
        }

        /// <summary>Of these bonuses, the ones that can be bought together now.</summary>
        public List<Bonus> Buyable(Job job, IEnumerable<Bonus> wanted, bool support)
        {
            var levels = new HashSet<int>();
            var list = new List<Bonus>();
            foreach (var bonus in wanted.OrderBy(b => b.level))   // what an entry needs always comes before it
                if (Lock(job, bonus, support, levels) == null) { levels.Add(bonus.level); list.Add(bonus); }
            return list;
        }

        // ---- buying ----
        /// <summary>Takes the price and records the purchase together, or does neither. The server may pay rewards at the same moment.</summary>
        void Take(string payment, string record, string shortage)
        {
            if (database.Query($"START TRANSACTION; {payment}; SET @paid = ROW_COUNT(); {record} COMMIT; SELECT @paid;") != "1") throw new PlayerException(shortage);
        }

        void PayPoints(Job job, int price, string record) => Take($"UPDATE roguelite_jobs SET points = points - {price} WHERE accid = {Me} AND job = {job.id} AND points >= {price}", record, $"Not enough {job.name} job points: this costs {price:N0}.");
        void PayMerits(int price, string record) => Take($"UPDATE roguelite_merits SET merits = merits - {price} WHERE accid = {Me} AND merits >= {price}", record, $"Not enough merits: this costs {price:N0}.");

        public void Buy(Job job, IEnumerable<Bonus> wanted, bool support)
        {
            Read();                                           // the server may have changed something since the page was drawn
            var list = Buyable(job, wanted, support);
            if (list.Count == 0) throw new PlayerException(wanted.Select(b => Lock(job, b, support)).FirstOrDefault(l => l != null) ?? "Nothing was chosen.");
            var price = list.Sum(Rules.Price);
            var record = string.Concat(list.Select(b => $"INSERT INTO roguelite_bonuses (accid, job, level, support) SELECT {Me}, {job.id}, {b.level}, {(support ? 1 : 0)} FROM DUAL WHERE @paid = 1;"));
            PayPoints(job, price, record);
            Read();
            foreach (var bonus in list) Bought($"{job.name} Lv.{bonus.level}{(support ? " as support job" : "")}: {bonus.Text}");
        }

        public void Buy(Job job, Job.Skill skill)
        {
            Read();
            var steps = Steps(job, skill);
            if (!Unlocked(job)) throw new PlayerException("Unlock " + job.name + " with merits first.");
            if (steps >= skill.steps.Count) throw new PlayerException(skill.name + " is already at its highest rank for " + job.name + ".");
            PayPoints(job, skill.steps[steps].price, $"INSERT INTO roguelite_skills (accid, job, skill, steps) SELECT {Me}, {job.id}, {Database.Text(skill.name)}, 1 FROM DUAL WHERE @paid = 1 ON DUPLICATE KEY UPDATE steps = {steps + 1};");
            Read();
            Bought($"{job.name}: {skill.name}, rank {skill.steps[steps].rank}");
        }

        /// <summary>Why the next step of this ability cannot be bought, apart from its price. Null: it can.</summary>
        public string Lock(Job job, Job.Ability ability, bool support)
        {
            var steps = Steps(job, ability, support);
            if (!Unlocked(job)) return "Unlock " + job.name + " with merits first.";
            if (ability.steps.Count == 0) return ability.name + " is there from level 1.";
            if (steps >= ability.steps.Count) return "Already as early as it can be.";
            if (support && steps >= Steps(job, ability, false)) return "Purchase it for the main job first.";
            return null;
        }

        public void Buy(Job job, Job.Ability ability, bool support)
        {
            Read();
            var why = Lock(job, ability, support);
            if (why != null) throw new PlayerException(why);
            var steps = Steps(job, ability, support);
            PayPoints(job, ability.steps[steps].price, $"INSERT INTO roguelite_abilities (accid, job, ability, support, steps) SELECT {Me}, {job.id}, {Database.Text(ability.name)}, {(support ? 1 : 0)}, 1 FROM DUAL WHERE @paid = 1 ON DUPLICATE KEY UPDATE steps = {steps + 1};");
            Read();
            Bought($"{job.name}{(support ? " as support job" : "")}: {ability.name} from level {ability.After(steps + 1)}");
        }

        public void Unlock(Job job)
        {
            Read();
            if (Unlocked(job)) throw new PlayerException(job.name + " is already unlocked.");
            PayMerits(NewJobPrice, $"INSERT INTO roguelite_jobs (accid, job, unlocked) SELECT {Me}, {job.id}, 1 FROM DUAL WHERE @paid = 1 ON DUPLICATE KEY UPDATE unlocked = 1;");
            Read();
            Bought("new job " + job.name);
        }

        /// <summary>Why the next rank cannot be bought, apart from its price. Null: it can.</summary>
        public string Lock(Rules.MeritUpgrade upgrade)
        {
            if (Rank(upgrade) < upgrade.prices.Count) return null;
            return Rules.GroupOf(upgrade).nextRun ? "Ready for your next run." : upgrade.prices.Count == 1 ? "Already purchased." : "This is at its highest rank.";
        }

        public void Buy(Rules.MeritUpgrade upgrade)
        {
            Read();
            var why = Lock(upgrade);
            if (why != null) throw new PlayerException(why);
            var rank = Rank(upgrade);
            PayMerits(upgrade.prices[rank], $"INSERT INTO roguelite_upgrades (accid, `upgrade`, `rank`) SELECT {Me}, {Database.Text(upgrade.id)}, 1 FROM DUAL WHERE @paid = 1 ON DUPLICATE KEY UPDATE `rank` = {rank + 1};");
            Read();
            Bought(upgrade.name + (upgrade.prices.Count > 1 ? " " + (rank + 1) : ""));
        }

        // ---- for trying things out, until runs pay rewards ----
        public void Give(int merits, int jobPoints)
        {
            database.Query($"INSERT INTO roguelite_merits (accid, merits) VALUES ({Me}, {merits}) ON DUPLICATE KEY UPDATE merits = merits + {merits};"
                + string.Concat(Rules.Jobs.Select(j => $"INSERT INTO roguelite_jobs (accid, job, points) VALUES ({Me}, {j.id}, {jobPoints}) ON DUPLICATE KEY UPDATE points = points + {jobPoints};")));
            Read();
        }

        /// <summary>Clears everything the account has earned, also in tables that only the server uses. The companions stay.</summary>
        public void Reset()
        {
            var tables = database.Query("SELECT table_name FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name LIKE 'roguelite\\_%' AND column_name = 'accid' AND table_name <> 'roguelite_party';")
                .Split(new[] { '\r', '\n' }, StringSplitOptions.RemoveEmptyEntries);
            database.Query("START TRANSACTION; " + string.Concat(tables.Select(t => $"DELETE FROM `{t}` WHERE accid = {Me}; ")) + "COMMIT;");
            Read();
        }

        // ---- totals ----
        public class Total { public string Name, Bought, All, Support; }

        /// <summary>Every bonus that adds up, with what is bought so far.</summary>
        public List<Total> Totals(Job job)
        {
            var numbers = job.bonuses.SelectMany(b => b.effects.Select(e => new { b, e })).GroupBy(x => x.e.name + "\t" + x.e.unit).Select(g =>
            {
                string Sum(Func<Bonus, bool> which) { var sum = g.Where(x => which(x.b)).Sum(x => x.e.value); return sum == 0 ? "-" : Bonus.Signed(sum) + g.First().e.unit; }
                return new Total { Name = g.First().e.name, Bought = Sum(b => Has(job, b.level, false)), All = Sum(b => true), Support = Sum(b => Has(job, b.level, true)) };
            });
            var ranked = job.bonuses.Where(b => b.rank != null).GroupBy(b => b.rank).Select(g =>
            {
                string Count(bool support) { var count = g.Count(b => Has(job, b.level, support)); return count == 0 ? "-" : "rank " + count; }
                return new Total { Name = g.Key, Bought = Count(false), All = "rank " + g.Count(), Support = Count(true) };
            });
            return numbers.Concat(ranked).ToList();
        }
    }
}
