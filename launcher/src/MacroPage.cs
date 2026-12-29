using System;
using System.Collections.Generic;
using System.Linq;
using System.Windows.Forms;

namespace Roguelite
{
    /// <summary>The MACROS page: what each job's macros say. They are made in the game.</summary>
    class MacroPage
    {
        readonly World world;
        readonly DataGridView jobs = Look.Grid(0, 0, 180, 450), list = Look.Grid(190, 32, 746, 390);
        readonly Label title = Look.Label("", 190, 4, 420, 18, Look.Bright), empty = Look.Label("", 190, 32, 746, 60, Look.Dim);
        readonly ComboBox pick = Look.Drop(640, 0, 296);
        List<Macros.Set> sets = new List<Macros.Set>();
        bool filling;

        public MacroPage(World world, Panel panel)
        {
            this.world = world;
            jobs.ColumnHeadersVisible = false;
            jobs.Columns.Add(new DataGridViewTextBoxColumn { ReadOnly = true, AutoSizeMode = DataGridViewAutoSizeColumnMode.Fill });
            jobs.SelectionChanged += (_, e) => { if (!filling) FreshJob(); };
            foreach (var one in new[] { Tuple.Create("Keys", 70), Tuple.Create("Name", 110), Tuple.Create("What it does", 0) })
            {
                var column = new DataGridViewTextBoxColumn { HeaderText = one.Item1, ReadOnly = true, SortMode = DataGridViewColumnSortMode.NotSortable };
                if (one.Item2 == 0) column.AutoSizeMode = DataGridViewAutoSizeColumnMode.Fill; else column.Width = one.Item2;
                list.Columns.Add(column);
            }
            list.DefaultCellStyle.WrapMode = DataGridViewTriState.True;
            list.DefaultCellStyle.Alignment = DataGridViewContentAlignment.TopLeft;
            list.DefaultCellStyle.Padding = new Padding(0, 3, 0, 3);
            pick.SelectedIndexChanged += (_, e) => { if (!filling) FreshSet(); };
            panel.Controls.AddRange(new Control[] { jobs, title, pick, list, empty,
                Look.Label("Each job keeps its own macros. They are saved here when the game closes, and are back when you play that job again.", 190, 430, 746, 18, Look.Dim) });
        }

        public void Fresh()
        {
            var rules = world.Progress?.Rules;
            if (rules == null) { title.Text = world.Ready ? "Opening..." : "Install the game first, on the SETUP page."; list.Visible = pick.Visible = false; return; }
            var chosen = (jobs.CurrentRow?.Tag as Job)?.id ?? world.Party.Player.Job;
            filling = true;
            jobs.Rows.Clear();
            foreach (var job in world.Party.Jobs)
            {
                var row = jobs.Rows[jobs.Rows.Add(job.name)];
                row.Tag = job;
                if (job.id == chosen) jobs.CurrentCell = row.Cells[0];
            }
            filling = false;
            FreshJob();
        }

        void FreshJob()
        {
            var job = jobs.CurrentRow?.Tag as Job;
            if (job == null) return;
            sets = world.Macros.Read(job.job);
            title.Text = job.name;
            filling = true;
            pick.Items.Clear();
            pick.Items.AddRange(sets.Select(s => (object)((s.BookName == "" ? "Book " + s.Book : s.BookName) + ", set " + s.Number)).ToArray());
            if (sets.Count > 0) pick.SelectedIndex = 0;
            filling = false;
            list.Visible = pick.Visible = sets.Count > 0;
            empty.Visible = sets.Count == 0;
            empty.Text = "No macros for " + job.name + " yet.\nPlay this job and make them in the game. They show up here once you close it.";
            FreshSet();
        }

        void FreshSet()
        {
            list.Rows.Clear();
            if (pick.SelectedIndex < 0 || pick.SelectedIndex >= sets.Count) return;
            foreach (var one in sets[pick.SelectedIndex].Macros)
            {
                var row = list.Rows[list.Rows.Add(one.Key, one.Name, string.Join("\n", one.Lines))];
                row.Height = Math.Max(1, one.Lines.Count) * (Look.Normal.Height + 1) + 12;
            }
        }
    }
}
