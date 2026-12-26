// Plays the cartridge in the VCS Emulator beside the real game's rules (../knights-tour-of-splorr/odin) and compares the
// two after every push of the stick: the path, the squares, the ways to go and the tours done, and the board's pixels.
// play TOURS SEED [folder for pictures]
package main

import "core:fmt"
import "core:math/rand"
import "core:os"
import "core:strconv"
import "core:strings"
import kt "kt:odin"
import "vcs:vcs"

c: vcs.Console
g: kt.Game
names: map[string]int
folder: string
frames_bad, moves, screens, backs, puts, finished, stucks, marked: int
low_sp: u8 = 255
WAY := [8][2]int{{1, -2}, {2, -1}, {2, 1}, {1, 2}, {-1, 2}, {-2, 1}, {-2, -1}, {-1, -2}}

at :: proc(name: string, i := 0) -> int {return int(c.riot.ram[names[name] - 0x80 + i])}

frame :: proc(stick: vcs.Joystick = {}) {
	c.input.joy[0] = stick
	// Stops near the end of overscan: the stick has been read, and c.picture shows the board as it was before that.
	start := c.frames
	for c.frames == start || c.tia.since_frame < 257 {
		vcs.run_lines(&c, 1)
		if c.frames > 2 {low_sp = min(low_sp, c.cpu.sp)}
		if c.cpu.jammed {fail("the processor stopped")}
	}
	c.audio_count = 0
	if c.frames > 3 && c.frame_lines != 262 {
		frames_bad += 1
		if frames_bad < 6 {fmt.println("frame", c.frames, "has", c.frame_lines, "lines, mode", at("mode"))}
	}
}

// Pushes and lets go.
tap :: proc(stick: vcs.Joystick) {
	frame(stick)
	frame()
}

flick :: proc(s: vcs.Switch) {
	c.input.switches = {s}
	frame()
	c.input.switches = {}
	frame()
}

fail :: proc(what: ..any) {
	fmt.println(..what)
	picture("wrong")
	os.exit(1)
}

picture :: proc(name: string) {
	if folder == "" {return}
	c.frame = c.picture
	pixels: [vcs.VIEW_MAX * vcs.WIDTH]u32
	h := vcs.render(&c, pixels[:], .NTSC)
	file: [dynamic]u8
	append(&file, fmt.tprintf("P6 %d %d 255\n", vcs.WIDTH, h))
	for p in pixels[:h * vcs.WIDTH] {append(&file, u8(p), u8(p >> 8), u8(p >> 16))}
	_ = os.write_entire_file(fmt.tprintf("%s/%s.ppm", folder, name), file[:])
}

legal :: proc() -> (mask: int) {
	h := kt.here(&g)
	for w, i in WAY {
		x, y := h % 8 + w.x, h / 8 + w.y
		if x >= 0 && x < 8 && y >= 0 && y < 8 && kt.can_move(&g, y * 8 + x) {mask |= 1 << uint(i)}
	}
	return
}

check :: proc(what: string) {
	h := kt.here(&g)
	ok := at("mode") == 1 && at("count") == int(g.count) && at("made") == int(g.made) && at("kx") == h % 8 && at("ky") == h / 8
	ok &&= at("start") == int(g.path[0]) && at("tours") == kt.tours_done(&g) && at("legal") == legal()
	ok &&= legal() == 0 || legal() >> uint(at("aim")) & 1 == 1
	for s in 0 ..< 64 {
		ok &&= (at("visited", s / 8) >> uint(s % 8) & 1 == 1) == (kt.visit(&g, s) > 0)
		ok &&= (at("done", s / 8) >> uint(s % 8) & 1 == 1) == bool(g.done[s])
	}
	s := int(g.path[0])
	for i in 0 ..< int(g.made) - 1 {
		w := WAY[at("path", i / 2) >> uint(i % 2 * 4) & 15]
		s += w.y * 8 + w.x
		ok &&= s == int(g.path[i + 1])
	}
	if !ok {fail("DIFFERENT after", what, "move", moves, "count", at("count"), g.count, "made", at("made"), g.made, "at", at("kx"), at("ky"), h, "legal", at("legal"), legal(), "aim", at("aim"), "tours", at("tours"), kt.tours_done(&g))}
}

first_line: int

