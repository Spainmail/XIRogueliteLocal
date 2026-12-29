using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Linq;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

namespace Roguelite
{
    class MainForm : Form
    {
        const int PageLeft = 172, PageTop = 86, W = PageLeft + Look.Wide + 24, H = PageTop + 454 + 62;   // where the pages start, and the window
        readonly World world;
        readonly Banner banner = new Banner { Bounds = new Rectangle(0, 0, W, 76) };
        readonly Bar bar = new Bar { Bounds = new Rectangle(12, H - 22, W - 24, 14) };
        readonly Label status = Look.Label("", 14, H - 42, W - 28, 18, Look.White);
        readonly Dictionary<string, Panel> pages = new Dictionary<string, Panel>();
        readonly Menu menu = new Menu { Bounds = new Rectangle(12, PageTop - 2, PageLeft - 32, 290) };
        readonly TextBox log = new TextBox { Multiline = true, ReadOnly = true, ScrollBars = ScrollBars.Vertical, BorderStyle = BorderStyle.FixedSingle, BackColor = Look.Panel, ForeColor = Look.Text, Font = Look.Normal, WordWrap = true, MaxLength = 0 };
        readonly List<Control> lockable = new List<Control>();      // what must not be used while something is running
        CancellationTokenSource work;
        bool playing, closing;
        string page;

        // PLAY
        Button play; Label playText; Label playInfo; Scene scene; PartyTable party;
        // SETUP
        TextBox gameFolder; RadioButton useCopy, useExisting; ComboBox serverFrom; Label steps, gameInfo; string serverZip = "";
        // UPGRADES
        UpgradePage upgrades; bool upgrading;
        // MACROS
        MacroPage macros;
        // OPTIONS
        TextBox myName; ComboBox myRace, myFace, mySize; bool fillingOptions;
        // ADD-ONS
        DataGridView addons; TextBox filter;

        Config Config => world.Install.Config;

        public MainForm(World world)
        {
            this.world = world;
            Text = App.Name; FormBorderStyle = FormBorderStyle.FixedSingle; MaximizeBox = false; StartPosition = FormStartPosition.CenterScreen;
            BackColor = Look.Back; Font = Look.Normal; AutoScaleDimensions = new SizeF(96, 96); AutoScaleMode = AutoScaleMode.Dpi; ClientSize = new Size(W, H);
            SuspendLayout();
            DoubleBuffered = true;
            Controls.Add(banner); Controls.Add(menu); Controls.Add(status); Controls.Add(bar);
            menu.Picked += Show;
            foreach (var tab in new[] { Tuple.Create("PLAY", (Action<Panel>)BuildPlay), Tuple.Create("UPGRADES", (Action<Panel>)(panel => upgrades = new UpgradePage(world, panel, Upgrade))), Tuple.Create("MACROS", (Action<Panel>)(panel => macros = new MacroPage(world, panel))), Tuple.Create("SETUP", (Action<Panel>)BuildSetup), Tuple.Create("ADD-ONS", (Action<Panel>)BuildAddons), Tuple.Create("OPTIONS", (Action<Panel>)BuildOptions), Tuple.Create("LOG", (Action<Panel>)BuildLog) })
            {
                var panel = tab.Item1 == "PLAY" ? scene = new Scene() : new Panel();
                panel.Bounds = new Rectangle(PageLeft, PageTop, Look.Wide, 454); panel.BackColor = Look.Back; panel.Visible = false;
                tab.Item2(panel);
                menu.Add(tab.Item1);
                pages[tab.Item1] = panel;
                Controls.Add(panel);
            }
            ResumeLayout();
            Activated += (_, e) => banner.Moving = scene.Moving = Config.Animate;
            Deactivate += (_, e) => banner.Moving = scene.Moving = false;
            Show(world.Ready ? "PLAY" : "SETUP");
            Say(world.Ready ? "Ready." : "Choose your game folder, then press INSTALL.");
        }

        void Show(string name)
        {
            page = name;
            menu.Chosen = name;
            foreach (var pair in pages) pair.Value.Visible = pair.Key == name;
            Invalidate();
            Fresh();
            if (NeedsProgress && world.Ready) Upgrade(world.OpenProgress);
        }

