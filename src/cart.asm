; Knight's Tour for the VCS: visit every square of a chessboard once, 4K and no extra RAM.
;
; The board is 32 playfield blocks wide, four to a square, and 8 rows of 20 lines. A visited square has the middle of
; its check turned inside out, so checks and marks share one colour. The knight is player 0 and the square it would
; jump to is player 1; the missiles are the rails at the sides. Three dark lines between rows give time to work out
; the next one.
; tools/build.py adds the tables and the colours.

VSYNC = $00
VBLANK = $01
WSYNC = $02
NUSIZ0 = $04
NUSIZ1 = $05
COLUP0 = $06
COLUP1 = $07
COLUPF = $08
COLUBK = $09
PF0 = $0D
PF1 = $0E
PF2 = $0F
RESP0 = $10
AUDC0 = $15
AUDF0 = $17
AUDV0 = $19
GRP0 = $1B
GRP1 = $1C
ENAM0 = $1D
ENAM1 = $1E
HMP0 = $20
HMOVE = $2A
HMCLR = $2B
INPT4 = $3C
SWCHA = $280
SWCHB = $282
INTIM = $284
TIM64T = $296

; zero page
path = $80              ; 32 bytes: the ways gone, two to a byte, low half first
visited = $A0           ; 8 rows, bit 0 on the left
done = $A8              ; 8 rows: tours finished, by the square they started on
start = $B0             ; row * 8 + column
kx = $B1                ; the knight
ky = $B2
count = $B3             ; squares visited; 0 before the first tour
made = $B4              ; how many there were before moves were taken back
aim = $B5               ; the way it would go, 0 to 7 clockwise
legal = $B6             ; the ways it can go, a bit each
tours = $B7             ; how many are done
mode = $B8              ; 0 title, 1 a tour, 2 all 64 done
deal = $B9              ; not 0: start a new tour in the next frame
clock = $BA
stick = $BB             ; $80 right, $40 left, $20 down, $10 up, 4 Select, 2 Reset, 1 button
press = $BC             ; what has just been pushed, or is held long enough to repeat
again = $BD             ; frames until it repeats
rng = $BE               ; 4 bytes
sfx = $C2               ; 2 voices: place in SFX, 0 silent
sfxt = $C4              ; 2 voices: frames left
tall = $C6              ; lines to a row of text
fade = $C7              ; added to the colours after each row of text
card = $C8              ; place in CARDS
home = $C9              ; not 0: Reset is taking the knight back to the start
ch = $CA                ; 10 characters of text
c1 = $D4                ; text colours: cells 0-4, 5-8, 9
c2 = $D5
c3 = $D6
lc = $D7
fn = $D4                ; (while building text) font pointers
fr = $D6
tmp = $D8
tb = $D9                ; text as playfield bits: 6 columns of 5 rows, bottom row first
row = $D9               ; from here to $E5: the board's kernel, once the text has been shown
kp = $DA                ; the knight's shape in this row
tp = $DC                ; the marker's
b1 = $DE                ; this row's middle: PF1, PF2, PF0, PF1, PF2
b2 = $DF
b3 = $E0
b4 = $E1
b5 = $E2
hide = $E3              ; the knight's bit, on a dark square: no mark behind it
ty = $E4                ; the marker's row
bits = $E5
nx = $D9                ; (between pictures) a square to look at
ny = $DA
way = $DB
; the stack has $F7 to $FF

.org $F000
boot:
	sei
	cld
	ldx #0
	txa
clear:
	dex
	txs
	pha
	bne clear           ; leaves the stack at $FF
	lda #$A5
	sta rng
	lda #$20            ; the rails are four wide
	sta NUSIZ0
	lda #$25            ; and the marker is double width
	sta NUSIZ1
	lda #KNIGHT_COLOR
	sta COLUP0
	lda #13             ; missiles start one clock before players
	ldx #2
	jsr place
	lda #145
	ldx #3
	jsr place

; ------------------------------------------------------------------------------------------------ the frame
main:
	lda #2
	sta WSYNC
	sta VBLANK
	sta VSYNC
	sta WSYNC
	sta WSYNC
	sta WSYNC
	lda #0
	sta VSYNC
	lda #43
	sta TIM64T
	inc clock
	jsr random8         ; so that no two games start alike
	lda mode
	cmp #1
	bne vb_wait
	jsr hud
	lda kx              ; the knight and the marker, across
	jsr square_left
	adc #4
	ldx #0
	jsr place
	ldx aim
	lda kx
	clc
	adc WAY_X,x
	and #7
	jsr square_left
	sbc #0              ; one less: double width players start a clock late
	ldx #1
	jsr place
