"""Check complete VICE campaign journals and export portable balance tables."""

import argparse
import csv
import json
from collections import Counter, defaultdict
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile


def require(ok, message):
    if not ok:
        raise ValueError(message)


def clock(sample, result):
    """Resolve the 32-bit CIA clock epoch using a second, independent counter.

    The first player script accumulated unsigned differences at every poll.
    Only the low 32 bits are authoritative. Do not round away partial frames.
    """
    period = result["frame_cycles"]
    expected = result["boot_cycles"] + (sample["frames"] - 1 + sample["misses"]) * period
    raw = sample["cycles"] % (1 << 32)
    cycles = raw + round((expected - raw) / (1 << 32)) * (1 << 32)
    require(abs(cycles - expected) < 2 * period, f"Clock mismatch at tick {sample['frames']}")
    return cycles


def time_fields(cycles, hz):
    return dict(cycles=cycles, seconds=round(cycles / hz, 6))


def interrupt_rows(folder):
    # VICE 3.8 register 4 is the stack pointer. At the checkpoint the
    # 6510 has saved PC and P, then the game pushed A, X, Y and $01.
    path = folder / "interrupts.jsonl"
    if not path.exists():
        return
    for line in path.read_text().splitlines():
        data = json.loads(line)
        regs = bytes.fromhex(data.pop("registers"))
        stack = bytes.fromhex(data.pop("stack"))
        sp = next(regs[i + 2] for i in range(2, len(regs), 4) if regs[i + 1] == 4)
        pc = stack[(sp + 6) & 255] + 256 * stack[(sp + 7) & 255]
        yield dict(run=folder.name, **data, interrupted_pc=f"${pc:04x}")


