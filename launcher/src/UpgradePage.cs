using System;
using System.Collections.Generic;
using System.Drawing;
using System.Linq;
using System.Windows.Forms;

namespace Roguelite
{
    /// <summary>The UPGRADES page: merits and every job on the left, what they can buy on the right.</summary>
    class UpgradePage
    {
        enum View { Bonuses, Skills, Abilities, Totals }

        readonly World world;
        readonly Action<Action<Reporter>> run;                // does the work in the background, then calls Fresh
        readonly DataGridView jobs = Look.Grid(0, 0, 180, 450), list = Look.Grid(190, 54, 746, 304);
        readonly Label title = Look.Label("", 190, 0, 746, 18, Look.Bright), detail = Look.Label("", 190, 364, 746, 50, Look.Dim);
        readonly Dictionary<View, Button> views = new Dictionary<View, Button>();
        readonly Button buy, buySupport;
        readonly PictureBox hat = new PictureBox { Bounds = new Rectangle(192, 8, 32, 32), BackColor = Color.Transparent, SizeMode = PictureBoxSizeMode.CenterImage, Visible = false };
        View view = View.Bonuses;
        Job job;                                              // null: the merits page
        bool filling;
        static readonly object Gap = new object();            // marks the empty row under Merits

        Progress Progress => world.Progress;

        public UpgradePage(World world, Panel panel, Action<Action<Reporter>> run)
        {
            this.world = world; this.run = run;
            list.RowTemplate.Height = 19;                      // 75 rows are a lot to scroll
            Columns(jobs, Tuple.Create("", 0), Tuple.Create("", 54));
            jobs.ColumnHeadersVisible = false;
            jobs.SelectionChanged += (_, e) => PickJob();
            list.SelectionChanged += (_, e) => { if (!filling) FreshDetail(); };
            var x = 190;
            foreach (var one in new[] { Tuple.Create(View.Bonuses, "Level bonuses"), Tuple.Create(View.Skills, "Skill ranks"), Tuple.Create(View.Abilities, "Early abilities"), Tuple.Create(View.Totals, "Totals") })
            {
                var button = Look.Button(one.Item2, x, 22, 182, (_, e) => { view = one.Item1; FreshList(true); });
                x += 188;
                views[one.Item1] = button;
                panel.Controls.Add(button);
            }
            buy = Look.Button("", 190, 420, 369, (_, e) => run((Action<Reporter>)buy.Tag), 30);
            buySupport = Look.Button("", 567, 420, 369, (_, e) => run((Action<Reporter>)buySupport.Tag), 30);
            panel.Controls.AddRange(new Control[] { hat, jobs, title, list, detail, buy, buySupport });
        }

        static void Columns(DataGridView grid, params Tuple<string, int>[] columns)
        {
            grid.Columns.Clear();
            foreach (var one in columns)
            {
                var column = new DataGridViewTextBoxColumn { HeaderText = one.Item1, ReadOnly = true, SortMode = DataGridViewColumnSortMode.NotSortable };
                if (one.Item2 == 0) column.AutoSizeMode = DataGridViewAutoSizeColumnMode.Fill; else column.Width = one.Item2;
                grid.Columns.Add(column);
            }
        }

        void PickJob()
        {
            if (filling || jobs.CurrentRow == null) return;
            if (jobs.CurrentRow.Tag == Gap)                    // step over it, but not while the grid is still moving
            {
                var next = job == null ? 2 : 0;
                jobs.BeginInvoke((Action)(() => { if (jobs.CurrentRow?.Tag == Gap) jobs.CurrentCell = jobs.Rows[next].Cells[0]; }));
                return;
            }
            job = jobs.CurrentRow.Tag as Job;
            FreshList(true);
        }

        static void Say(DataGridViewCell cell, string text, Color color) { cell.Value = text; cell.Style.ForeColor = color; }

        static void Tick(DataGridViewCell cell) { Say(cell, "\u2713", Look.Bright); cell.Style.Font = Look.Marks; }

