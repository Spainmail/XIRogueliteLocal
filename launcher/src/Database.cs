using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;

namespace Roguelite
{
    /// <summary>The portable MariaDB: no Windows service, listens on this PC only, all data in the "database" folder.</summary>
    public class Database
    {
        public const string Name = "xidb", User = "xi";
        public const int Account = 1000;                      // the one account this launcher makes and plays on
        const string Quiet = "SET autocommit=0; SET unique_checks=0; SET foreign_key_checks=0;\n";
        readonly Install install;
        Process process;

        public Database(Install install) { this.install = install; }
        Config Config => install.Config;
        string Tool(string name) => Path.Combine(install.MariaDb, "bin", App.Exe(name));
        public bool Installed => File.Exists(Tool("mariadbd"));

        public static string NewPassword()
        {
            const string letters = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789";
            var bytes = new byte[15];                        // 15: the longest password the game's login keeps
            using (var random = RandomNumberGenerator.Create()) random.GetBytes(bytes);
            return new string(bytes.Select(b => letters[b % letters.Length]).ToArray());
        }

        // ---- installing ----
        public void Download(Reporter to)
        {
            if (Installed) return;
            var source = Components.Current.mariadb;
            string file, url, sum;
            var ready = Directory.Exists(install.Downloads) ? Directory.GetFiles(install.Downloads, "mariadb-*-winx64.zip").FirstOrDefault() : null;
            if (ready != null) to.Say("Using " + Path.GetFileName(ready) + " from the downloads folder.");
            else
            {
                to.Say("Looking up MariaDB " + source.series + "...");
                Newest(Net.Text(source.api, to), out var version, out file, out sum);
                url = source.archive.Replace("{version}", version).Replace("{file}", file);
                ready = Net.File(url, Path.Combine(install.Downloads, file), sum, to);
            }
            to.Say("Unpacking MariaDB...");
            var staging = install.MariaDb + ".new";
            Files.DeleteFolder(staging);
            // the server, its tools and its messages: the zip also has test files and debug symbols nobody needs here
            Zip.Extract(ready, staging, name => { var rel = Zip.DropTop(name); return rel == null || rel.EndsWith(".pdb") || rel.EndsWith(".lib") || rel.StartsWith("include/") || rel.StartsWith("mysql-test/") ? null : rel; }, to);
            if (!File.Exists(Path.Combine(staging, "bin", App.Exe("mariadbd")))) throw new PlayerException("The MariaDB download does not contain the database server.");
            Files.DeleteFolder(install.MariaDb);
            Directory.Move(staging, install.MariaDb);
            File.Delete(ready);
        }

        /// <summary>Reads MariaDB's release list: the newest Windows zip with its checksum.</summary>
        public static void Newest(string json, out string version, out string file, out string sum)
        {
            var releases = (Dictionary<string, object>)Json.Read<Dictionary<string, object>>(json)["releases"];
            foreach (var release in releases.OrderByDescending(r => System.Version.Parse(Regex.Match(r.Key, @"^\d+\.\d+\.\d+").Value)))
                foreach (Dictionary<string, object> item in (System.Collections.IEnumerable)((Dictionary<string, object>)release.Value)["files"])
                {
                    file = item["file_name"] as string ?? "";
                    if (!file.EndsWith("-winx64.zip") || file.Contains("debug")) continue;
                    sum = (item["checksum"] as Dictionary<string, object>)?["sha256sum"] as string;
                    if (string.IsNullOrEmpty(sum)) continue;
                    version = release.Key;
                    return;
                }
            throw new PlayerException("MariaDB's site did not list a Windows download. Try again later.");
        }

        public void Create(Reporter to)
        {
            if (Config.DbRootPassword == "") { Config.DbRootPassword = NewPassword(); Config.DbPassword = NewPassword(); install.Save(); }
            if (Directory.Exists(Path.Combine(install.DbData, "mysql"))) return;
            to.Say("Creating the database folder...");
            to.Progress(-1);
            var staging = install.DbData + ".new";
            Files.DeleteFolder(staging);
            Run.Result made;
            if (App.IsWindows) made = Run.Wait(Tool("mariadb-install-db"), $"--datadir={Run.Quote(staging)} --password={Config.DbRootPassword}");
            else
            {
                made = Run.Wait(Tool("mariadb-install-db"), $"--no-defaults --basedir=/usr --datadir={staging} --auth-root-authentication-method=normal --skip-test-db --user=root");
            }
            if (made.Code != 0) throw new PlayerException("MariaDB could not create its database folder:\n" + Tail(made.Out + made.Err));
            Directory.Move(staging, install.DbData);
        }