        bool NeedsProgress => page == "PLAY" || page == "UPGRADES" || page == "MACROS";

        protected override void OnPaintBackground(PaintEventArgs e)
        {
            Sky.Draw(e.Graphics, this);
            if (page == null || page == "PLAY") return;       // the other pages are a pale sheet with a dark edge
            var sheet = pages[page].Bounds;
            sheet.Inflate(sheet.Left - menu.Right - 8, 8);
            Look.Fill(e.Graphics, sheet, 10, Look.Back, Look.Back, Look.Navy, 3);
        }

        /// <summary>Reads what the visible page shows. Cheap, and only for the page in front.</summary>
        void Fresh()
        {
            bar.Ready = work == null && world.Ready;
            if (page == "PLAY") FreshPlay();
            else if (page == "SETUP") FreshSetup();
            else if (page == "ADD-ONS") FreshAddons();
            else if (page == "UPGRADES") upgrades.Fresh();
            else if (page == "MACROS") macros.Fresh();
            else if (page == "OPTIONS") FreshOptions();
        }

        // ---- running things ----
        void Say(string text)
        {
            if (IsDisposed) return;
            if (InvokeRequired) { try { BeginInvoke((Action)(() => Say(text))); } catch (InvalidOperationException) { } return; }
            var line = DateTime.Now.ToString("HH:mm:ss ") + text.Replace("\r", "").Replace("\n", Environment.NewLine + "         ");
            if (log.TextLength > 200000) log.Clear();
            log.AppendText(line + Environment.NewLine);
            status.Text = text.Split('\n')[0].Trim();
            try { Directory.CreateDirectory(world.Install.Logs); File.AppendAllText(Path.Combine(world.Install.Logs, "launcher.log"), DateTime.Now.ToString("yyyy-MM-dd ") + line + Environment.NewLine); }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { }
        }

        void Progress(double value) { try { BeginInvoke((Action)(() => bar.Value = value)); } catch (InvalidOperationException) { } }

        async void Do(Action<Reporter> job, Action after = null)
        {
            if (work != null) return;
            work = new CancellationTokenSource();
            foreach (var control in lockable) control.Enabled = false;
            Fresh();
            var to = new Reporter { Say = Say, Progress = Progress, Cancel = work.Token };
            string problem = null;
            try { await Task.Run(() => job(to)); }
            catch (OperationCanceledException) { Say("Stopped."); }
            catch (PlayerException e) { problem = e.Message; }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { problem = e.Message + "\n\nClose programs that may be using this folder and try again."; }
            catch (Exception e) { problem = "Unexpected problem: " + e.Message; Say(e.ToString()); }
            work.Dispose(); work = null; playing = false;
            bar.Value = 0;
            foreach (var control in lockable) control.Enabled = true;
            if (closing) { Close(); return; }
            if (problem != null) { Say("PROBLEM: " + problem); MessageBox.Show(this, problem, App.Name, MessageBoxButtons.OK, MessageBoxIcon.Warning); }
            else after?.Invoke();
            Fresh();
        }

        /// <summary>Reads or purchases upgrades. While the world runs this happens beside it, because PLAY is still busy then.</summary>
        async void Upgrade(Action<Reporter> job)
        {
            if (work == null) { Do(to => { world.OpenDatabase(to); job(to); }); return; }
            if (upgrading) return;
            if (!playing || !world.Server.AnyRunning) { Say("Wait until this is finished."); return; }
            upgrading = true;
            string problem = null;
            try { await Task.Run(() => job(new Reporter { Say = Say })); }
            catch (PlayerException e) { problem = e.Message; }
            catch (Exception e) { problem = "Unexpected problem: " + e.Message; Say(e.ToString()); }
            upgrading = false;
            if (IsDisposed) return;
            if (problem != null) { Say("PROBLEM: " + problem); MessageBox.Show(this, problem, App.Name, MessageBoxButtons.OK, MessageBoxIcon.Warning); }
            Fresh();
        }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            base.OnFormClosing(e);
            if (e.CloseReason == CloseReason.WindowsShutDown) { work?.Cancel(); world.StopWorld(new Reporter()); return; }
            if (work != null)
            {
                e.Cancel = true;
                if (closing) return;
                if (playing && Ashita.GameRunning && MessageBox.Show(this, "The game is still open. Closing the launcher stops the world and disconnects you.\n\nClose anyway?", App.Name, MessageBoxButtons.YesNo) != DialogResult.Yes) return;
                closing = true;                               // Do() closes the window once the work has stopped cleanly
                Say("Stopping...");
                work?.Cancel();
            }
            else if (world.Server.AnyRunning || world.Database.Running)
            {
                e.Cancel = true;
                closing = true;
                Do(world.StopWorld);
            }
        }

