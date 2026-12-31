#!/usr/bin/env python3
"""stats against answers worked out by hand. Uses temporary copies only. Run: python3 test_stats.py"""
import collections, contextlib, csv, fcntl, importlib.machinery, importlib.util, io, itertools, json, os, random, shutil, subprocess, sys, tempfile
from datetime import date, datetime, timedelta
from pathlib import Path
SRC = Path(__file__).resolve().parent / "stats"
REAL = [*(SRC.parent / "data").glob("*.csv"), *(SRC.parent / "example").glob("*.csv")]
REAL_BEFORE = {p: p.read_bytes() for p in REAL}
T = Path(tempfile.mkdtemp())
(T / "data").mkdir()
shutil.copy(SRC, T / "stats")
os.environ.pop("STATS_DATA", None); os.environ["STATS_TZ"] = "America/Toronto"
sys.dont_write_bytecode = True
loader = importlib.machinery.SourceFileLoader("stats", str(T / "stats"))  # the copy finds the copied folder
S = importlib.util.module_from_spec(importlib.util.spec_from_loader("stats", loader)); loader.exec_module(S)
assert S.A == T.resolve() / "data", S.A
S.now = lambda: datetime(2027, 6, 1, 12, 0, tzinfo=S.ZONE)

ACC, STAT, POST = "account.csv", "post_stats.csv", "posts.csv"
HEAD = {ACC: "date_checked,platform,metric,value,window,source", STAT: "date_checked,post_id,metric,value,source",
        POST: "post_id,platform,published_local,format,video_id,has_visual,topic,url"}
def post(i, when, vid="V01", platform="instagram"):
    return f"{i},{platform},{when},reel,{vid},yes,topic {i},https://x.test/{i}"
def reset(posts=(), stats=(), acc=()):
    for name, lines in ((POST, posts), (STAT, stats), (ACC, acc)):
        (T / "data" / name).write_bytes("".join(x + "\r\n" for x in (HEAD[name], *lines)).encode())
    (T / "data/videos.csv").write_text("video_id,title\nV01,First\nV02,Second\nV03,Third\n")
def raw(name): return (T / "data" / name).read_bytes()
def everything(): return tuple(raw(n) for n in HEAD)
def write(text, name="in.csv"):
    (T / name).write_bytes(text if isinstance(text, bytes) else text.encode()); return str(T / name)
def cli(*args):
    out, err = io.StringIO(), io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err): code = S.main(list(args))
    return code, out.getvalue(), err.getvalue()
fresh = itertools.count()
def stat_file(*lines): return write("\n".join((HEAD[STAT], *lines)) + "\n", f"in{next(fresh)}.csv")
def refused(says, *args):
    before = everything(); code, out, err = cli("import", *args)
    assert code == 1 and not out and "Nothing was written" in err and says in err, (says, code, out, err)
    assert everything() == before, "a refused import changed a file: " + says
def cells(text, first):
    return [[c.strip() for c in l.strip("|").split("|")] for l in text.splitlines() if l.startswith("| " + first)]

# 1. Hand-computed changes: 108 to 115 is +7. 250 to 1234 is +984. 12.5 to 11.25 is -1.25. 1000000 to 12345678 is +11345678.
reset([post("I01", "2027-01-05 12:00")],
      ["2027-01-06,I01,views,250,s", "2027-01-12,I01,views,1234,s", "2027-01-06,I01,avg_watch_seconds,12.5,s",
       "2027-01-12,I01,avg_watch_seconds,11.25,s", "2027-01-06,I01,likes,4,s", "2027-01-12,I01,likes,missing,s"],
      ["2027-01-05,instagram,followers,108,now,s", "2027-01-06,instagram,followers,115,now,s",
       "2027-01-05,youtube,views,1000000,all time,s", "2027-01-06,youtube,views,12345678,all time,s"])
out = cli()[1]
for want in ("instagram followers [now] = 115 (+7 since 2027-01-05)", "views 1234 (+984 since 2027-01-06)",
             "avg_watch_seconds 11.25 (-1.25 since 2027-01-06)", "youtube views [all time] = 12345678 (+11345678 since 2027-01-05)",
             "likes missing (checked 2027-01-12)"): assert want in out, (want, out)