        // ---- running ----
        public void Start(Reporter to)
        {
            if (Running) return;
            if (!Installed || !Directory.Exists(install.DbData)) throw new PlayerException("The database is not installed yet. Press INSTALL on the SETUP page.");
            for (var port = FirstPort; ; port++)
            {
                if (port > FirstPort + 50) throw new PlayerException("No free network port was found for the database.");
                if (Run.TcpUsed(port)) continue;
                if (port != Config.DbPort) { Config.DbPort = port; install.Save(); }
                break;
            }
            to.Say("Starting the database...");
            // --no-defaults: another MySQL or MariaDB on this PC may have left a my.ini that is none of our business
            var info = Run.Hidden(Tool("mariadbd"), $"--no-defaults --datadir={Run.Quote(install.DbData)} --port={Config.DbPort} --bind-address=127.0.0.1 "
                + "--character-set-server=utf8mb4 --collation-server=utf8mb4_general_ci --innodb-flush-log-at-trx-commit=2 --innodb-buffer-pool-size=256M --log-error=" + Run.Quote(ErrorLog)
                + (App.IsWindows ? "" : $" --user=root --socket={install.DbData}/db.sock"), install.MariaDb);
            info.RedirectStandardInput = info.RedirectStandardOutput = info.RedirectStandardError = false;
            Directory.CreateDirectory(install.Logs);
            if (File.Exists(ErrorLog)) File.Delete(ErrorLog);
            process = new Process { StartInfo = info };
            Run.Start(process);
            Run.Tie(process);
            var clock = Stopwatch.StartNew();
            while (!Run.TcpOpen(Config.DbPort))
            {
                if (process.HasExited || clock.Elapsed.TotalSeconds > 90)
                    throw new PlayerException("The database did not start. Its log (logs\\database.log) ends with:\n" + Tail(File.Exists(ErrorLog) ? ReadShared(ErrorLog) : ""));
                to.Cancel.WaitHandle.WaitOne(150);
                to.Cancel.ThrowIfCancellationRequested();
            }
            if (!App.IsWindows && Run.Wait(Tool("mariadb"), $"--no-defaults -h127.0.0.1 -P{Config.DbPort} -uroot", $"ALTER USER 'root'@'localhost' IDENTIFIED BY '{Config.DbRootPassword}';").Code != 0) { }
        }

        const int FirstPort = 3307;                           // 3306 belongs to any other MySQL on this PC
        string ErrorLog => Path.Combine(install.Logs, "database.log");
        public bool Running => process != null && !process.HasExited;

        public void Stop()
        {
            if (!Running) return;
            var asked = Run.Wait(Tool("mariadb-admin"), $"--no-defaults -h127.0.0.1 -P{Config.DbPort} -uroot shutdown", null, null, Secret(Config.DbRootPassword));
            if (asked.Code != 0 || !process.WaitForExit(30000)) { try { process.Kill(); process.WaitForExit(5000); } catch (InvalidOperationException) { } }
            process = null;
        }

        // ---- queries ----
        static Dictionary<string, string> Secret(string password) => new Dictionary<string, string> { { "MYSQL_PWD", password } };   // not on the command line, where every program can read it

        public string Query(string sql, bool root = false, bool useDatabase = true)
        {
            var result = Run.Wait(Tool("mariadb"), $"--no-defaults -h127.0.0.1 -P{Config.DbPort} -u{(root ? "root" : User)} --batch --skip-column-names --default-character-set=utf8mb4" + (useDatabase ? " " + Name : ""),
                sql, null, Secret(root ? Config.DbRootPassword : Config.DbPassword));
            if (result.Code != 0) throw new PlayerException("The database reported a problem:\n" + Tail(result.Err));
            return result.Out.Trim();
        }

        public static string Text(string value) => "'" + value.Replace("\\", "\\\\").Replace("'", "''") + "'";