        // ---- PLAY ----
        void BuildPlay(Panel panel)
        {
            party = new PartyTable(world, panel, Upgrade);
            scene.Card = new Rectangle(4, 246, 430, 74);
            playInfo = new Columns(90) { Bounds = new Rectangle(20, 259, 400, 52) };
            play = Look.Button("PLAY", 520, 338, 360, (_, e) => PressPlay(), 64);
            play.Font = Look.Big; play.ForeColor = Look.Bright;
            playText = Look.Label("", 425, 410, 550, 20, Look.White); playText.TextAlign = ContentAlignment.MiddleCenter; playText.Font = Look.Bold;
            panel.Controls.AddRange(new Control[] { play, playText, playInfo });
        }

        void PressPlay()
        {
            if (playing) { if (!Ashita.GameRunning || MessageBox.Show(this, "Stop the world while you are playing? You will be disconnected.", App.Name, MessageBoxButtons.YesNo) == DialogResult.Yes) { Say("Stopping..."); work?.Cancel(); } return; }
            if (work != null) return;
            if (!world.Ready) { Show("SETUP"); return; }
            if (world.Server.Differs != null && MessageBox.Show(this, world.Server.Differs + "\n\nNew things will be missing or not work until both are the same version. Play anyway?", App.Name, MessageBoxButtons.YesNo, MessageBoxIcon.Warning, MessageBoxDefaultButton.Button2) != DialogResult.Yes) { Show("SETUP"); return; }
            playing = true;
            Do(world.Play, () => { if (NeedsProgress) Show(page); });   // the run may have paid something
        }

        void FreshPlay()
        {
            var ready = world.Ready;
            play.Text = playing ? "STOP" : ready ? "PLAY" : "SET UP";
            play.Enabled = playing || work == null;
            playText.Text = playing ? "The world is running. It stops when you close the game." : world.Server.AnyRunning ? "The world is still running. PLAY joins it again." : ready ? world.Server.Differs ?? "" : "Not installed yet.";
            party.Fresh();
            var mine = world.Progress;
            scene.Bare = !ready || mine == null;
            if (!ready || mine == null) { playInfo.Text = ""; return; }
            var bought = mine.Rules.meritGroups.Where(g => g.nextRun).SelectMany(g => g.upgrades).Where(u => mine.Rank(u) > 0).Select(u => u.name).ToList();
            playInfo.Text = $"Merits\t{mine.Merits:N0}\nChapter\t1\nNext run\t{(bought.Count == 0 ? "nothing extra purchased" : string.Join(", ", bought))}";
        }