out = cli("video", "V01")[1]
assert cells(out, "metric") == [["metric", "2027-01-06 (day 1)", "2027-01-12 (day 7)", "last change"]], out
assert cells(out, "views") == [["views", "250", "1234", "+984"]] and cells(out, "likes") == [["likes", "4", "missing", "-"]], out
assert cells(out, "avg_watch") == [["avg_watch_seconds", "12.5", "11.25", "-1.25"]], out
assert cli("video", "V02")[1] == "V02 Second\nNo post recorded in posts.csv.\n" and cli("video", "V99")[0] == 1
print("PASS changes - hand-computed, one-video view")

# 2. Day 7. Dates below were counted on a calendar.
def d7(published, *readings):
    p = {"published_local": published}
    return S.day7({date.fromisoformat(d): v for d, v in readings}, S.post_day(p))
assert d7("2027-01-05 23:59", ("2027-01-11", "1"), ("2027-01-12", "2"), ("2027-01-13", "3")) == (7, "2")
assert d7("2027-01-06 00:00", ("2027-01-11", "1"), ("2027-01-12", "2"), ("2027-01-13", "3")) == (7, "3")  # one minute later
assert d7("2027-03-13 23:30", ("2027-03-19", "1"), ("2027-03-20", "2")) == (7, "2")   # clocks forward March 14: 167-hour week
assert d7("2027-03-14 00:00", ("2027-03-20", "1"), ("2027-03-21", "2")) == (7, "2")
assert d7("2027-10-31 23:30", ("2027-11-06", "1"), ("2027-11-07", "2"), ("2027-11-08", "3")) == (7, "2")  # clocks back November 7
assert d7("2026-12-28 12:00", ("2027-01-04", "9")) == (7, "9")                        # across the year
assert d7("2028-02-25 12:00", ("2028-03-03", "9")) == (7, "9")                        # leap day
assert d7("2027-01-05 12:00", ("2027-01-11", "6"), ("2027-01-13", "8")) == (8, "8")   # tie takes the later day
assert d7("2027-01-05 12:00", ("2027-01-10", "5")) == (5, "5") and d7("2027-01-05 12:00", ("2027-01-14", "9")) == (9, "9")
assert d7("2027-01-05 12:00", ("2027-01-09", "4"), ("2027-01-15", "10")) is None      # days 4 and 10 do not count
assert d7("2027-01-05 12:00", ("2027-01-12", "missing"), ("2027-01-14", "9")) == (9, "9")
assert d7("2027-01-05 12:00", ("2027-01-12", "0")) == (7, "0")                        # a real 0 is a number
# Every possible set of reading days 0 to 12, against the preference order written out by hand.
start = date(2027, 3, 10); n = 0
for bits in itertools.product((0, 1), repeat=13):
    have = [d for d in range(13) if bits[d]]
    want = next(((d, str(d)) for d in (7, 8, 6, 9, 5) if d in have), None)
    assert S.day7({start + timedelta(d): str(d) for d in have}, start) == want, have; n += 1
assert n == 8192
reset([post("I01", "2027-01-05 12:00"), post("I02", "2027-01-05 12:00", "V02"), post("I03", "2027-05-26 12:00", "V03"),
       post("X01", "2027-01-05 12:00", "", "x"), post("T01", "2027-01-05 12:00", "V01", "tiktok")],
      ["2027-01-12,I01,views,90,s", "2027-01-13,I02,views,1000,s", "2027-01-06,I02,length_seconds,31,s",
       "2027-06-01,I03,views,5,s",  # day 6 is today: day 7 has not come, so no number yet
       "2027-01-20,T01,views,7,s", "2027-01-12,X01,views,3,s"])
out = cli("day7")[1]
assert [r[1:3] + r[4:] for r in cells(out, "V")] == [
    ["I02", "instagram", "1000 (d8)", "31"], ["I01", "instagram", "90 (d7)", "missing"],
    ["I03", "instagram", "due 2027-06-02", "missing"], ["T01", "tiktok", "missing", "missing"]], out