        // ---- the game's tables ----
        /// <summary>sql\*.sql in name order with triggers.sql last, then the SQL of the modules in modules\init.txt: the order LandSandBoat's dbtool.py uses.</summary>
        public static List<string> SqlFiles(string server)
        {
            var folder = Path.Combine(server, "sql");
            var files = Directory.GetFiles(folder, "*.sql").OrderBy(f => Path.GetFileName(f) == "triggers.sql").ThenBy(f => Path.GetFileName(f), StringComparer.Ordinal).ToList();
            var init = Path.Combine(server, "modules", "init.txt");
            if (File.Exists(init))
                foreach (var raw in File.ReadAllLines(init))
                {
                    var line = raw.Trim();
                    if (line == "" || line.StartsWith("#")) continue;
                    var path = Files.Inside(Path.Combine(server, "modules"), line);
                    if (Directory.Exists(path)) files.AddRange(Directory.GetFiles(path, "*.sql", SearchOption.AllDirectories).OrderBy(f => f.Replace('\\', '/'), StringComparer.Ordinal));
                    else if (path.EndsWith(".sql") && File.Exists(path)) files.Add(path);
                }
            return files;
        }

        /// <summary>The tables that hold the player's progress, as listed by the server's own tools\dbtool.py. Updates never replace them.</summary>
        public static HashSet<string> PlayerFiles(string server)
        {
            var tool = Path.Combine(server, "tools", "dbtool.py");
            var list = File.Exists(tool) ? Regex.Match(File.ReadAllText(tool), @"(?ms)^player_data\s*=\s*\[(.*?)^\]") : Match.Empty;
            var names = new HashSet<string>(Regex.Matches(list.Groups[1].Value, "\"([a-z0-9_]+\\.sql)\"").Cast<Match>().Select(m => m.Groups[1].Value));
            if (!names.Contains("chars.sql") || !names.Contains("accounts.sql") || names.Count < 20)
                throw new PlayerException("This server package does not say which tables hold characters (tools\\dbtool.py), so its update was not started. Your characters are untouched.");
            return names;
        }

        void Import(IList<string> files, Reporter to)
        {
            for (var i = 0; i < files.Count; i++)
            {
                to.Cancel.ThrowIfCancellationRequested();
                to.Progress((double)i / files.Count);
                try { Query(Quiet + "SOURCE " + files[i].Replace('\\', '/') + "\nCOMMIT;\n"); }
                catch (PlayerException e) { throw new PlayerException("Importing " + Path.GetFileName(files[i]) + " failed.\n" + e.Message, e); }
            }
            to.Progress(0);
        }

        /// <summary>A new, empty world. Only runs until the first one is complete.</summary>
        public void Fill(string server, Reporter to)
        {
            if (Config.DbReady) return;
            to.Say("Building the world's database (about a minute)...");
            var password = Text(Config.DbPassword);
            Query($"DROP DATABASE IF EXISTS {Name}; CREATE DATABASE {Name} CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;"
                + string.Concat(new[] { "localhost", "127.0.0.1" }.Select(host => $"CREATE USER IF NOT EXISTS '{User}'@'{host}'; ALTER USER '{User}'@'{host}' IDENTIFIED BY {password}; GRANT ALL PRIVILEGES ON {Name}.* TO '{User}'@'{host}';")), true, false);
            Import(SqlFiles(server), to);
            if (Config.Login == "") { Config.Login = "player"; Config.Password = NewPassword(); install.Save(); }
            // the login server accepts MariaDB's PASSWORD() and stores a stronger hash at the first login (src/login/auth_session.cpp)
            Query($"INSERT INTO accounts (id, login, password, timecreate, timelastmodify, status, priv) VALUES ({Account}, {Text(Config.Login)}, PASSWORD({Text(Config.Password)}), NOW(), NOW(), 1, 1);");
            Config.DbReady = true;
            Config.DbUpdatePending = false;
            install.Save();
        }