        // ---- SETUP ----
        void BuildSetup(Panel panel)
        {
            gameFolder = Look.Box(0, 22, 770);
            gameInfo = Look.Label("", 0, 48, Look.Wide, 18, Look.Dim);
            useCopy = Look.Radio("Make a separate copy of the game (recommended: your own install is never touched)", 0, 72, Look.Wide, Config.UseCopy);
            useExisting = Look.Radio("Use my installed game as it is (saves disk space)", 0, 94, Look.Wide, !Config.UseCopy);
            serverFrom = Look.Drop(110, 126, 360, "Download the latest server", "Server package from this PC (.zip)...", "A server I built myself (folder)...");
            serverFrom.SelectedIndex = string.IsNullOrEmpty(Config.OwnServerDir) ? 0 : 2;
            serverFrom.SelectionChangeCommitted += (_, e) => PickServer();
            steps = new Columns(22, 182) { Bounds = new Rectangle(0, 166, 760, 126) };
            var go = Look.Button("INSTALL", 780, 166, 156, (_, e) => PressInstall(), 44);
            go.ForeColor = Look.Bright;
            var stop = Look.Button("Stop", 780, 214, 156, (_, e) => { if (!playing) work?.Cancel(); });
            gameFolder.Text = Config.SourceFfxi != "" ? Config.SourceFfxi : Game.Find()?.Ffxi ?? "";
            gameFolder.TextChanged += (_, e) => GameInfo();
            var browse = Look.Button("Browse", 778, 20, 76, (_, e) => { using (var pick = new FolderBrowserDialog { Description = "Pick your FINAL FANTASY XI folder", SelectedPath = Directory.Exists(gameFolder.Text) ? gameFolder.Text : "" }) if (pick.ShowDialog(this) == DialogResult.OK) gameFolder.Text = pick.SelectedPath; });
            var find = Look.Button("Find", 860, 20, 76, (_, e) => { var found = Game.Find(); if (found != null) gameFolder.Text = found.Ffxi; else MessageBox.Show(this, "FINAL FANTASY XI was not found on this PC. If it is not installed yet, see part 1 of INSTALL.md. Otherwise use Browse.", App.Name); });
            var update = Look.Button("Update server", 0, 300, 150, (_, e) => UpdateServer());
            var ashita = Look.Button("Update Ashita", 158, 300, 150, (_, e) => Do(to => { if (Ashita.GameRunning) throw new PlayerException("Close the game first."); world.Ashita.Download(to, true); to.Say("Ashita is up to date."); }));
            panel.Controls.AddRange(new Control[] { Look.Label("Your updated FINAL FANTASY XI folder", 0, 0, 500, 18, Look.Bright), gameFolder, browse, find, gameInfo, useCopy, useExisting, Look.Label("Game server", 0, 130, 100), serverFrom, steps, go, stop, update, ashita,
                Look.Label("PLAY uses what is installed. Nothing updates by itself.", 0, 330, Look.Wide, 16, Look.Dim) });
            lockable.AddRange(new Control[] { gameFolder, browse, find, useCopy, useExisting, serverFrom, go, update, ashita });
        }

        void PickServer()
        {
            serverZip = "";
            if (serverFrom.SelectedIndex == 1)
            {
                using (var pick = new OpenFileDialog { Filter = "Server package|*.zip", Title = "Pick the server package" })
                    if (pick.ShowDialog(this) == DialogResult.OK) { serverZip = pick.FileName; Say("INSTALL will use " + pick.FileName); return; }
            }
            else if (serverFrom.SelectedIndex == 2)
            {
                using (var pick = new FolderBrowserDialog { Description = "Pick your built LandSandBoat folder (the one with xi_map.exe)" })
                    if (pick.ShowDialog(this) == DialogResult.OK)
                    {
                        if (Server.IsServer(pick.SelectedPath)) { Config.OwnServerDir = pick.SelectedPath; world.Install.Save(); Say("Using the server in " + pick.SelectedPath); FreshSetup(); return; }
                        MessageBox.Show(this, "That folder has no built server (xi_map.exe and the others). Build it first.", App.Name);
                    }
            }
            Config.OwnServerDir = ""; world.Install.Save();
            serverFrom.SelectedIndex = 0;
            FreshSetup();
        }

        void PressInstall()
        {
            var folder = gameFolder.Text.Trim(); var copy = useCopy.Checked; var zip = serverZip;
            Do(to => world.Setup(folder, copy, zip, to), () => { serverZip = ""; if (Config.OwnServerDir == "") serverFrom.SelectedIndex = 0; Show("PLAY"); });
        }

        void UpdateServer()
        {
            var zip = serverZip;
            if (Config.OwnServerDir != "") { MessageBox.Show(this, "You use a server you built yourself. Update it with git and tools\\dbtool.py.", App.Name); return; }
            if (!world.Ready) { MessageBox.Show(this, "Press INSTALL first.", App.Name); return; }
            Do(to => world.UpdateServer(zip, to), () => { serverZip = ""; serverFrom.SelectedIndex = 0; });
        }

