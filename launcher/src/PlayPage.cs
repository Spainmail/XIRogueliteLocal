using System;
using System.Collections.Generic;
using System.Drawing;
using System.Linq;
using System.Windows.Forms;

namespace Roguelite
{
    /// <summary>The PLAY page's table: a row for each place in the party, the player first. A click on a cell changes it right there.</summary>
    class PartyTable
    {
        enum Column { Name, Race, Job, SubJob }

        const string Nobody = "(empty)", None = "none";
        readonly World world;
        readonly Action<Action<Reporter>> run;                // does the work in the background, then calls Fresh
        readonly DataGridView list = Look.Grid(0, 0, Look.Wide, 100);
        readonly Label hint = Look.Label("", 2, 0, Look.Wide - 4, 18, Look.White);
        readonly TextBox text = Look.Box(0, 0, 100);
        readonly ComboBox pick = Look.Drop(0, 0, 100);
        List<Member> places = new List<Member>();
        List<int> choices;                                    // what the lines of the open list stand for
        int row; Column column;                               // the cell that is being changed

        Party Party => world.Party;

        public PartyTable(World world, Panel panel, Action<Action<Reporter>> run)
        {
            this.world = world; this.run = run;
            foreach (var one in new[] { Tuple.Create("Name", 260), Tuple.Create("Race", 200), Tuple.Create("Job", 230), Tuple.Create("Support job", 0) })
            {
                var added = new DataGridViewTextBoxColumn { HeaderText = one.Item1, ReadOnly = true, SortMode = DataGridViewColumnSortMode.NotSortable };
                if (one.Item2 == 0) added.AutoSizeMode = DataGridViewAutoSizeColumnMode.Fill; else added.Width = one.Item2;
                list.Columns.Add(added);
            }
            list.SelectionMode = DataGridViewSelectionMode.CellSelect;
            list.ScrollBars = ScrollBars.None;
            list.RowTemplate.Height = 28;
            list.ColumnHeadersHeightSizeMode = DataGridViewColumnHeadersHeightSizeMode.DisableResizing;
            list.ColumnHeadersHeight = 24;
            list.CellClick += (_, e) => { if (e.RowIndex >= 0 && e.ColumnIndex >= 0) Edit(e.RowIndex, (Column)e.ColumnIndex); };
            list.CellMouseEnter += (_, e) => list.Cursor = e.RowIndex >= 0 ? Cursors.Hand : Cursors.Default;
            list.KeyDown += (_, e) =>
            {
                if (e.KeyCode != Keys.Enter && e.KeyCode != Keys.Space && e.KeyCode != Keys.F2 || list.CurrentCell == null) return;
                e.Handled = true;
                Edit(list.CurrentCell.RowIndex, (Column)list.CurrentCell.ColumnIndex);
            };
            text.MaxLength = 15;
            text.KeyDown += (_, e) =>
            {
                if (e.KeyCode != Keys.Enter && e.KeyCode != Keys.Escape) return;
                e.SuppressKeyPress = true;
                if (e.KeyCode == Keys.Escape) text.Visible = false; else SaveName();
            };
            text.Leave += (_, e) => SaveName();
            pick.SelectionChangeCommitted += (_, e) => SavePick();
            pick.DropDownClosed += (_, e) => { if (pick.IsHandleCreated) pick.BeginInvoke((Action)(() => pick.Visible = false)); };   // after the choice was handled
            text.Visible = pick.Visible = false;
            panel.Controls.AddRange(new Control[] { text, pick, list, hint });
        }

        string JobName(int id) => world.Progress.Rules.AllJobs.FirstOrDefault(j => j.id == id)?.name ?? "?";