def analyze(folder, tables, archive):
    result = json.loads((folder / "result.json").read_text())
    settings = json.loads((folder / "settings.json").read_text())
    events = [json.loads(line) for line in (folder / "events.jsonl").read_text().splitlines()]
    hz = result["clock_hz"]
    name = folder.name
    require(result["status"] == events[-1]["event"] == "victory", f"{name} has no recorded win")
    require(events[0]["event"] == "start" and events[0]["level"] == 1, "Missing starting shop")
    previous = 0
    for sample in events:
        cycles = clock(sample, result)
        require(cycles >= previous, f"Journal out of order in {name}")
        sample.update(time_fields(cycles, hz))
        previous = cycles
    last = events[-1]
    require(last["boss_phase"] == 3 and last["boss_hp"] == 0 and last["hp"] > 0, "Incomplete boss fight")
    require(clock(result["final"], result) == last["cycles"], "Inconsistent end time")
    origin = dict(events[0], cycles=0, frames=0, seconds=0)
    entries = [e for e in events if e["event"] == "entry"]
    require([e["floor"] for e in entries] == list(range(1, 17)), "Expected one visit to each floor")
    counts = Counter()
    start = origin
    keys = (
        "steps kills size1 size2 size3 size4 elites deaths hp_lost hp_used mp_used "
        "hp_bought mp_bought portals shops equips sold sales spent looted_gold"
    ).split()
    end_points = entries[1:] + [last]
    require(len(result["floors"]) == len(end_points), "Missing floor data")
    for n, (row, end) in enumerate(zip(result["floors"], end_points), 1):
        elapsed = end["cycles"] - start["cycles"]
        require(row["floor"] == n and (row["cycles"] - elapsed) % 2**32 == 0, "Invalid floor time")
        require(row["frames"] == end["frames"] - start["frames"], "Invalid step count")
        require(row["xp"] == end["total_xp"] - start["total_xp"], "Invalid XP")
        require(
            sum(row.get(f"size{i}", 0) for i in range(1, 5)) == row.get("kills", 0), "Invalid kill count"
        )
        row.update(time_fields(elapsed, hz))
        stats = {key: row.get(key, 0) for key in keys}
        counts.update(stats)
        tables["floors"].append(
            dict(
                run=name,
                floor=n,
                entry_level=row["entry_level"],
                exit_level=row["exit_level"],
                **time_fields(elapsed, hz),
                frames=row["frames"],
                xp=row["xp"],
                **stats,
                hp_found=row.get("hp_used_found", 0),
                mp_found=row.get("mp_used_found", 0),
                gold_in=row["gold_in"],
                gold_out=row["gold_out"],
                hp_out=end["hp"],
                mp_out=end["mp"],
                max_hp=end["max_hp"],
                max_mp=end["max_mp"],
                hp_pots=end["hp_pots"],
                mp_pots=end["mp_pots"],
                scrolls=end["scrolls"],
                equipped=end["worn"],
                bag_used=end["bag_used"],
                misses=end["misses"] - start["misses"],
                late_splits=end["late_splits"] - start["late_splits"],
            )
        )
        start = end
    require(sum(r["cycles"] for r in result["floors"]) == last["cycles"], "Bad cycle total")
    require(sum(r["xp"] for r in result["floors"]) == last["total_xp"], "Bad XP total")
    require(counts["deaths"] == sum(e["event"] == "death" for e in events), "Bad death count")
    levels = [origin] + [e for e in events if e["event"] == "level"]
    require(
        [e["level"] for e in levels] == list(range(1, last["level"] + 1)), "Missing level observation"
    )
    for start, end in zip(levels, levels[1:] + [last]):
        tables["levels"].append(
            dict(
                run=name,
                level=start["level"],
                floor_in=start["floor"],
                floor_out=end["floor"],
                start_cycles=start["cycles"],
                start_seconds=start["seconds"],
                **time_fields(end["cycles"] - start["cycles"], hz),
                xp_at_start=start["total_xp"],
                xp_gained=end["total_xp"] - start["total_xp"],
                gold_at_start=start["gold"],
                gold_at_end=end["gold"],
                max_hp=end["max_hp"],
                max_mp=end["max_mp"],
                deaths=sum(e["event"] == "death" and e["level"] == start["level"] for e in events),
            )
        )
    for e in events:
        if (
            e["event"] in ("death", "phase", "victory")
            or e["floor"] == 16
            and e["event"] in ("entry", "descend")
        ):
            fields = "event frames cycles seconds floor level x y hp max_hp mp max_mp hp_pots mp_pots scrolls gold bag_used worn".split()
            tables["encounters"].append(
                dict(
                    run=name,
                    **{key: e[key] for key in fields},
                    phase=e["boss_phase"] if e["floor"] == 16 else "",
                    boss_hp=e["boss_hp"] if e["floor"] == 16 else "",
                )
            )
    traces = list(interrupt_rows(folder))
    if traces:
        require(len(traces) == last["misses"], "Lost interrupt trace")
        tables["interrupts"].extend(traces)
    wall = result["elapsed_wall"]
    speed = round(last["cycles"] / hz / wall, 3)
    tables["runs"].append(
        dict(
            run=name,
            model=result["model"],
            seed=result["seed"],
            delay=settings["args"]["delay"],
            frugal=int(settings["args"].get("frugal", False)),
            outcome=result["status"],
            **time_fields(last["cycles"], hz),
            wall_seconds=wall,
            speed=speed,
            clock_hz=hz,
            frames=last["frames"],
            misses=last["misses"],
            late_splits=last["late_splits"],
            peak_cycles=last["peak_cycles"],
            level=last["level"],
            xp=last["total_xp"],
            **counts,
            gold=last["gold"],
            hp=last["hp"],
            mp=last["mp"],
            hp_pots=last["hp_pots"],
            mp_pots=last["mp_pots"],
            arena_seconds=result["floors"][-1]["seconds"],
            arena_deaths=result["floors"][-1].get("deaths", 0),
            sha256=settings["sha256"],
        )
    )
    if archive:
        # Keep normalized source data with the controls and VICE images.
        # Exclude host-specific paths, VICE configs and the actual PRG.
        result.update(speed=speed, final={k: last[k] for k in result["final"]})
        for key in ("out", "program", "vice"):
            settings["args"].pop(key, None)
        archive.writestr(f"{name}/result.json", json.dumps(result, indent=2))
        archive.writestr(f"{name}/settings.json", json.dumps(settings, indent=2))
        archive.writestr(f"{name}/events.jsonl", "".join(json.dumps(e) + "\n" for e in events))
        for pattern in ("inputs.csv", "*.png", "interrupts.jsonl"):
            for path in sorted(folder.glob(pattern)):
                archive.write(path, f"{name}/{path.name}")
    print(
        f"{name}: {last['cycles']:,} cycles, {last['seconds']:.2f} s at {speed:.2f}x, "
        f"level {last['level']}, {counts['deaths']} deaths, {last['misses']} missed frames"
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folders", nargs="+", type=Path)
    parser.add_argument("--out", required=True, type=Path)
    parser.add_argument(
        "--archive", type=Path, help="Also save normalized journals, screenshots and control traces"
    )
    args = parser.parse_args()
    require(len({f.name for f in args.folders}) == len(args.folders), "Run names must be unique")
    tables = defaultdict(list)
    archive = ZipFile(args.archive, "w", compression=ZIP_DEFLATED) if args.archive else None
    try:
        for folder in args.folders:
            analyze(folder, tables, archive)
        args.out.mkdir(parents=True, exist_ok=True)
        for name, rows in tables.items():
            target = args.out / (name + ".csv")
            with target.open("w", newline="", encoding="utf8") as stream:
                writer = csv.DictWriter(stream, fieldnames=rows[0].keys(), lineterminator="\n")
                writer.writeheader()
                writer.writerows(rows)
            if archive:
                archive.write(target, target.name)
    finally:
        if archive:
            archive.close()


if __name__ == "__main__":
    main()