vb_wait:
	lda INTIM
	bne vb_wait
	sta WSYNC
	ldx deal
	bne dealing
	sta VBLANK
	lda mode
	beq cards_title
	cmp #2
	beq cards_over
	jmp screen
dealing:                ; a dark frame, to find a start for the next tour
	lda #228
	sta TIM64T
	jsr start_tour
	lda #0
	sta deal
deal_wait:
	lda INTIM
	bne deal_wait
	sta WSYNC
	sta WSYNC
	jmp after
cards_title:
	lda #TITLE_CARD
	bne cards           ; always
cards_over:
	lda #OVER_CARD
cards:
	jmp show_cards

after:                  ; the picture is done
	lda #2
	sta WSYNC
	sta VBLANK
	lda #35
	sta TIM64T
	jsr sounds
	jsr controls
os_wait:
	lda INTIM
	bne os_wait
	jmp main

square_left:            ; A: column in, first clock out, carry clear
	asl
	asl
	asl
	asl
	adc #16
	rts

; X: 0 and 1 players, 2 and 3 missiles. A: 0 to 159. Two lines.
place:
	sta HMCLR
	clc
	adc #33
	sta WSYNC
	sec
	nop
place15:
	sbc #15
	bcs place15
	sta RESP0,x
	eor #7
	asl
	asl
	asl
	asl
	sta HMP0,x
	sta WSYNC
	sta HMOVE
	ldx #6
settle:
	dex
	bne settle
	sta HMCLR
	rts

; ------------------------------------------------------------------------------------------------ the rules
controls:
	lda SWCHB           ; bit 0 Reset, bit 1 Select, low when pushed
	eor #3
	and #3
	asl
	tay
	lda SWCHA
	eor #$FF
	and #$F0
	sta tmp
	tya
	ora tmp
	bit INPT4
	bmi no_button
	ora #1
no_button:
	tax
	eor stick
	stx stick
	and stick           ; only what was not down before
	sta press
	bne fresh
	txa
	and #$F0
	beq fresh
	dec again
	bne held
	sta press
	lda #7
	sta again
	bne held            ; always
fresh:
	lda #22
	sta again
held:
	lda mode
	cmp #1
	beq touring
	lda press           ; a card is up: the button goes on
	lsr
	bcc rest
	lda mode
	beq next_tour
	ldx #7              ; all 64 are done: forget them
	lda #0
forget:
	sta done,x
	dex
	bpl forget
	sta tours
	sta mode
	sta count
rest:
	rts

next_tour:
	inc deal
	rts

touring:
	lda count
	cmp #64
	bne not_finished
	lda press
	and #5              ; the button or Select
	beq rest
	lda tours
	cmp #64
	bne next_tour
	lda #2
	sta mode
	rts
not_finished:
	ldx home
	bne going_home
	lda press
	lsr
	bcs jump
	lsr
	bcs to_start
	lsr
	bcs another
	asl press
	bcs aim_right
	asl press
	bcs aim_left
	asl press
	bcs take_back
	asl press
	bcs put_back
	rts
another:                ; another start, before the first move only
	lda count
	cmp #1
	beq next_tour
	rts
aim_right:
	lda #1
	bne look            ; always
aim_left:
	lda #7
look:                   ; to the next way that can be gone, A steps round at a time
	sta tmp
	lda legal
	beq rest
	jsr turn
	lda #SFX_LOOK
say:
	ldx #0
	stx clock           ; the marker's blink starts over, so it shows at once
	jmp play

to_start:               ; back to the start, a move a frame, keeping the moves
	inc home
going_home:
	lda count
	cmp #2
	bcs back_one
	lda #0
	sta home
	rts
take_back:
	lda count
	cmp #2
	bcc rest
back_one:
	jsr back
	jsr look_round
	lda #SFX_BACK
	jmp say

back:                   ; one move, and aim the way it had gone
	jsr flip            ; off this square
	dec count
	ldx count
	dex
	jsr get_way
	sta aim
	eor #4              ; the other way about
	jmp shift_knight