        // ---- drawing ----
        public void Fresh()
        {
            foreach (var control in new Control[] { jobs, list, detail, buy, buySupport }.Concat(views.Values)) control.Visible = Progress != null;
            if (Progress == null) { hat.Visible = false; title.Text = world.Ready ? "Opening your upgrades..." : "Install the game first, on the SETUP page."; return; }
            if (job != null) job = Progress.Rules.AllJobs.FirstOrDefault(j => j.id == job.id);
            filling = true;
            jobs.Rows.Clear();
            var merits = jobs.Rows[jobs.Rows.Add("Merits", "")];
            Look.JobIcon(merits.Cells[0], JobIcons.Merits, 18);
            merits.Cells[1].Value = Progress.Merits.ToString("N0");
            if (job == null) jobs.CurrentCell = merits.Cells[0];
            var gap = jobs.Rows[jobs.Rows.Add("", "")];
            gap.Tag = Gap;
            gap.DefaultCellStyle.SelectionBackColor = Look.Back;
            foreach (var one in Progress.Rules.AllJobs)
            {
                var row = jobs.Rows[jobs.Rows.Add(one.name, !one.Playable ? "not yet" : Progress.Unlocked(one) ? Progress.Points(one).ToString("N0") : "locked")];
                row.Tag = one;
                if (!Progress.Unlocked(one)) row.DefaultCellStyle.ForeColor = Look.Dim;
                Look.JobIcon(row.Cells[0], one.id, 18, !Progress.Unlocked(one));
                if (job == one) jobs.CurrentCell = row.Cells[0];
            }
            foreach (DataGridViewRow row in jobs.Rows) row.Height = row.Tag == Gap ? 10 : Math.Max(row == merits ? 20 : 19, Look.Normal.Height + 2);
            filling = false;
            FreshList(false);
        }

        void FreshList(bool fromTop)
        {
            if (Progress == null) return;
            int top = list.FirstDisplayedScrollingRowIndex, at = list.CurrentRow?.Index ?? 0;
            var chosen = list.SelectedRows.Cast<DataGridViewRow>().Select(r => r.Index).ToList();
            foreach (var pair in views)
            {
                pair.Value.Visible = job != null && job.Playable;
                pair.Value.ForeColor = pair.Key == view ? Look.Bright : Look.Dim;
            }
            list.Visible = job == null || job.Playable;
            hat.Image = job == null ? null : JobIcons.Of(job.id);                  // the merits have no buttons, so no room for it
            hat.Visible = hat.Image != null;
            var room = hat.Visible ? 44 : 0;                   // for the hat, beside the title and the buttons
            title.SetBounds(190 + room, 0, 746 - room, 18);
            var wide = (746 - room - 18) / views.Count;
            foreach (var one in views.Values.Select((button, i) => new { button, i })) one.button.SetBounds(190 + room + one.i * (wide + 6), 22, wide, one.button.Height);
            title.Text = job == null ? $"{Progress.Merits:N0} merits" : !job.Playable ? job.name + " cannot be unlocked yet." : $"{job.name}, {Progress.Points(job):N0} job points" + (Progress.Unlocked(job) ? "" : " (locked)");
            filling = true;
            list.SuspendLayout();
            list.Rows.Clear();
            list.MultiSelect = job != null && view == View.Bonuses;
            var y = job == null ? 24 : 54;
            list.SetBounds(0, y, 0, 358 - y, BoundsSpecified.Y | BoundsSpecified.Height);
            if (job == null) FillMerits();
            else if (!job.Playable) { }
            else if (view == View.Bonuses) FillBonuses();
            else if (view == View.Skills) FillSkills();
            else if (view == View.Abilities) FillAbilities();
            else FillTotals();
            if (list.Rows.Count > 0)
            {
                if (fromTop) list.CurrentCell = list.Rows[0].Cells[0];
                else
                {
                    list.CurrentCell = list.Rows[Math.Min(at, list.Rows.Count - 1)].Cells[0];
                    foreach (var index in chosen.Where(i => i < list.Rows.Count)) list.Rows[index].Selected = true;
                    if (top > 0) list.FirstDisplayedScrollingRowIndex = Math.Min(top, list.Rows.Count - 1);
                }
            }
            list.ResumeLayout();
            filling = false;
            FreshDetail();
        }

