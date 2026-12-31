using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;
using System.Text.RegularExpressions;

namespace Roguelite
{
    public class Server
    {
        // the order LandSandBoat's own start-up uses: the world server first, the map last
        static readonly string[] Programs = { "xi_world", "xi_connect", "xi_search", "xi_profile", "xi_map" };
        const string Overlay = "zz_launcher.lua";
        readonly Install install;
        readonly Dictionary<string, Process> running = new Dictionary<string, Process>();
        readonly Dictionary<string, StreamWriter> logs = new Dictionary<string, StreamWriter>();
        readonly HashSet<string> ready = new HashSet<string>();

        public Server(Install install) { this.install = install; }

        public static bool IsServer(string folder) => Programs.All(p => File.Exists(Path.Combine(folder, App.Exe(p)))) && Directory.Exists(Path.Combine(folder, "sql")) && Directory.Exists(Path.Combine(folder, "settings", "default"));
        public bool Installed => IsServer(install.Server);
        public string Version => File.Exists(Path.Combine(install.Server, "VERSION.txt")) ? File.ReadLines(Path.Combine(install.Server, "VERSION.txt")).FirstOrDefault() ?? "" : "own build";

        /// <summary>A sentence for the player when the server package and the launcher are from different releases, or null.</summary>
        public string Differs
        {
            get
            {
                var mine = System.Text.RegularExpressions.Regex.Match(Installed ? Version : "", @"^v(\d+\.\d+\.\d+)");
                if (!mine.Success || mine.Groups[1].Value == App.Version) return null;
                var (old, fix) = new Version(mine.Groups[1].Value) < new Version(App.Version) ? ("server", "Update server on the SETUP page") : ("launcher", "download the new launcher");
                return $"The server is v{mine.Groups[1]} but the launcher is v{App.Version}.\nThe {old} is too old: {fix}.";
            }
        }

        public string ClientVersion
        {
            get
            {
                var file = Path.Combine(install.Server, "settings", "default", "login.lua");
                return File.Exists(file) ? Regex.Match(File.ReadAllText(file), @"CLIENT_VER\s*=\s*['""]([^'""]+)").Groups[1].Value : "";
            }
        }

        // ---- installing ----
        public void Download(Reporter to)
        {
            var repo = install.ServerRepo;
            if (repo == "") throw new PlayerException("There is no published server to download yet. On the SETUP page, choose a server package (zip) or a server you built yourself.");
            var asset = Components.Current.server.asset;
            var url = $"https://github.com/{repo}/releases/latest/download/{asset}";
            string sums;
            try { sums = Net.Text(url + ".sha256", to); }
            catch (PlayerException e) when (e.Message.Contains("answered 404")) { throw new PlayerException($"{repo} has not published a server yet. On the SETUP page, choose a server package (zip) or a server you built yourself.", e); }
            var sum = Regex.Match(sums, "[0-9a-fA-F]{64}").Value;
            if (sum == "") throw new PlayerException("The server's release has no valid checksum file.");
            var zip = Net.File(url, Path.Combine(install.Downloads, asset), sum, to);
            InstallPackage(zip, to);
            File.Delete(zip);
        }

        /// <summary>Unpacks beside the old server and swaps at the end, so a failed update leaves the old one working.</summary>
        public void InstallPackage(string zip, Reporter to)
        {
            var target = install.At("server");
            to.Say("Unpacking the server...");
            string staging = target + ".new", old = target + ".old";
            if (!Directory.Exists(target) && Directory.Exists(old)) Directory.Move(old, target);     // an earlier swap was cut off half way
            Files.DeleteFolder(staging);
            Zip.Extract(zip, staging, Zip.DropTop, to);
            if (!IsServer(staging)) { Files.DeleteFolder(staging); throw new PlayerException(Path.GetFileName(zip) + " is not a server package."); }
            if (install.Config.DbReady) Database.PlayerFiles(staging);                                // refuses a package that could not be updated to
            if (Directory.Exists(target))
            {
                foreach (var file in Directory.GetFiles(Path.Combine(target, "settings"), "*.lua")) File.Copy(file, Path.Combine(staging, "settings", Path.GetFileName(file)), true);
                foreach (var name in new[] { "login.key", "login.cert" }) if (File.Exists(Path.Combine(target, name))) File.Copy(Path.Combine(target, name), Path.Combine(staging, name), true);
            }
            install.Config.OwnServerDir = "";
            install.Config.DbUpdatePending = install.Config.DbReady;
            install.Save();
            Files.DeleteFolder(old);
            if (Directory.Exists(target)) Directory.Move(target, old);
            Directory.Move(staging, target);
            Files.DeleteFolder(old);
        }