// Call after a frame in which nothing changed.
check_screen :: proc() {
	light, dark, knight, mark := names["LIGHT"], names["DARK"], names["KNIGHT_COLOR"], names["MARK_COLOR"]
	if first_line == 0 {
		for l in 40 ..< 110 {if int(c.picture[l][0]) == dark && int(c.picture[l + 3][16]) == light {first_line = l + 3; break}}
		fmt.println("the board starts on line", first_line)
	}
	h, a := kt.here(&g), WAY[at("aim")]
	there := h + a.y * 8 + a.x if legal() != 0 else -1
	knights, marks := 0, 0
	for y in -3 ..< 160 {
		r, l := y / 20, y %% 20
		for x in 0 ..< 160 {
			got := int(c.picture[first_line + y][x])
			want := dark
			if x >= 12 && x < 16 || x >= 144 && x < 148 {want = knight} else if x >= 16 && x < 144 && y >= 0 && l < 17 {
				col := (x - 16) / 16
				sq := r * 8 + col
				lit := (r + col) % 2 == 0
				in_mark := l >= 3 && l < 14 && (x - 16) % 16 / 4 % 3 != 0
				if kt.visit(&g, sq) > 0 && in_mark && !(sq == h && !lit) {lit = !lit}
				want = light if lit else dark
				if sq == h && got == knight && in_mark {knights += 1; continue}
				if sq == there && got == mark {marks += 1; continue}
			}
			if got != want {fail("SCREEN WRONG at move", moves, "line", y, "clock", x, "is", got, "not", want, "knight", h, "marker", there)}
		}
	}
	bits := 0
	for i in 0 ..< 17 {for b in 0 ..< 8 {bits += int(c.cart.rom[names["KNIGHT"] - 0xF000 + i] >> uint(b) & 1)}}
	if knights != bits {fail("the knight has", knights, "pixels, not", bits)}
	if marks != 0 && marks != marker_pixels() {fail("the marker has", marks, "pixels, not", marker_pixels())}
	if marks > 0 {
		if marked == 0 {picture("marker")}
		marked += 1
	}
	screens += 1
}

marker_pixels :: proc() -> (n: int) {
	for i in 0 ..< 17 {for b in 0 ..< 8 {n += 2 * int(c.cart.rom[names["MARKER"] - 0xF000 + i] >> uint(b) & 1)}}
	return
}

// Points the marker the shorter way round and jumps.
go :: proc(to: int) {
	h := kt.here(&g)
	want := -1
	for w, i in WAY {if to % 8 - h % 8 == w.x && to / 8 - h / 8 == w.y {want = i}}
	for n := 0; at("aim") != want; n += 1 {
		if n > 8 {fail("the marker does not come round to", want)}
		before := at("aim")
		tap({.Right} if (want - before) %% 8 <= 4 else {.Left})
	}
	tap({.Fire})
	kt.move(&g, to)
	moves += 1
	if kt.finished(&g) {finished += 1} else if legal() == 0 {stucks += 1}
	check("a jump")
}

exits :: proc(s: int, seen: ^[64]bool) -> (n: int) {
	for t in 0 ..< 64 {n += int(!seen[t] && kt.knights_move(s, t))}
	return
}

// The rest of a tour from here: fewest exits first, trying again with other choices when it gets stuck.
solve :: proc() -> [64]u8 {
	for {
		path := g.path
		seen: [64]bool
		n := int(g.count)
		for s in path[:n] {seen[s] = true}
		for n < 64 {
			best, pick := 99, -1
			for t in 0 ..< 64 {
				if seen[t] || !kt.knights_move(int(path[n - 1]), t) {continue}
				if e := exits(t, &seen) * 8 + rand.int_max(8); e < best {best, pick = e, t}
			}
			if pick < 0 {break}
			path[n] = u8(pick)
			seen[pick] = true
			n += 1
		}
		if n == 64 {return path}
	}
}

// The cartridge picks the start; it must be one nobody has finished and not the last one, unless there is no other.
dealt :: proc(was: int) {
	s := at("start")
	if g.done[s] || (s == was && kt.tours_done(&g) < 63) {fail("dealt", s, "after", was, "done", g.done[s])}
	g.path[0], g.count, g.made = u8(s), 1, 1
	check("a new tour")
}

// Reset takes the moves back one a frame.
go_home :: proc() {
	flick(.Reset)
	for n := 0; at("home") != 0; n += 1 {
		if n > 64 {fail("Reset does not get home")}
		frame()
	}
}