assert "Posts with day-7 views: instagram 2, tiktok 0." in out and "X01" not in out and "3 (d7)" in cli("day7", "--all")[1]
print("PASS day 7 - midnight, both clock changes, ties, gaps, all 8192 sets of days 0 to 12")

# 3. Import, repeats, round trips.
reset([post("I01", "2027-01-05 12:00")])
one = ["2027-01-12,I01,views,1234,\"Insights, phone \"\"app\"\"\"", "2027-01-12,I01,likes,,Insights", "2027-01-12,I01,saves,0,Insights"]
f = stat_file(*one); before = raw(STAT)
assert cli("import", f) == (0, "post_stats.csv: added 3 rows (1 missing), 0 already there\n", "")
once = raw(STAT)
assert once == before + b'2027-01-12,I01,views,1234,"Insights, phone ""app"""\r\n2027-01-12,I01,likes,missing,Insights\r\n2027-01-12,I01,saves,0,Insights\r\n'
assert cli("import", f)[1] == "post_stats.csv: added 0 rows (0 missing), 3 already there\n" and raw(STAT) == once
assert cli("import", str(T / "data" / STAT))[0] == 0 and raw(STAT) == once     # the store imported into itself
reset([post("I01", "2027-01-05 12:00")]); assert cli("import", write(once, "copy.csv"))[0] == 0 and raw(STAT) == once
cli("import", stat_file("2027-01-12,I01,likes,40,Insights"))                         # a number may follow missing, same day
assert raw(STAT) == once + b"2027-01-12,I01,likes,40,Insights\r\n" and cli("import", f)[1].endswith("3 already there\n")
assert "likes 40" in cli()[1]
reset(); new = "\n".join((HEAD[POST], post("I01", "2027-01-05 12:00"), post("I02", "2027-01-06 00:00", ""))) + "\n"
assert "added 2" in cli("import", write(new))[1] and "added 0" in cli("import", write(new))[1]
assert "added 1" in cli("import", write(b"\xef\xbb\xbf" + HEAD[ACC].encode() + b"\r\n2027-01-12,youtube,followers,3,now,Studio\r\n\r\n"), "--new-metric", "followers")[1]
shuffled = "source,value,metric,post_id,date_checked\nInsights,8,views,I01,2027-01-12\n"
cli("import", write(shuffled)); assert raw(STAT).endswith(b"\r\n2027-01-12,I01,views,8,Insights\r\n")
(T / "data" / STAT).write_bytes(raw(STAT)[:-2])                                  # last line without its line break
cli("import", stat_file("2027-01-13,I01,views,9,s")); assert raw(STAT).endswith(b"views,8,Insights\r\n2027-01-13,I01,views,9,s\r\n")
print("PASS import - exact bytes, twice adds nothing, round trips")

# 4. Column map. These column names are invented for the test; no real export has been seen.
reset([post("I01", "2027-01-05 12:00"), post("I02", "2027-01-05 12:00", "V02")])
export = "Link,Plays,Hearts,Junk\nhttps://x.test/I01,10,2,a\nI02,20,,b\n"
M = {"table": "post_stats", "columns": {"Link": "post_id", "Plays": "metric:views", "Hearts": "metric:likes", "Junk": "ignore"},
     "fixed": {"date_checked": "2027-01-12", "source": "export"}}
def mapped(**change): return write(json.dumps({**M, **change}), "map.json")
def cols(**c): return {**M["columns"], **c}
assert cli("import", write(export), "--map", mapped())[1] == "post_stats.csv: added 4 rows (1 missing), 0 already there\n"
assert raw(STAT).decode().split("\r\n")[1:] == ["2027-01-12,I01,views,10,export", "2027-01-12,I01,likes,2,export",
                                                "2027-01-12,I02,views,20,export", "2027-01-12,I02,likes,missing,export", ""]