        public void Fresh()
        {
            text.Visible = pick.Visible = false;
            var ready = world.Ready && Party != null && Party.Supported;
            list.Visible = ready;
            hint.Top = 4;
            hint.Text = ready ? "" : !world.Ready ? "Install the game first, on the SETUP page." : Party == null ? "Opening your party..." : "This server cannot take a party from here yet. Press Update server on the SETUP page.";
            if (!ready) return;
            places = Party.Places;
            var at = list.CurrentCell == null ? Point.Empty : list.CurrentCellAddress;
            list.Rows.Clear();
            for (var i = 0; i < places.Count; i++)
            {
                var one = places[i];
                var support = Party.SupportJobs(i == 0).Any();
                var added = list.Rows[one == null ? list.Rows.Add("", "", Nobody, "") : list.Rows.Add(i == 0 ? one.Name + "  (you)" : one.Name, Member.Races[one.Race - 1], JobName(one.Job), one.SubJob != 0 ? JobName(one.SubJob) : support ? None : "not purchased yet")];
                if (i == 0) added.DefaultCellStyle.Font = Look.Bold;
                if (one != null) Look.JobIcon(added.Cells[(int)Column.Job], one.Job, 24);
                if (one != null && one.SubJob != 0) Look.JobIcon(added.Cells[(int)Column.SubJob], one.SubJob, 24);
                if (one == null) added.DefaultCellStyle.ForeColor = Look.Dim;
                else if (one.SubJob == 0) added.Cells[3].Style.ForeColor = Look.Dim;
            }
            list.Height = 24 + 28 * places.Count + 2;
            list.CurrentCell = list.Rows[Math.Min(at.Y, places.Count - 1)].Cells[at.X];
            hint.Top = list.Bottom + 6;
            hint.Text = Party.Locked ? "Jobs changed now count from the next run. Close the game to change anything else." : "Click a name, race or job to change it." + (Party.Size < 6 ? " Party size on the UPGRADES page makes room for more." : "");
        }

        void Edit(int place, Column what)
        {
            text.Visible = pick.Visible = false;
            if (place >= places.Count) return;
            var one = places[place];
            if (Party.Locked && (one == null || what == Column.Name || what == Column.Race)) { hint.Text = "Close the game to change this. Only jobs can change while it is open."; return; }
            if (one == null && what != Column.Job) { hint.Text = "This place is empty. Choose a job to bring somebody."; return; }
            row = place; column = what;
            var cell = list.GetCellDisplayRectangle((int)what, place, false);
            var area = new Rectangle(list.Left + cell.Left, list.Top + cell.Top + 3, cell.Width - 2, cell.Height);
            if (what == Column.Name)
            {
                text.Bounds = area;
                text.Text = one.Name;
                Open(text);
                text.SelectAll();
                return;
            }
            var jobs = Party.Jobs.ToList();
            var names = new List<string>();
            choices = new List<int>();
            void Add(int id, string name) { choices.Add(id); names.Add(name); }
            if (what == Column.Race) for (var i = 0; i < Member.Races.Length; i++) Add(i + 1, Member.Races[i]);
            else if (what == Column.Job)
            {
                foreach (var job in jobs) Add(job.id, job.name);
                if (place > 0 && !Party.Locked) Add(0, Nobody);
            }
            else
            {
                if (!Party.SupportJobs(place == 0).Any()) { hint.Text = "Support jobs " + (place == 0 ? "for yourself" : "for companions") + " are on the UPGRADES page, under Merits."; return; }
                Add(0, None);
                foreach (var job in Party.SupportJobs(place == 0).Where(j => j.id != one.Job)) Add(job.id, job.name);
            }
            pick.Items.Clear();
            pick.Items.AddRange(names.ToArray());
            pick.SelectedIndex = choices.IndexOf(what == Column.Race ? one.Race : what == Column.Job ? one?.Job ?? 0 : one.SubJob);
            pick.MaxDropDownItems = 24;
            pick.Bounds = area;
            Open(pick);
            pick.DroppedDown = true;
        }

        static void Open(Control editor)
        {
            editor.Visible = true;
            editor.BringToFront();
            editor.Focus();
        }

        void SaveName()
        {
            if (!text.Visible) return;
            text.Visible = false;
            var place = row; var name = text.Text;
            if (place < places.Count && places[place] != null && name.Trim() != places[place].Name) run(to => Party.SetName(place, name));
        }

        void SavePick()
        {
            if (!pick.Visible || pick.SelectedIndex < 0) return;
            pick.Visible = false;
            var place = row; var chosen = choices[pick.SelectedIndex];
            if (column == Column.Race) run(to => Party.SetRace(place, chosen));
            else if (column == Column.Job) run(to => Party.SetJob(place, chosen));
            else run(to => Party.SetSubJob(place, chosen));
        }
    }
}
