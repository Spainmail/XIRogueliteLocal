using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Net.Http.Headers;
using System.Security.Cryptography;

namespace Roguelite
{
    public static class Net
    {
        static readonly HttpClient http = MakeClient();

        static HttpClient MakeClient()
        {
            var client = new HttpClient { Timeout = System.Threading.Timeout.InfiniteTimeSpan };
            client.DefaultRequestHeaders.UserAgent.ParseAdd("RogueliteLauncher/" + App.Version);
            return client;
        }

        public static string Text(string url, Reporter to)
        {
            try
            {
                using (var limit = System.Threading.CancellationTokenSource.CreateLinkedTokenSource(to.Cancel))
                {
                    limit.CancelAfter(30000);
                    using (var answer = http.GetAsync(url, limit.Token).GetAwaiter().GetResult())
                    {
                        if (!answer.IsSuccessStatusCode) throw Failed(url, "the site answered " + (int)answer.StatusCode);
                        return answer.Content.ReadAsStringAsync().GetAwaiter().GetResult();
                    }
                }
            }
            catch (Exception e) when (e is HttpRequestException || (e is OperationCanceledException && !to.Cancel.IsCancellationRequested))
            {
                throw Failed(url, Reason(e), e);
            }
        }

        /// <summary>Downloads to a file. A stopped download carries on where it was. A wrong checksum is an error.</summary>
        public static string File(string url, string path, string sha256, Reporter to)
        {
            if (System.IO.File.Exists(path))
            {
                if (!string.IsNullOrEmpty(sha256) && Sha256(path) == sha256.ToLowerInvariant()) return path;
                System.IO.File.Delete(path);
            }
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            var part = path + ".part";
            to.Say("Downloading " + Path.GetFileName(path) + "...");
            for (var attempt = 1; ; attempt++)
            {
                try { Fetch(url, part, to); break; }
                catch (Exception e) when (!(e is PlayerException) && !to.Cancel.IsCancellationRequested
                                          && (e is HttpRequestException || e is IOException || e is WebException || e is OperationCanceledException))
                {
                    if (attempt == 4) throw Failed(url, Reason(e), e);
                    to.Say("  connection lost, trying again...");
                    to.Cancel.WaitHandle.WaitOne(attempt * 3000);
                    to.Cancel.ThrowIfCancellationRequested();
                }
            }
            if (!string.IsNullOrEmpty(sha256) && Sha256(part) != sha256.ToLowerInvariant())
            {
                System.IO.File.Delete(part);
                throw new PlayerException(Path.GetFileName(path) + " did not match its expected checksum, so it was deleted. Try again. If it keeps happening, the file was changed at its source.");
            }
            System.IO.File.Move(part, path);
            to.Progress(0);
            return path;
        }

        static void Fetch(string url, string part, Reporter to)
        {
            var have = System.IO.File.Exists(part) ? new FileInfo(part).Length : 0;
            var ask = new HttpRequestMessage(HttpMethod.Get, url);
            if (have > 0) ask.Headers.Range = new RangeHeaderValue(have, null);
            using (var answer = http.SendAsync(ask, HttpCompletionOption.ResponseHeadersRead, to.Cancel).GetAwaiter().GetResult())
            {
                if (answer.StatusCode == HttpStatusCode.RequestedRangeNotSatisfiable) { System.IO.File.Delete(part); throw new IOException("stale partial download"); }
                if (!answer.IsSuccessStatusCode) throw Failed(url, "the site answered " + (int)answer.StatusCode);
                if (answer.StatusCode != HttpStatusCode.PartialContent) have = 0;
                var size = answer.Content.Headers.ContentLength;
                using (var from = answer.Content.ReadAsStreamAsync().GetAwaiter().GetResult())
                using (var into = new FileStream(part, have > 0 ? FileMode.Append : FileMode.Create))
                {
                    var buffer = new byte[1 << 17];
                    long done = 0; int read;
                    while ((read = from.ReadAsync(buffer, 0, buffer.Length, to.Cancel).GetAwaiter().GetResult()) > 0)
                    {
                        into.Write(buffer, 0, read);
                        done += read;
                        to.Progress(size > 0 ? (double)(have + done) / (have + size.Value) : -1);
                    }
                    if (size.HasValue && done != size.Value) throw new IOException("the download stopped early");
                }
            }
        }

        static PlayerException Failed(string url, string why, Exception inner = null) =>
            new PlayerException("Could not download from " + new Uri(url).Host + " (" + why + ").\n" + url, inner);

        static string Reason(Exception e)
        {
            if (e is OperationCanceledException) return "no answer in time";
            while (e.InnerException != null) e = e.InnerException;
            return e.Message;
        }

        public static string Sha256(string path)
        {
            using (var sha = SHA256.Create())
            using (var stream = System.IO.File.OpenRead(path))
                return BitConverter.ToString(sha.ComputeHash(stream)).Replace("-", "").ToLowerInvariant();
        }
    }

    public static class Zip
    {
        /// <summary>Unpacks a zip. place() gives each entry's path below target, or null to leave it out.</summary>
        public static void Extract(string zip, string target, Func<string, string> place, Reporter to)
        {
            using (var archive = Open(zip))
            {
                var entries = archive.Entries.Where(e => !IsFolder(e)).ToList();
                for (var i = 0; i < entries.Count; i++)
                {
                    to.Cancel.ThrowIfCancellationRequested();
                    if (i % 50 == 0) to.Progress((double)i / entries.Count);
                    var rel = place(entries[i].FullName.Replace('\\', '/'));
                    if (string.IsNullOrEmpty(rel)) continue;
                    var path = Files.Inside(target, rel);
                    Directory.CreateDirectory(Path.GetDirectoryName(path));
                    entries[i].ExtractToFile(path, true);
                }
            }
            to.Progress(0);
        }

        public static ZipArchive Open(string zip)
        {
            try { return ZipFile.OpenRead(zip); }
            catch (InvalidDataException e) { throw new PlayerException(Path.GetFileName(zip) + " is not a complete zip file.", e); }
        }

        static bool IsFolder(ZipArchiveEntry entry) => entry.FullName.EndsWith("/") || entry.FullName.EndsWith("\\");

        public static List<string> Names(string zip)
        {
            using (var archive = Open(zip)) return archive.Entries.Where(e => !IsFolder(e)).Select(e => e.FullName.Replace('\\', '/')).ToList();
        }

        /// <summary>The path without its first folder ("Ashita-v4beta-abc/addons/x" is "addons/x").</summary>
        public static string DropTop(string name)
        {
            var slash = name.IndexOf('/');
            return slash < 0 ? null : name.Substring(slash + 1);
        }
    }
}