put_back:
	ldx count
	cpx made
	bcs stay
	dex
	jsr get_way
	sta aim
	; on into jump: going the same way again keeps the moves after it
jump:
	ldx aim
	lda legal
	and BIT,x
	beq stay
	ldx count
	cpx made
	bcs new_way
	dex
	jsr get_way
	cmp aim
	beq known_way
	ldx count
new_way:
	dex
	jsr set_way
	ldx count
	inx
	stx made
known_way:
	inc count
	lda aim
	jsr shift_knight
	jsr flip
	jsr look_round
	lda count
	cmp #64
	beq finished
	lda legal
	beq stuck
	jsr aim_somewhere
	lda #SFX_HOP
	jmp say
stuck:
	lda #SFX_STUCK
	jmp say
finished:
	lda start
	lsr
	lsr
	lsr
	tay
	lda start
	and #7
	tax
	lda BIT,x
	ora done,y
	sta done,y
	inc tours
	lda #SFX_FINISHED
	jmp say
stay:
	rts

aim_somewhere:          ; stay with this way if it can be gone, or take the next one round
	lda #1
	sta tmp
	ldx aim
	lda legal
	and BIT,x
	bne stay
turn:                   ; from aim, tmp steps at a time, to a way that can be gone. There must be one
	clc
	lda aim
	adc tmp
	and #7
	sta aim
	tax
	lda legal
	and BIT,x
	beq turn
	rts

shift_knight:           ; way A
	tax
	clc
	lda kx
	adc WAY_X,x
	sta kx
	clc
	lda ky
	adc WAY_Y,x
	sta ky
	rts

flip:                   ; the visit to the knight's square
	ldx kx
	lda BIT,x
	ldx ky
	eor visited,x
	sta visited,x
	rts

get_way:                ; move X, from 0, to A
	txa
	lsr
	tax
	lda path,x
	bcc low_half
	lsr
	lsr
	lsr
	lsr
low_half:
	and #15
	rts

set_way:                ; move X is aim
	txa
	lsr
	tax
	bcc set_low
	lda aim
	asl
	asl
	asl
	asl
	sta tmp
	lda path,x
	and #$0F
	bcc set_both        ; always
set_low:
	lda aim
	sta tmp
	lda path,x
	and #$F0
set_both:
	ora tmp
	sta path,x
	rts

look_round:             ; which ways can be gone from here
	lda #0
	sta legal
	ldx #7
round:
	clc
	lda kx
	adc WAY_X,x
	cmp #8
	bcs no_way
	tay
	lda ky
	adc WAY_Y,x         ; the carry is clear
	cmp #8
	bcs no_way
	sta ny
	lda BIT,y
	ldy ny
	and visited,y
	bne no_way
	lda legal
	ora BIT,x
	sta legal
no_way:
	dex
	bpl round
	rts

start_tour:             ; from a square no tour is finished from, and not this one unless it is the last
	lda #64
	sec
	sbc tours
	sta nx              ; how many there are
	lda #255
	sta way             ; the one to pass over
	lda count
	beq any
	cmp #64
	beq any
	lda nx
	cmp #2
	bcc any
	lda start
	sta way
	dec nx
any:
	jsr random8
	and #63
less:
	cmp nx
	bcc enough
	sbc nx
	bcs less            ; always
enough:
	sta ny              ; how many to skip
	ldx #0
try_square:
	cpx way
	beq next_square
	txa
	and #7
	tay
	lda BIT,y
	sta tmp
	txa
	lsr
	lsr
	lsr
	tay
	lda done,y
	and tmp
	bne next_square
	dec ny
	bmi found
next_square:
	inx
	bne try_square      ; always: there is one
found:
	stx start
	txa
	and #7
	sta kx
	txa
	lsr
	lsr
	lsr
	sta ky
	ldx #7
	lda #0
unvisit:
	sta visited,x
	dex
	bpl unvisit
	sta aim
	lda #1
	sta count
	sta made
	sta mode
	jsr flip
	jsr look_round
	jsr aim_somewhere
	lda #SFX_HOP
	ldx #0
	; on into play

play:                   ; sound A on voice X
	sta sfx,x
	lda #1
	sta sfxt,x
	rts

random8:                ; a 32 bit shift register, 8 steps
	ldx #8