        void FillMerits()
        {
            Columns(list, Tuple.Create("Upgrade", 0), Tuple.Create("Owned", 90), Tuple.Create("Price", 80));
            Header("New jobs");
            foreach (var one in Progress.Rules.Jobs.Where(j => !j.starter))
            {
                var row = list.Rows[list.Rows.Add("  " + one.name)];
                row.Tag = one;
                Look.JobIcon(row.Cells[0], one.id, 18);
                if (Progress.Unlocked(one)) Tick(row.Cells[1]);
                else { Say(row.Cells[1], "-", Look.Dim); Price(row.Cells[2], Progress.NewJobPrice, Progress.Merits); }
            }
            foreach (var group in Progress.Rules.meritGroups)
            {
                Header(group.name);
                foreach (var one in group.upgrades)
                {
                    int rank = Progress.Rank(one), most = one.prices.Count;
                    var row = list.Rows[list.Rows.Add("  " + one.name)];
                    row.Tag = one;
                    if (most == 1 && rank == 1 && !group.nextRun) Tick(row.Cells[1]);
                    else Say(row.Cells[1], most == 1 ? rank == 0 ? "-" : "ready" : $"{rank} of {most}", rank > 0 ? Look.Bright : Look.Dim);
                    if (Progress.Lock(one) == null) Price(row.Cells[2], one.prices[rank], Progress.Merits);
                }
            }
        }

        void Header(string name) => list.Rows[list.Rows.Add(name)].DefaultCellStyle.ForeColor = Look.Warn;

        static void Price(DataGridViewCell cell, int price, long have) => Say(cell, price.ToString("N0"), have >= price ? Look.Bright : Look.Dim);

        void FillBonuses()
        {
            Columns(list, Tuple.Create("Lv", 32), Tuple.Create("Bonus", 0), Tuple.Create("Main", 62), Tuple.Create("Support", 66));
            // what comes without buying anything stands between the bonuses, at the level where it comes
            var free = job.abilities.Select(a => new Free { Level = a.After(Progress.Steps(job, a, false)), Name = a.name }).OrderBy(f => f.Level).ToList();
            foreach (var bonus in job.bonuses)
            {
                foreach (var one in free.Where(f => f.Level == bonus.level))
                {
                    var gift = list.Rows[list.Rows.Add(one.Level.ToString(), $"{one.Name} (ability)", "free")];
                    gift.Tag = one;
                    gift.DefaultCellStyle.ForeColor = Look.Warn;
                }
                var row = list.Rows[list.Rows.Add(bonus.level.ToString(), bonus.Text)];
                row.Tag = bonus;
                row.Cells[1].ToolTipText = bonus.Text;
                FillPrice(row.Cells[2], bonus, false);
                if (bonus.level <= Progress.Rules.supportMaxLevel) FillPrice(row.Cells[3], bonus, true);
                if (!Progress.Has(job, bonus.level, false)) row.Cells[1].Style.ForeColor = Progress.Lock(job, bonus, false) == null ? Look.Text : Look.Dim;
                else row.Cells[1].Style.ForeColor = Look.Bright;
            }
        }

        class Free { public int Level; public string Name; }

        void FillPrice(DataGridViewCell cell, Bonus bonus, bool support)
        {
            if (Progress.Has(job, bonus.level, support)) Tick(cell);
            else if (support && !bonus.support) Say(cell, "-", Look.Dim);
            else if (Progress.Lock(job, bonus, support) != null) Say(cell, "locked", Look.Dim);
            else Price(cell, Progress.Rules.Price(bonus), Progress.Points(job));
        }

        void FillSkills()
        {
            Columns(list, Tuple.Create("Skill", 0), Tuple.Create("Rank", 60), Tuple.Create("Highest", 70), Tuple.Create("Next", 60), Tuple.Create("Price", 62));
            foreach (var skill in job.skills)
            {
                var steps = Progress.Steps(job, skill);
                var row = list.Rows[list.Rows.Add(skill.name, "", skill.After(skill.steps.Count))];
                row.Tag = skill;
                Say(row.Cells[1], skill.After(steps), steps > 0 ? Look.Bright : Look.Text);
                if (steps == skill.steps.Count) continue;
                row.Cells[3].Value = skill.steps[steps].rank;
                Price(row.Cells[4], skill.steps[steps].price, Progress.Points(job));
            }
        }

