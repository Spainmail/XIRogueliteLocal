using System;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

namespace Roguelite
{
    static class Program
    {
        [STAThread]
        static int Main(string[] args)
        {
            var here = Path.GetDirectoryName(System.Reflection.Assembly.GetExecutingAssembly().Location);
            if (args.Length > 0 && args[0] == "--cli") return Cli(here, args.Skip(1).ToArray());

            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);
            Application.ThreadException += (_, e) => Crash(here, e.Exception);
            AppDomain.CurrentDomain.UnhandledException += (_, e) => Crash(here, e.ExceptionObject as Exception);

            if (!File.Exists(Path.Combine(here, "launcher.json")))
            {
                var target = InstallForm.Ask(here);
                if (target == null) return 0;
                if (!string.Equals(target, here, StringComparison.OrdinalIgnoreCase)) return 0;     // it was started from its new folder
            }
            using (var one = new Mutex(true, "RogueliteLauncher-" + here.ToLowerInvariant().Replace('\\', '/'), out var first))
            {
                if (!first) { MessageBox.Show("The launcher is already open.", App.Name); return 0; }
                Application.Run(new MainForm(new World(new Install(here))));
                GC.KeepAlive(one);
            }
            return 0;
        }

        static void Crash(string here, Exception problem)
        {
            try { File.AppendAllText(Path.Combine(here, "launcher-error.log"), DateTime.Now + "\r\n" + problem + "\r\n\r\n"); } catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { }
            MessageBox.Show("Something went wrong in the launcher:\n\n" + problem?.Message + "\n\nDetails are in launcher-error.log.", App.Name);
        }

        /// <summary>The same work without a window, for the automated tests and for trying a server build.</summary>
        static int Cli(string here, string[] args)
        {
            var world = new World(new Install(Environment.GetEnvironmentVariable("ROGUELITE_ROOT") ?? here));
            var to = new Reporter { Say = Console.WriteLine };
            string Arg(int i) => args.Length > i ? args[i] : "";
            try
            {
                switch (Arg(0))
                {
                    case "setup": world.Setup(Arg(1), Arg(2) == "copy", Arg(3), to); break;
                    case "update": world.UpdateServer(Arg(1), to); break;
                    case "backup": world.Backup(to); break;
                    case "restore": world.Restore(Arg(1), to); break;
                    case "status": foreach (var step in world.Status()) Console.WriteLine($"{(step.Done ? "ok " : "-- ")} {step.Name}: {step.State}"); break;
                    case "addon": Console.WriteLine(string.Join(",", File.Exists(Arg(1)) ? world.Ashita.InstallZip(Arg(1), to) : Ashita.Catalog.Any(e => e.id == Arg(1)) ? world.Ashita.InstallEntry(Ashita.Catalog.First(e => e.id == Arg(1)), to) : world.Ashita.InstallAddress(Arg(1), to))); break;
                    case "addons": foreach (var e in world.Ashita.List()) Console.WriteLine($"{(e.On ? "x" : " ")} {(e.Installed ? "" : "(not installed) ")}{e.Name} {e.Version} - {e.Description}"); break;
                    case "ashita-newest": world.Ashita.Download(to, true); break;
                    case "world":                              // runs until Enter is pressed
                        try { world.StartWorld(to); Console.ReadLine(); } finally { world.StopWorld(to); }
                        break;
                    case "upgrades": case "give": case "unlock": case "buy": case "skill": case "ability": case "upgrade": case "reset-progress": case "party": Upgrades(world, args, to); break;
                    case "play": world.Play(to); break;
                    default: Console.WriteLine("setup <game folder> <copy|existing> [server.zip] | update [server.zip] | backup | restore <file> | status | addon <id, address or zip> | addons | ashita-newest | world | play | upgrades | give <merits> <job points> | unlock <job> | buy <job> <levels, like 1,2,9> [support] | skill <job> <name> | ability <job> <name> [support] | upgrade <id> | reset-progress | party [add <name> <race 1-8> <face 0-15> <job> | job <name> <job> | along <name> | home <name> | delete <name>]"); return 2;
                }
                return 0;
            }
            catch (PlayerException e) { Console.WriteLine("ERROR: " + e.Message); return 1; }
        }

        static void Upgrades(World world, string[] args, Reporter to)
        {
            try
            {
                world.OpenProgress(to);
                var mine = world.Progress;
                Job Find(string name) => mine.Rules.Jobs.FirstOrDefault(j => j.job == name.ToUpperInvariant()) ?? throw new PlayerException("There is no job " + name + ".");
                switch (args[0])
                {
                    case "give": mine.Give(int.Parse(args[1]), int.Parse(args[2])); break;
                    case "unlock": mine.Unlock(Find(args[1])); break;
                    case "buy": var job = Find(args[1]); mine.Buy(job, args[2].Split(',').Select(l => job.At(int.Parse(l))), args.Contains("support")); break;
                    case "skill": mine.Buy(Find(args[1]), Find(args[1]).skills.First(s => s.name == args[2])); break;
                    case "ability": mine.Buy(Find(args[1]), Find(args[1]).abilities.First(a => a.name == args[2]), args.Contains("support")); break;
                    case "upgrade": mine.Buy(mine.Rules.MeritUpgrades.First(u => u.id == args[1])); break;
                    case "reset-progress": world.ResetProgress(to); break;
                    case "party": Companions(world.Party, args.Skip(1).ToArray(), Find); return;
                }
                Console.WriteLine($"merits {mine.Merits}, next job {mine.NewJobPrice}, " + string.Join(", ", mine.Rules.MeritUpgrades.Where(u => mine.Rank(u) > 0).Select(u => u.id + " " + mine.Rank(u))));
                foreach (var one in mine.Rules.Jobs)
                    Console.WriteLine($"{one.job} {(mine.Unlocked(one) ? "unlocked" : "locked")} {mine.Points(one)} main [{string.Join(",", one.bonuses.Where(b => mine.Has(one, b.level, false)).Select(b => b.level))}] support [{string.Join(",", one.bonuses.Where(b => mine.Has(one, b.level, true)).Select(b => b.level))}] skills [{string.Join(",", one.skills.Where(s => mine.Steps(one, s) > 0).Select(s => s.name + " " + s.After(mine.Steps(one, s))))}] abilities [{string.Join(",", one.abilities.Where(a => mine.Steps(one, a, false) > 0).Select(a => $"{a.name} {a.After(mine.Steps(one, a, false))}/{a.After(mine.Steps(one, a, true))}"))}]");
            }
            finally { world.Database.Stop(); }
        }

        static void Companions(Party party, string[] args, Func<string, Job> find)
        {
            if (!party.Supported) throw new PlayerException("This server is too old for a party. Update it first.");
            Companion Who() => party.All.FirstOrDefault(c => c.Name == args[1]) ?? throw new PlayerException("There is no companion " + args[1] + ".");
            switch (args.FirstOrDefault())
            {
                case "add": party.Save(new Companion { Name = args[1], Race = int.Parse(args[2]), Face = int.Parse(args[3]), Job = find(args[4]).id }); break;
                case "job": var one = Who(); one.Job = find(args[2]).id; party.Save(one); break;
                case "along": party.Move(Who(), true); break;
                case "home": party.Move(Who(), false); break;
                case "delete": party.Delete(Who()); break;
            }
            Console.WriteLine($"party {party.Along + 1} of {party.Size}");
            foreach (var one in party.All) Console.WriteLine($"{one.Position} {one.Name} {Companion.Races[one.Race - 1]} {Companion.Faces[one.Face]} job {one.Job} character {one.Character}");
        }
    }
}