wander :: proc(n: int) {
	for _ in 0 ..< n {
		switch rand.int_max(8) {
		case 0, 1:
			if g.count > 1 {
				kt.take_back_to(&g, int(g.path[g.count - 2]))
				backs += 1
			}
			tap({.Down})
			check("a move back")
		case 2:
			if g.count < g.made {
				kt.move(&g, int(g.path[g.count]))
				puts += 1
			}
			tap({.Up})
			check("a move put back")
		case 3:
			tap({.Left} if rand.int_max(2) == 0 else {.Right})
			check("a look round")
		case:
			if legal() == 0 {
				tap({.Fire})
				check("the button when stuck")
				continue
			}
			for {
				w := WAY[rand.int_max(8)]
				h := kt.here(&g)
				x, y := h % 8 + w.x, h / 8 + w.y
				if x >= 0 && x < 8 && y >= 0 && y < 8 && kt.can_move(&g, y * 8 + x) {
					go(y * 8 + x)
					break
				}
			}
		}
		if rand.int_max(6) == 0 {
			frame()
			check_screen()
		}
	}
}

main :: proc() {
	tours := strconv.parse_int(os.args[1]) or_else 1
	rand.reset(u64(strconv.parse_int(os.args[2]) or_else 1))
	if len(os.args) > 3 {folder = os.args[3]}
	text, _ := os.read_entire_file("build/names.txt", context.allocator)
	for line in strings.split_lines(string(text)) {
		if parts := strings.fields(line); len(parts) == 2 {names[parts[0]] = strconv.parse_int(parts[1]) or_else 0}
	}
	rom, err := os.read_entire_file("build/knights-tour.a26", context.allocator)
	if err != nil || !vcs.cart_load(&c.cart, rom) {fail("no cartridge")}
	vcs.palette_init()
	vcs.power_on(&c)
	for _ in 0 ..< 10 + rand.int_max(60) {frame()}
	picture("title")
	tap({.Fire})
	frame()
	dealt(-1)
	check_screen()
	picture("start")
	// Select passes a start over, but only before the first move
	for _ in 0 ..< 5 {
		was := at("start")
		flick(.Select)
		frame()
		dealt(was)
	}
	wander(60)
	picture("wander")
	go_home()
	kt.take_back_to(&g, int(g.path[0]))
	check("Reset")
	if g.made > 1 { // held, the stick repeats
		n := 0
		for g.count < g.made && n < 60 {
			frame({.Up})
			n += 1
			if at("count") > int(g.count) {kt.move(&g, int(g.path[g.count]))}
		}
		frame()
		check("a held stick")
		if g.count < min(g.made, 5) {fail("a held stick put back only", g.count)}
	}
	for t in 0 ..< tours {
		go_home()
		kt.take_back_to(&g, int(g.path[0]))
		path := solve()
		for s, i in path[1:] {
			go(int(s))
			if i % 9 == 0 {
				frame()
				check_screen()
			}
			if t == 0 && i == 30 {picture("middle")}
		}
		frame()
		check_screen()
		if t == 0 {picture("finished")}
		if t == tours - 1 { // as if the other 63 were done too
			for i in 0 ..< 8 {c.riot.ram[names["done"] - 0x80 + i] = 0xFF}
			c.riot.ram[names["tours"] - 0x80] = 64
			frame()
			picture("last")
			tap({.Fire})
			if at("mode") != 2 {fail("no ending after the last tour")}
			for _ in 0 ..< 10 {frame()}
			picture("ending")
			tap({.Fire})
			if at("mode") != 0 || at("tours") != 0 || at("done", 3) != 0 {fail("the ending did not start over")}
			// and with one left, that is the one
			for i in 0 ..< 8 {c.riot.ram[names["done"] - 0x80 + i] = 0xFF if i != 5 else 0xF7}
			c.riot.ram[names["tours"] - 0x80] = 63
			tap({.Fire})
			frame()
			if at("start") != 43 || at("mode") != 1 {fail("not the last tour left:", at("start"))}
			flick(.Select)
			frame()
			if at("start") != 43 {fail("Select left the last tour")}
		} else {
			was := at("start")
			tap({.Fire})
			frame()
			dealt(was)
		}
	}
	fmt.println(moves, "jumps,", backs, "back,", puts, "put back,", stucks, "stuck,", finished, "tours finished,", screens, "screens,", marked, "with the marker; all agree")
	if marked == 0 {fail("the marker was never seen")}
	fmt.printfln("  frames not 262 lines: %d of %d; the stack went down to $%02X ($F7 is as low as it may go)", frames_bad, c.frames, int(low_sp) + 1)
	os.exit(1 if frames_bad > 0 || low_sp < 0xF6 else 0)
}
