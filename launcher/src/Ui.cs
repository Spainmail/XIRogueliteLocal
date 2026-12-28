using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Linq;
using System.Windows.Forms;

namespace Roguelite
{
    /// <summary>The look: a small fixed window, black, green and square. No pictures.</summary>
    static class Look
    {
        public static readonly Color Back = Color.FromArgb(12, 14, 18), Panel = Color.FromArgb(22, 26, 32), Line = Color.FromArgb(58, 74, 78),
            Text = Color.FromArgb(198, 214, 206), Dim = Color.FromArgb(128, 146, 142), Bright = Color.FromArgb(92, 240, 160), Warn = Color.FromArgb(255, 190, 90);
        public const int Wide = 936;                          // of a page, between the window's margins
        static readonly string Face = new[] { "Consolas", "Lucida Console", "DejaVu Sans Mono" }.FirstOrDefault(HasFont) ?? FontFamily.GenericMonospace.Name;
        public static readonly Font Normal = new Font(Face, 9f), Big = new Font(Face, 18f, FontStyle.Bold), Bold = new Font(Face, 9f, FontStyle.Bold), Marks = new Font("Segoe UI Symbol", 9f);

        static bool HasFont(string name) { using (var font = new Font(name, 9f)) return font.Name == name; }

        public static Button Button(string text, int x, int y, int width, EventHandler click, int height = 26)
        {
            var button = new FlatButton { Text = text, Bounds = new Rectangle(x, y, width, height), FlatStyle = FlatStyle.Flat, BackColor = Panel, ForeColor = Text, Font = Normal, UseVisualStyleBackColor = false };
            button.FlatAppearance.BorderColor = Line;
            button.FlatAppearance.MouseOverBackColor = Color.FromArgb(34, 48, 48);
            button.FlatAppearance.MouseDownBackColor = Color.FromArgb(44, 70, 62);
            button.Click += click;
            return button;
        }

        public static Label Label(string text, int x, int y, int width, int height = 18, Color? color = null) =>
            new Label { Text = text, Bounds = new Rectangle(x, y, width, height), ForeColor = color ?? Text, BackColor = Color.Transparent, Font = Normal, UseMnemonic = false };

        public static TextBox Box(int x, int y, int width) => new TextBox { Bounds = new Rectangle(x, y, width, 22), BorderStyle = BorderStyle.FixedSingle, BackColor = Panel, ForeColor = Text, Font = Normal };

        public static CheckBox Check(string text, int x, int y, int width, bool on) => new FlatCheck { Text = text, Bounds = new Rectangle(x, y, width, 22), Checked = on, ForeColor = Text, Font = Normal, FlatStyle = FlatStyle.Flat, UseMnemonic = false };
        public static RadioButton Radio(string text, int x, int y, int width, bool on) => new FlatRadio { Text = text, Bounds = new Rectangle(x, y, width, 22), Checked = on, ForeColor = Text, Font = Normal, FlatStyle = FlatStyle.Flat, UseMnemonic = false };

        public static ComboBox Drop(int x, int y, int width, params string[] items)
        {
            var box = new ComboBox { Bounds = new Rectangle(x, y, width, 22), DropDownStyle = ComboBoxStyle.DropDownList, FlatStyle = FlatStyle.Flat, BackColor = Panel, ForeColor = Text, Font = Normal };
            box.Items.AddRange(items);
            return box;
        }

        public static DataGridView Grid(int x, int y, int width, int height)
        {
            var grid = new DataGridView
            {
                Bounds = new Rectangle(x, y, width, height), BackgroundColor = Back, GridColor = Color.FromArgb(34, 40, 46), BorderStyle = BorderStyle.FixedSingle, Font = Normal,
                RowHeadersVisible = false, AllowUserToAddRows = false, AllowUserToDeleteRows = false, AllowUserToResizeRows = false, AllowUserToResizeColumns = false,
                SelectionMode = DataGridViewSelectionMode.FullRowSelect, MultiSelect = false, EnableHeadersVisualStyles = false, ColumnHeadersBorderStyle = DataGridViewHeaderBorderStyle.Single,
                CellBorderStyle = DataGridViewCellBorderStyle.SingleHorizontal, ColumnHeadersHeightSizeMode = DataGridViewColumnHeadersHeightSizeMode.AutoSize
            };
            grid.DefaultCellStyle = new DataGridViewCellStyle { BackColor = Back, ForeColor = Text, SelectionBackColor = Color.FromArgb(30, 54, 48), SelectionForeColor = Bright, Font = Normal };
            grid.ColumnHeadersDefaultCellStyle = new DataGridViewCellStyle { BackColor = Panel, ForeColor = Dim, SelectionBackColor = Panel, Font = Normal };
            typeof(DataGridView).GetProperty("DoubleBuffered", System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic).SetValue(grid, true, null);
            return grid;
        }