        void GameInfo()
        {
            var text = gameFolder.Text.Trim();
            try
            {
                var game = Game.Pick(text);
                var old = Game.TooOld(game.Ffxi, world.Server.ClientVersion);
                gameInfo.Text = old != null ? "Too old for the server: pick the folder that PlayOnline updates." : "Found. Game version from " + (Game.Build(game.Ffxi)?.ToString("MMMM yyyy", System.Globalization.CultureInfo.InvariantCulture) ?? "an unknown date") + ", " + game.Language + ".";
                gameInfo.ForeColor = old != null ? Look.Warn : Look.Dim;
            }
            catch (Exception e) when (e is PlayerException || e is ArgumentException || e is NotSupportedException || e is IOException) { gameInfo.Text = text == "" ? "Not found. Install and update the game first: INSTALL.md, part 1." : "No complete FINAL FANTASY XI in this folder."; gameInfo.ForeColor = Look.Warn; }
        }

        void FreshSetup()
        {
            GameInfo();
            steps.Text = string.Join("\n", world.Status().Select(s => (s.Done ? "\u2713" : "-") + "\t" + s.Name + "\t" + (s.State.Length > 80 ? s.State.Substring(0, 79) + "~" : s.State))) + "\n\tLauncher\tv" + App.Version;
        }

        // ---- ADD-ONS ----
        void BuildAddons(Panel panel)
        {
            filter = Look.Box(50, 0, 180);
            filter.TextChanged += (_, e) => FreshAddons();
            addons = Look.Grid(0, 30, Look.Wide, 392);
            addons.Columns.Add(new DataGridViewTextBoxColumn { HeaderText = "On", Width = 40, ReadOnly = true });
            addons.Columns.Add(new DataGridViewTextBoxColumn { HeaderText = "Name", Width = 130, ReadOnly = true });
            addons.Columns.Add(new DataGridViewTextBoxColumn { HeaderText = "What it does", AutoSizeMode = DataGridViewAutoSizeColumnMode.Fill, ReadOnly = true, DefaultCellStyle = new DataGridViewCellStyle { WrapMode = DataGridViewTriState.True } });
            addons.Columns.Add(new DataGridViewTextBoxColumn { HeaderText = "", Width = 84, ReadOnly = true });
            foreach (DataGridViewColumn column in addons.Columns) column.SortMode = DataGridViewColumnSortMode.NotSortable;
            addons.CellClick += (_, e) => { if (e.RowIndex >= 0 && (e.ColumnIndex == 0 || e.ColumnIndex == 3)) PressAddon(e.RowIndex, e.ColumnIndex); };
            addons.KeyDown += (_, e) => { if (e.KeyCode == Keys.Space && addons.CurrentRow != null) { PressAddon(addons.CurrentRow.Index, 0); e.Handled = true; } };
            var web = Look.Button("Install from a link...", 0, 428, 180, (_, e) => InstallLink());
            var file = Look.Button("Install from a zip...", 188, 428, 180, (_, e) => InstallFile());
            var open = Look.Button("Open folder", 376, 428, 120, (_, e) => { if (Directory.Exists(world.Install.Ashita)) Look.Open(Path.Combine(world.Install.Ashita, "addons")); });
            panel.Controls.AddRange(new Control[] { Look.Label("Find", 0, 3, 48), filter, Look.Label("Changes apply the next time you press PLAY.", 250, 3, 386, 18, Look.Dim), addons, web, file, open });
            lockable.AddRange(new Control[] { addons, web, file });
        }