        // ---- settings ----
        /// <summary>Usually 51220, but Windows hands out the ports from 49152 to any program that connects somewhere. The loader is told about ours.</summary>
        public const int ProfilePort = 48220;

        /// <summary>The server loads settings\default first and then settings\*.lua in name order. Ours comes last, so it wins,
        /// and the server's own files stay untouched.</summary>
        public void WriteSettings()
        {
            var text = new StringBuilder("-- Written by the launcher at every start: how the server reaches this PC's database.\n");
            void Set(string key, string value) => text.Append($"xi.settings.network.{key} = {value}\n");
            Set("SQL_HOST", "'127.0.0.1'");
            Set("SQL_PORT", install.Config.DbPort.ToString());
            Set("SQL_LOGIN", $"'{Database.User}'");
            Set("SQL_PASSWORD", $"'{install.Config.DbPassword}'");
            Set("PROFILE_PORT", ProfilePort.ToString());
            Set("SQL_DATABASE", $"'{Database.Name}'");
            text.Append("xi.settings.login.ACCOUNT_CREATION = false\n");      // the launcher made the only account, and the login ports are open to the home network
            Files.WriteSafely(Path.Combine(install.Server, "settings", Overlay), text.ToString());
        }

        // ---- running ----
        public bool AnyRunning { get { lock (running) return running.Values.Any(p => !p.HasExited); } }

        public void Start(Reporter to)
        {
            if (!Installed) throw new PlayerException("The server is not installed yet. Press INSTALL on the SETUP page.");
            foreach (var port in new[] { 54001, 54002, 54003, 54230, 54231, ProfilePort, 51240 })
            {
                if (!Run.TcpUsed(port) && !Run.TcpRefused(port)) continue;
                var holder = Run.Holder(port);
                if (holder != Run.Unknown || Run.TcpUsed(port)) throw new PlayerException($"Network port {port}, which the server needs, is used by {holder}. Close that program and press PLAY again. You can open it again when the game is running.");
                to.Say($"Windows keeps network port {port} for itself. If the server does not start, restart the computer and press PLAY before you open other programs.");
            }
            if (Run.UdpUsed(54230)) throw new PlayerException($"Network port 54230, which the server needs, is used by {Run.Holder(54230)}. Close that program and press PLAY again.");
            WriteSettings();
            RemoveHalfCertificate();
            Directory.CreateDirectory(Path.Combine(install.Server, "log"));
            Directory.CreateDirectory(install.Logs);
            lock (running) { running.Clear(); ready.Clear(); }
            to.Say("Starting the server...");
            foreach (var name in Programs)
            {
                Launch(name);
                // xi_connect makes the certificate that xi_profile also reads
                if (name == "xi_connect") WaitFor(to, 60, "xi_connect", "xi_world");
            }
            to.Progress(-1);
            WaitFor(to, 300, Programs);
            to.Progress(0);
        }