e = write(export); less = {k: v for k, v in M["columns"].items() if k != "Junk"}
refused("Unknown: ['Link', 'Plays', 'Hearts', 'Junk']", e)
refused("'Junk' is in the file but not in the map", e, "--map", mapped(columns=less))
refused("'Extra' is in the map but not in the file", e, "--map", mapped(columns=cols(Extra="ignore")))
refused("'nope', which is not a post_stats.csv column", e, "--map", mapped(columns=cols(Junk="nope")))
refused("fills 'source' 0 times", e, "--map", mapped(fixed={"date_checked": "2027-01-12"}))
refused("fills 'source' 2 times", e, "--map", mapped(columns=cols(Junk="source")))
refused("two columns map to metric 'views'", e, "--map", mapped(columns=cols(Hearts="metric:views")))
refused("has not been used before", e, "--map", mapped(columns=cols(Hearts="metric:hearts")))
refused("the map needs", e, "--map", mapped(table="other"))
refused("the map needs", e, "--map", mapped(table=["post_stats"]))
refused("same thing twice", e, "--map", write('{"table":"posts","table":"posts"}', "map.json"))
refused("not valid JSON", e, "--map", write("{", "map.json"))
print("PASS column map - long rows from wide columns, 12 bad maps or files refused")

# 5. Malformed rows. Each file also holds one good row, which must not be written either.
reset([post("I01", "2027-01-05 12:00")], ["2027-01-12,I01,views,50,s"], ["2027-01-05,x,followers,6,now,s"])
good = "2027-01-13,I01,views,60,s"; bad = {
    "2027-02-30,I01,likes,1,s": "real date", "20270112,I01,likes,1,s": "real date", "2027-1-12,I01,likes,1,s": "real date",
    ",I01,likes,1,s": "date_checked is blank", "2027-06-02,I01,likes,1,s": "in the future", "2027-01-04,I01,likes,1,s": "before the post",
    "2027-01-12,I99,likes,1,s": "not in posts.csv", "2027-01-12,I01,likes,1,": "source is blank", "2027-01-12,I01,,1,s": "metric is blank",
    "2027-01-12,I01,veiws,1,s": "has not been used before", "2027-01-12,I01,likes,1": "4 cells, expected 5", "2027-01-12,I01,likes,1,s,t": "6 cells, expected 5",
    "2027-01-12,I01,views,51,s": "already recorded differently (50)", "2027-01-12,I01,views,missing,s": "already recorded differently (50)",
    "2027-01-13,I01,views,61,s": "already recorded differently (60)", "2027-01-14,I01,views,0,s": "0 contradicts an earlier count",
    "2027-01-12,I01,full_watch_pct,100.1,s": "above 100", "2027-01-12,I01,likes,-1,s": "below 0",
    '2027-01-12,I01,likes,1,"a\nb"': "line break", '2027-01-12,I01,likes,1,"open': "not valid CSV"}
for v in ("-0", "223.5", "1.2K", "1e3", "nan", "inf", "12%", "-", "N/A", "Missing", "007", "1.", ".5", "+5", "1 234", "٣", '"1,234"'): bad[f"2027-01-12,I01,likes,{v},s"] = {"-0": "0, not -0", "223.5": "whole number"}.get(v, "plain number")
for line, says in bad.items(): refused(says, stat_file(good, line))
pbad = {post("I01", "2027-01-05 12:01"): "already recorded differently", post("I02", "2027-01-05"): "must look like", post("I02", "2027-01-05 9:00"): "must look like",
        post("I02", "2027-03-14 02:30"): "never happened in America/Toronto", post("I02", "2027-06-01 12:01"): "in the future", post("I02", "2027-01-05 12:00", "V77"): "not in videos.csv",
        post("I02", "2027-01-05 12:00", "V01", "insta"): "is not one of", "I02,x,2027-01-05 12:00,text,,maybe,t,https://x.test/9": "yes or no",
        "I02,x,2027-01-05 12:00,text,,no,t,x.test/9": "url must start", "I02,x,2027-01-05 12:00,text,,no,t,https://x.test/I01": "already recorded as I01"}