shift:
	lsr rng+3
	ror rng+2
	ror rng+1
	ror rng
	bcc no_tap
	lda rng+3
	eor #$A3
	sta rng+3
no_tap:
	dex
	bne shift
	lda rng
	rts

sounds:
	ldx #1
voice:
	ldy sfx,x
	beq hush
	dec sfxt,x
	bne next_voice
	lda SFX,y           ; frames, 0 to end
	beq ended
	sta sfxt,x
	lda SFX+1,y
	sta AUDV0,x
	lsr
	lsr
	lsr
	lsr
	sta AUDC0,x
	lda SFX+2,y
	sta AUDF0,x
	iny
	iny
	iny
	sty sfx,x
	bne next_voice      ; always
ended:
	sta sfx,x
hush:
	lda #0
	sta AUDV0,x
next_voice:
	dex
	bpl voice
	rts

; ------------------------------------------------------------------------------------------------ text
hud:                    ; squares visited and tours done, both of 64
	lda count
	ldy #0
	jsr number
	lda tours
	ldy #5
	jsr number
	ldy #5
of_64:
	lda #SLASH
	sta ch+2,y
	lda #6
	sta ch+3,y
	lda #4
	sta ch+4,y
	cpy #0
	beq hud_text
	ldy #0
	beq of_64           ; always
hud_text:
	jsr build
	lda #COUNT_COLOR
	ldx count
	cpx #64
	beq all_visited
	ldx legal
	bne can_go
	lda #STUCK_COLOR
	bne can_go          ; always
all_visited:
	lda #GOOD_COLOR
can_go:
	sta c1
	lda #TOURS_COLOR
	sta c2
	sta c3
	lda #2
	sta tall
	lda #0
	sta fade
	rts

number:                 ; A, under 100, to ch + Y in two characters
	ldx #SPACE
	stx ch,y            ; SPACE is glyph 10, and also the tens' first count
	ldx #0
	sec
ten:
	sbc #10
	bcc units
	inx
	bne ten             ; always
units:
	adc #10
	sta ch+1,y
	txa
	beq one_digit
	sta ch,y
one_digit:
	rts

build:                  ; ch to tb, about 1000 cycles
	lda #<FONT
	sta fn
	lda #<FONT_BACK
	sta fr
	lda #>FONT
	sta fn+1
	lda #>FONT_BACK
	sta fr+1
	ldx #4
build_row:
;BUILD
	clc
	lda fn
	adc #GLYPHS
	sta fn
	bcc same_page
	inc fn+1
	clc
same_page:
	lda fr
	adc #GLYPHS
	sta fr
	bcc same_page_too
	inc fr+1
same_page_too:
	dex
	bmi built
	jmp build_row
built:
	rts

text:                   ; shows tb: 5 rows of `tall` lines, each with a dark line under it
	ldx #4
	lda tall
	sta lc
text_line:
	sta WSYNC
	ldy c1
	sty COLUPF
	lda tb,x
	sta PF0
	lda tb+5,x
	sta PF1
	lda tb+10,x
	sta PF2             ; 27
	lda tb+15,x
	sta PF0             ; 34: the left half's PF0 is past
	ldy c2
	lda tb+20,x
	sta PF1             ; 44
	lda tb              ; 3 cycles
	sty COLUPF          ; 50: in the gap before cell 5
	lda tb+25,x
	sta PF2             ; 57
	ldy c3
	dec lc
	sty COLUPF          ; 68: in the gap before cell 9
	bne text_line
	lda #0
	sta WSYNC
	sta PF0
	sta PF1
	sta PF2
	clc
	lda c1
	adc fade
	sta c1
	clc
	lda c2
	adc fade
	sta c2
	clc
	lda c3
	adc fade
	sta c3
	lda tall
	sta lc
	dex
	bpl text_line
	rts

show_cards:             ; A: the place in CARDS
	sta card
next_card:
	sta WSYNC
	lda #CARD_TIME
	sta TIM64T
	ldx card
	lda CARDS,x         ; lines to a row, 0 to end
	beq cards_done
	sta tall
	lda CARDS+1,x
	sta fade
	ldy #0
label:
	lda CARDS+4,x
	sta ch,y
	inx
	iny
	cpy #10
	bne label
	jsr build
	ldx card
	lda CARDS+2,x
	sta c1
	lda CARDS+3,x
	sta c2
	sta c3
	txa
	clc
	adc #14
	sta card
