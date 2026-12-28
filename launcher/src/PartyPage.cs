using System;
using System.Collections.Generic;
using System.Drawing;
using System.Linq;
using System.Windows.Forms;

namespace Roguelite
{
    /// <summary>The PARTY page: the companions, who comes along, and the form that makes and changes them.</summary>
    class PartyPage
    {
        readonly World world;
        readonly Action<Action<Reporter>> run;                // does the work in the background, then calls Fresh
        readonly Label title = Look.Label("", 0, 0, Look.Wide, 18, Look.Bright), detail = Look.Label("", 0, 376, Look.Wide, 34, Look.Dim);
        readonly DataGridView list = Look.Grid(0, 24, Look.Wide, 256);
        readonly TextBox name = Look.Box(50, 296, 150);
        readonly ComboBox race = Look.Drop(280, 296, 150, Companion.Races), face = Look.Drop(280, 328, 150, Companion.Faces), job = Look.Drop(50, 328, 150);
        readonly Button save, move, delete;
        readonly Control[] form;
        // stand in for the fields that cannot change now, because Windows draws switched-off ones almost white
        readonly Dictionary<Control, Label> fixedTexts = new Dictionary<Control, Label>();
        Companion shown;                                      // in the form. Id 0: a new one
        bool filling;

        Party Party => world.Party;

        public PartyPage(World world, Panel panel, Action<Action<Reporter>> run)
        {
            this.world = world; this.run = run;
            foreach (var one in new[] { Tuple.Create("Party", 60), Tuple.Create("Name", 0), Tuple.Create("Job", 130), Tuple.Create("Race", 150), Tuple.Create("Face", 60) })
            {
                var column = new DataGridViewTextBoxColumn { HeaderText = one.Item1, ReadOnly = true, SortMode = DataGridViewColumnSortMode.NotSortable };
                if (one.Item2 == 0) column.AutoSizeMode = DataGridViewAutoSizeColumnMode.Fill; else column.Width = one.Item2;
                list.Columns.Add(column);
            }
            list.SelectionChanged += (_, e) => { if (!filling) FreshForm(); };
            name.MaxLength = 15;
            save = Look.Button("", 0, 416, 306, (_, e) => Save(), 30);
            move = Look.Button("", 315, 416, 306, (_, e) => { var one = shown; var along = one.Position == 0; run(to => { Party.Move(one, along); to.Say(one.Name + (along ? " comes along." : " stays at home.")); }); }, 30);
            delete = Look.Button("Delete", 630, 416, 306, (_, e) => Delete(), 30);
            form = new Control[] { Look.Label("Name", 0, 299, 48), name, Look.Label("Job", 0, 331, 48), job, Look.Label("Race", 230, 299, 48), race, Look.Label("Face", 230, 331, 48), face, save, move, delete };
            panel.Controls.AddRange(new Control[] { title, list, detail });
            panel.Controls.AddRange(form);
            foreach (var field in new Control[] { name, job, race, face })
            {
                fixedTexts[field] = Look.Label("", field.Left + 2, field.Top + 3, field.Width);
                panel.Controls.Add(fixedTexts[field]);
            }
        }

        public void Fresh()
        {
            var ready = Party != null && Party.Supported;
            foreach (var control in form.Concat(fixedTexts.Values).Concat(new Control[] { list, detail })) control.Visible = ready;
            if (!ready)
            {
                title.Text = !world.Ready ? "Install the game first, on the SETUP page." : Party == null ? "Opening your party..." : "This server cannot take a party from here yet. Press Update server on the SETUP page.";
                return;
            }
            title.Text = $"Your party: {Party.Along + 1} of {Party.Size}, you included";
            var at = shown?.Id ?? 0;
            var known = Party.All.FirstOrDefault(c => c.Id == at) ?? (shown == null || at != 0 ? Party.All.FirstOrDefault() : null);
            filling = true;
            list.Rows.Clear();
            foreach (var one in Party.All)
            {
                var row = list.Rows[list.Rows.Add(one.Position > 0 ? "\u2713" : "-", one.Name, JobName(one.Job), Companion.Races[one.Race - 1], Companion.Faces[one.Face])];
                row.Tag = one;
                if (one.Position > 0) row.Cells[0].Style = new DataGridViewCellStyle { Font = Look.Marks, ForeColor = Look.Bright };
                else row.DefaultCellStyle.ForeColor = Look.Dim;
                if (one == known) list.CurrentCell = row.Cells[0];
            }
            if (Party.All.Count < Party.Most)
            {
                var row = list.Rows[list.Rows.Add("", "New companion...")];
                row.DefaultCellStyle.ForeColor = Look.Warn;
                if (known == null) list.CurrentCell = row.Cells[0];
            }
            filling = false;
            FreshForm();
        }