for line, says in pbad.items(): refused(says, write(HEAD[POST] + "\n" + post("I03", "2027-01-05 12:00") + "\n" + line + "\n"))
refused("0 contradicts", write(HEAD[ACC] + "\n2027-01-06,x,followers,0,now,s\n"))
refused("is empty", write("")); refused("no rows", write(HEAD[STAT] + "\n")); refused("UTF-8", write(b"\xff\xfe\x00"))
refused("repeated columns", write("value,value\n1,2\n")); refused("Not there: ['source']", write("date_checked,post_id,metric,value\n2027-01-12,I01,likes,1\n"))
refused("No such file", str(T / "absent.csv"))
refused("already recorded as I01", write(HEAD[POST] + "\nI02,x,2027-01-05 12:00,text,,no,t,https://www.x.test/I01/?s=20\n"))
yt = lambda i, v: f"{i},youtube,2027-01-05 12:00,text,,no,t,https://www.youtube.com/watch?v={v}"
fb = lambda i, v: f"{i},facebook,2027-01-05 12:00,text,,no,t,https://www.facebook.com/story.php?story_fbid={v}&id=1"
assert cli("import", write("\n".join([HEAD[POST], yt("Y01", "aaa"), yt("Y02", "bbb"), fb("F01", "11"), fb("F02", "12")])))[0] == 0      # different posts, same path
refused("already recorded as Y01", write(HEAD[POST] + "\n" + yt("Y03", "aaa&t=5") + "\n"))
assert cli("import", stat_file("2027-01-11,Y01,views,90,s", "2027-01-12,Y01,views,70,s", "2027-01-12,Y02,views,70,s"))[1].splitlines()[1:] == ["NOTE line 3: Y01 views fell from 90 to 70. Added anyway; check for a typing slip."]
real_sync, before = os.fsync, everything()
def full(fd): raise OSError("disk full")
os.fsync = full
try: assert cli("import", stat_file(good))[0] == 1
finally: os.fsync = real_sync
assert everything() == before, "a failed write left bytes behind"
assert cli("import", stat_file(good, "2027-01-14,I01,views,missing,s"))[0] == 0
print(f"PASS malformed - {len(bad) + len(pbad) + 7} files refused with nothing written, failed disk write undone")

# 6. Random histories against a separate plain model: a dictionary of what each key should hold.
rng = random.Random(7); batches = refusals = 0
for trial in range(150):
    reset([post(f"I{k}", "2027-01-05 12:00") for k in range(3)]); model = {}  # key -> values recorded, in order
    for _ in range(8):
        batch, then, ok = [], {k: list(v) for k, v in model.items()}, True
        for _ in range(rng.randint(1, 12)):
            k = (f"2027-01-{rng.randint(5, 9):02}", f"I{rng.randrange(3)}", rng.choice(["views", "likes"]))
            had = then.setdefault(k, [])
            v = rng.choice(had) if had and rng.random() < .85 else rng.choice(["missing", "", str(rng.randint(1, 999))])
            batch.append(",".join((*k, v, "s"))); v = v or "missing"
            if v in had: pass                                  # already there
            elif had in ([], ["missing"]): had.append(v)       # new, or a number after missing
            else: ok = False                                   # would contradict a recorded number
        f, before = stat_file(*batch), raw(STAT)
        code, after = cli("import", f)[0], raw(STAT); batches += 1
        assert (code == 0) == ok, batch
        assert after.startswith(before), "an old row was lost or changed"
        if ok: model = then; assert cli("import", f)[0] == 0 and raw(STAT) == after
        else: refusals += 1; assert after == before
        assert after.count(b"\r\n") == 1 + sum(map(len, model.values()))
    held = collections.defaultdict(list)
    for r in csv.DictReader(io.StringIO(raw(STAT).decode())): held[r["date_checked"], r["post_id"], r["metric"]].append(r["value"])
    assert held == {k: v for k, v in model.items() if v}
assert 100 < refusals < batches - 100, (refusals, batches)
print(f"PASS random histories - {batches} imports, {refusals} rightly refused, no old row lost or changed")

