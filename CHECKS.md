# What was checked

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
