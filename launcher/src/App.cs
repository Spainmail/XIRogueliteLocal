using System;
using System.Collections.Generic;
using System.IO;
using System.Reflection;
using System.Text;
using System.Web.Script.Serialization;

namespace Roguelite
{
    /// <summary>A problem whose message is written for the player. Shown as it is, without a stack trace.</summary>
    public class PlayerException : Exception
    {
        public PlayerException(string message, Exception inner = null) : base(message, inner) { }
    }

    public static class App
    {
        public const string Name = "FFXI Roguelite";
        public const string DefaultFolder = @"C:\FFXIRoguelite";
        public static readonly string Version = Assembly.GetExecutingAssembly().GetName().Version.ToString(3);
        public static readonly bool IsWindows = Environment.OSVersion.Platform == PlatformID.Win32NT;

        /// <summary>"xi_map" is xi_map.exe on Windows. The Linux name is only used by the automated tests.</summary>
        public static string Exe(string name) => IsWindows ? name + ".exe" : name;

        public static string Resource(string name)
        {
            using (var stream = Assembly.GetExecutingAssembly().GetManifestResourceStream(name))
            using (var reader = new StreamReader(stream, Encoding.UTF8))
                return reader.ReadToEnd();
        }

        public static byte[] ResourceBytes(string name)
        {
            using (var stream = Assembly.GetExecutingAssembly().GetManifestResourceStream(name))
            using (var copy = new MemoryStream())
            {
                stream.CopyTo(copy);
                return copy.ToArray();
            }
        }
    }

    public static class Json
    {
        static JavaScriptSerializer Make() => new JavaScriptSerializer { MaxJsonLength = 64 * 1024 * 1024 };
        public static T Read<T>(string text) => Make().Deserialize<T>(text);
        public static string Write(object value) => Make().Serialize(value);
    }

    public class Components
    {
        public class AshitaInfo { public string repo, commit, branch; }
        public class LoaderInfo { public string version, url, sha256; }
        public class MariaInfo { public string series, api, archive; }
        public class RuntimeInfo { public string minimum, x64, x86; }
        public class ServerInfo { public string repo, asset; }
        public AshitaInfo ashita; public LoaderInfo xiloader; public MariaInfo mariadb; public RuntimeInfo vcredist; public ServerInfo server;

        static Components current;
        public static Components Current => current ?? (current = Json.Read<Components>(App.Resource("components.json")));
    }

    /// <summary>launcher.json: everything the launcher remembers.</summary>
    public class Config
    {
        // the game
        public string FfxiDir = "", ViewerDir = "";       // what the game is started from
        public string SourceFfxi = "", SourceViewer = ""; // the player's own install a copy was made from
        public bool UseCopy = true;
        public string Language = "US";                    // US, EU or JP
        // the server
        public string OwnServerDir = "";                  // a server the player built; empty: the downloaded one
        public string ServerRepo = "";                    // overrides components.json
        public string DbRootPassword = "", DbPassword = "", Login = "", Password = "";
        public int DbPort = 3307;
        public bool DbReady, DbUpdatePending;
        public string AshitaVersion = "", LoaderVersion = "";
        // options
        public int Width = 1280, Height = 720, Background = 2048;
        public int Music = 50, Effects = 50;              // volume in percent, set by the run window's add-on
        public int WindowMode = 1;                        // 0 full screen, 1 window, 3 borderless
        public bool KeepWorldRunning, Animate = true, ItemTexts = true;
        public List<string> Addons = new List<string>(), Plugins = new List<string>();
        public bool ScriptMade;
        public List<string> Offered = new List<string>(); // add-ons of Ashita that were switched on once. After that it's up to the player
        // the player's character. It is made anew at every start of the game, see Party.MakePlayer
        public string MyName = "";
        public int MyRace = 1, MyFace, MySize = 1, MyJob = 1, MySubJob;
        public bool StartRun = true;                      // PLAY goes past the title screen and into a run
        public List<int> EmptyPlaces = new List<int>();   // places in the party that stay empty
        public string MacroJob = "";                      // whose macros are in the game's folder now. Empty: all are kept
        public long MacroCharacter;                       // the character whose folder that is
    }

    /// <summary>One installation: the folder the launcher lives in and everything below it.</summary>
    public class Install
    {
        public readonly string Root;
        public Config Config;
        readonly object gate = new object();

        public Install(string root)
        {
            Root = Path.GetFullPath(root);
            Config = File.Exists(ConfigPath) ? Json.Read<Config>(File.ReadAllText(ConfigPath)) : new Config();
        }


        public string At(params string[] parts)
        {
            var path = Root;
            foreach (var part in parts) path = Path.Combine(path, part);
            return path;
        }

        public string ConfigPath => Path.Combine(Root, "launcher.json");
        public string Downloads => At("downloads");
        public string Logs => At("logs");
        public string Backups => At("backups");
        public string GameCopy => At("game", "SquareEnix");
        public string Ashita => At("ashita");
        public string MariaDb => At("mariadb");
        public string DbData => At("database");
        public string Server => string.IsNullOrEmpty(Config.OwnServerDir) ? At("server") : Config.OwnServerDir;
        public string ServerRepo => string.IsNullOrEmpty(Config.ServerRepo) ? Components.Current.server.repo : Config.ServerRepo;

        public void Save()
        {
            lock (gate)
            {
                Directory.CreateDirectory(Root);
                Files.WriteSafely(ConfigPath, Json.Write(Config));
            }
        }
    }

    /// <summary>Where work reports to: the log window, the progress bar, and a way to stop.</summary>
    public class Reporter
    {
        public Action<string> Say = _ => { };
        public Action<double> Progress = _ => { };        // 0..1, or negative for "busy"
        public System.Threading.CancellationToken Cancel = System.Threading.CancellationToken.None;
    }

    public static class Files
    {
        /// <summary>Writes beside the file first, so a crash never leaves half a file.</summary>
        public static void WriteSafely(string path, string text, Encoding encoding = null)
        {
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            var temp = path + ".tmp";
            File.WriteAllText(temp, text, encoding ?? new UTF8Encoding(false));
            if (File.Exists(path)) File.Replace(temp, path, null); else File.Move(temp, path);
        }

        public static void DeleteFolder(string path)
        {
            if (!Directory.Exists(path)) return;
            foreach (var file in Directory.EnumerateFiles(path, "*", SearchOption.AllDirectories))
                if ((File.GetAttributes(file) & FileAttributes.ReadOnly) != 0) File.SetAttributes(file, FileAttributes.Normal);
            Directory.Delete(path, true);
        }

        /// <summary>base + rel, refusing anything that would land outside base (a zip can hold "..\" names).</summary>
        public static string Inside(string root, string rel)
        {
            var top = Path.GetFullPath(root).TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar;
            var full = Path.GetFullPath(Path.Combine(top, rel.Replace('/', Path.DirectorySeparatorChar)));
            if (!full.StartsWith(top, StringComparison.OrdinalIgnoreCase)) throw new PlayerException("The download contains an unsafe file name: " + rel);
            return full;
        }
    }
}