        /// <summary>Brings an existing world to a new server version and keeps every character. Repeats safely if it was interrupted.</summary>
        public void Update(string server, Reporter to)
        {
            if (!Config.DbReady || !Config.DbUpdatePending) return;
            var player = PlayerFiles(server);
            var python = Path.Combine(server, "python", "python.exe");
            var script = Path.Combine(server, "tools", "player_migrate.py");
            if (!File.Exists(script) || (App.IsWindows && !File.Exists(python))) throw new PlayerException("This server has no player_migrate.py or bundled Python, so your characters were not touched. If you built it yourself, run tools\\dbtool.py update.");
            Backup("before-update", to);
            to.Say("Updating the world's database...");
            var tables = new HashSet<string>(Query("SHOW TABLES;").Split('\n').Select(t => t.Trim() + ".sql"));
            var main = Path.Combine(server, "sql");
            Import(SqlFiles(server).Where(f => Path.GetDirectoryName(f) != main || !player.Contains(Path.GetFileName(f)) || !tables.Contains(Path.GetFileName(f))).ToList(), to);
            var moved = Run.Wait(App.IsWindows ? python : "python3", "-I " + Run.Quote(script), null, server, new Dictionary<string, string>
            {
                { "XI_NETWORK_SQL_HOST", "127.0.0.1" }, { "XI_NETWORK_SQL_PORT", Config.DbPort.ToString() }, { "XI_NETWORK_SQL_DATABASE", Name },
                { "XI_NETWORK_SQL_LOGIN", User }, { "XI_NETWORK_SQL_PASSWORD", Config.DbPassword }, { "PYTHONIOENCODING", "utf-8" }
            }, line => to.Say("  " + line));
            if (moved.Code != 0) throw new PlayerException("Updating the characters' tables failed. A backup from just before is in the backups folder.\n" + Tail(moved.Out + moved.Err));
            Config.DbUpdatePending = false;
            install.Save();
        }

        // ---- backups ----
        public string Backup(string label, Reporter to)
        {
            to.Say("Backing up your characters and world...");
            Directory.CreateDirectory(install.Backups);
            var path = Path.Combine(install.Backups, DateTime.Now.ToString("yyyyMMdd-HHmmss") + "-" + label + ".sql");
            var made = Run.Wait(Tool("mariadb-dump"), $"--no-defaults -h127.0.0.1 -P{Config.DbPort} -u{User} --hex-blob --add-drop-trigger --single-transaction --default-character-set=utf8mb4 --result-file={Run.Quote(path + ".tmp")} {Name}", null, null, Secret(Config.DbPassword));
            if (made.Code != 0) throw new PlayerException("The backup failed, so nothing else was changed:\n" + Tail(made.Err));
            File.Move(path + ".tmp", path);
            foreach (var old in Directory.GetFiles(install.Backups, "*-before-*.sql").OrderByDescending(f => f, StringComparer.Ordinal).Skip(10)) File.Delete(old);   // only the automatic ones
            return path;
        }

        public void Restore(string file, Reporter to)
        {
            using (var reader = new StreamReader(file))
            {
                var first = reader.ReadLine() ?? "";
                if (!first.Contains("MariaDB dump") && !first.Contains("sandbox mode")) throw new PlayerException(Path.GetFileName(file) + " is not a backup made by this launcher.");
            }
            if (!End(file).Contains("-- Dump completed")) throw new PlayerException(Path.GetFileName(file) + " is not complete, so nothing was changed.");
            Backup("before-restore", to);
            to.Say("Restoring " + Path.GetFileName(file) + "...");
            Config.DbUpdatePending = true;                    // the backup may be from an older server version
            install.Save();
            // tables that a newer server added are not in the backup, and would keep rows of the world that is replaced
            Query($"DROP DATABASE {Name}; CREATE DATABASE {Name} CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci;", false, false);
            Import(new[] { file }, to);
        }

        static string End(string file)
        {
            using (var stream = File.OpenRead(file))
            using (var reader = new StreamReader(stream))
            {
                stream.Seek(-Math.Min(200, stream.Length), SeekOrigin.End);
                return reader.ReadToEnd();
            }
        }

        public static string ReadShared(string path)
        {
            using (var stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.ReadWrite | FileShare.Delete))
            using (var reader = new StreamReader(stream, Encoding.UTF8)) return reader.ReadToEnd();
        }

        public static string Tail(string text, int lines = 12) => string.Join("\n", text.Replace("\r", "").Split('\n').Where(l => l.Trim() != "").Reverse().Take(lines).Reverse());
    }
}
