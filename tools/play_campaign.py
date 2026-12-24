"""Play the unmodified interactive game in a private VICE 3.8 session.

The controller uses the full dungeon map for pathfinding and targets visible
actors. It writes only simulated keyboard, button and relative mouse inputs.
See docs/campaign-runs.md for measurement boundaries and limitations.
"""

import argparse
import csv
import hashlib
import json
import os
from pathlib import Path
import socket
import struct
import subprocess
import time
from collections import Counter, deque
from contextlib import contextmanager
from stress import ROOT, Monitor, labels, PERIOD


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


@contextmanager
def emulator(args, out):
    model = args.model
    prg = args.program or ROOT / f"build/walk/{model}/walk.prg"
    reference = ROOT / f"build/walk/{model}"
    if sha(prg) != sha(reference / "walk.prg"):
        raise ValueError("PRG differs from the local symbol build")
    sym = labels(reference / "stress.labels")
    if not sym.get("WALK") or sym.get("DEVELOPMENT") != 0:
        raise ValueError("Expected symbols for a playable build with development controls off")
    vice = args.vice.resolve()
    cfg = out / "private.ini"
    cfg.write_text("[Version]\nConfigVersion=3.8\n\n[C64SC]\n")
    startup = None
    if os.name == "nt":
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 0
    with (out / "console.log").open("w") as log:
        for attempt in range(4):
            with socket.socket() as s:
                s.bind(("127.0.0.1", 0))
                port = s.getsockname()[1]
            cmd = [
                str(vice),
                "-config",
                str(cfg),
                "-default",
                "+saveres",
                "+confirmonexit",
                "-model",
                "ntsc" if model == "ntsc" else "c64",
                "-speed",
                "3000",
                "-warp",
                "+sound",
                "-jamaction",
                "5",
                "-binarymonitor",
                "-binarymonitoraddress",
                f"ip4://127.0.0.1:{port}",
                "-controlport1device",
                "3",
                "+mouse",
                "-logfile",
                str(out / "vice.log"),
                "-autostartprgmode",
                "1",
                "-autostart",
                str(prg.resolve()),
            ]
            proc = subprocess.Popen(cmd, cwd=vice.parent, stdout=log, stderr=log, startupinfo=startup)
            sock = None
            try:
                for _ in range(130):
                    if proc.poll() is not None:
                        break
                    try:
                        sock = socket.create_connection(("127.0.0.1", port), timeout=1)
                        break
                    except OSError:
                        time.sleep(0.08)
                if sock is None:
                    continue
                sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
                mon = Monitor(sock, time.monotonic() + 7200)
                v = mon.command(0x85)
                (out / "settings.json").write_text(
                    json.dumps(
                        dict(
                            args=vars(args),
                            model=model,
                            sha256=sha(prg),
                            vice=list(v[1 : 1 + v[0]]),
                            speed=mon.resource_int("Speed"),
                            mouse=mon.resource_int("JoyPort1Device"),
                        ),
                        default=str,
                        indent=2,
                    )
                )
                yield mon, sym
                return
            finally:
                if sock:
                    try:
                        sock.settimeout(0.25)
                        sock.sendall(struct.pack("<BBIIB", 2, 2, 0, 0, 0xBB))
                    except OSError:
                        pass
                    sock.close()
                try:
                    proc.wait(timeout=2)
                except subprocess.TimeoutExpired:
                    proc.terminate()
                    proc.wait()
        raise RuntimeError("VICE startup failed")


def arguments():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--model", default="ntsc", choices=("ntsc", "pal"))
    ap.add_argument("--program", type=Path)
    ap.add_argument("--vice", type=Path, default=Path("G:/Apps/GTK3VICE-3.8-win64/bin/x64sc.exe"))
    ap.add_argument("--out", type=Path, required=True)
    ap.add_argument(
        "--delay", type=int, default=0, help="extra polls to wait on the title before pressing Return"
    )
    ap.add_argument("--limit", type=int, default=350000)
    ap.add_argument(
        "--frugal", action="store_true", help="conserve scrolls and delay town visits until profitable"
    )
    args = ap.parse_args()
    if args.delay < 0 or args.limit < 100:
        ap.error("Use a nonnegative delay and a limit of at least 100 ticks")
    args.out = args.out.resolve()
    args.out.mkdir(parents=True, exist_ok=False)
    return args


