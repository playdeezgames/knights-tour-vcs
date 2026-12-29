# Knight's Tour for the VCS

[Knight's Tour of SPLORR!!](https://github.com/playdeezgames/knights-tour-of-splorr) on an Atari 2600: take the knight to every square of a chessboard, once each. Made to run in the [VCS Emulator](https://github.com/playdeezgames/vcs-emulator). Also played on an Atari Flashback AR3080 (December 28, 2026); not tried on an original 2600.

- **Joystick:** left and right go round the squares the knight can reach, and the button jumps. Down takes a move back and up puts it back; both repeat when held.
- **Select** picks another square to start from, before the first move. **Reset** takes the knight back to the start.
- **On screen:** the squares visited and the tours done, both of 64. The first turns red when the knight is stuck and green when the tour is finished.
- **Rules:** those of the original: 64 tours, one for each square to start from, in a random order, with an ending when all are done.

## Build

Needs the `vcs-emulator` and `knights-tour-of-splorr` repos next to this one.

- `tools/build.py` makes `build/knights-tour.a26`: a plain 4K cartridge, just over half full, with no extra RAM.
- `tools/test.sh [picture folder]` plays it in the emulator beside the real game's rules, four games side by side. After every push of the stick it compares the path, the squares, the ways to go and the tours done; it checks the board's pixels as it goes, and that every frame is 262 lines. `TOURS=n` sets the tours each one finishes.
- `tools/pages.sh` builds `docs/`, a page with the emulator and the cartridge already in it.

## How it works

- The board is playfield, four blocks to a square. A visited square has its middle turned inside out, so one colour does for the checks and the marks and nothing flickers.
- The knight and the marker are the two players, and the rails at the sides are the missiles.
- The path is kept as directions, two to a byte: 32 bytes for a whole tour.
- `tools/fills.txt` holds the blank lines at the bottom of each screen. If one changes height, adjust it until the test finds no frame that is not 262 lines.

## Different from the original

- Tours done are forgotten when the power goes off (the web page saves the whole machine, so there they last).
- Visited squares are marked, not numbered, and moves are taken back one at a time.
- It has sounds. The original is silent.