        void FreshAddons()
        {
            var top = addons.FirstDisplayedScrollingRowIndex;
            var chosen = addons.CurrentRow?.Index ?? 0;
            addons.SuspendLayout();
            addons.Rows.Clear();
            foreach (var one in world.Ashita.List())
            {
                if (filter.Text != "" && (one.Name + " " + one.Description).IndexOf(filter.Text, StringComparison.OrdinalIgnoreCase) < 0) continue;
                var row = addons.Rows[addons.Rows.Add(one.Installed ? one.On ? "[x]" : "[ ]" : "", (one.Catalog?.name ?? one.Name) + (one.Plugin ? " *" : ""), one.Description, !one.Installed ? "INSTALL" : one.Needed ? "" : "remove")];
                row.Tag = one;
                var lines = TextRenderer.MeasureText(one.Description, Look.Normal, new Size(addons.Columns[2].Width - 10, 0), TextFormatFlags.WordBreak | TextFormatFlags.NoPrefix).Height;
                row.Height = Math.Max(row.Height, lines + 6);
                row.Cells[2].ToolTipText = one.Description + (one.Author == "" ? "" : "\nby " + one.Author) + (one.Version == "" ? "" : "\nversion " + one.Version) + (one.Catalog == null ? "" : "\n" + one.Catalog.license + ", " + one.Catalog.homepage) + (one.Plugin ? "\n* plugin" : "");
                if (!one.Installed) { row.DefaultCellStyle.ForeColor = Look.Dim; row.Cells[3].Style.ForeColor = Look.Bright; } else if (one.On) row.Cells[0].Style.ForeColor = Look.Bright;
            }
            if (addons.Rows.Count > 0) { addons.CurrentCell = addons.Rows[Math.Min(chosen, addons.Rows.Count - 1)].Cells[1]; if (top > 0) addons.FirstDisplayedScrollingRowIndex = Math.Min(top, addons.Rows.Count - 1); }
            addons.ResumeLayout();
        }

        void PressAddon(int index, int column)
        {
            var one = (Ashita.Extension)addons.Rows[index].Tag;
            if (!one.Installed)
            {
                if (column == 3) Do(to => { if (!world.Ashita.Installed) throw new PlayerException("Install Ashita first (SETUP page)."); world.Ashita.InstallEntry(one.Catalog, to); to.Say(one.Catalog.name + " is installed and on."); });
            }
            else if (one.Needed) { }
            else if (column == 0) { world.Ashita.Turn(one, !one.On); FreshAddons(); }
            else if (MessageBox.Show(this, "Remove " + one.Name + "? Its folder moves to the \"removed\" folder next to the launcher.", App.Name, MessageBoxButtons.YesNo) == DialogResult.Yes)
                Do(to => { if (Ashita.GameRunning) throw new PlayerException("Close the game first."); world.Ashita.Remove(one); to.Say(one.Name + " was removed."); });
        }

        const string Trust = "Add-ons are programs. They run inside the game with administrator rights, so only install ones whose author you trust.";

        void InstallLink()
        {
            using (var ask = new Form { Text = "Install an add-on", ClientSize = new Size(480, 150), FormBorderStyle = FormBorderStyle.FixedDialog, MaximizeBox = false, MinimizeBox = false, StartPosition = FormStartPosition.CenterParent, BackColor = Look.Back, Font = Look.Normal })
            {
                var box = Look.Box(12, 32, 456);
                var yes = Look.Button("Install", 292, 112, 84, (_, e) => ask.DialogResult = DialogResult.OK);
                var no = Look.Button("Cancel", 384, 112, 84, (_, e) => ask.DialogResult = DialogResult.Cancel);
                ask.Controls.AddRange(new Control[] { Look.Label("GitHub page of an Ashita v4 add-on, or a link to its .zip", 12, 10, 456), box, Look.Label(Trust, 12, 62, 456, 44, Look.Warn), yes, no });
                ask.AcceptButton = yes; ask.CancelButton = no;
                if (ask.ShowDialog(this) != DialogResult.OK || box.Text.Trim() == "") return;
                var link = box.Text;
                Do(to => to.Say("Installed and switched on: " + string.Join(", ", world.Ashita.InstallAddress(link, to))));
            }
        }

        void InstallFile()
        {
            using (var pick = new OpenFileDialog { Filter = "Add-on|*.zip", Title = "Pick an Ashita v4 add-on" })
            {
                if (pick.ShowDialog(this) != DialogResult.OK || MessageBox.Show(this, Trust + "\n\nInstall " + Path.GetFileName(pick.FileName) + "?", App.Name, MessageBoxButtons.YesNo) != DialogResult.Yes) return;
                Do(to => to.Say("Installed and switched on: " + string.Join(", ", world.Ashita.InstallZip(pick.FileName, to))));
            }
        }

