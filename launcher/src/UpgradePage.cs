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
        readonly DataGridView jobs = Look.Grid(0, 0, 150, 342), list = Look.Grid(160, 54, 476, 196);
        readonly Label title = Look.Label("", 160, 0, 476, 18, Look.Bright), detail = Look.Label("", 160, 256, 476, 50, Look.Dim);
        readonly Dictionary<View, Button> views = new Dictionary<View, Button>();
        readonly Button buy, buySupport;
        View view = View.Bonuses;
        Job job;                                              // null: the merits page
        bool filling;

        Progress Progress => world.Progress;

        public UpgradePage(World world, Panel panel, Action<Action<Reporter>> run)
        {
            this.world = world; this.run = run;
            list.RowTemplate.Height = 19;                      // 75 rows are a lot to scroll
            Columns(jobs, Tuple.Create("", 0), Tuple.Create("", 62));
            jobs.ColumnHeadersVisible = false;
            jobs.SelectionChanged += (_, e) => { if (filling || jobs.CurrentRow == null) return; job = jobs.CurrentRow.Tag as Job; FreshList(true); };
            list.SelectionChanged += (_, e) => { if (!filling) FreshDetail(); };
            var x = 160;
            foreach (var one in new[] { Tuple.Create(View.Bonuses, "Level bonuses"), Tuple.Create(View.Skills, "Skill ranks"), Tuple.Create(View.Abilities, "Early abilities"), Tuple.Create(View.Totals, "Totals") })
            {
                var button = Look.Button(one.Item2, x, 22, 116, (_, e) => { view = one.Item1; FreshList(true); });
                x += 120;
                views[one.Item1] = button;
                panel.Controls.Add(button);
            }
            buy = Look.Button("", 160, 312, 234, (_, e) => run((Action<Reporter>)buy.Tag), 30);
            buySupport = Look.Button("", 402, 312, 234, (_, e) => run((Action<Reporter>)buySupport.Tag), 30);
            panel.Controls.AddRange(new Control[] { jobs, title, list, detail, buy, buySupport });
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

        static void Say(DataGridViewCell cell, string text, Color color) { cell.Value = text; cell.Style.ForeColor = color; }

        // ---- drawing ----
        public void Fresh()
        {
            foreach (var control in new Control[] { jobs, list, detail, buy, buySupport }.Concat(views.Values)) control.Visible = Progress != null;
            if (Progress == null) { title.Text = world.Ready ? "Opening your upgrades..." : "Install the game first, on the SETUP page."; return; }
            if (job != null) job = Progress.Rules.Jobs.FirstOrDefault(j => j.id == job.id);
            filling = true;
            jobs.Rows.Clear();
            var merits = jobs.Rows[jobs.Rows.Add("Merits", "")];
            merits.Cells[1].Value = Progress.Merits.ToString("N0");
            if (job == null) jobs.CurrentCell = merits.Cells[0];
            foreach (var one in Progress.Rules.Jobs)
            {
                var row = jobs.Rows[jobs.Rows.Add(one.name, Progress.Unlocked(one) ? Progress.Points(one).ToString("N0") : "locked")];
                row.Tag = one;
                if (!Progress.Unlocked(one)) row.DefaultCellStyle.ForeColor = Look.Dim;
                if (job == one) jobs.CurrentCell = row.Cells[0];
            }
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
                pair.Value.Visible = job != null;
                pair.Value.ForeColor = pair.Key == view ? Look.Bright : Look.Dim;
                pair.Value.FlatAppearance.BorderColor = pair.Key == view ? Look.Bright : Look.Line;
            }
            title.Text = job == null ? $"{Progress.Merits:N0} merits" : $"{job.name}, {Progress.Points(job):N0} job points" + (Progress.Unlocked(job) ? "" : " (locked)");
            filling = true;
            list.SuspendLayout();
            list.Rows.Clear();
            list.MultiSelect = job != null && view == View.Bonuses;
            var y = job == null ? 24 : 54;
            list.SetBounds(0, y, 0, 250 - y, BoundsSpecified.Y | BoundsSpecified.Height);
            if (job == null) FillMerits();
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
            Header("New jobs", "");
            foreach (var one in Progress.Rules.Jobs.Where(j => !j.starter))
            {
                var row = list.Rows[list.Rows.Add("  " + one.name)];
                row.Tag = one;
                if (Progress.Unlocked(one)) Say(row.Cells[1], "unlocked", Look.Bright);
                else { Say(row.Cells[1], "-", Look.Dim); Price(row.Cells[2], Progress.NewJobPrice, Progress.Merits); }
            }
            foreach (var group in Progress.Rules.meritGroups)
            {
                Header(group.name, group.limit > 0 ? $"{Progress.Used(group)} of {group.limit}" : "");
                foreach (var one in group.upgrades)
                {
                    int rank = Progress.Rank(one), most = one.prices.Count;
                    var row = list.Rows[list.Rows.Add("  " + one.name)];
                    row.Tag = one;
                    Say(row.Cells[1], most == 1 ? rank == 1 ? "bought" : "-" : $"{rank} of {most}", rank > 0 ? Look.Bright : Look.Dim);
                    if (Progress.Lock(one) == null) Price(row.Cells[2], one.prices[rank], Progress.Merits);
                    else if (rank < most) Say(row.Cells[2], "full", Look.Dim);
                }
            }
        }

        void Header(string name, string used) => list.Rows[list.Rows.Add(name, used)].DefaultCellStyle.ForeColor = Look.Warn;

        static void Price(DataGridViewCell cell, int price, long have) => Say(cell, price.ToString("N0"), have >= price ? Look.Bright : Look.Dim);

        void FillBonuses()
        {
            Columns(list, Tuple.Create("Lv", 32), Tuple.Create("Bonus", 0), Tuple.Create("Main", 62), Tuple.Create("Support", 66));
            foreach (var bonus in job.bonuses)
            {
                var row = list.Rows[list.Rows.Add(bonus.level.ToString(), bonus.Text)];
                row.Tag = bonus;
                row.Cells[1].ToolTipText = bonus.Text;
                FillPrice(row.Cells[2], bonus, false);
                if (bonus.level <= Progress.Rules.supportMaxLevel) FillPrice(row.Cells[3], bonus, true);
                if (!Progress.Has(job, bonus.level, false)) row.Cells[1].Style.ForeColor = Progress.Lock(job, bonus, false) == null ? Look.Text : Look.Dim;
                else row.Cells[1].Style.ForeColor = Look.Bright;
            }
        }

        void FillPrice(DataGridViewCell cell, Bonus bonus, bool support)
        {
            if (Progress.Has(job, bonus.level, support)) Say(cell, "bought", Look.Bright);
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
            Columns(list, Tuple.Create("Bonus", 0), Tuple.Create("Bought", 80), Tuple.Create("Full list", 80), Tuple.Create("Support", 80));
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
            var tag = list.CurrentRow?.Tag;
            buy.Visible = job != null ? view != View.Totals : tag != null;
            buySupport.Visible = job == null ? tag is Rules.MeritUpgrade one && Progress.Rules.GroupOf(one).refund : (view == View.Bonuses || view == View.Abilities);
            if (job == null) DetailMerits(tag);
            else if (view == View.Bonuses) DetailBonuses();
            else if (view == View.Skills) DetailSkill((Job.Skill)tag);
            else if (view == View.Abilities) DetailAbility((Job.Ability)tag);
            else detail.Text = "What every bonus adds up to for a level 75 " + job.name + ".\nThe Support column is for a level 37 support job.";
        }

        void DetailMerits(object tag)
        {
            if (tag is Job one)
            {
                detail.Text = Progress.Unlocked(one) ? one.name + " is unlocked for you and your companions." : $"You and your companions can play {one.name}. Each new job costs {Progress.Rules.newJob.step} merits more than the last.";
                Offer(buy, "Unlock " + one.name, Progress.Unlocked(one) ? 0 : Progress.NewJobPrice, Progress.Merits, () => Progress.Unlock(one));
            }
            else if (tag is Rules.MeritUpgrade upgrade)
            {
                var rank = Progress.Rank(upgrade);
                var group = Progress.Rules.GroupOf(upgrade);
                var why = Progress.Lock(upgrade);
                detail.Text = upgrade.text + "\n" + (why ?? (group.limit > 0 ? $"\"{group.name}\" shares {group.limit} ranks. {group.limit - Progress.Used(group)} left." : ""));
                Offer(buy, "Buy", why == null ? upgrade.prices[rank] : 0, Progress.Merits, () => Progress.Buy(upgrade));
                if (group.refund) Offer(buySupport, "Give back", rank > 0 ? upgrade.prices[rank - 1] : 0, long.MaxValue, () => Progress.Return(upgrade));
            }
            else detail.Text = "";
        }

        void DetailSkill(Job.Skill skill)
        {
            var steps = Progress.Steps(job, skill);
            var next = steps < skill.steps.Count && Progress.Unlocked(job) ? skill.steps[steps] : null;
            var from = job;
            detail.Text = $"A better rank raises the limit of {skill.name}. It counts only while {job.name} is the main job.";
            Offer(buy, next == null ? "Buy" : "Buy rank " + next.rank, next?.price ?? 0, Progress.Points(job), () => Progress.Buy(from, skill));
        }

        void DetailAbility(Job.Ability ability)
        {
            var from = job;
            string why = Progress.Lock(job, ability, false), supportWhy = Progress.Lock(job, ability, true);
            detail.Text = why == null ? $"{job.name} learns {ability.name} at level {ability.level} for free, and sooner with these steps." + (supportWhy == null ? "" : "\nSupport job: " + supportWhy) : why;
            foreach (var support in new[] { false, true })
            {
                var next = (support ? supportWhy : why) == null ? ability.steps[Progress.Steps(job, ability, support)] : null;
                Offer(support ? buySupport : buy, (next == null ? "Buy" : "Buy level " + next.level) + (support ? " for support" : ""), next?.price ?? 0, Progress.Points(job), () => Progress.Buy(from, ability, support));
            }
        }

        void DetailBonuses()
        {
            var from = job;
            var chosen = Chosen;
            List<Bonus> main = Progress.Buyable(job, chosen, false), support = Progress.Buyable(job, chosen, true);
            if (chosen.Count == 1)
            {
                var one = chosen[0];
                var about = job.about.Where(a => one.Text.StartsWith(a.Key)).Select(a => a.Value).FirstOrDefault();
                string why = Progress.Lock(job, one, false), supportWhy = Progress.Lock(job, one, true);
                if (why == "Already bought.") why = supportWhy == null || supportWhy == "Already bought." ? null : "Support job: " + supportWhy;
                var sums = Progress.Totals(job).Where(t => one.effects.Any(e => e.name == t.Name) || one.rank == t.Name).Select(t => $"{t.Name}: {(t.Bought == "-" ? "nothing" : t.Bought)} so far, {t.All} in all.");
                detail.Text = string.Join("\n", new[] { about, why, string.Join(" ", sums) }.Where(t => !string.IsNullOrEmpty(t)));
            }
            else detail.Text = chosen.Count == 0 ? "Pick a bonus. Hold Shift or Ctrl to pick several." : $"{chosen.Count} bonuses chosen. {main.Count} can be bought for the main job and {support.Count} for the support job.";
            Offer(buy, main.Count > 1 ? $"Buy {main.Count}" : "Buy", main.Sum(Progress.Rules.Price), Progress.Points(job), () => Progress.Buy(from, chosen, false));
            Offer(buySupport, support.Count > 1 ? $"Buy {support.Count} for support" : "Buy for support", support.Sum(Progress.Rules.Price), Progress.Points(job), () => Progress.Buy(from, chosen, true));
        }

        /// <summary>What a button sells. A price of 0 means there is nothing to buy.</summary>
        void Offer(Button button, string text, int price, long have, Action sell)
        {
            var from = job;
            button.Text = price == 0 ? text : $"{text} ({price:N0})";
            button.Enabled = price > 0 && have >= price;
            button.ForeColor = button.Enabled ? Look.Bright : Look.Text;
            button.FlatAppearance.BorderColor = button.Enabled ? Look.Bright : Look.Line;
            button.Tag = (Action<Reporter>)(to => { sell(); to.Say((text.StartsWith("Give") ? "Given back. " : "Bought. ") + (from == null ? $"{Progress.Merits:N0} merits" : $"{Progress.Points(from):N0} {from.name} job points") + " left."); });
        }
    }
}