        void FillAbilities()
        {
            Columns(list, Tuple.Create("Ability", 0), Tuple.Create("Main", 76), Tuple.Create("Support", 76), Tuple.Create("Next", 76), Tuple.Create("Price", 58));
            foreach (var ability in job.abilities)
            {
                int main = Progress.Steps(job, ability, false), support = Progress.Steps(job, ability, true);
                var row = list.Rows[list.Rows.Add(ability.name)];
                row.Tag = ability;
                Say(row.Cells[1], "level " + ability.After(main), main > 0 ? Look.Bright : Look.Text);
                if (ability.steps.Count > 0) Say(row.Cells[2], "level " + ability.After(support), support > 0 ? Look.Bright : Look.Text);
                if (main == ability.steps.Count) continue;
                row.Cells[3].Value = "level " + ability.steps[main].level;
                Price(row.Cells[4], ability.steps[main].price, Progress.Points(job));
            }
        }

        void FillTotals()
        {
            Columns(list, Tuple.Create("Bonus", 0), Tuple.Create("Purchased", 80), Tuple.Create("Full list", 80), Tuple.Create("Support", 80));
            foreach (var total in Progress.Totals(job))
            {
                var row = list.Rows[list.Rows.Add(total.Name, total.Bought, total.All, total.Support)];
                row.Cells[0].ToolTipText = total.Name;
                foreach (var index in new[] { 1, 3 }) row.Cells[index].Style.ForeColor = (string)row.Cells[index].Value == "-" ? Look.Dim : Look.Bright;
            }
        }

        // ---- the chosen rows ----
        List<Bonus> Chosen => list.SelectedRows.Cast<DataGridViewRow>().Select(r => r.Tag).OfType<Bonus>().OrderBy(b => b.level).ToList();

        void FreshDetail()
        {
            if (Progress == null) return;
            if (job != null && !job.Playable)
            {
                buy.Visible = buySupport.Visible = false;
                detail.Text = "";
                return;
            }
            var tag = list.CurrentRow?.Tag;
            buy.Visible = job != null ? view != View.Totals : tag != null;
            buySupport.Visible = job != null && (view == View.Bonuses || view == View.Abilities);
            if (job == null) DetailMerits(tag);
            else if (view == View.Bonuses) DetailBonuses();
            else if (view == View.Skills) DetailSkill((Job.Skill)tag);
            else if (view == View.Abilities) DetailAbility((Job.Ability)tag);
            else detail.Text = "What every bonus adds up to for a level 75 " + job.name + ".\nThe Support column is for a level 37 support job.";
            if (job != null && !Progress.Unlocked(job)) { buySupport.Visible = false; buy.Visible = true; OfferJob(job); }
        }

        void OfferJob(Job one) => Offer(buy, "Unlock " + one.name, Progress.Unlocked(one) ? 0 : Progress.NewJobPrice, null, () => Progress.Unlock(one));

        void DetailMerits(object tag)
        {
            if (tag is Job one)
            {
                detail.Text = Progress.Unlocked(one) ? one.name + " is unlocked for you and your companions." : $"You and your companions can play {one.name}. Each new job costs {Progress.Rules.newJob.step} merits more than the last.";
                OfferJob(one);
            }
            else if (tag is Rules.MeritUpgrade upgrade)
            {
                var rank = Progress.Rank(upgrade);
                var why = Progress.Lock(upgrade);
                var note = upgrade.prices.Count > 1 ? null : why ?? (Progress.Rules.GroupOf(upgrade).nextRun ? "Lasts for one run. It is used up when the run starts, even if it does nothing." : null);
                detail.Text = upgrade.Describe(rank) + (note == null ? "" : "\n" + note);
                var opens = upgrade.effect == null && !Progress.Rules.GroupOf(upgrade).nextRun && (rank == 0 || upgrade.prices.Count == 1);
                Offer(buy, opens ? "Unlock" : "Purchase", why == null ? upgrade.prices[rank] : 0, null, () => Progress.Buy(upgrade));
            }
            else detail.Text = "";
        }