        void Launch(string name)
        {
            var log = new StreamWriter(Path.Combine(install.Logs, name + ".log"), false, new UTF8Encoding(false)) { AutoFlush = true };
            var info = Run.Hidden(Path.Combine(install.Server, App.Exe(name)), "", install.Server);
            info.StandardOutputEncoding = info.StandardErrorEncoding = new UTF8Encoding(false);
            var process = new Process { StartInfo = info };
            DataReceivedEventHandler read = (_, e) =>
            {
                if (e.Data == null) return;
                lock (log) { try { log.WriteLine(e.Data); } catch (ObjectDisposedException) { } }
                if (e.Data.Contains("server is ready to work")) lock (running) ready.Add(name);
                var lag = LagLine(e.Data);
                if (lag != null) lock (lags) lags.Enqueue(lag);
            };
            process.OutputDataReceived += read;
            process.ErrorDataReceived += read;
            try { Run.Start(process); }
            catch (PlayerException) { log.Dispose(); throw; }     // or the next try could not write to it
            Run.Tie(process);
            process.BeginOutputReadLine();
            process.BeginErrorReadLine();
            lock (running) { running[name] = process; logs[name] = log; }
        }

        // What the server writes when it answers late, see LAG_REPORT in settings/default/logging.lua
        const int MostLags = 400;
        readonly Queue<string> lags = new Queue<string>();
        int lagsSaid;

        /// <summary>"Lag at [10:02:31]: the server was busy for 480 ms", or null if the line is about something else.</summary>
        internal static string LagLine(string line)
        {
            if (!line.Contains("Lag: ")) return null;
            var parts = Regex.Match(Regex.Replace(line, @"\x1b\[[0-9;]*m", ""), @"^\[(?:\S+ )?(\d\d:\d\d:\d\d)[^\]]*\].*?\bLag: (.+)$");
            return parts.Success ? $"Lag at [{parts.Groups[1].Value}]: {parts.Groups[2].Value.Trim()}" : null;
        }

        /// <summary>Called while the game runs, so the log shows them beside the player's notes.</summary>
        public void SayLags(Reporter to)
        {
            string[] fresh;
            lock (lags) { fresh = lags.ToArray(); lags.Clear(); }
            foreach (var line in fresh)
            {
                if (lagsSaid > MostLags) return;
                to.Say(lagsSaid++ < MostLags ? line : "More of these are only in logs\\xi_map.log.");
            }
        }

        void WaitFor(Reporter to, int seconds, params string[] names)
        {
            var clock = Stopwatch.StartNew();
            while (true)
            {
                lock (running) if (names.All(ready.Contains)) return;
                CheckAlive();
                if (clock.Elapsed.TotalSeconds > seconds) throw new PlayerException("The server did not finish starting within " + seconds + " seconds. See the files in the logs folder.");
                to.Cancel.WaitHandle.WaitOne(150);
                to.Cancel.ThrowIfCancellationRequested();
            }
        }

        public void CheckAlive()
        {
            string dead;
            lock (running) dead = running.Where(p => p.Value.HasExited).Select(p => p.Key).FirstOrDefault();
            if (dead == null) return;
            System.Threading.Thread.Sleep(300);                // its last lines are still being read
            throw new PlayerException($"{App.Exe(dead)} stopped unexpectedly. The end of logs\\{dead}.log:\n" + Database.Tail(Database.ReadShared(Path.Combine(install.Logs, dead + ".log"))));
        }

        public void Stop()
        {
            lagsSaid = 0;
            List<KeyValuePair<string, Process>> all;
            lock (running) all = Programs.Reverse().Where(running.ContainsKey).Select(n => new KeyValuePair<string, Process>(n, running[n])).ToList();   // the map first: it saves the characters
            foreach (var one in all) Run.StopGently(one.Value, one.Key == "xi_map" ? 20000 : 5000);
            lock (running)
            {
                running.Clear();
                foreach (var log in logs.Values) lock (log) log.Dispose();
                logs.Clear();
            }
        }

        /// <summary>login.key without login.cert (a first start that was cut off) stops every later start. The server makes a new pair.</summary>
        void RemoveHalfCertificate()
        {
            string key = Path.Combine(install.Server, "login.key"), cert = Path.Combine(install.Server, "login.cert");
            if (File.Exists(key) != File.Exists(cert)) { File.Delete(key); File.Delete(cert); }
        }
    }
}
