using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.NetworkInformation;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Text;

namespace Roguelite
{
    /// <summary>Starting, watching and stopping programs.</summary>
    public static class Run
    {
        public class Result { public int Code; public string Out, Err; }

        /// <summary>Runs a console program to its end, without a window. Text for its input is written as UTF-8.</summary>
        public static Result Wait(string exe, string arguments, string input = null, string folder = null, IDictionary<string, string> environment = null, Action<string> line = null)
        {
            var info = Hidden(exe, arguments, folder);
            info.StandardOutputEncoding = info.StandardErrorEncoding = new UTF8Encoding(false);
            if (environment != null) foreach (var pair in environment) info.EnvironmentVariables[pair.Key] = pair.Value;
            using (var process = new Process { StartInfo = info })
            {
                StringBuilder output = new StringBuilder(), errors = new StringBuilder();
                process.OutputDataReceived += (_, e) => { if (e.Data != null) { output.AppendLine(e.Data); line?.Invoke(e.Data); } };
                process.ErrorDataReceived += (_, e) => { if (e.Data != null) errors.AppendLine(e.Data); };
                Start(process);
                process.BeginOutputReadLine();
                process.BeginErrorReadLine();
                try
                {
                    if (input != null)
                    {
                        var bytes = new UTF8Encoding(false).GetBytes(input);
                        process.StandardInput.BaseStream.Write(bytes, 0, bytes.Length);
                        process.StandardInput.BaseStream.Flush();
                    }
                    process.StandardInput.Close();
                }
                catch (IOException) { }                       // it ended before reading everything: its exit code says why
                process.WaitForExit();
                return new Result { Code = process.ExitCode, Out = output.ToString(), Err = errors.ToString() };
            }
        }

        public static ProcessStartInfo Hidden(string exe, string arguments, string folder) => new ProcessStartInfo(exe, arguments)
        {
            UseShellExecute = false, CreateNoWindow = true, WorkingDirectory = folder ?? Path.GetDirectoryName(exe),
            RedirectStandardInput = true, RedirectStandardOutput = true, RedirectStandardError = true
        };

        public static void Start(Process process)
        {
            try { process.Start(); }
            catch (System.ComponentModel.Win32Exception e)
            {
                if (e.NativeErrorCode == 4551) throw new PlayerException("Windows Smart App Control blocked " + Path.GetFileName(process.StartInfo.FileName) + ", because this project's programs are not signed. See \"Windows blocks a program\" in INSTALL.md.", e);
                throw new PlayerException("Could not start " + process.StartInfo.FileName + ": " + e.Message, e);
            }
        }

        public static string Quote(string argument) => "\"" + argument.TrimEnd('\\') + "\"";

        public static bool TcpOpen(int port)
        {
            using (var client = new TcpClient())
            {
                try { return client.ConnectAsync(IPAddress.Loopback, port).Wait(300) && client.Connected; }
                catch (AggregateException) { return false; }
            }
        }

        public static bool TcpUsed(int port) => IPGlobalProperties.GetIPGlobalProperties().GetActiveTcpListeners().Any(e => e.Port == port);
        public static bool UdpUsed(int port) => IPGlobalProperties.GetIPGlobalProperties().GetActiveUdpListeners().Any(e => e.Port == port);

        /// <summary>Tries the port in the way the server does. Windows can keep ranges of ports for itself, which no list of programs shows.</summary>
        public static bool TcpRefused(int port)
        {
            using (var socket = new Socket(AddressFamily.InterNetwork, SocketType.Stream, ProtocolType.Tcp))
            {
                socket.SetSocketOption(SocketOptionLevel.Socket, SocketOptionName.ReuseAddress, true);
                try { socket.Bind(new IPEndPoint(IPAddress.Any, port)); return false; }
                catch (SocketException) { return true; }
            }
        }

        public const string Unknown = "another program";

        /// <summary>The name of the program that has a port, or Unknown. It can have it without listening, which only the q shows.</summary>
        public static string Holder(int port)
        {
            try
            {
                foreach (var line in Wait("netstat", App.IsWindows ? "-anoq" : "-ano", null, App.IsWindows ? Environment.SystemDirectory : "/").Out.Split('\n'))
                {
                    var words = line.Split((char[])null, StringSplitOptions.RemoveEmptyEntries);
                    if (words.Length < 4 || !words[1].EndsWith(":" + port) || !int.TryParse(words[words.Length - 1], out var id) || id == 0) continue;
                    return Process.GetProcessById(id).ProcessName;
                }
            }
            catch (Exception e) when (e is PlayerException || e is ArgumentException || e is InvalidOperationException) { }
            return Unknown;
        }

        /// <summary>Asks a hidden console program to close the way Ctrl+C would, so the server can save first. Kills it after the wait.</summary>
        public static void StopGently(Process process, int milliseconds)
        {
            try
            {
                if (process.HasExited) return;
                if (!App.IsWindows) Wait("/bin/kill", "-TERM " + process.Id, null, "/");
                else lock (console)
                {
                    if (AttachConsole((uint)process.Id))
                    {
                        SetConsoleCtrlHandler(IntPtr.Zero, true);
                        GenerateConsoleCtrlEvent(0, 0);
                        process.WaitForExit(milliseconds);
                        FreeConsole();
                        SetConsoleCtrlHandler(IntPtr.Zero, false);
                    }
                }
                if (!process.WaitForExit(milliseconds)) { process.Kill(); process.WaitForExit(5000); }
            }
            catch (Exception e) when (e is InvalidOperationException || e is System.ComponentModel.Win32Exception) { }  // it closed by itself meanwhile
        }

        static readonly object console = new object();
        static IntPtr job;

        /// <summary>Ties a program to the launcher: if the launcher crashes or is ended, Windows closes the program too.</summary>
        public static void Tie(Process process)
        {
            if (!App.IsWindows) return;
            if (job == IntPtr.Zero)
            {
                job = CreateJobObject(IntPtr.Zero, null);
                var limits = new ExtendedLimits();
                limits.Basic.LimitFlags = 0x2000;             // JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE
                SetInformationJobObject(job, 9, ref limits, (uint)Marshal.SizeOf(typeof(ExtendedLimits)));
            }
            AssignProcessToJobObject(job, process.Handle);
        }

        [DllImport("kernel32")] static extern bool AttachConsole(uint id);
        [DllImport("kernel32")] static extern bool FreeConsole();
        [DllImport("kernel32")] static extern bool SetConsoleCtrlHandler(IntPtr handler, bool add);
        [DllImport("kernel32")] static extern bool GenerateConsoleCtrlEvent(uint kind, uint group);
        [DllImport("kernel32", CharSet = CharSet.Unicode)] static extern IntPtr CreateJobObject(IntPtr security, string name);
        [DllImport("kernel32")] static extern bool SetInformationJobObject(IntPtr job, int kind, ref ExtendedLimits limits, uint size);
        [DllImport("kernel32")] static extern bool AssignProcessToJobObject(IntPtr job, IntPtr process);

        [StructLayout(LayoutKind.Sequential)]
        struct BasicLimits { public long A, B; public uint LimitFlags; public UIntPtr C, D; public uint E; public UIntPtr F; public uint G, H; }
        [StructLayout(LayoutKind.Sequential)]
        struct ExtendedLimits { public BasicLimits Basic; public ulong I, J, K, L, M, N; public UIntPtr O, P, Q, R; }
    }
}