        public static void Open(string target)
        {
            try { Process.Start(new ProcessStartInfo(target) { UseShellExecute = true })?.Dispose(); }
            catch (Exception e) when (e is System.ComponentModel.Win32Exception || e is FileNotFoundException) { MessageBox.Show("Could not open " + target + ":\n" + e.Message, App.Name); }
        }
    }

    // Windows draws the text of switched-off controls almost black, which cannot be read on this background
    class FlatButton : Button { protected override void OnPaint(PaintEventArgs e) { base.OnPaint(e); if (!Enabled) Off.Draw(this, e.Graphics, 0, TextFormatFlags.HorizontalCenter); } }
    class FlatCheck : CheckBox { protected override void OnPaint(PaintEventArgs e) { base.OnPaint(e); if (!Enabled) Off.Draw(this, e.Graphics, 16, TextFormatFlags.Left); } }
    class FlatRadio : RadioButton { protected override void OnPaint(PaintEventArgs e) { base.OnPaint(e); if (!Enabled) Off.Draw(this, e.Graphics, 16, TextFormatFlags.Left); } }

    static class Off
    {
        static readonly Color Ink = Color.FromArgb(92, 104, 102);
        public static void Draw(ButtonBase control, Graphics g, int left, TextFormatFlags side)
        {
            var area = new Rectangle(left + 3, 3, control.Width - left - 6, control.Height - 6);
            using (var brush = new SolidBrush(control.BackColor)) g.FillRectangle(brush, area);
            TextRenderer.DrawText(g, control.Text, control.Font, area, Ink, side | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPrefix);
        }
    }

    /// <summary>The strip at the top: a star field and one scrolling line. It stops while the window is not in front.</summary>
    class Banner : Control
    {
        readonly Timer timer = new Timer { Interval = 33 };
        readonly float[,] stars = new float[70, 3];
        readonly Random random = new Random();
        const string Words = "FFXI ROGUELITE   +++   your own Vana'diel, offline, on this PC   +++   built on LandSandBoat, Ashita, xiloader and MariaDB   +++   thanks to everyone behind them, and to XI: Forever Offline for showing the way   +++   ";
        float offset; int wordsWidth;
        public bool Moving { set { timer.Enabled = value; } }

        public Banner()
        {
            SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint, true);
            for (var i = 0; i < stars.GetLength(0); i++) { stars[i, 0] = (float)random.NextDouble(); stars[i, 1] = (float)random.NextDouble(); stars[i, 2] = 0.2f + (float)random.NextDouble(); }
            timer.Tick += (_, e) =>
            {
                offset += 1.6f;
                for (var i = 0; i < stars.GetLength(0); i++) { stars[i, 0] -= stars[i, 2] * 0.004f; if (stars[i, 0] < 0) { stars[i, 0] = 1; stars[i, 1] = (float)random.NextDouble(); } }
                Invalidate();
            };
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            g.Clear(Color.FromArgb(6, 8, 12));
            for (var i = 0; i < stars.GetLength(0); i++)
            {
                var light = (int)(60 + 150 * Math.Min(1, stars[i, 2]));
                using (var brush = new SolidBrush(Color.FromArgb(light / 2, light, light * 3 / 4))) g.FillRectangle(brush, stars[i, 0] * Width, stars[i, 1] * Height, stars[i, 2] > 0.8 ? 2 : 1, stars[i, 2] > 0.8 ? 2 : 1);
            }
            TextRenderer.DrawText(g, "FFXI ROGUELITE", Look.Big, new Point(10, 6), Look.Bright, TextFormatFlags.NoPadding);
            TextRenderer.DrawText(g, "v" + App.Version, Look.Normal, new Rectangle(0, 8, Width - 12, 18), Look.Dim, TextFormatFlags.Right);
            if (wordsWidth == 0) wordsWidth = TextRenderer.MeasureText(g, Words, Look.Normal, Size.Empty, TextFormatFlags.NoPadding).Width;
            var x = -(int)(offset % wordsWidth);
            for (; x < Width; x += wordsWidth) TextRenderer.DrawText(g, Words, Look.Normal, new Point(x, Height - 21), Look.Dim, TextFormatFlags.NoPadding);
            using (var pen = new Pen(Look.Line)) g.DrawLine(pen, 0, Height - 1, Width, Height - 1);
        }