        // ---- OPTIONS ----
        void BuildOptions(Panel panel)
        {
            var sizes = new List<string> { "1280 x 720", "1600 x 900", "1920 x 1080", "2560 x 1440", "3840 x 2160" };
            var mine = Config.Width + " x " + Config.Height;
            if (!sizes.Contains(mine)) sizes.Insert(0, mine);
            var size = Look.Drop(170, 24, 200, sizes.ToArray()); size.SelectedItem = mine;
            size.SelectedIndexChanged += (_, e) => { var parts = ((string)size.SelectedItem).Split('x'); Config.Width = int.Parse(parts[0]); Config.Height = int.Parse(parts[1]); world.Install.Save(); };
            var modes = new[] { 1, 3, 0 };
            var mode = Look.Drop(170, 52, 200, "Window", "Borderless window", "Full screen"); mode.SelectedIndex = Math.Max(0, Array.IndexOf(modes, Config.WindowMode));
            mode.SelectedIndexChanged += (_, e) => { Config.WindowMode = modes[mode.SelectedIndex]; world.Install.Save(); };
            var depths = new[] { 1024, 2048, 4096 };
            var depth = Look.Drop(170, 80, 200, "Low (1024)", "Normal (2048)", "High (4096)"); depth.SelectedIndex = Math.Max(0, Array.IndexOf(depths, Config.Background));
            depth.SelectedIndexChanged += (_, e) => { Config.Background = depths[depth.SelectedIndex]; world.Install.Save(); };
            var keep = Look.Check("Keep the world running after I close the game", 0, 112, 500, Config.KeepWorldRunning);
            keep.CheckedChanged += (_, e) => { Config.KeepWorldRunning = keep.Checked; world.Install.Save(); };
            var move = Look.Check("Animate this window", 0, 136, 500, Config.Animate);
            move.CheckedChanged += (_, e) => { Config.Animate = banner.Moving = scene.Moving = move.Checked; world.Install.Save(); };
            var texts = Look.Check("Show the growing defense of armor in its description (only in a separate copy of the game)", 0, 168, 800, Config.ItemTexts);
            texts.CheckedChanged += (_, e) => { Config.ItemTexts = texts.Checked; world.Install.Save(); };
            var straight = Look.Check("PLAY goes straight into a run, past the title screen", 480, 136, 456, Config.StartRun);
            straight.CheckedChanged += (_, e) => { Config.StartRun = straight.Checked; world.Install.Save(); };
            myName = Look.Box(570, 24, 200); myName.MaxLength = 15;
            myName.Leave += (_, e) => SaveMyName();
            myName.KeyDown += (_, e) => { if (e.KeyCode != Keys.Enter) return; e.SuppressKeyPress = true; SaveMyName(); };
            myRace = Look.Drop(570, 52, 200, Member.Races); myFace = Look.Drop(570, 80, 90, Member.Faces); mySize = Look.Drop(680, 80, 90, Member.Sizes);
            foreach (var one in new[] { myRace, myFace, mySize })
                one.SelectedIndexChanged += (_, e) => { if (fillingOptions) return; Config.MyRace = myRace.SelectedIndex + 1; Config.MyFace = myFace.SelectedIndex; Config.MySize = mySize.SelectedIndex; world.Install.Save(); };
            Slider Volume(int y, int value, Action<int> save)
            {
                var slider = new Slider { Bounds = new Rectangle(570, y, 240, 22), Value = value };
                slider.Changed += () => { save(slider.Value); world.Install.Save(); };
                return slider;
            }
            var music = Volume(294, Config.Music, v => Config.Music = v);
            var effects = Volume(322, Config.Effects, v => Config.Effects = v);
            var backup = Look.Button("Back up now", 0, 224, 150, (_, e) => Do(world.Backup));
            var restore = Look.Button("Restore...", 158, 224, 150, (_, e) =>
            {
                using (var pick = new OpenFileDialog { Filter = "Backup|*.sql", InitialDirectory = Directory.Exists(world.Install.Backups) ? world.Install.Backups : world.Install.Root })
                    if (pick.ShowDialog(this) == DialogResult.OK && MessageBox.Show(this, "Replace every character and the whole world with this backup?\n\nThe world as it is now is backed up first.", App.Name, MessageBoxButtons.YesNo) == DialogResult.Yes) Do(to => world.Restore(pick.FileName, to));
            });
            var account = Look.Button("Show login", 0, 296, 150, (_, e) => MessageBox.Show(this, Config.Login == "" ? "The account is made during INSTALL." : "You never need to type these. The launcher logs you in.\n\nName: " + Config.Login + "\nPassword: " + Config.Password, App.Name));
            var give = Look.Button("Add test points", 328, 224, 150, (_, e) => Upgrade(to => { world.OpenProgress(to); world.Progress.Give(500, 5000); to.Say("Added 500 merits, and 5,000 job points for every job."); }));
            var reset = Look.Button("Reset progress", 486, 224, 150, (_, e) =>
            {
                if (MessageBox.Show(this, "Start over? This removes all merits and job points, and every job and upgrade you unlocked or purchased with them.\n\nYour party stays. Those with a job that is locked again become Warriors, support jobs are taken off, and those who no longer fit in the party wait until there is room again.\n\nThe launcher makes a backup first.", App.Name, MessageBoxButtons.YesNo, MessageBoxIcon.Warning, MessageBoxDefaultButton.Button2) == DialogResult.Yes)
                    Do(world.ResetProgress);
            });
            panel.Controls.AddRange(new Control[]
            {
                Look.Label("Your character", 480, 0, 300, 18, Look.Bright), Look.Label("Name", 480, 28, 88), myName, Look.Label("Race", 480, 56, 88), myRace, Look.Label("Face, size", 480, 84, 88), myFace, mySize,
                Look.Label("It is made anew every time you press PLAY.", 480, 112, 456, 18, Look.Dim), straight,
                Look.Label("Volume", 480, 272, 300, 18, Look.Bright), Look.Label("BGM", 480, 297, 88), music, Look.Label("SFX", 480, 325, 88), effects,
                Look.Label("Set at every start of the game. You can still change it in the game's menu while you play.", 480, 350, 456, 34, Look.Dim),
                Look.Label("Lasting progress", 328, 200, 300, 18, Look.Bright), give, reset,
                Look.Label("Screen", 0, 0, 300, 18, Look.Bright), Look.Label("Size", 0, 28, 160), size, Look.Label("Mode", 0, 56, 160), mode, Look.Label("3D quality", 0, 84, 160), depth, keep, move, texts,
                Look.Label("Characters and world", 0, 200, 300, 18, Look.Bright), backup, restore,
                Look.Label("More", 0, 272, 300, 18, Look.Bright), account, Look.Button("Open folder", 158, 296, 150, (_, e) => Look.Open(world.Install.Root))
            });
            lockable.AddRange(new Control[] { backup, restore, give, reset });
        }

        void FreshOptions()
        {
            fillingOptions = true;
            if (!myName.Focused) myName.Text = Config.MyName;
            myRace.SelectedIndex = Config.MyRace - 1; myFace.SelectedIndex = Config.MyFace; mySize.SelectedIndex = Config.MySize;
            fillingOptions = false;
        }

        void SaveMyName()
        {
            var name = myName.Text;
            if (!world.Ready || name.Trim() == Config.MyName || work != null) return;
            Upgrade(to => { if (world.Party == null) world.OpenProgress(to); world.Party.SetName(0, name); to.Say("Your character is named " + Config.MyName + " from now on."); });
        }

        // ---- LOG ----
        void BuildLog(Panel panel)
        {
            log.Bounds = new Rectangle(0, 0, Look.Wide, 420);
            panel.Controls.AddRange(new Control[] { log, Look.Button("Copy", 0, 428, 100, (_, e) => { if (log.TextLength > 0) Clipboard.SetText(log.Text); }), Look.Button("Open logs folder", 108, 428, 160, (_, e) => { Directory.CreateDirectory(world.Install.Logs); Look.Open(world.Install.Logs); }) });
        }
    }
}