card_wait:
	lda INTIM
	bne card_wait
	jsr text
	jmp next_card
cards_done:
	ldy CARDS+1,x       ; lines left
fill:
	sta WSYNC
	dey
	bne fill
	jmp after

; ------------------------------------------------------------------------------------------------ the board
screen:
	sta WSYNC
	jsr text
	; the marker's row: none when it cannot go, and it blinks
	ldy #255
	ldx aim
	lda legal
	beq no_marker
	lda clock
	and #$10
	bne no_marker
	clc
	lda ky
	adc WAY_Y,x
	tay
no_marker:
	sty ty
	lda #>KNIGHT
	sta kp+1
	sta tp+1
	lda #0
	sta hide
	lda kx              ; is the knight on a dark square?
	eor ky
	lsr
	bcc on_light
	ldx kx
	lda BIT,x
	sta hide
on_light:
	lda #255
	sta row
	sta WSYNC
	sta WSYNC
	sta WSYNC
	lda #DARK
	sta COLUBK
	lda #LIGHT
	sta COLUPF
	lda #MARK_COLOR
	sta COLUP1
	lda #2
	sta ENAM0
	sta ENAM1
next_row:               ; three lines, about 200 cycles
	sta WSYNC
	lda #0
	sta PF1
	sta PF2
	sta GRP0
	sta GRP1
	ldy row
	iny
	cpy #8
	bne more_rows
	jmp board_done
more_rows:
	sty row
	lda #<BLANK
	cpy ky
	bne not_here
	lda #<KNIGHT
not_here:
	sta kp
	lda #<BLANK
	cpy ty
	bne not_there
	lda #<MARKER
not_there:
	sta tp
	lda visited,y
	cpy ky
	bne mark_all
	eor hide
mark_all:
	sta bits
	tya
	and #1
	tax                 ; which way the checks go, until the next row
	lda bits
	and #3
	tay
	lda NORMAL,y
	eor CHECK1,x
	sta b1
	lda bits
	lsr
	lsr
	sta bits
	and #3
	tay
	lda BACK,y
	eor CHECK2,x
	sta b2
	lda bits
	lsr
	lsr
	sta bits
	and #1
	tay
	lda NORMAL,y
	eor CHECK3,x
	sta b3
	lda bits
	lsr
	sta bits
	and #3
	tay
	lda NORMAL,y
	eor CHECK4,x
	sta b4
	lda bits
	lsr
	lsr
	tay
	lda BACK,y
	eor CHECK5,x
	sta b5
	ldy #16
upper:                  ; the check's top
	sta WSYNC
	lda (kp),y
	sta GRP0
	lda (tp),y
	sta GRP1
	lda CHECK1,x
	sta PF1             ; 23
	lda CHECK2,x
	sta PF2             ; 30
	lda CHECK3,x
	sta PF0             ; 37: past the left half's
	lda CHECK4,x
	sta PF1             ; 44
	lda CHECK5,x
	sta PF2             ; 51
	lda #0
	sta PF0             ; 56: ready for the next line
	dey
	cpy #13
	bne upper
middle:                 ; its middle, with the marks
	sta WSYNC
	lda (kp),y
	sta GRP0
	lda (tp),y
	sta GRP1
	lda b1
	sta PF1             ; 22
	lda b2
	sta PF2             ; 28
	lda b3
	sta PF0             ; 34
	lda b4
	sta PF1             ; 40
	nop
	nop
	lda b5
	sta PF2             ; 50
	lda #0
	sta PF0             ; 55
	dey
	cpy #2
	bne middle
lower:                  ; its bottom
	sta WSYNC
	lda (kp),y
	sta GRP0
	lda (tp),y
	sta GRP1
	lda CHECK1,x
	sta PF1
	lda CHECK2,x
	sta PF2
	lda CHECK3,x
	sta PF0
	lda CHECK4,x
	sta PF1
	lda CHECK5,x
	sta PF2
	lda #0
	sta PF0
	dey
	bpl lower
	jmp next_row
board_done:
	sta WSYNC
	sta WSYNC
	sta WSYNC
	lda #0
	sta COLUBK
	sta ENAM0
	sta ENAM1
	ldy #SCREEN_FILL
	jmp fill

;DATA
;TABLES

.org $FFFC
	.word boot
	.word boot