        protected override void Dispose(bool all) { if (all) timer.Dispose(); base.Dispose(all); }
    }

    class Bar : Control
    {
        double value;
        int busy;
        readonly Timer timer = new Timer { Interval = 60 };
        public Bar() { SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint, true); timer.Tick += (_, e) => { busy++; Invalidate(); }; }
        public double Value { set { if (Math.Abs(this.value - value) < 0.002 && value != 0) return; this.value = value; timer.Enabled = value < 0; Invalidate(); } }

        protected override void OnPaint(PaintEventArgs e)
        {
            e.Graphics.Clear(Look.Panel);
            int blocks = Width / 9;
            using (var brush = new SolidBrush(Look.Bright))
                for (var i = 0; i < blocks; i++)
                    if (value < 0 ? (i + blocks - busy % blocks) % blocks < 6 : i < value * blocks) e.Graphics.FillRectangle(brush, 2 + i * 9, 2, 7, Height - 4);
            using (var pen = new Pen(Look.Line)) e.Graphics.DrawRectangle(pen, 0, 0, Width - 1, Height - 1);
        }
        protected override void Dispose(bool all) { if (all) timer.Dispose(); base.Dispose(all); }
    }

    /// <summary>The first start: choose the folder. The launcher copies itself there, so this one file is also the installer.</summary>
    class InstallForm : Form
    {
        readonly TextBox folder = Look.Box(16, 78, 370);
        readonly CheckBox shortcut = Look.Check("Put a shortcut on the desktop", 16, 110, 300, true);
        string result;

        InstallForm(string here)
        {
            Text = App.Name + " installer"; FormBorderStyle = FormBorderStyle.FixedDialog; MaximizeBox = MinimizeBox = false; StartPosition = FormStartPosition.CenterScreen;
            BackColor = Look.Back; Font = Look.Normal; AutoScaleDimensions = new SizeF(96, 96); AutoScaleMode = AutoScaleMode.Dpi; ClientSize = new Size(480, 200);
            folder.Text = App.DefaultFolder;
            Controls.AddRange(new Control[]
            {
                Look.Label("Where should " + App.Name + " live?", 16, 14, 440, 18, Look.Bright),
                Look.Label("It needs about 3 GB, or about 20 GB with its own copy of the\ngame. Do not use Program Files.", 16, 36, 450, 36, Look.Dim),
                folder, Look.Button("Browse", 392, 76, 72, (_, e) => { using (var pick = new FolderBrowserDialog { SelectedPath = Directory.Exists(folder.Text) ? folder.Text : "" }) if (pick.ShowDialog(this) == DialogResult.OK) folder.Text = pick.SelectedPath; }),
                shortcut
            });
            var next = Look.Button("NEXT", 284, 156, 86, (_, e) => Go(here), 30);
            var cancel = Look.Button("Cancel", 378, 156, 86, (_, e) => Close(), 30);
            next.ForeColor = Look.Bright; AcceptButton = next; CancelButton = cancel;
            Controls.Add(next); Controls.Add(cancel);
        }

        void Go(string here)
        {
            try
            {
                var target = Path.GetFullPath(folder.Text.Trim()).TrimEnd('\\');
                if (target.Any(c => c > 126)) throw new PlayerException("Please choose a folder with only plain English letters in its path.");
                if (target.Length < 4) throw new PlayerException("Please choose a folder, not a whole drive.");
                if (new[] { Environment.SpecialFolder.ProgramFiles, Environment.SpecialFolder.ProgramFilesX86, Environment.SpecialFolder.Windows }.Select(Environment.GetFolderPath).Any(p => p != "" && target.StartsWith(p, StringComparison.OrdinalIgnoreCase)))
                    throw new PlayerException("Windows protects that folder. Please choose another one, for example " + App.DefaultFolder + ".");
                Directory.CreateDirectory(target);
                var exe = Path.Combine(target, "RogueliteLauncher.exe");
                var mine = System.Reflection.Assembly.GetExecutingAssembly().Location;
                if (!string.Equals(mine, exe, StringComparison.OrdinalIgnoreCase)) File.Copy(mine, exe, true);
                if (!File.Exists(Path.Combine(target, "launcher.json"))) new Install(target).Save();
                if (shortcut.Checked) Shortcut(exe, target);
                if (!string.Equals(target, here, StringComparison.OrdinalIgnoreCase)) Process.Start(new ProcessStartInfo(exe) { WorkingDirectory = target, UseShellExecute = false })?.Dispose();
                result = target;
                Close();
            }
            catch (Exception e) when (e is PlayerException || e is IOException || e is UnauthorizedAccessException || e is ArgumentException || e is NotSupportedException || e is System.ComponentModel.Win32Exception)
            {
                MessageBox.Show(this, e.Message, App.Name, MessageBoxButtons.OK, MessageBoxIcon.Warning);
            }
        }

        static void Shortcut(string exe, string target)
        {
            try
            {
                dynamic shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
                dynamic link = shell.CreateShortcut(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), App.Name + ".lnk"));
                link.TargetPath = exe; link.WorkingDirectory = target; link.Save();
            }
            catch (Exception) { /* a missing shortcut must not stop the installation */ }
        }

        public static string Ask(string here)
        {
            using (var form = new InstallForm(here)) { Application.Run(form); return form.result; }
        }
    }
}
