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
        const string Overlay = "zz_launcher.lua", RatesOverlay = "zz_rates.lua";
        readonly Install install;
        readonly Dictionary<string, Process> running = new Dictionary<string, Process>();
        readonly Dictionary<string, StreamWriter> logs = new Dictionary<string, StreamWriter>();
        readonly HashSet<string> ready = new HashSet<string>();

        public Server(Install install) { this.install = install; }

        public static bool IsServer(string folder) => Programs.All(p => File.Exists(Path.Combine(folder, App.Exe(p)))) && Directory.Exists(Path.Combine(folder, "sql")) && Directory.Exists(Path.Combine(folder, "settings", "default"));
        public bool Installed => IsServer(install.Server);
        public string Version => File.Exists(Path.Combine(install.Server, "VERSION.txt")) ? File.ReadLines(Path.Combine(install.Server, "VERSION.txt")).FirstOrDefault() ?? "" : "own build";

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
        /// <summary>The server loads settings\default first and then settings\*.lua in name order. Our two files come last, so they win,
        /// the server's own files stay untouched, and hand-made main.lua or map.lua files still work.</summary>
        public void WriteSettings(Action<string> say)
        {
            var text = new StringBuilder("-- Written by the launcher at every start: how the server reaches this PC's database.\n");
            void Set(string key, string value) => text.Append($"xi.settings.network.{key} = {value}\n");
            Set("SQL_HOST", "'127.0.0.1'");
            Set("SQL_PORT", install.Config.DbPort.ToString());
            Set("SQL_LOGIN", $"'{Database.User}'");
            Set("SQL_PASSWORD", $"'{install.Config.DbPassword}'");
            Set("SQL_DATABASE", $"'{Database.Name}'");
            text.Append("xi.settings.login.ACCOUNT_CREATION = false\n");      // the launcher made the only account, and the login ports are open to the home network
            Files.WriteSafely(Path.Combine(install.Server, "settings", Overlay), text.ToString());

            install.Rates.Load();                             // it may have been edited by hand since
            var rates = new StringBuilder("-- Written by the launcher at every start, from rates.json next to the launcher. Change it there or on the RATES page.\n");
            foreach (var rate in Rate.All)
            {
                var value = install.Rates.Get(rate.Id);
                if (value == null) continue;
                var wrong = rate.Check(value, out var lua);
                if (wrong != null) say($"rates.json: {rate.Id} = {value} was ignored. {wrong}");
                else if (rate.Default(install.Server) != null) rates.Append($"xi.settings.{rate.file}.{rate.key} = {lua}\n");
            }
            Files.WriteSafely(Path.Combine(install.Server, "settings", RatesOverlay), rates.ToString());
        }

        // ---- running ----
        public bool AnyRunning { get { lock (running) return running.Values.Any(p => !p.HasExited); } }

        public void Start(Reporter to)
        {
            if (!Installed) throw new PlayerException("The server is not installed yet. Press INSTALL on the SETUP page.");
            foreach (var port in new[] { 54001, 54002, 54003, 54230, 54231, 51220 })
                if (Run.TcpUsed(port)) throw new PlayerException($"Network port {port}, which the server needs, is used by {Run.Holder(port)}. Close that program and press PLAY again.");
            if (Run.UdpUsed(54230)) throw new PlayerException($"Network port 54230, which the server needs, is used by {Run.Holder(54230)}. Close that program and press PLAY again.");
            WriteSettings(to.Say);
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
            };
            process.OutputDataReceived += read;
            process.ErrorDataReceived += read;
            Run.Start(process);
            Run.Tie(process);
            process.BeginOutputReadLine();
            process.BeginErrorReadLine();
            lock (running) { running[name] = process; logs[name] = log; }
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

    /// <summary>rates.json: only what the player changed, as "map.EXP_RATE": 3. The same names XI: Forever Offline uses.</summary>
    public class RatesFile
    {
        readonly string path;
        Dictionary<string, string> values = new Dictionary<string, string>();
        public RatesFile(string path) { this.path = path; try { Load(); } catch (PlayerException) { } }   // PLAY says what is wrong with it
        public int Count => values.Count;
        public string Get(string id) => values.TryGetValue(id, out var value) ? value : null;
        public void Set(string id, string value) { if (string.IsNullOrEmpty(value)) values.Remove(id); else values[id] = value; }
        public void Clear() => values.Clear();

        public void Load()
        {
            if (!File.Exists(path)) { values.Clear(); return; }
            try
            {
                values = Json.Read<Dictionary<string, object>>(File.ReadAllText(path)).Where(p => p.Value != null)
                    .ToDictionary(p => p.Key, p => p.Value is bool on ? (on ? "on" : "off") : Convert.ToString(p.Value, CultureInfo.InvariantCulture));
            }
            catch (Exception e) when (e is ArgumentException || e is InvalidOperationException || e is NullReferenceException) { throw new PlayerException("rates.json has a typing mistake, so the world was not started. Fix it, or delete it to go back to the server's defaults.\n" + path, e); }
        }

        public void Save()
        {
            var lines = values.OrderBy(p => p.Key, StringComparer.Ordinal).Select(p => $"  \"{p.Key}\": " + (p.Value == "on" ? "true" : p.Value == "off" ? "false" : double.TryParse(p.Value, NumberStyles.Float, CultureInfo.InvariantCulture, out var number) ? number.ToString("0.####", CultureInfo.InvariantCulture) : Json.Write(p.Value)));
            Files.WriteSafely(path, "{\n" + string.Join(",\n", lines) + "\n}\n");
        }
    }

    /// <summary>One server setting the RATES page offers. The list is data\rates.json; defaults come from the installed server.</summary>
    public class Rate
    {
        public string group, file, key, label, kind, help;     // kind: number, whole, switch (true/false) or flag (1/0)
        public double min, max;
        public string Id => file + "." + key;

        static List<Rate> all;
        public static List<Rate> All => all ?? (all = Json.Read<List<Rate>>(App.Resource("rates.json")));

        /// <summary>What is wrong with a value, or null; lua is how the settings file writes it.</summary>
        public string Check(string value, out string lua)
        {
            lua = null;
            value = (value ?? "").Trim().ToLowerInvariant();
            if (kind == "switch" || kind == "flag")
            {
                if (value != "on" && value != "off") return "Use on or off.";
                lua = kind == "flag" ? (value == "on" ? "1" : "0") : (value == "on" ? "true" : "false");
                return null;
            }
            if (!double.TryParse(value.Replace(',', '.'), NumberStyles.AllowDecimalPoint | NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture, out var number)) return "Use a number.";
            if (kind == "whole" && number != Math.Floor(number)) return "Use a whole number.";
            if (number < min || number > max) return $"Use a number from {Show(min)} to {Show(max)}.";
            lua = Show(number);
            return null;
        }

        static string Show(double number) => number.ToString("0.####", CultureInfo.InvariantCulture);

        /// <summary>The server's own default for this setting, or null when this server does not have it.</summary>
        public string Default(string server)
        {
            var path = Path.Combine(server, "settings", "default", file + ".lua");
            if (!File.Exists(path)) return null;
            if (!cache.TryGetValue(path, out var text) || text.Item1 != File.GetLastWriteTimeUtc(path)) cache[path] = text = Tuple.Create(File.GetLastWriteTimeUtc(path), File.ReadAllText(path));
            var match = Regex.Match(text.Item2, @"(?m)^\s*" + Regex.Escape(key) + @"\s*=\s*([^,\s]+)");
            if (!match.Success) return null;
            var value = match.Groups[1].Value;
            if (kind == "switch") return value == "true" ? "on" : "off";
            if (kind == "flag") return value == "0" ? "off" : "on";
            return double.TryParse(value, NumberStyles.Float, CultureInfo.InvariantCulture, out var number) ? Show(number) : null;
        }
        static readonly Dictionary<string, Tuple<DateTime, string>> cache = new Dictionary<string, Tuple<DateTime, string>>();

        // ---- presets ----
        static readonly Dictionary<string, double> Speeds = new Dictionary<string, double> { { "Server default", 1 }, { "Faster (x3)", 3 }, { "Short runs (x10)", 10 } };
        public static IEnumerable<string> Presets => Speeds.Keys;
        static readonly string[] Scaled = { "map.EXP_RATE", "main.EXP_RATE", "main.BOOK_EXP_RATE", "main.ROE_EXP_RATE", "map.CAPACITY_RATE", "map.SKILLUP_CHANCE_MULTIPLIER", "map.CRAFT_CHANCE_MULTIPLIER", "main.GIL_RATE", "map.MOB_GIL_MULTIPLIER" };

        /// <summary>A preset only changes how fast you grow. Every other setting stays as the player left it.</summary>
        public static void Apply(string preset, RatesFile rates)
        {
            var factor = Speeds[preset];
            foreach (var id in Scaled) rates.Set(id, factor == 1 ? null : Show(factor));
        }
    }
}
