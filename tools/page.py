"""Turns the VCS Emulator's page into this game's: page.py EMULATOR_PAGE DOCS. Stops if the emulator's page has changed shape."""
import hashlib, pathlib, re, sys

page, docs = pathlib.Path(sys.argv[1]).read_text(), pathlib.Path(sys.argv[2])


def swap(old, new, count=1):
    global page
    assert page.count(old) == count, f"the emulator's page has changed: {old[:60]!r}"
    page = page.replace(old, new)


def between(start, end, new):
    global page
    assert page.count(start) == 1 and end in page.split(start)[1], f"the emulator's page has changed: {start!r}"
    head, tail = page.split(start)
    page = head + new + tail.split(end, 1)[1]


swap("<title>VCS Emulator</title>", "<title>Knight's Tour for the VCS</title>")
swap("<h1>VCS Emulator</h1>", "<h1>Knight's Tour for the VCS</h1>")
# Only the controls the game uses. The rest stay in the page, hidden, because its script looks for them.
between('<div class="row">\n  <label class="file">', '<details>', '''<div class="row">
  <button id="select">Select</button>
  <button id="reset">Reset</button>
  <button id="mute" aria-pressed="false">Mute</button>
  <button id="pause" aria-pressed="false">Pause</button>
  <button id="full">Full screen</button>
  <button id="power">Start over</button>
  <a href="knights-tour.a26" download>Download the cartridge</a>
</div>
<div hidden>
  <input type="file" id="file"><button id="bw"></button><button id="left"></button><button id="right"></button>
  <select id="controller"><option value="0"></option></select><select id="region"><option value="-1"></option></select>
  <select id="mapper"></select><button id="blend" aria-pressed="false"></button>
</div>
<details open>''')
between("<summary>Keys and files</summary>", "</details>", '''<summary>How to play</summary>
  <p>Take the knight to every square on the board, and never the same one twice. There are 64 tours, one for each square to start from, and every one of them can be finished.</p>
  <table>
    <tr><th>Choose a square</th><td>Left and Right go round the squares the knight can reach. The white corners show which. A gamepad or a touch screen works too; the red button is Space.</td></tr>
    <tr><th>Jump</th><td>Space. Been somewhere stupid? Down takes a move back, and Up puts it back.</td></tr>
    <tr><th>Along the top</th><td>Squares visited, then tours done. The first turns red when the knight is stuck.</td></tr>
    <tr><th>Select</th><td>1. Another square to start from, before the first move.</td></tr>
    <tr><th>Reset</th><td>2. Back to the start.</td></tr>
    <tr><th>Saving</th><td>This browser keeps your place when the page closes. Start over wipes it, tours done too.</td></tr>
    <tr><th>Other keys</th><td>P pause, M mute, F full screen</td></tr>
  </table>
</details>''')
between("<footer>", "</footer>", '''<footer>
  A game by TheGrumpyGameDev for the Atari 2600 Video Computer System; not made or endorsed by Atari.
  The game and the emulator it runs in were built by Claude, an AI agent (Claude Code), at the author's direction.<br>
  <a href="https://playdeezgames.github.io/knights-tour-of-splorr/">the original game</a> &middot;
  <a href="https://playdeezgames.github.io/vcs-emulator/">the emulator</a> &middot;
  <a href="https://github.com/playdeezgames/knights-tour-vcs">source</a> &middot;
  <a href="https://thegrumpygamedev.itch.io/">itch.io</a> &middot;
  <a href="https://playdeezgames.github.io/oeuvre-of-splorr/">more games</a>
</footer>''')
between("function describe() {", "\n}\n", 'function describe() { say("Tap Space to start. On a touch screen, tap the red button."); }\n')

rom = docs / "knights-tour.a26"
build = hashlib.sha1(b"".join((docs / f).read_bytes() for f in ("vcs.wasm", "odin.js", "knights-tour.a26"))).hexdigest()[:10]
page, n = re.subn(r'(odin\.js|vcs\.wasm)\?v=\w+', rf"\1?v={build}", page)
assert n == 2, "the emulator's page has changed: its file links"
swap("const SAVE = null;", f'const SAVE = {{ key: "vcs:knights-tour", rom: "{hashlib.sha1(rom.read_bytes()).hexdigest()[:10]}" }};')
between("  vcs = mem.exports;\n", "\n  requestAnimationFrame", f'''  vcs = mem.exports;
  return fetch("knights-tour.a26?v={build}");
}}).then((r) => {{
  if (!r.ok) throw new Error("cartridge: " + r.status);
  return r.arrayBuffer();
}}).then((b) => {{
  insert(new Uint8Array(b), "Knight's Tour");
  restore();
  requestAnimationFrame''')
swap('say("The emulator could not load.", true)', 'say("The game could not load. Try reloading the page.", true)')
(docs / "index.html").write_text(page)
