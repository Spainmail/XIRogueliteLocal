using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Drawing.Text;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace Roguelite
{
    /// <summary>The look: after the PlayOnline Viewer, with its steel blue, light grey panels and glossy buttons. Everything is drawn here, there are no pictures.</summary>
    static class Look
    {
        public const int Wide = 936;                          // of a page, between its margins
        public static readonly Color Back = Color.FromArgb(222, 227, 236), Panel = Color.FromArgb(250, 250, 244), Line = Color.FromArgb(120, 136, 168),
            Text = Color.FromArgb(28, 36, 56), Dim = Color.FromArgb(92, 104, 130), Bright = Color.FromArgb(22, 84, 180), Warn = Color.FromArgb(172, 82, 0),
            Navy = Color.FromArgb(24, 42, 84), White = Color.FromArgb(244, 248, 255);
        static readonly PrivateFontCollection Own = new PrivateFontCollection();
        static readonly FontFamily Face = Load("viewer-regular.ttf", "viewer-bold.ttf");
        public static readonly Font Normal = new Font(Face, 8.25f), Big = new Font(Face, 18f, FontStyle.Bold), Bold = new Font(Face, 8.25f, FontStyle.Bold), Marks = new Font("Segoe UI Symbol", 9f);

        [DllImport("gdi32.dll")] static extern IntPtr AddFontMemResourceEx(IntPtr font, uint size, IntPtr reserved, out uint count);

        /// <summary>The launcher's own font, after the PlayOnline Viewer. It is part of the exe and is not installed. Windows draws some text with GDI+ and most with GDI, and each needs to know it. The automated tests on Linux use an installed one.</summary>
        static FontFamily Load(params string[] files)
        {
            if (!App.IsWindows) return new FontFamily(new[] { "Roguelite Viewer", "DejaVu Sans" }.First(HasFont));

            foreach (var file in files)
            {
                var data = App.ResourceBytes(file);
                var memory = Marshal.AllocCoTaskMem(data.Length);   // both use it for as long as the launcher runs
                Marshal.Copy(data, 0, memory, data.Length);
                Own.AddMemoryFont(memory, data.Length);
                AddFontMemResourceEx(memory, (uint)data.Length, IntPtr.Zero, out _);
            }

            return Own.Families[0];
        }

        static bool HasFont(string name) { using (var font = new Font(name, 9f)) return font.Name == name; }

        public static Button Button(string text, int x, int y, int width, EventHandler click, int height = 26)
        {
            var button = new FlatButton { Text = text, Bounds = new Rectangle(x, y, width, height), FlatStyle = FlatStyle.Flat, BackColor = Color.Transparent, ForeColor = Text, Font = Bold, UseVisualStyleBackColor = false };
            button.Click += click;
            return button;
        }

        public static Label Label(string text, int x, int y, int width, int height = 18, Color? color = null) =>
            new Label { Text = text, Bounds = new Rectangle(x, y, width, height), ForeColor = color ?? Text, BackColor = Color.Transparent, Font = color == Bright ? Bold : Normal, UseMnemonic = false };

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
                Bounds = new Rectangle(x, y, width, height), BackgroundColor = Color.FromArgb(240, 243, 248), GridColor = Color.FromArgb(206, 213, 226), BorderStyle = BorderStyle.FixedSingle, Font = Normal,
                RowHeadersVisible = false, AllowUserToAddRows = false, AllowUserToDeleteRows = false, AllowUserToResizeRows = false, AllowUserToResizeColumns = false,
                SelectionMode = DataGridViewSelectionMode.FullRowSelect, MultiSelect = false, EnableHeadersVisualStyles = false, ColumnHeadersBorderStyle = DataGridViewHeaderBorderStyle.Single,
                CellBorderStyle = DataGridViewCellBorderStyle.SingleHorizontal, ColumnHeadersHeightSizeMode = DataGridViewColumnHeadersHeightSizeMode.AutoSize
            };
            grid.DefaultCellStyle = new DataGridViewCellStyle { BackColor = Color.FromArgb(240, 243, 248), ForeColor = Text, SelectionBackColor = Color.FromArgb(62, 100, 176), SelectionForeColor = White, Font = Normal };
            grid.ColumnHeadersDefaultCellStyle = new DataGridViewCellStyle { BackColor = Color.FromArgb(112, 130, 170), ForeColor = White, SelectionBackColor = Color.FromArgb(112, 130, 170), Font = Bold };
            typeof(DataGridView).GetProperty("DoubleBuffered", System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic).SetValue(grid, true, null);
            grid.CellPainting += PaintIcon;
            return grid;
        }

        class CellIcon { public Bitmap Image; public int Size; public bool Dim; }

        /// <summary>Puts the icon of a job in front of the text of a cell. Does nothing if the game's files had none.</summary>
        public static void JobIcon(DataGridViewCell cell, int job, int size, bool dim = false)
        {
            var image = JobIcons.Of(job);
            if (image == null) return;
            cell.Tag = new CellIcon { Image = image, Size = size, Dim = dim };
            cell.Style.Padding = new Padding(size + 5, 0, 0, 0);
        }

        static void PaintIcon(object sender, DataGridViewCellPaintingEventArgs e)
        {
            if (e.RowIndex < 0 || e.ColumnIndex < 0 || !(((DataGridView)sender)[e.ColumnIndex, e.RowIndex].Tag is CellIcon icon)) return;
            e.Paint(e.ClipBounds, DataGridViewPaintParts.All);
            DrawIcon(e.Graphics, icon.Image, new Rectangle(e.CellBounds.Left + 3, e.CellBounds.Top + (e.CellBounds.Height - 1 - icon.Size) / 2, icon.Size, icon.Size), icon.Dim);
            e.Handled = true;
        }

        public static void DrawIcon(Graphics g, Bitmap image, Rectangle area, bool dim)
        {
            using (var look = new ImageAttributes())
            {
                if (dim) look.SetColorMatrix(new ColorMatrix { Matrix33 = 0.45f });
                look.SetWrapMode(WrapMode.TileFlipXY);         // or the edges get mixed with nothing
                var before = g.InterpolationMode;
                g.InterpolationMode = InterpolationMode.HighQualityBicubic;
                g.DrawImage(image, area, 0, 0, image.Width, image.Height, GraphicsUnit.Pixel, look);
                g.InterpolationMode = before;
            }
        }

        // ---- drawing ----
        public static GraphicsPath Round(RectangleF area, float radius)
        {
            var path = new GraphicsPath();
            var d = Math.Min(radius * 2, Math.Min(area.Width, area.Height));
            path.AddArc(area.Left, area.Top, d, d, 180, 90);
            path.AddArc(area.Right - d, area.Top, d, d, 270, 90);
            path.AddArc(area.Right - d, area.Bottom - d, d, d, 0, 90);
            path.AddArc(area.Left, area.Bottom - d, d, d, 90, 90);
            path.CloseFigure();
            return path;
        }

        public static void Fill(Graphics g, RectangleF area, float radius, Color top, Color bottom, Color line, float width = 1)
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            using (var path = Round(area, radius))
            using (var brush = new LinearGradientBrush(new RectangleF(area.X, area.Y - 1, area.Width, area.Height + 2), top, bottom, 90f))
            using (var pen = new Pen(line, width))
            {
                g.FillPath(brush, path);
                g.DrawPath(pen, path);
            }
        }

        /// <summary>White text with a dark edge, for text that stands on the sky.</summary>
        public static void Outlined(Graphics g, string text, Font font, RectangleF area, StringAlignment side = StringAlignment.Near)
        {
            g.SmoothingMode = SmoothingMode.AntiAlias;
            using (var path = new GraphicsPath(FillMode.Winding))
            using (var format = new StringFormat(StringFormatFlags.NoWrap) { Alignment = side, LineAlignment = StringAlignment.Center })
            using (var pen = new Pen(Color.FromArgb(200, Navy), 2.4f) { LineJoin = LineJoin.Round })
            using (var brush = new SolidBrush(White))
            {
                path.AddString(text, font.FontFamily, (int)font.Style, font.SizeInPoints * g.DpiY / 72, area, format);
                g.DrawPath(pen, path);
                g.FillPath(brush, path);
            }
        }

        public static void Open(string target)
        {
            try { Process.Start(new ProcessStartInfo(target) { UseShellExecute = true })?.Dispose(); }
            catch (Exception e) when (e is System.ComponentModel.Win32Exception || e is FileNotFoundException) { MessageBox.Show("Could not open " + target + ":\n" + e.Message, App.Name); }
        }
    }

    /// <summary>A glossy blue button. The light one is what to press, or what is chosen: those are the buttons with bright text.</summary>
    class FlatButton : Button
    {
        bool over, down;
        public FlatButton() { SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.SupportsTransparentBackColor, true); }
        protected override void OnMouseEnter(EventArgs e) { over = true; Invalidate(); base.OnMouseEnter(e); }
        protected override void OnMouseLeave(EventArgs e) { over = down = false; Invalidate(); base.OnMouseLeave(e); }
        protected override void OnMouseDown(MouseEventArgs e) { down = true; Invalidate(); base.OnMouseDown(e); }
        protected override void OnMouseUp(MouseEventArgs e) { down = false; Invalidate(); base.OnMouseUp(e); }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            OnPaintBackground(e);
            var light = ForeColor == Look.Bright;
            Color top = light ? Color.FromArgb(214, 238, 252) : Color.FromArgb(112, 142, 204), bottom = light ? Color.FromArgb(104, 168, 220) : Color.FromArgb(42, 70, 144);
            if (!Enabled) { top = Color.FromArgb(196, 203, 216); bottom = Color.FromArgb(168, 177, 194); }
            else if (down) { var swap = top; top = bottom; bottom = swap; }
            else if (over) { top = ControlPaint.Light(top, 0.4f); bottom = ControlPaint.Light(bottom, 0.4f); }
            var area = new RectangleF(1, 1, Width - 3, Height - 3);
            Look.Fill(g, area, Math.Min(Height / 2f, 13), top, bottom, Enabled ? Look.Navy : Look.Line, Focused && ShowFocusCues ? 2 : 1);
            if (Enabled && !down)
                using (var shine = new SolidBrush(Color.FromArgb(light ? 120 : 46, Color.White)))
                using (var path = Look.Round(new RectangleF(4, 3, Width - 9, Height / 2f - 3), Math.Min(Height / 4f, 8)))
                    g.FillPath(shine, path);
            var words = new Rectangle(4, 0, Width - 8, Height - 1);
            TextRenderer.DrawText(g, Text, Font, words, !Enabled ? Color.FromArgb(112, 120, 138) : light ? Look.Navy : Look.White, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPrefix);
        }
    }

    // Windows draws the text of switched-off controls in a colour that is hard to read here
    class FlatCheck : CheckBox { protected override void OnPaint(PaintEventArgs e) { base.OnPaint(e); if (!Enabled) Off.Draw(this, e.Graphics); } }
    class FlatRadio : RadioButton { protected override void OnPaint(PaintEventArgs e) { base.OnPaint(e); if (!Enabled) Off.Draw(this, e.Graphics); } }

    static class Off
    {
        public static void Draw(ButtonBase control, Graphics g)
        {
            var area = new Rectangle(19, 3, control.Width - 22, control.Height - 6);
            using (var brush = new SolidBrush(control.BackColor)) g.FillRectangle(brush, area);
            TextRenderer.DrawText(g, control.Text, control.Font, area, Color.FromArgb(130, 138, 154), TextFormatFlags.Left | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPrefix);
        }
    }

    /// <summary>The background of the whole window. Each control that shows it draws its own part.</summary>
    static class Sky
    {
        static Bitmap picture;

        public static void Draw(Graphics g, Control control)
        {
            var form = control.FindForm();
            if (form == null || form.ClientSize.Width < 1 || form.ClientSize.Height < 1) return;
            if (picture == null || picture.Size != form.ClientSize) { picture?.Dispose(); picture = Paint(form.ClientSize); }
            var at = control == form ? Point.Empty : form.PointToClient(control.PointToScreen(Point.Empty));
            g.DrawImage(picture, control.ClientRectangle, new Rectangle(at, control.ClientSize), GraphicsUnit.Pixel);
        }

        static Bitmap Paint(Size size)
        {
            var made = new Bitmap(size.Width, size.Height);
            using (var g = Graphics.FromImage(made))
            {
                var all = new Rectangle(Point.Empty, size);
                using (var brush = new LinearGradientBrush(all, Color.Black, Color.Black, 90f) { InterpolationColors = new ColorBlend { Colors = new[] { Color.FromArgb(38, 66, 118), Color.FromArgb(84, 118, 170), Color.FromArgb(126, 154, 194), Color.FromArgb(62, 92, 148) }, Positions = new[] { 0f, 0.22f, 0.62f, 1f } } })
                    g.FillRectangle(brush, all);
                g.SmoothingMode = SmoothingMode.AntiAlias;
                // soft light from the upper right, and wide faint arcs
                using (var path = new GraphicsPath())
                {
                    path.AddEllipse(size.Width * 0.35f, -size.Height * 0.5f, size.Width * 0.9f, size.Height * 1.5f);
                    using (var glow = new PathGradientBrush(path) { CenterColor = Color.FromArgb(90, 214, 232, 252), SurroundColors = new[] { Color.FromArgb(0, 214, 232, 252) } }) g.FillPath(glow, path);
                }
                for (var i = 0; i < 5; i++)
                    using (var pen = new Pen(Color.FromArgb(26 - i * 3, Color.White), 10 + i * 9)) g.DrawEllipse(pen, size.Width * (0.52f - i * 0.05f), size.Height * (0.2f - i * 0.12f), size.Height * (1.1f + i * 0.28f), size.Height * (1.1f + i * 0.28f));
            }
            return made;
        }
    }

    /// <summary>The top of the window: name, version and clock, and a silver bar with one scrolling line. It stops while the window is not in front.</summary>
    class Banner : Control
    {
        readonly Timer timer = new Timer { Interval = 33 }, clock = new Timer { Interval = 1000, Enabled = true };
        const string Words = "Your own Vana'diel, offline, on this PC   \u25C6   Built on LandSandBoat, Ashita, xiloader and MariaDB   \u25C6   Thanks to everyone behind them, and to XI: Forever Offline for showing the way   \u25C6   ";
        float offset; int wordsWidth, minute = -1;
        public bool Moving { set { timer.Enabled = value; } }
        Rectangle Strip => new Rectangle(0, Height - Height * 30 / 80, Width, Height * 26 / 80);
        Rectangle Line => new Rectangle(Strip.Height * 3, Strip.Top + 2, Width - Strip.Height * 4, Strip.Height - 4);

        public Banner()
        {
            SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint, true);
            timer.Tick += (_, e) => { offset += 1.2f; Invalidate(Line); };
            clock.Tick += (_, e) => { if (DateTime.Now.Minute != minute) Invalidate(); };
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            Sky.Draw(g, this);
            minute = DateTime.Now.Minute;
            var top = new Rectangle(14, 0, Width - 28, Strip.Top);
            if (e.ClipRectangle.Top < Strip.Top)
            {
                Look.Outlined(g, "FFXI ROGUELITE", Look.Big, top);
                Look.Outlined(g, DateTime.Now.ToString("yyyy-MM-dd  ddd  HH:mm", System.Globalization.CultureInfo.InvariantCulture).ToUpperInvariant(), Look.Bold, top, StringAlignment.Center);
                Look.Outlined(g, "v" + App.Version, Look.Bold, top, StringAlignment.Far);
            }
            var strip = Strip;
            using (var silver = new LinearGradientBrush(new Rectangle(0, strip.Top - 1, 10, strip.Height + 2), Color.FromArgb(236, 240, 246), Color.FromArgb(150, 164, 190), 90f)) g.FillRectangle(silver, strip);
            using (var pen = new Pen(Look.Navy)) { g.DrawLine(pen, 0, strip.Top, Width, strip.Top); g.DrawLine(pen, 0, strip.Bottom, Width, strip.Bottom); }
            var dot = new RectangleF(strip.Height, strip.Top + 4, strip.Height - 8, strip.Height - 8);
            Look.Fill(g, dot, dot.Height / 2, Color.FromArgb(130, 170, 230), Color.FromArgb(24, 52, 124), Look.Navy);
            using (var white = new SolidBrush(Look.White)) g.FillPolygon(white, new[] { new PointF(dot.X + dot.Width * 0.38f, dot.Y + dot.Height * 0.25f), new PointF(dot.X + dot.Width * 0.76f, dot.Y + dot.Height * 0.5f), new PointF(dot.X + dot.Width * 0.38f, dot.Y + dot.Height * 0.75f) });
            if (wordsWidth == 0) wordsWidth = TextRenderer.MeasureText(g, Words, Look.Normal, Size.Empty, TextFormatFlags.NoPadding).Width;
            g.SetClip(Line);
            for (var x = Line.Left - (int)(offset % wordsWidth); x < Line.Right; x += wordsWidth)
                TextRenderer.DrawText(g, Words, Look.Normal, new Rectangle(x, Line.Top, wordsWidth + 20, Line.Height), Look.Text, TextFormatFlags.NoPadding | TextFormatFlags.VerticalCenter | TextFormatFlags.PreserveGraphicsClipping);
        }

        protected override void Dispose(bool all) { if (all) { timer.Dispose(); clock.Dispose(); } base.Dispose(all); }
    }

    /// <summary>The menu at the left: a pale, see-through card with one line for each page.</summary>
    class Menu : Control
    {
        readonly List<string> names = new List<string>();
        int over = -1;
        string chosen;
        public event Action<string> Picked;
        public string Chosen { set { chosen = value; Invalidate(); } }
        int Row => (Height - 16) / names.Count;

        public Menu() { SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint | ControlStyles.Selectable, true); TabStop = true; }
        public void Add(string name) { names.Add(name); }

        int At(int y) { var row = (y - 8) / Row; return y < 8 || row >= names.Count ? -1 : row; }
        protected override void OnMouseMove(MouseEventArgs e) { base.OnMouseMove(e); if (At(e.Y) != over) { over = At(e.Y); Cursor = over < 0 ? Cursors.Default : Cursors.Hand; Invalidate(); } }
        protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); over = -1; Invalidate(); }
        protected override void OnMouseDown(MouseEventArgs e) { base.OnMouseDown(e); Focus(); if (At(e.Y) >= 0) Picked?.Invoke(names[At(e.Y)]); }
        protected override bool IsInputKey(Keys key) => key == Keys.Up || key == Keys.Down || base.IsInputKey(key);
        protected override void OnKeyDown(KeyEventArgs e)
        {
            base.OnKeyDown(e);
            var next = names.IndexOf(chosen) + (e.KeyCode == Keys.Down ? 1 : e.KeyCode == Keys.Up ? -1 : 0);
            if ((e.KeyCode == Keys.Down || e.KeyCode == Keys.Up) && next >= 0 && next < names.Count) Picked?.Invoke(names[next]);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            Sky.Draw(g, this);
            Look.Fill(g, new RectangleF(1, 1, Width - 3, Height - 3), 10, Color.FromArgb(214, 226, 233, 243), Color.FromArgb(190, 186, 199, 220), Color.FromArgb(236, 242, 250), 2);
            for (var i = 0; i < names.Count; i++)
            {
                var area = new Rectangle(8, 8 + i * Row, Width - 18, Row);
                var mine = names[i] == chosen;
                if (mine) Look.Fill(g, new RectangleF(area.X, area.Y + 3, area.Width, area.Height - 7), 9, Color.FromArgb(112, 142, 204), Color.FromArgb(42, 70, 144), Look.Navy);
                else if (i == over) Look.Fill(g, new RectangleF(area.X, area.Y + 3, area.Width, area.Height - 7), 9, Color.FromArgb(150, 255, 255, 255), Color.FromArgb(120, 214, 232, 250), Color.FromArgb(150, 170, 206));
                TextRenderer.DrawText(g, names[i], Look.Bold, new Rectangle(area.X + 10, area.Y, area.Width - 26, area.Height), mine ? Look.White : Look.Text, TextFormatFlags.VerticalCenter | TextFormatFlags.NoPrefix);
                if (!mine) continue;
                using (var white = new SolidBrush(Look.White)) g.FillPolygon(white, new[] { new PointF(area.Right - 15, area.Y + area.Height / 2f - 5), new PointF(area.Right - 8, area.Y + area.Height / 2f), new PointF(area.Right - 15, area.Y + area.Height / 2f + 5) });
            }
        }
    }

    /// <summary>The PLAY page: the party, a turning wire globe on the open background, and a card with what the next run starts with.</summary>
    class Scene : Panel
    {
        readonly Timer timer = new Timer { Interval = 50 };
        double turn = 0.4;
        public Rectangle Card;
        bool bare;
        /// <summary>Without the card, while there is nothing to write on it.</summary>
        public bool Bare { set { if (bare == value) return; bare = value; Invalidate(); } }
        public bool Moving { set { timer.Enabled = value; } }
        Rectangle Globe => new Rectangle(Width * 65 / 100, Height * 51 / 100, Height * 40 / 100, Height * 40 / 100);

        public Scene()
        {
            DoubleBuffered = true;
            timer.Tick += (_, e) => { if (!Visible) return; turn += 0.012; Invalidate(Rectangle.Inflate(Globe, 4, 4)); };
        }

        protected override void OnPaintBackground(PaintEventArgs e)
        {
            var g = e.Graphics;
            Sky.Draw(g, this);
            if (!bare) Look.Fill(g, Card, 10, Color.FromArgb(214, 226, 233, 243), Color.FromArgb(190, 186, 199, 220), Color.FromArgb(236, 242, 250), 2);
            RectangleF area = Globe;
            float r = area.Width / 2, x = area.X + r, y = area.Y + r;
            g.SmoothingMode = SmoothingMode.AntiAlias;
            using (var path = new GraphicsPath())
            {
                path.AddEllipse(area);
                using (var glass = new PathGradientBrush(path) { CenterPoint = new PointF(x - r * 0.35f, y - r * 0.4f), CenterColor = Color.FromArgb(110, 235, 244, 255), SurroundColors = new[] { Color.FromArgb(46, 40, 70, 130) } }) g.FillPath(glass, path);
            }
            using (var pen = new Pen(Color.FromArgb(150, 236, 244, 255), 1.3f))
            {
                g.DrawEllipse(pen, area);
                var state = g.Save();
                g.TranslateTransform(x, y); g.RotateTransform(-22);
                for (var i = 0; i < 6; i++) { var w = (float)Math.Abs(Math.Cos(turn + i * Math.PI / 6)) * r; g.DrawEllipse(pen, -w, -r, w * 2, r * 2); }
                foreach (var part in new[] { -0.6f, -0.3f, 0f, 0.3f, 0.6f }) { var w = (float)Math.Sqrt(1 - part * part) * r; g.DrawEllipse(pen, -w, part * r - w * 0.16f, w * 2, w * 0.32f); }
                g.Restore(state);
            }
        }

        protected override void Dispose(bool all) { if (all) timer.Dispose(); base.Dispose(all); }
    }

    /// <summary>Text in columns: a tab goes to the next one.</summary>
    class Columns : Label
    {
        readonly int[] starts;
        public Columns(params int[] starts) { this.starts = starts; Font = Look.Normal; ForeColor = Look.Text; BackColor = Color.Transparent; UseMnemonic = false; }

        protected override void OnPaint(PaintEventArgs e)
        {
            var lines = Text.Split('\n');
            for (var y = 0; y < lines.Length; y++)
            {
                var words = lines[y].Split('\t');
                for (var x = 0; x < words.Length; x++)
                {
                    var left = x == 0 ? 0 : (int)(starts[x - 1] * e.Graphics.DpiX / 96);
                    var area = new Rectangle(left, y * Height / Math.Max(lines.Length, 3), Width - left, Font.Height + 2);
                    TextRenderer.DrawText(e.Graphics, words[x], words[x] == "\u2713" ? Look.Marks : Font, area, words[x] == "\u2713" ? Look.Bright : ForeColor, TextFormatFlags.NoPrefix | TextFormatFlags.NoPadding | TextFormatFlags.EndEllipsis);
                }
            }
        }
    }

    /// <summary>0 to 100 in steps of 5, with the number behind it.</summary>
    class Slider : Control
    {
        const int Step = 5, Number = 44, Knob = 12;
        int value;
        public event Action Changed;                          // by the player, once they let go
        public int Value { get => value; set { this.value = Math.Max(0, Math.Min(100, value)); Invalidate(); } }
        int Way => Width - Number - Knob;

        public Slider()
        {
            SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint | ControlStyles.Selectable, true);
            TabStop = true; Cursor = Cursors.Hand; BackColor = Look.Back;
        }

        void Drag(MouseEventArgs e) { if (e.Button == MouseButtons.Left) Value = (int)Math.Round((e.X - Knob / 2) * 100.0 / Way / Step) * Step; }
        protected override void OnMouseDown(MouseEventArgs e) { base.OnMouseDown(e); Focus(); Drag(e); }
        protected override void OnMouseMove(MouseEventArgs e) { base.OnMouseMove(e); Drag(e); }
        protected override void OnMouseUp(MouseEventArgs e) { base.OnMouseUp(e); Changed?.Invoke(); }
        protected override bool IsInputKey(Keys key) => key == Keys.Left || key == Keys.Right || base.IsInputKey(key);
        protected override void OnKeyDown(KeyEventArgs e)
        {
            base.OnKeyDown(e);
            if (e.KeyCode != Keys.Left && e.KeyCode != Keys.Right) return;
            Value += e.KeyCode == Keys.Right ? Step : -Step;
            Changed?.Invoke();
        }
        protected override void OnGotFocus(EventArgs e) { base.OnGotFocus(e); Invalidate(); }
        protected override void OnLostFocus(EventArgs e) { base.OnLostFocus(e); Invalidate(); }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            float middle = Height / 2f, at = Way * value / 100f;
            Look.Fill(g, new RectangleF(1, middle - 3, Way + Knob - 2, 6), 3, Look.Panel, Look.Panel, Look.Line);
            if (value > 0) Look.Fill(g, new RectangleF(1, middle - 3, at + Knob / 2f, 6), 3, Color.FromArgb(112, 142, 204), Color.FromArgb(42, 70, 144), Look.Navy);
            Look.Fill(g, new RectangleF(at, middle - 9, Knob - 1, 18), 4, Color.FromArgb(226, 244, 255), Color.FromArgb(96, 164, 220), Focused ? Look.Bright : Look.Navy, Focused ? 2 : 1);
            TextRenderer.DrawText(g, value + "%", Look.Normal, new Rectangle(Width - Number + 4, 0, Number - 4, Height), Look.Text, TextFormatFlags.VerticalCenter);
        }
    }

    class Bar : Control
    {
        double value;
        bool ready;
        int busy;
        readonly Timer timer = new Timer { Interval = 60 };
        public Bar() { SetStyle(ControlStyles.OptimizedDoubleBuffer | ControlStyles.AllPaintingInWmPaint | ControlStyles.UserPaint, true); timer.Tick += (_, e) => { busy++; Invalidate(); }; }
        public double Value { set { if (Math.Abs(this.value - value) < 0.002 && value != 0) return; this.value = value; timer.Enabled = value < 0; Invalidate(); } }
        /// <summary>Full and golden while there is no work: the game can be played.</summary>
        public bool Ready { set { if (ready == value) return; ready = value; Invalidate(); } }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            Sky.Draw(g, this);
            var all = new RectangleF(0.5f, 0.5f, Width - 2, Height - 2);
            Look.Fill(g, all, Height / 2f, Color.FromArgb(120, 24, 42, 84), Color.FromArgb(120, 70, 96, 146), Color.FromArgb(210, 222, 240));
            if (value == 0)
            {
                if (ready) Look.Fill(g, all, Height / 2f, Color.FromArgb(255, 238, 168), Color.FromArgb(214, 158, 42), Look.White);
                return;
            }
            var wide = value < 0 ? all.Width * 0.18f : Math.Max(all.Height, all.Width * (float)Math.Min(1, value));
            var from = value < 0 ? (all.Width - wide) * (float)(0.5 - 0.5 * Math.Cos(busy * 0.09)) : 0;
            Look.Fill(g, new RectangleF(all.X + from, all.Y, wide, all.Height), Height / 2f, Color.FromArgb(226, 244, 255), Color.FromArgb(96, 164, 220), Look.White);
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