# 7. The real command line: eight imports of one file at the same moment add it once.
reset([post("X01", "2026-12-29 12:00", "", "x")])
f = stat_file(*(f"2026-12-30,X01,{m},{i},s" for i, m in enumerate(S.VIDEO_METRICS)))
jobs = [subprocess.Popen([sys.executable, "-B", str(T / "stats"), "import", f], stdout=subprocess.PIPE, text=True) for _ in range(8)]
said = collections.Counter(j.communicate()[0].strip() for j in jobs)
assert said == {"post_stats.csv: added 9 rows (0 missing), 0 already there": 1, "post_stats.csv: added 0 rows (0 missing), 9 already there": 7}, said
assert raw(STAT).count(b"\r\n") == 10 and all(j.returncode == 0 for j in jobs)
reset([post("X01", "2026-12-29 12:00", "", "x")])
with open(T / "data" / STAT, "r+b", buffering=0) as held:                        # hold the lock, add the same rows, let go
    fcntl.flock(held, fcntl.LOCK_EX)
    waiting = subprocess.Popen([sys.executable, "-B", str(T / "stats"), "import", f], stdout=subprocess.PIPE, text=True)
    try: waiting.wait(1.5); raise SystemExit("import did not wait its turn")
    except subprocess.TimeoutExpired: pass
    held.seek(0, 2); held.write(Path(f).read_bytes().split(b"\n", 1)[1])
assert "added 0 rows (0 missing), 9 already there" in waiting.communicate()[0]
print("PASS eight at once - added once, and an import waits its turn")
# Proven in proofs/Stats.lean; here the real code must answer like the proven model.
rng, lines, real, start, seen = random.Random(11), [], [], date(2027, 1, 10), collections.Counter()
show = lambda v: "-" if v == "missing" else str(int(float(v)))
for _ in range(4000):
    r = {d: rng.choice(["missing", str(rng.randint(0, 99))]) for d in rng.sample(range(0, 14), rng.randint(0, 7))}
    got = S.day7({start + timedelta(d): v for d, v in r.items()}, start)
    lines.append("d " + " ".join(f"{d} {show(v)}" for d, v in r.items())); real.append("= none" if got is None else f"= {got[0]} {got[1]}")
KEY = [(f"2027-01-{d}", m) for d in (12, 13) for m in ("avg_watch_seconds", "length_seconds")]
flat = lambda rows: " ".join(f"{KEY.index((r['date_checked'], r['metric']))} {show(r['value'])}" for r in rows)
for _ in range(600):
    reset([post("I01", "2027-01-10 12:00")]); had = []
    for _ in range(3):      # three imports on top of each other, few keys and values so that repeats and clashes are common
        new = [dict(zip(("date_checked", "metric", "value"), (*rng.choice(KEY), rng.choice(["missing", "missing", "1", "1.0", "2"])))) for _ in range(rng.randint(1, 3))]
        code = cli("import", stat_file(*(f"{r['date_checked']},I01,{r['metric']},{r['value']},s" for r in new)))[0]
        with open(T / "data" / STAT, newline="") as f: now_has = list(csv.DictReader(f))
        lines.append(f"i {flat(had)} / {flat(new)}"); real.append("= refused" if code else f"= {flat(now_has)}"); seen[code] += 1
        assert now_has[:len(had)] == had and (not code or now_has == had); had = now_has
r = subprocess.run([Path.home() / ".elan/bin/lean", "--run", SRC.parent / "proofs/Stats.lean"], input="\n".join(lines), capture_output=True, text=True)
assert r.returncode == 0 and "sorryAx" not in r.stdout, r.stdout + r.stderr
model = [x.strip() for x in r.stdout.splitlines() if x.startswith("=")]
assert len(model) == len(real) and min(seen.values()) > 200, seen
for i, a, b in zip(lines, model, real): assert a == b, (i, a, b)
print(f"PASS Lean - day 7 agrees on 4000 histories, import on {seen[0]} accepted and {seen[1]} refused files")

assert {p: p.read_bytes() for p in REAL} == REAL_BEFORE, "a file outside the temporary folder changed during the test"
shutil.rmtree(T)
print("PASS your own files untouched")
