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
                    case "rate":
                        var rate = Rate.All.First(r => r.Id == Arg(1));
                        var wrong = rate.Check(Arg(2), out _);
                        if (wrong != null) throw new PlayerException(wrong);
                        world.Install.Rates.Set(rate.Id, Arg(2)); world.Install.Rates.Save(); break;
                    case "addon": Console.WriteLine(string.Join(",", File.Exists(Arg(1)) ? world.Ashita.InstallZip(Arg(1), to) : Ashita.Catalog.Any(e => e.id == Arg(1)) ? world.Ashita.InstallEntry(Ashita.Catalog.First(e => e.id == Arg(1)), to) : world.Ashita.InstallAddress(Arg(1), to))); break;
                    case "addons": foreach (var e in world.Ashita.List()) Console.WriteLine($"{(e.On ? "x" : " ")} {(e.Installed ? "" : "(not installed) ")}{e.Name} {e.Version} - {e.Description}"); break;
                    case "ashita-newest": world.Ashita.Download(to, true); break;
                    case "world":                              // runs until Enter is pressed
                        try { world.StartWorld(to); Console.ReadLine(); } finally { world.StopWorld(to); }
                        break;
                    case "play": world.Play(to); break;
                    default: Console.WriteLine("setup <game folder> <copy|existing> [server.zip] | update [server.zip] | backup | restore <file> | status | rate <file.KEY> <value> | addon <id, address or zip> | addons | ashita-newest | world | play"); return 2;
                }
                return 0;
            }
            catch (PlayerException e) { Console.WriteLine("ERROR: " + e.Message); return 1; }
        }
    }
}
