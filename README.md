# video-stats

Keeps your video numbers in plain CSV files and compares videos fairly: each one at seven days old.

**This was built with AI.** A person set the goal and made the decisions. Claude wrote the code, tests, proofs and this page.

A video that has been up for a month will usually beat one from yesterday. `day7` compares them at the same age. If
there is no reading from days 5 to 9, it says so instead of guessing.

## Use it

Needs Python 3 and nothing else.

    cp -r example data        # start with made-up numbers, then replace them with yours
    ./stats                   # latest numbers
    ./stats video V01         # one video
    ./stats day7              # videos compared at seven days old
    ./stats day7 --all        # include posts that are not videos
    ./stats import FILE.csv   # add rows from another file

Your numbers stay in `data/`, which git ignores. Set `STATS_DATA` to keep them elsewhere. Set `STATS_TZ` to your time
zone, such as `Europe/Paris`. The default is `America/Toronto`.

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
seen needs `--new-metric NAME`. If anything is wrong, nothing is written and every problem is listed.

## What was checked

**Proven in Lean** ([proofs/Stats.lean](proofs/Stats.lean)), for a model of the rules: the day-7 number is a real reading
from days 5 to 9 and none is nearer to day 7. An accepted import only adds rows, leaves none out, never leaves two
numbers for the same thing, and changes nothing if you run it again.

**Tested:** the real code agrees with the model on thousands of day-7 histories and imports. Malformed files are refused.

**Not in the proof:** the checks on a single row, posts.csv, and the rule that 0 may not follow a real count.

    python3 test_stats.py            # a few seconds; needs Lean 4 in ~/.elan/bin
    lean proofs/Stats.lean

## Licence

MIT.