def resume(m):
    m.command(0xAA)
    return m.wait_stop()


# A UI cell's center in the 320x200 screen. Movement keys are pulses,
# consumed by the knight on the next movement tick. C and SPACE debounce.
def cell(x, y):
    return (35 + 8 * x, 20 + 8 * y)


def bag(i):
    return cell(17 + 4 * (i % 4), 3 + 3 * (i // 4))


class Controller:
    def __init__(self, m, s, args):
        self.m, self.s, self.args = m, s, args
        self.out = args.out
        self.ram = bytearray(65536)
        self.f = self.cycles = self.buttons = 0
        self.start = time.monotonic()
        self.hz = 1022727 if args.model == "ntsc" else 985248
        self.period = PERIOD[args.model]
        self.stop = s["finish_work"]
        self.keymap = {}
        # Locate the PA7, PA0 and PA4 port reads from the release binary.
        # Only PINS at CIA1 and the two previous paddle samples get writes.
        code = (ROOT / f"build/walk/{args.model}/walk.prg").read_bytes()
        base = int.from_bytes(code[:2], "little")

        def find(after, mask):
            index = code.index(bytes([169, mask, 141, 0, 220, 173, 1, 220]), s[after] - base + 2)
            return base + index - 2 + 5

        for addr, keys in [
            (s["left_shift_sample"], {"A": 4, "W": 2, "S": 32, "3": 1, "4": 8, "E": 64, "!": 128}),
            (s["scroll_sample"], {"D": 4, "R": 2, "F": 32, "5": 1, "6": 8, "T": 64}),
            (s["character_sample"], {"C": 16}),
            (s["space_sample"], {" ": 16}),
            (find("scroll_release", 127), {"Q": 64, "1": 1, "2": 8}),
            (find("walk_scan", 254), {"enter": 2}),
            (find("shift_release", 239), {"I": 2}),
        ]:
            for key, mask in keys.items():
                self.keymap[key] = (addr, mask)
        self.keys = Counter()
        self.trace = (self.out / "inputs.csv").open("w", newline="")
        self.input = csv.writer(self.trace)
        self.input.writerow(["frame", "buttons", "keys", "dx", "dy"])

    def direct(self, name, n=1):
        return int.from_bytes(self.m.memory(self.s[name], n, 1), "little")

    def read(self, name, n=1):
        a = self.s[name]
        return self.ram[a] if n == 1 else int.from_bytes(self.ram[a : a + n], "little")

    def plane(self, name, n):
        a = self.s[name]
        return self.ram[a : a + n]

    def store_input(self, addr, values):
        bank = 0 if addr in (0xDC01, 0xDC03) and len(values) == 1 else 1
        if bank and not (addr == self.s["mouse_pot"] and len(values) == 2):
            raise ValueError("Only input writes are supported")
        self.m.command(2, struct.pack("<BHHBH", 0, addr, addr + len(values) - 1, 0, bank) + values)

    def pins(self, b):
        if b:
            self.store_input(0xDC01, bytes([255 - b]))
        self.store_input(0xDC03, bytes([b]))

    def cia(self):
        # CIA2 A and B continuously count down, including DMA and IRQs.
        return int.from_bytes(self.m.memory(0xDD04, 4), "little")

    def sync(self):
        now = self.cia()
        raw = (self.clock0 - now) & 0xFFFFFFFF
        # Group reads by memory region to keep the monitor overhead down.
        for start, end in ((0x580, 0x1900), (0x2B80, 0x4040), (0x5200, 0x5820), (0xC800, 0xC840)):
            self.ram[start:end] = self.m.memory(start, end - start, 1)
        # Anchor the absolute timer to the frame count. Subtracting every
        # sample separately can mistake a small backwards tick for 2^32
        # extra cycles as the cascaded CIA counter rolls its low word.
        lost = self.read("misses", 2)
        estimate = (
            self.boot_cycles + (self.f - 1 + lost) * self.period if hasattr(self, "boot_cycles") else raw
        )
        self.cycles = raw + round((estimate - raw) / 2**32) * 2**32
        warm = self.s["WARMUP_FRAMES"]
        if self.f > warm:
            if abs(self.cycles - estimate) >= 2 * self.period or self.read("frames_elapsed", 2) != (
                (self.f - warm + lost) & 65535
            ):
                raise RuntimeError(f"Clock and IRQ counts differ at tick {self.f}")
        if lost != self.missed:
            self.missed = lost
            self.log(
                "miss",
                True,
                step=self.read("step_count", 2),
                peak_step=self.read("c_peak_step", 2),
                panel=self.read("panel"),
                pan=self.read("a_mode"),
                generation=self.read("generating"),
                repaint=self.read("repaint"),
                last=self.read("last_cycles", 2),
            )
            self.shot(f"miss-{self.f}")

    def shot(self, name):
        self.m.screenshot(self.out / (name + ".png"))

    def boot(self):
        def expect(addr):
            pc = resume(self.m)
            if pc != addr:
                raise RuntimeError(f"Expected ${addr:04x} on boot, saw ${pc:04x}")

        cp = self.m.checkpoint(self.s["title_poll"])
        for _ in range(self.args.delay + 2):
            expect(self.s["title_poll"])
        self.clock0 = self.cia()
        self.missed = 0
        self.pins(2)
        self.m.command(0x13, cp[:4])
        cp = self.m.checkpoint(self.s["title_accept"])
        expect(self.s["title_accept"])
        self.pins(0)
        self.m.command(0x13, cp[:4])
        self.m.checkpoint(self.stop)
        self.m.checkpoint(self.s["c_missed_frame_checkpoint"])
        expect(self.stop)
        self.f = 1
        self.sync()
        self.boot_cycles = self.cycles
        self.pot = self.plane("mouse_pot", 2)
        self.advance(18)
        self.sync()
        self.shot("town")
        if self.read("panel") != 6 or self.direct("difficulty") != 1:
            raise RuntimeError("Expected Normal difficulty and starting shop")
        print("Start", self.f, self.cycles, self.pot, self.direct("gold"), flush=True)

    def resume_frame(self):
        pc = resume(self.m)
        while pc == self.s["c_missed_frame_checkpoint"]:
            # The raster IRQ has found pending work. Save a small stack
            # trace before it increments the miss counter and resumes.
            registers = self.m.command(0x31, b"\x00")
            stack = self.m.memory(0x100, 256, 1)
            info = dict(
                frame=self.f + 1,
                registers=registers.hex(),
                stack=stack.hex(),
                depth=self.direct("depth"),
                x=self.direct("a_x"),
                y=self.direct("a_y"),
                panel=self.direct("panel"),
                pan=self.direct("a_mode"),
                repaint=self.direct("repaint"),
                generating=self.direct("generating"),
            )
            with (self.out / "interrupts.jsonl").open("a") as stream:
                print(json.dumps(info), file=stream)
            pc = resume(self.m)
        return pc

    def frame(self, buttons=0, key="", dx=0, dy=0):
        if self.f >= self.args.limit:
            raise TimeoutError("Frame limit")
        if buttons != self.buttons or key or dx or dy:
            self.input.writerow((self.f + 1, buttons, key, dx, dy))
        if buttons != self.buttons:
            self.buttons = buttons
            self.pins(buttons)
        if dx or dy:
            # Synthetic 1351 quadrature. The two stored input samples
            # simulate a relative change against VICE's resting POT values.
            assert max(abs(dx), abs(dy)) <= 30
            self.store_input(
                self.s["mouse_pot"], bytes(((self.pot[0] - 2 * dx) & 126, (self.pot[1] + 2 * dy) & 126))
            )
        if key:
            addr, mask = self.keymap[key]
            self.keys[key] += 1
            for offset, pins in ((0, buttons | mask), (3, buttons)):
                cp = self.m.checkpoint(addr + offset)
                pc = self.resume_frame()
                self.m.command(0x13, cp[:4])
                if pc != addr + offset:
                    if pc == self.stop:
                        self.f += 1
                        return
                    raise RuntimeError(f"Missing key {key} at {pc:04x}")
                self.pins(pins)
        pc = self.resume_frame()
        if pc != self.stop:
            raise RuntimeError(f"Unexpected stop {pc:04x}")
        self.f += 1

    def advance(self, n, buttons=0):
        for _ in range(n):
            self.frame(buttons)

    def point(self, xy, button=0):
        x = self.direct("mouse_x", 2)
        y = self.direct("mouse_y")
        while (x, y) != xy:
            dx = max(-30, min(30, xy[0] - x))
            dy = max(-30, min(30, xy[1] - y))
            self.frame(button, dx=dx, dy=dy)
            x += dx
            y += dy

    def click(self, xy, shift=False, wait=1):
        self.point(xy)
        if self.buttons:
            self.frame()
        self.frame(16, "!" if shift else "")
        self.advance(wait)
        self.sync()

    def key(self, k, wait=1):
        self.frame(key=k)
        if k in ("C", " "):
            self.frame(key=k)
        self.advance(wait)
        self.sync()

    def settled(self):
        for _ in range(65):
            if not self.read("repaint"):
                return
            self.advance(3)
            self.sync()
        raise RuntimeError("UI did not settle")

    def ui(self, x, y, shift=False):
        self.click(cell(x, y), shift)
        self.settled()


SLOTS = (1, 2, 3, 3, 4, 5, 6, 7, 8, 9, 10)
DIR = {1: "D", 128: "S", -1: "A", -128: "W"}
EXIT = 121 * 129
SELF = (0, 1, 128, 129)
TILE_BLOCK = frozenset((1, 31, 28, 32, 34, 36))


def route(world):
    # The four occupied cells must all fit. Ignore moving bodies here,
    # then use the current occupants and loot to make the next decision.
    space = bytearray(16384)
    for k in range(129, 16254):
        if (
            world[k] not in TILE_BLOCK
            and world[k + 1] not in TILE_BLOCK
            and world[k + 128] not in TILE_BLOCK
            and world[k + 129] not in TILE_BLOCK
        ):
            space[k] = 1
    edges = {k: tuple(k + d for d in DIR if space[k + d]) for k, v in enumerate(space) if v}
    dist = {EXIT: 0}
    q = deque(dist)
    while q:
        k = q.popleft()
        for j in edges.get(k, ()):
            if j not in dist:
                dist[j] = dist[k] + 1
                q.append(j)
    return edges, dist


def quality(item, level):
    if not item:
        return 0
    rank = item >> 4
    # Score by rarity and level within each slot. Favor ranks with powers.
    return (rank + 1) * 12 + level + 12 * (rank >= 4)


class Player(Controller):
    def snapshot(self):
        r = self.read
        lvl = r("char_level")
        xp = r("xp", 2)
        earned = sum(self.thresholds[: lvl - 1]) + xp
        return dict(
            frames=self.f,
            cycles=self.cycles,
            seconds=round(self.cycles / self.hz, 4),
            floor=r("depth"),
            level=lvl,
            xp=xp,
            total_xp=earned,
            gold=r("gold", 3),
            hp=r("health"),
            max_hp=r("max_hp"),
            mp=r("mana"),
            max_mp=r("max_mp"),
            hp_pots=r("potions"),
            mp_pots=self.ram[self.s["potions"] + 1],
            scrolls=r("scrolls"),
            permanent=list(self.plane("permanent", 4)),
            stats=list(self.plane("stats_base", 8)),
            worn=self.plane("pack", 11).hex(),
            levels=list(self.plane("levels", 11)),
            bag_used=sum(bool(v) for v in self.plane("bag", 16)),
            x=r("a_x"),
            y=r("a_y"),
            boss_phase=r("boss_phase"),
            boss_hp=self.plane("enemy_hp", 256)[255],
            misses=r("misses", 2),
            late_splits=r("late_splits", 2),
            peak_cycles=r("max_cycles", 2),
        )

    def log(self, kind, show=False, **extra):
        snap = self.snapshot()
        self.journal.write(json.dumps(dict(event=kind, **snap, **extra)) + "\n")
        self.journal.flush()
        if show:
            real = time.monotonic() - self.start
            print(
                f"{kind:10} f{snap['floor']:02} lv{snap['level']:02} {snap['x']:3},{snap['y']:3} HP {snap['hp']:2}/{snap['max_hp']} MP {snap['mp']:3} pot {snap['hp_pots']}/{snap['mp_pots']} gold {snap['gold']:5} kills {self.count['kills']:3} game {snap['seconds']:.1f}s wall {real:.1f}s {snap['seconds']/real:.1f}x frame {self.f} miss {snap['misses']}/{snap['late_splits']}",
                flush=True,
            )
            self.trace.flush()

    def record(self, status):
        state = self.snapshot()
        dur = time.monotonic() - self.start
        result = dict(
            status=status,
            model=self.args.model,
            clock_hz=self.hz,
            frame_cycles=self.period,
            boot_cycles=self.boot_cycles,
            elapsed_wall=round(dur, 3),
            speed=round(self.cycles / self.hz / dur, 3),
            seed=self.seed,
            final=state,
            floors=self.rows,
            keys=self.keys,
        )
        if self.begin:
            result["current"] = self.row(state)
        (self.out / "result.json").write_text(json.dumps(result, indent=2))

    def row(self, end):
        start = self.begin
        row = dict(
            floor=start["floor"],
            entry_level=start["level"],
            exit_level=end["level"],
            xp=end["total_xp"] - start["total_xp"],
            gold_in=start["gold"],
            gold_out=end["gold"],
            hp=end["hp"],
            mp=end["mp"],
            hp_pots=end["hp_pots"],
            mp_pots=end["mp_pots"],
            cycles=end["cycles"] - start["cycles"],
            frames=end["frames"] - start["frames"],
        )
        row["seconds"] = round(row["cycles"] / self.hz, 4)
        row.update(self.count)
        return row

    def checkpoint(self):
        self.log("progress", True)
        self.record("playing")
        self.nextlog = self.f + 1250

    def gear(self):
        return list(zip(self.plane("pack", 27), self.plane("levels", 27)))

    def slot(self, item):
        g = self.gear()
        typ = item & 15
        return min((j for j, t in enumerate(SLOTS) if t == typ), key=lambda j: quality(*g[j]))

    def upgrade(self):
        g = self.gear()
        for i, (item, level) in enumerate(g[11:]):
            if item:
                target = self.slot(item)
                if quality(item, level) > quality(*g[target]):
                    return i, target
        return None

    def allocate(self):
        r = self.read
        while r("unspent"):
            self.ui(11, 17)
            assert r("panel") == 7, ("level allocation", r("panel"))
            # Ranger, with enough constitution to survive the deeper floors.
            for attr in (2, 3, 1, 2, 3):
                if self.plane("draft", 4)[attr] >= 3 * r("char_level"):
                    attr = 1
                self.ui(21, 4 + 2 * attr)
            if r("draft_left"):
                raise RuntimeError("Level points remaining")
            self.ui(11, 14)
            self.log("allocate")

    def arrange(self):
        if not self.read("unspent") and not self.upgrade():
            return
        town = self.read("panel") == 6
        if self.buttons:
            self.frame()
        self.key("C", 12)
        if self.read("panel") not in (1, 3):
            return
        self.allocate()
        if self.upgrade() and self.read("panel") == 1:
            self.key("I", 12)
        for _ in range(20):
            pair = self.upgrade()
            if pair is None:
                break
            i, j = pair
            item = self.gear()[11 + i]
            self.click(bag(i))
            self.ui(self.plane("outfit_x", 11)[j], self.plane("outfit_y", 11)[j])
            if self.gear()[j] != item:
                raise RuntimeError(f'Could not equip {item} to {j} panel {self.read("panel")}')
            self.count["equips"] += 1
            self.log("equip", slot=j, item=item)
        self.key(" ", 12)
        # The last buffered step can enter an open portal as the sheet
        # opens. In that case Space lands back in town, ready for shop().
        assert self.read("panel") in ((6,) if town else (0, 6))

    def shop(self, initial=False):
        r = self.read
        self.settled()
        self.log("start" if initial else "town", True)
        if initial:
            self.ui(5, 3)  # starter crossbow if affordable
            if not r("bag"):
                self.ui(5, 2)
        self.arrange()
        for i, v in enumerate(self.plane("bag", 16)):
            if v:
                before = r("gold", 3)
                self.click(bag(i), True)
                self.settled()
                self.count["sold"] += 1
                self.count["sales"] += r("gold", 3) - before
        if not initial and r("depth") > 1:
            self.count["shops"] += 1
            # Pay the posted depth-based prices. Never assume a sale went through.
            if self.args.frugal and r("scrolls") < 2 and r("gold", 3) >= 4 * r("depth") - 1:
                before = r("gold", 3)
                self.ui(4, 13)
                self.count["spent"] += before - r("gold", 3)
            for i in (0, 1):
                while self.plane("potions", 2)[i] < 4 and r("gold", 3) >= 2 * r("depth"):
                    before = r("gold", 3)
                    self.ui(4 + 8 * i, 14)
                    if before == r("gold", 3):
                        break
                    self.count["hp_bought" if not i else "mp_bought"] += 1
                    self.count["spent"] += before - r("gold", 3)
            if r("scrolls") < 2 and r("gold", 3) >= 4 * r("depth") - 1:
                before = r("gold", 3)
                self.ui(4, 13)
                self.count["spent"] += before - r("gold", 3)
        self.key("2")
        self.log("descend")
        self.ui(5, 16)

    def visible(self):
        r = self.read
        xx = self.plane("a_x", 256)
        yy = self.plane("a_y", 256)
        sizes = self.plane("a_size", 256)
        hp = self.plane("enemy_hp", 256)
        x, y = xx[0], yy[0]
        cx, cy = r("coarse_x"), r("coarse_y")
        actors = []
        for i in range(1, 256):
            if not hp[i]:
                continue
            u, v, n = xx[i], yy[i], sizes[i]
            if not (cx <= u + n - 1 and u < cx + 32 and cy <= v + n - 1 and v < cy + 18):
                continue
            gap = max(u - x - 1, v - y - 1, x - u - n + 1, y - v - n + 1)
            tx = max(cx, min(u + (n - 1) * 0.5, cx + 31))
            ty = max(cy, min(v + (n - 1) * 0.5, cy + 17))
            actors.append((gap, i, n, u, v, cell(int(tx - cx), int(ty - cy))))
        actors.sort()
        return actors

    def track(self):
        # Net changes between decisions. Never count shop transactions as
        # field pickups or count a newly generated floor as a mass death.
        r = self.read
        now = self.snapshot()
        prev = self.prev
        live = self.plane("enemy_hp", 256)
        if prev and prev["floor"] == now["floor"]:
            if prev["level"] != now["level"]:
                self.log("level", True)
            if now["floor"] == 16 and prev["boss_phase"] != now["boss_phase"]:
                self.log("phase", True)
                self.shot("phase-" + str(now["boss_phase"]))
            if now["hp"] < prev["hp"]:
                self.count["hp_lost"] += prev["hp"] - now["hp"]
            for field, dest in [("hp_pots", "hp_used"), ("mp_pots", "mp_used")]:
                self.count[dest] += max(0, prev[field] - now[field])
                self.count[dest + "_found"] += max(0, now[field] - prev[field])
            self.count["looted_gold"] += max(0, now["gold"] - prev["gold"])
            if prev["x"] != now["x"] or prev["y"] != now["y"]:
                self.count["steps"] += 1
                self.still = 0
            else:
                self.still += self.f - prev["frames"]
            if self.alive != live:
                for i in range(1, 256):
                    if self.alive[i] and not live[i]:
                        self.count["kills"] += 1
                        self.count["size" + str(self.plane("a_size", 256)[i])] += 1
                        if now["floor"] < 16 and i % 32 == r("elite_slot"):
                            self.count["elites"] += 1
        self.prev = now
        self.alive = live

    def arrive(self):
        r = self.read
        self.floor = r("depth")
        self.seed = r("campaign", 2)
        world = self.m.memory(0x8000, 16384, 1)
        if self.floor < 16:
            self.edges, self.dist = route(world)
            if 645 not in self.dist:
                raise RuntimeError("No route to the stairs")
        self.still = 0
        self.visits = Counter()
        self.prev = None
        self.retry = 0
        self.log("entry", True)
        self.shot("floor-%02d" % self.floor)
        self.track()

    def next_step(self):
        # Start with the shortest route to the exit. Consider nearby
        # treasure only if a two-cell knight can actually walk onto it.
        r = self.read
        x, y = r("a_x"), r("a_y")
        k = 128 * y + x
        self.visits[k] += 1
        if r("portal_live"):
            dx, dy = r("portal_col") - x, r("portal_row") - y
            return "D" if dx > 1 else "A" if dx < -1 else "S" if dy > 1 else "W"
        options = self.edges.get(k, ())
        if not options:
            # After death the knight stands directly on the up stair.
            return "D" if x < 4 else "S"
        nextcell = min(options, key=lambda j: (self.dist.get(j, 9999), self.visits[j]))
        if self.dist.get(k, 0) < 4 or self.visits[k] > 5:
            return DIR[nextcell - k]
        lo = max(0, y - 7) * 128
        world = self.m.memory(0x8000 + lo, min(16 * 128, 16384 - lo), 1)
        hp, mp = self.plane("potions", 2)
        g = self.gear()
        space = any(not i for i, l in g[11:])
        # An item hidden in part by a creature can only be collected
        # after it moves. Limit repeat approaches to the same cell.
        q = deque([(k, 0, None)])
        seen = {k}
        best = 0
        while q:
            node, cost, first = q.popleft()
            if cost and self.visits[node] < 3:
                for off in SELF:
                    tile = world[node + off - lo]
                    val = 0
                    if tile == 22 and hp < 4:
                        val = 6 + 2 * (4 - hp)
                    elif tile == 27 and mp < 4:
                        val = 5 + 2 * (4 - mp)
                    elif tile in (17, 41, 42, 43):
                        val = {17: 2, 41: 4, 42: 8, 43: 10}[tile]
                    elif tile >= 128 and space:
                        val = 5
                        if 128 <= tile < 168:
                            typ = (tile - 128) // 4 + 1
                            val = 10 if not g[self.slot(typ)][0] else 6
                        elif 208 <= tile <= 237 and ((tile >> 1) & 7) >= 3:
                            val = 10
                    if not val:
                        continue
                    score = (
                        val
                        - cost
                        - max(0, self.dist.get(node, 9999) - self.dist[k])
                        - 3 * self.visits[node]
                    )
                    if score > best:
                        best = score
                        nextcell = first
            if cost < 5:
                for j in self.edges[node]:
                    if j not in seen:
                        seen.add(j)
                        q.append((j, cost + 1, first or j))
        return DIR[nextcell - k]

    def visit_now(self, packed, need, near, pots):
        money = self.read("gold", 3)
        if not self.args.frugal:
            return self.floor > 1 and (need or packed and not near) and money + 40 >= self.floor * 2
        # Keep one scroll for a later sale, even when nearly broke.
        if self.floor < 2 or near:
            return False
        return (packed or not pots[0] or (need and money > self.floor * 40)) and (
            self.read("scrolls") > 1 or money >= self.floor * 4
        )

    def do_turn(self):
        r = self.read
        # A key tap is buffered until the next legal step. Spend only
        # ordinary gameplay frames moving the pointer and pressing keys.
        actors = self.visible()
        boss = self.floor == 16
        hp, mp = r("health"), r("mana")
        mh, mm = r("max_hp"), r("max_mp")
        pots = self.plane("potions", 2)
        delay = self.plane("skill_delay", 6)
        x, y = r("a_x"), r("a_y")
        near = [a for a in actors if a[0] <= 6]
        target = actors[0] if actors else None
        moving = ""
        urgent = []
        if not r("game_started"):
            moving = "S" if boss else self.next_step()
            self.key(moving, 1)
            return
        if boss:
            guards = [a for a in actors if a[1] != 255]
            seals = [a for a in guards if a[1] in (49, 153)]
            target = next(
                iter([a for a in guards if a[0] <= 6] or seals or [a for a in actors if a[1] == 255]),
                None,
            )
            if r("eruption"):
                moving = "S" if y < 10 else "W"
        else:
            moving = self.next_step()
            # Talk to the merchant when the bag is full or the belt is
            # nearly dry. Enter the actual portal by taking the next step.
            end = self.floor == 15 and self.dist.get(128 * y + x, 1000) < 10 and not self.final_shop
            packed = all(self.plane("bag", 16))
            need = not pots[0] or not pots[1] and mp < 20
            if (
                r("scrolls")
                and not r("portal_live")
                and self.f > self.retry
                and (end or self.visit_now(packed, need, near, pots))
            ):
                self.retry = self.f + 100
                self.key("T")
                if r("portal_live"):
                    self.count["portals"] += 1
                    if end:
                        self.final_shop = True
                return
        if hp * 2 <= mh and pots[0]:
            urgent.append("Q")
        elif hp * 4 <= mh * 3 and not delay[5] and mp >= 24 and not boss:
            urgent.append("R")
        if mp * 2 <= mm and pots[1] and (boss or mp <= 16 or len(near) > 2):
            urgent.append("E")
        if (
            target
            and target[0] <= 2
            and not r("invincible")
            and not delay[3]
            and mp >= 30
            and not boss
            and (hp <= (mh * 2) // 3 or len(near) >= 3)
        ):
            urgent.append("F")
        # Shoot while walking. If a creature blocks the route, keep
        # striking until it moves or dies. Save mana when melee suffices.
        fire = 0
        if target:
            gap, i, n, u, v, xy = target
            if (
                gap <= 1
                and not boss
                and (mp < 24 or self.plane("enemy_hp", 256)[i] <= r("attack_rating"))
            ):
                fire = 1
            elif gap <= (14 if boss else 7) and (boss or mp >= 8 or gap == 1):
                fire = 16
            elif gap == 1:
                fire = 1
            if (
                not boss
                and fire == 16
                and gap <= 4
                and mp >= 10
                and n >= 2
                and not r("portal_live")
                and self.still < 60
            ):
                # Pause to deal with the larger ranged threats.
                moving = ""
        if boss and target and target[1] == 255 and r("phase_rest"):
            fire = 0
        if moving:
            urgent.append(moving)
        if fire:
            mx, my = r("mouse_x", 2), r("mouse_y")
            dx, dy = xy[0] - mx, xy[1] - my
        else:
            dx = dy = 0
        # Aim and send one input per tick until the next decision, 4 to 8
        # ticks from now. Drinking can coexist with movement.
        ticks = 8 - (r("a_play", 2) % 8)
        if ticks < 4:
            ticks += 4
        for _ in range(ticks):
            sx, sy = max(-30, min(30, dx)), max(-30, min(30, dy))
            dx -= sx
            dy -= sy
            now = fire if not (dx or dy) else 0
            if now == 16 and self.buttons != 16:
                key = "!"
            elif now == 16 and not r("mouse_fire") and self.buttons == 16 and _ == 0:
                now = 0
                key = urgent.pop(0) if urgent else ""
            else:
                key = urgent.pop(0) if urgent else ""
            self.frame(now, key, sx, sy)
        self.sync()

    def play(self):
        # Generation and camera motion consume time but need no new input.
        # Group each transition with the floor the player is leaving.
        self.journal = (self.out / "events.jsonl").open("w")
        self.seed = self.floor = self.nextlog = 0
        self.rows = []
        self.count = Counter()
        self.final_shop = False
        self.begin = None
        self.boot()
        self.thresholds = struct.unpack("<32H", self.plane("xp_targets", 64))
        self.begin = self.snapshot()
        self.begin.update(frames=0, cycles=0)
        self.prev = None
        r = self.read
        try:
            self.shop(True)
            while self.f < self.args.limit:
                if r("victory"):
                    self.track()
                    self.log("victory", True)
                    self.rows.append(self.row(self.snapshot()))
                    self.begin = None
                    self.record("victory")
                    self.advance(18)
                    self.shot("victory")
                    return
                if self.f >= self.nextlog:
                    self.checkpoint()
                if r("stair_cmd") or r("repaint") or r("generating") or r("a_mode"):
                    self.advance(12 if r("generating") else 3)
                    self.sync()
                    continue
                if r("panel") == 6:
                    self.shop()
                    self.prev = None
                    continue
                if r("panel"):
                    raise RuntimeError("unexpected panel " + str(r("panel")))
                if r("depth") != self.floor:
                    if self.floor:
                        snap = self.snapshot()
                        self.rows.append(self.row(snap))
                        self.begin = snap
                        self.count.clear()
                    self.arrive()
                    self.final_shop = False
                self.track()
                if not r("health"):
                    self.count["deaths"] += 1
                    self.log("death", True)
                    self.shot(f"death-{self.f}")
                    self.key("enter", 14)
                    self.prev = None
                    continue
                if r("unspent") or self.upgrade():
                    self.arrange()
                    continue
                self.do_turn()
            raise TimeoutError("Frame limit")
        except BaseException:
            self.sync()
            self.log("stop", True)
            self.shot("stop")
            self.record("incomplete")
            raise
        finally:
            self.journal.close()


if __name__ == "__main__":
    args = arguments()
    with emulator(args, args.out) as (m, s):
        bot = Player(m, s, args)
        try:
            bot.play()
        finally:
            bot.trace.close()