        void DetailSkill(Job.Skill skill)
        {
            var steps = Progress.Steps(job, skill);
            var next = steps < skill.steps.Count && Progress.Unlocked(job) ? skill.steps[steps] : null;
            var from = job;
            detail.Text = $"Raises the limit of {skill.name} while {job.name} is the main job.\nCurrent rank: {skill.After(steps)}\n" + (steps < skill.steps.Count ? "Next rank: " + skill.steps[steps].rank : "This is the highest rank.");
            Offer(buy, next == null ? "Purchase" : "Purchase rank " + next.rank, next?.price ?? 0, from, () => Progress.Buy(from, skill));
        }

        void DetailAbility(Job.Ability ability)
        {
            var from = job;
            string why = Progress.Lock(job, ability, false), supportWhy = Progress.Lock(job, ability, true);
            detail.Text = ability.steps.Count == 0 || !Progress.Unlocked(job) ? why : $"{job.name} learns {ability.name} at level {ability.level} for free.\nMain job: {Levels(ability, false)}\nSupport job: {Levels(ability, true)}";
            foreach (var support in new[] { false, true })
            {
                var next = (support ? supportWhy : why) == null ? ability.steps[Progress.Steps(job, ability, support)] : null;
                Offer(support ? buySupport : buy, "Purchase" + (support ? " for support" : ""), next?.price ?? 0, from, () => Progress.Buy(from, ability, support));
            }
        }

        string Levels(Job.Ability ability, bool support)
        {
            var steps = Progress.Steps(job, ability, support);
            return $"level {ability.After(steps)}, " + (steps < ability.steps.Count ? $"next level {ability.steps[steps].level}" : "as early as it can be");
        }

        void DetailBonuses()
        {
            var from = job;
            var chosen = Chosen;
            if (chosen.Count == 0 && list.CurrentRow?.Tag is Free free)
            {
                detail.Text = $"{job.name} gets the ability {free.Name} at level {free.Level} for free. It needs no job points.";
                buy.Visible = buySupport.Visible = false;
                return;
            }
            List<Bonus> main = Progress.Buyable(job, chosen, false), support = Progress.Buyable(job, chosen, true);
            if (chosen.Count == 1)
            {
                var one = chosen[0];
                var about = job.about.Where(a => one.Text.StartsWith(a.Key)).Select(a => a.Value).FirstOrDefault();
                string why = Progress.Lock(job, one, false), supportWhy = Progress.Lock(job, one, true);
                if (why == "Already purchased.") why = supportWhy == null || supportWhy == "Already purchased." ? null : "Support job: " + supportWhy;
                var sums = Progress.Totals(job).Where(t => one.effects.Any(e => e.name == t.Name) || one.rank == t.Name).Select(t => $"{t.Name}: {(t.Bought == "-" ? "nothing" : t.Bought)} so far, {t.All} in all.");
                detail.Text = string.Join("\n", new[] { about, why, string.Join(" ", sums) }.Where(t => !string.IsNullOrEmpty(t)));
            }
            else detail.Text = chosen.Count == 0 ? "Pick a bonus. Hold Shift or Ctrl to pick several." : $"{chosen.Count} bonuses chosen. {main.Count} can be purchased for the main job and {support.Count} for the support job.";
            Offer(buy, main.Count > 1 ? $"Purchase {main.Count}" : "Purchase", main.Sum(Progress.Rules.Price), from, () => Progress.Buy(from, chosen, false));
            Offer(buySupport, support.Count > 1 ? $"Purchase {support.Count} for support" : "Purchase for support", support.Sum(Progress.Rules.Price), from, () => Progress.Buy(from, chosen, true));
        }

        /// <summary>What a button sells. A price of 0 means there is nothing to sell. Without a job it takes merits.</summary>
        void Offer(Button button, string text, int price, Job from, Action sell)
        {
            var have = from == null ? Progress.Merits : Progress.Points(from);
            button.Text = price == 0 ? text : $"{text} ({price:N0}{(from == null && job != null ? " merits" : "")})";
            button.Enabled = price > 0 && have >= price;
            button.ForeColor = button.Enabled ? Look.Bright : Look.Text;
            button.Tag = (Action<Reporter>)(to => { sell(); to.Say((text.StartsWith("Unlock") ? "Unlocked. " : "Purchased. ") + (from == null ? $"{Progress.Merits:N0} merits" : $"{Progress.Points(from):N0} {from.name} job points") + " left."); });
        }
    }
}
