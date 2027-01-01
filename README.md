# video-stats

Keeps your video numbers in plain CSV files and compares videos fairly: each one at seven days old.

**This was built with AI.** A person set the goal and made the decisions. Claude wrote the code, tests, proofs and this page.

A video that has been up for a month will usually beat one from yesterday. `day7` compares them at the same age. If
there is no reading from days 5 to 9, it says so instead of guessing.

## Use it

Needs Python 3.9 or newer on macOS or Linux, and nothing else. It does not run on Windows.

    cp -r example data        # start with made-up numbers, then replace them with yours
    ./stats                   # latest numbers
    ./stats video V01         # one video
    ./stats day7              # videos compared at seven days old
    ./stats day7 --all        # include posts that are not videos
    ./stats import FILE.csv   # add rows from another file

Your numbers stay in `data/`, which git ignores. Set `STATS_DATA` to keep them elsewhere. Set `STATS_TZ` to your time
zone, such as `Europe/Paris`. The default is `America/Toronto`.

Add rows with `./stats import`, which checks them. `videos.csv` is the one file import does not fill: add a line to it
by hand (`V03,Title`) before importing a post that names that video. You can edit the other files by hand too, but every
command checks them first, and a cell it cannot use stops it with the file, line and column, for example
`post_stats.csv line 3, column value: value '1,234' must be a plain number like 1234 or 12.5, or missing`. Keep the
header line, write dates as `2026-03-09` and numbers as plain digits. The order of the rows does not matter.

The day-7 number appears once the post is seven days old, and can still change until day 9 has passed: a reading added
later that is nearer to day 7 replaces the one shown (day 8 replaces day 6, because a tie takes the later day). The
`(d6)` beside the number says which day it is from.

| File | Columns |
|---|---|
| account.csv | date_checked, platform, metric, value, window, source |
| post_stats.csv | date_checked, post_id, metric, value, source |
| posts.csv | post_id, platform, published_local, format, video_id, has_visual, topic, url |
| videos.csv | video_id, title |

### Importing a file with other column names

Describe its columns in a JSON file and pass it with `--map`:

    {"table": "post_stats",
     "columns": {"Day": "date_checked", "Link": "post_id", "Plays": "metric:views", "Hearts": "metric:likes", "Junk": "ignore"},
     "fixed": {"source": "app export"}}

`table` is account, post_stats or posts. Each column goes to one of that table's columns, to `metric:NAME` when it holds
one metric's numbers, or to `ignore`. `fixed` fills a column with the same text on every row. A metric the tool has not
seen needs `--new-metric NAME`. If anything is wrong, nothing is written and the problems are listed: the first one in
each row, up to 20 rows, then a count of the rest.

The map only renames columns. It does not convert values: `1,234`, `1.2K`, `45%` or a date like `3/9/2026` are refused,
so turn them into `1234`, `1200`, `45` and `2026-03-09` in the export first.

A post whose address is already recorded under another ID is refused. Two addresses count as the same post when the
site and path match (`www.`, `m.` and `mobile.` are ignored, and twitter.com is x.com). On Instagram, TikTok, YouTube,
X, Facebook and LinkedIn everything after `?` is ignored except the IDs YouTube and Facebook keep there, and
`youtu.be/ID`, `/shorts/ID` and `watch?v=ID` are one video. On any other site the part after `?` or `#` must match too,
apart from `utm_` tags. A short share link (such as `vm.tiktok.com/...`) is not recognised as the post it leads to.

## What was checked

**Proven in Lean** ([proofs/Stats.lean](proofs/Stats.lean)), for a model of the rules: the day-7 number is a real reading
from days 5 to 9 and none is nearer to day 7. The latest number is a real reading, none is from a later day, and a
number is not passed over for a `missing` of the same day. Neither these nor the number a change is measured from depend
on the order of the rows. An accepted import only adds rows, leaves none out, never leaves two numbers for the same
thing, and changes nothing if you run it again.

**Tested:** the real code agrees with the model on thousands of day-7 histories, latest numbers and imports. Malformed
files are refused, by import and by the commands that read. 140 random sets of files print what the rules above say,
and print the same after their rows are shuffled and under other Python hash seeds.

**Not in the proof:** the checks on a single row, posts.csv, the rule that 0 may not follow a real count, and the
rule for when two addresses are the same post.

    python3 test_stats.py            # about 15 seconds
    lean proofs/Stats.lean

The test looks for `lean` in `~/.elan/bin`, then on your PATH. Without Lean it still runs everything else and says that
the proofs were skipped. The proofs were checked with Lean 4.28.0 and 4.32.0; 4.14.0 is too old to run the comparison.

## Licence

MIT.