        string JobName(int id) => world.Progress.Rules.AllJobs.FirstOrDefault(j => j.id == id)?.name ?? "?";

        void FreshForm()
        {
            var draft = shown != null && shown.Id == 0 ? shown : null;
            shown = list.CurrentRow?.Tag as Companion ?? draft ?? new Companion();
            if (shown == draft) Take();                       // keeps what was typed when saving it failed
            var jobs = Party.Jobs.ToList();
            job.Items.Clear();
            job.Items.AddRange(jobs.Select(j => (object)j.name).ToArray());
            job.SelectedIndex = jobs.FindIndex(j => j.id == shown.Job);
            name.Text = shown.Name; race.SelectedIndex = shown.Race - 1; face.SelectedIndex = shown.Face;
            var open = !Party.Locked;
            foreach (var pair in fixedTexts)
            {
                pair.Key.Visible = open && (pair.Key == job || shown.Character == 0);
                pair.Value.Visible = !pair.Key.Visible;
            }
            fixedTexts[name].Text = shown.Name; fixedTexts[job].Text = JobName(shown.Job); fixedTexts[race].Text = Companion.Races[shown.Race - 1]; fixedTexts[face].Text = Companion.Faces[shown.Face];
            save.Text = shown.Id == 0 ? "Add" : "Save changes";
            move.Text = shown.Position > 0 ? "Leave at home" : "Take along";
            move.Visible = delete.Visible = shown.Id != 0;
            Ready(save, open); Ready(move, open && (shown.Position > 0 || !Party.Full)); Ready(delete, open);
            detail.Text = Party.Locked ? "Close the game to change your party."
                : shown.Id == 0 ? "A new companion joins the party if there is room. You can have " + Party.Most + ".\nUnlock more jobs, and room for more companions, on the UPGRADES page."
                : shown.Character != 0 ? shown.Name + " is in your world already, so only the job can change."
                : shown.Position == 0 && Party.Full ? "Your party is full. Leave someone at home, or purchase Party size on the UPGRADES page." : "";
        }

        static void Ready(Button button, bool on)
        {
            button.Enabled = on;
            button.ForeColor = on ? Look.Bright : Look.Text;
            button.FlatAppearance.BorderColor = on ? Look.Bright : Look.Line;
        }

        void Take()
        {
            if (race.SelectedIndex < 0) return;
            shown.Name = name.Text; shown.Race = race.SelectedIndex + 1; shown.Face = face.SelectedIndex;
            var picked = Party.Jobs.FirstOrDefault(j => j.name == (string)job.SelectedItem);
            if (picked != null) shown.Job = picked.id;
        }

        void Save()
        {
            var isNew = shown.Id == 0;
            if (!isNew) shown = new Companion { Id = shown.Id, Position = shown.Position, Character = shown.Character, Job = shown.Job };
            Take();
            var one = shown;
            run(to => { Party.Save(one); to.Say(one.Name + (isNew ? " was added." : " was changed.")); });
        }

        void Delete()
        {
            var one = shown;
            var text = $"Delete {one.Name}?" + (one.Character == 0 ? "" : "\n\nLevels and everything " + one.Name + " carries are lost.");
            if (MessageBox.Show(list.FindForm(), text, App.Name, MessageBoxButtons.YesNo, MessageBoxIcon.Question, MessageBoxDefaultButton.Button2) != DialogResult.Yes) return;
            run(to => { Party.Delete(one); to.Say(one.Name + " was deleted."); });
        }
    }
}
