; Define the starting address for the sprite
SPRITE0_X       = $D000   ; Sprite X-coordinate
SPRITE0_Y       = $D001   ; Sprite Y-coordinate
SPRITES_BIT8_X  = $D010   ; Sprite X-coordinate bit 8 for all sprites
SPRITE_PTR     = $07F8   ; Sprite pointer (screen memory)
SPRITE_PTR_B     = $3FF8   ; Sprite pointer (screen memory)
; These 8 bytes are sprite pointers that point to the screen memory where the sprite data is stored.
; Each sprite has a byte that maps to 64 bytes times the number here and added to the
; base address of the screen memory. For example, sprite 0 is at $07F8, so the screen memory
; for sprite 0 is $0000 + 0 * 64 = $0000. For a target memory of $2000, the byte should be
; $2000 / 64 = #$32.

SPRITE_ENABLE  = $D015   ; Sprite enable register
SPRITE_COLOR   = $D027   ; Sprite color register
SPRITE_DATA_ADDR0 = $2000 ; Starting address for sprite data
SPRITE_DATA_ADDR1 = $2040 ; Starting address for sprite data
SPRITE_DATA_ADDR4 = $2100 ; Starting address for sprite data
SPRITE_DATA_ADDR5 = $2140 ; Starting address for sprite data
SPRITE_MEM_BANK = $DD00  ; Memory bank switching

; $D018 is the memory setup register for the VIC-II chip.
; It is used to control the memory bank for the VIC-II chip.
; It's bits are as follows:
; Bits 1-3:     Memory bank for the VIC-II chip character memory
; Bits 4-7:     Memory bank for the VIC-II chip screen memory
VICII_MEM_BANK = $D018


; Register $DD00 is known as Port A on the CIA#2 chip.
; It is used to control the memory bank for the VIC-II chip.
; It's bits are as follows:
; Bit 7: DATA IN
; Bit 6: CLK IN
; Bit 5: DATA OUT
; Bit 4: CLK OUT
; Bit 3: ATN IN
; Bit 2: RS232 OUT TxD
; Bit 1-0: VIC Bank Select
; The VIC Bank Select bits determine which 16K bank of memory the VIC-II chip is currently accessing.
;    00 = Bank 0 ($C000-$FFFF)
;    01 = Bank 1 ($8000-$BFFF)
;    10 = Bank 2 ($4000-$7FFF)
;    11 = Bank 3 ($0000-$3FFF)
; By default, this register is value $00, which means the VIC-II chip is accessing Bank 0 ($C000-$FFFF).

JOYSTICK_PORT2 = $DC00  ; Joystick port 2
BORDER_COLOR = $D020    ; Border color register
CIA1_DDRA = $DC02       ; CIA#1 port A data direction
CIA1_DDRB = $DC03       ; CIA#1 port B data direction

RASTER_LOW         = $D012   ; Raster register
RASTER_HIGH        = $D011   ; Bit 8 of current raster line
; Register $D012 contains the following bits:
; Bit 7: 1 = Raster interrupt occurred
; Bit 6-0: Current raster line (0-255)




SCREEN_PTR = $0400

; Initialize the program
* = $0801               ; Set the program start address (BASIC start address)
!byte $0c, $08, $0a, $00, $9e, $32, $30, $36, $31, $00, $00, $00
* = $080d               ; Set the actual start of assembly

START:
    SEI                     ; Disable interrupts
    LDX #$00                ; Initialize index register X
    LDY #$00                ; Initialize index register Y

    ; Set up sprite data in memory
    LDA #$03
    STA SPRITE_MEM_BANK     ; Set memory bank to 0

    ; Copy sprite data to the memory location $2000
    LDA #(SPRITE_DATA_ADDR0/64)  ; byte of the sprite data address (64 * x + $0000)
    STA SPRITE_PTR
    STA SPRITE_PTR_B
    LDA #$FF                ; Enable sprite 0
    STA SPRITE_ENABLE
    LDA #$01                ; Set sprite color to white
    STA SPRITE_COLOR
    LDA #$30                ; Initial X coordinate
    STA SPRITE0_X
    LDA #$60                ; Initial Y coordinate
    STA SPRITE0_Y

    ; Keep joystick reads valid and start with CIA#1 ports as inputs.
    LDA #$00
    STA CIA1_DDRA
    STA CIA1_DDRB

    JSR WAIT_VSYNC          ; Wait for VSync
    LDA #$01
    STA BORDER_COLOR
    LDA #$00
    STA PATTERN_COUNT

    LDA #$02
    STA $D800+41
    LDA #$03
    STA $D801+41
    LDA #$00
    STA $0400
    STA $0401
    STA $3C00
    STA $3C01

    ; Page flip the text screen being viewed for double buffering using the VIC chip
PRESSED_FIRE:

MAIN_LOOP:
    LDA FIRE_ONCE
    BEQ FIRE_DONE
    JSR WAIT_VSYNC2          ; Wait for VSync
    JSR FIRE_ACTION
FIRE_DONE:    
    JSR WAIT_VSYNC          ; Wait for VSync

    LDA VICII_MEM_BANK
    EOR #$E0
    STA VICII_MEM_BANK
    
    LDA #$00
    STA FIRE_ONCE        ; Clear the FIRE_ONCE flag

    ; Scan the key of the keyboard into 8 bytes
    JSR SCAN_KEYBOARD


    ; Read the joystick port 2
    LDA JOYSTICK_PORT2
    AND #$1F
    CMP #$1F
    BEQ IDLING
    LDA MOVE_FRACTION
    CLC
    ADC MOVE_SPEED
    STA MOVE_FRACTION
    LDA MOVE_FRACTION+1
    ADC MOVE_SPEED+1
    STA MOVE_FRACTION+1
    CMP #$00
    BEQ SKIP_MOVE
LOOP_MOVE:
    LDA JOYSTICK_PORT2
    ROR                     ; Rotate the bits to the right
    BCS SKIP_MOVE_SPRITE_UP         ; If the carry bit is clear, move the sprite up
    JSR MOVE_SPRITE_UP
SKIP_MOVE_SPRITE_UP:    
    ROR
    BCS SKIP_MOVE_SPRITE_DOWN         ; If the carry bit is clear, move the sprite down
    JSR MOVE_SPRITE_DOWN
SKIP_MOVE_SPRITE_DOWN:
    ROR
    BCS SKIP_MOVE_SPRITE_LEFT         ; If the carry bit is clear, move the sprite left
    JSR MOVE_SPRITE_LEFT
SKIP_MOVE_SPRITE_LEFT:
    ROR
    BCS SKIP_MOVE_SPRITE_RIGHT         ; If the carry bit is clear, move the sprite right
    JSR MOVE_SPRITE_RIGHT
SKIP_MOVE_SPRITE_RIGHT:
    ROR
    BCS SKIP_PRESSED_FIRE         ; If the carry bit is clear, fire was pressed
    INC FIRE_ONCE
    LDA #$00
    STA MOVE_COUNTER
SKIP_PRESSED_FIRE:
;    JMP MAIN_LOOP
;NEXT_MOVE:
    DEC MOVE_FRACTION+1
    BNE LOOP_MOVE
    JSR ANIMATE_MOVE
SKIP_MOVE:
    JMP MAIN_LOOP

IDLING:
    LDA #$00
    STA MOVE_COUNTER
    JSR ANIMATE_MOVE
    JMP MAIN_LOOP

; Loop to move the sprite left and right
MOVE_SPRITE_RIGHT:
    PHA
    LDA SPRITE0_X
    CLC
    ADC #$01                ; Move sprite rights
    STA SPRITE0_X
    BCC SKIP_RIGHT_CARRY
    LDA SPRITES_BIT8_X
    EOR #$01
    STA SPRITES_BIT8_X
SKIP_RIGHT_CARRY:    
    SEC
    JSR ANIMATE_DIR
    PLA
    RTS

MOVE_SPRITE_LEFT:
    PHA
    LDA SPRITE0_X
    SEC
    SBC #$01                ; Move sprite left
    STA SPRITE0_X
    BCS SKIP_LEFT_CARRY
    LDA SPRITES_BIT8_X
    EOR #$01
    STA SPRITES_BIT8_X
SKIP_LEFT_CARRY:
    CLC
    JSR ANIMATE_DIR
    PLA
    RTS

    CLI                     ; Enable interrupts
    RTS                     ; Return from subroutine

MOVE_SPRITE_UP:
    DEC SPRITE0_Y
    RTS

MOVE_SPRITE_DOWN:
    INC SPRITE0_Y
    RTS

WAIT_VSYNC:
    DEC BORDER_COLOR
    ; Wait for the start of the next frame (VSync)
WAIT_RASTER:
    LDA RASTER_LOW
    CMP #$1C
    BNE WAIT_RASTER
    LDA RASTER_HIGH
    AND #$80
    BNE WAIT_RASTER
    INC BORDER_COLOR
    RTS

WAIT_VSYNC2:
    DEC BORDER_COLOR
    ; Wait for the start of the next frame (VSync)
WAIT_RASTER2:
    LDA RASTER_LOW
    CMP #$60
    BNE WAIT_RASTER2
    LDA RASTER_HIGH
    AND #$80
    BNE WAIT_RASTER2
    INC BORDER_COLOR
    RTS

ANIMATE_MOVE:
    PHA
    INC MOVE_COUNTER
    LDA MOVE_COUNTER
    CLC
    ADC #$0F-1
    AND #$10
    BEQ ANIMATE_MOVE_IS_ZERO
    ; Is 1
    LDA SPRITE_PTR
    ORA #$01
    STA SPRITE_PTR
    STA SPRITE_PTR_B
    PLA
    RTS
ANIMATE_MOVE_IS_ZERO:
    LDA SPRITE_PTR
    AND #$FE
    STA SPRITE_PTR
    STA SPRITE_PTR_B
    PLA
    RTS

ANIMATE_DIR:
    PHA
    BCS ANIMATE_DIR_RIGHT
    LDA SPRITE_PTR
    AND #$FB
    STA SPRITE_PTR
    STA SPRITE_PTR_B
    PLA
    RTS
ANIMATE_DIR_RIGHT:
    LDA SPRITE_PTR
    ORA #$04
    STA SPRITE_PTR
    STA SPRITE_PTR_B
    PLA
    RTS
    
FIRE_ACTION:
SHIFT_LEFT:
    LDA #$00
    TAX
    LDA #39
    TAY
SHIFT_LEFT_LOOP1:    
    LDA SCREEN_PTR+1, X     ; LINE 1
    STA SCREEN_PTR+0, X
    LDA SCREEN_PTR+41, X    ; LINE 2
    STA SCREEN_PTR+40, X
    LDA SCREEN_PTR+81, X    ; LINE 3
    STA SCREEN_PTR+80, X
    LDA SCREEN_PTR+121, X    ; LINE 4
    STA SCREEN_PTR+120, X
    LDA SCREEN_PTR+161, X   ; LINE 5
    STA SCREEN_PTR+160, X
    LDA SCREEN_PTR+201, X   ; LINE 6
    STA SCREEN_PTR+200, X
    INX
    DEY
    BNE SHIFT_LEFT_LOOP1

    INC BORDER_COLOR
    LDA #$00
    TAX
    LDA #39
    TAY
    DEC BORDER_COLOR
SHIFT_LEFT_LOOP2:
    LDA SCREEN_PTR+241, X   ; LINE 7
    STA SCREEN_PTR+240, X
    LDA SCREEN_PTR+281, X   ; LINE 8
    STA SCREEN_PTR+280, X
    LDA SCREEN_PTR+321, X   ; LINE 9
    STA SCREEN_PTR+320, X
    LDA SCREEN_PTR+361, X   ; LINE 10
    STA SCREEN_PTR+360, X
    LDA SCREEN_PTR+401, X   ; LINE 11
    STA SCREEN_PTR+400, X
    LDA SCREEN_PTR+441, X   ; LINE 12
    STA SCREEN_PTR+440, X
    LDA SCREEN_PTR+481, X   ; LINE 13
    STA SCREEN_PTR+480, X
    LDA SCREEN_PTR+521, X   ; LINE 14
    STA SCREEN_PTR+520, X
    LDA SCREEN_PTR+561, X   ; LINE 15
    STA SCREEN_PTR+560, X

    LDA SCREEN_PTR+601, X   ; LINE 16
    STA SCREEN_PTR+600, X
    LDA SCREEN_PTR+641, X   ; LINE 17
    STA SCREEN_PTR+640, X
    LDA SCREEN_PTR+681, X   ; LINE 18
    STA SCREEN_PTR+680, X

    LDA SCREEN_PTR+721, X   ; LINE 19
    STA SCREEN_PTR+720, X
    LDA SCREEN_PTR+761, X   ; LINE 20
    STA SCREEN_PTR+760, X
    LDA SCREEN_PTR+801, X   ; LINE 21
    STA SCREEN_PTR+800, X
    LDA SCREEN_PTR+841, X   ; LINE 22
    STA SCREEN_PTR+840, X
    LDA SCREEN_PTR+881, X   ; LINE 23
    STA SCREEN_PTR+880, X
    LDA SCREEN_PTR+921, X   ; LINE 24
    STA SCREEN_PTR+920, X
    LDA SCREEN_PTR+961, X   ; LINE 25
    STA SCREEN_PTR+960, X
    INX
    DEY
    BNE SHIFT_LEFT_LOOP2

    LDX PATTERN_COUNT
    CPX #40
    BCC PATTERN_COUNT_IN_RANGE
    LDX #$00
    STX PATTERN_COUNT
PATTERN_COUNT_IN_RANGE:
    LDA PATTERN, x
    PHA
    INX
    STX PATTERN_COUNT
    CPX #40
    BNE PATTERN_COUNT_NO_RESET
    LDA #$00
    STA PATTERN_COUNT
PATTERN_COUNT_NO_RESET:
    PLA
    TAX
    CPX #6
    BCC PATTERN_INDEX_IN_RANGE
    LDX #0
PATTERN_INDEX_IN_RANGE:
    LDA PATTERN_JUMP_TABLE_HIGH, x
    PHA
    LDA PATTERN_JUMP_TABLE_LOW, x
    PHA
    RTS
    CMP #0
    BEQ JUMP_PATTERN0
    CMP #1
    BEQ JUMP_PATTERN1
    CMP #2
    BEQ JUMP_PATTERN2
    CMP #3
    BEQ JUMP_PATTERN3
    CMP #4
    BEQ JUMP_PATTERN4
JUMP_PATTERN0:
    JMP PATTERN0
JUMP_PATTERN1:
    JMP PATTERN1
JUMP_PATTERN2:
    JMP PATTERN2
JUMP_PATTERN3:
    JMP PATTERN3
JUMP_PATTERN4:
    JMP PATTERN4

PATTERN_JUMP_TABLE_LOW:
    !byte <(PATTERN0-1), <(PATTERN1-1), <(PATTERN2-1), <(PATTERN3-1), <(PATTERN4-1), <(PATTERN5-1)
PATTERN_JUMP_TABLE_HIGH:
    !byte >(PATTERN0-1), >(PATTERN1-1), >(PATTERN2-1), >(PATTERN3-1), >(PATTERN4-1), >(PATTERN5-1)

PATTERN0:
    LDA #$51
    STA SCREEN_PTR+39           ; LINE 1
    STA SCREEN_PTR+79           ; LINE 2
    STA SCREEN_PTR+119          ; LINE 3
    STA SCREEN_PTR+159          ; LINE 4
    STA SCREEN_PTR+199          ; LINE 5
    STA SCREEN_PTR+239          ; LINE 6
    STA SCREEN_PTR+279          ; LINE 7
    STA SCREEN_PTR+319          ; LINE 8
    LDA #$20
    STA SCREEN_PTR+359          ; LINE 9
    STA SCREEN_PTR+399          ; LINE 10
    STA SCREEN_PTR+439          ; LINE 11
    STA SCREEN_PTR+479          ; LINE 12
    STA SCREEN_PTR+519          ; LINE 13
    STA SCREEN_PTR+559          ; LINE 14
    STA SCREEN_PTR+599          ; LINE 15
    STA SCREEN_PTR+639          ; LINE 16
    STA SCREEN_PTR+679          ; LINE 17
    LDA #$51
    STA SCREEN_PTR+719          ; LINE 18
    STA SCREEN_PTR+759          ; LINE 19
    STA SCREEN_PTR+799          ; LINE 20
    STA SCREEN_PTR+839          ; LINE 21
    STA SCREEN_PTR+879          ; LINE 22
    STA SCREEN_PTR+919          ; LINE 23
    STA SCREEN_PTR+959          ; LINE 24
    STA SCREEN_PTR+999          ; LINE 25
    RTS

PATTERN1:
    LDA #$51
    STA SCREEN_PTR+39           ; LINE 1
    STA SCREEN_PTR+79           ; LINE 2
    LDA #$20
    STA SCREEN_PTR+119          ; LINE 3
    STA SCREEN_PTR+159          ; LINE 4
    STA SCREEN_PTR+199          ; LINE 5
    STA SCREEN_PTR+239          ; LINE 6
    STA SCREEN_PTR+279          ; LINE 7
    STA SCREEN_PTR+319          ; LINE 8
    STA SCREEN_PTR+359          ; LINE 9
    STA SCREEN_PTR+399          ; LINE 10
    STA SCREEN_PTR+439          ; LINE 11
    STA SCREEN_PTR+479          ; LINE 12
    STA SCREEN_PTR+519          ; LINE 13
    STA SCREEN_PTR+559          ; LINE 14
    STA SCREEN_PTR+599          ; LINE 15
    STA SCREEN_PTR+639          ; LINE 16
    STA SCREEN_PTR+679          ; LINE 17
    STA SCREEN_PTR+719          ; LINE 18
    STA SCREEN_PTR+759          ; LINE 19
    STA SCREEN_PTR+799          ; LINE 20
    STA SCREEN_PTR+839          ; LINE 21
    STA SCREEN_PTR+879          ; LINE 22
    STA SCREEN_PTR+919          ; LINE 23
    LDA #$51
    STA SCREEN_PTR+959          ; LINE 24
    STA SCREEN_PTR+999          ; LINE 25
    RTS

PATTERN2:
    LDA #$51
    STA SCREEN_PTR+39           ; LINE 1
    LDA #$20
    STA SCREEN_PTR+79           ; LINE 2
    STA SCREEN_PTR+119          ; LINE 3
    STA SCREEN_PTR+159          ; LINE 4
    STA SCREEN_PTR+199          ; LINE 5
    STA SCREEN_PTR+239          ; LINE 6
    STA SCREEN_PTR+279          ; LINE 7
    STA SCREEN_PTR+319          ; LINE 8
    STA SCREEN_PTR+359          ; LINE 9
    STA SCREEN_PTR+399          ; LINE 10
    STA SCREEN_PTR+439          ; LINE 11
    STA SCREEN_PTR+479          ; LINE 12
    STA SCREEN_PTR+519          ; LINE 13
    STA SCREEN_PTR+559          ; LINE 14
    STA SCREEN_PTR+599          ; LINE 15
    STA SCREEN_PTR+639          ; LINE 16
    STA SCREEN_PTR+679          ; LINE 17
    STA SCREEN_PTR+719          ; LINE 18
    STA SCREEN_PTR+759          ; LINE 19
    STA SCREEN_PTR+799          ; LINE 20
    STA SCREEN_PTR+839          ; LINE 21
    STA SCREEN_PTR+879          ; LINE 22
    STA SCREEN_PTR+919          ; LINE 23
    STA SCREEN_PTR+959          ; LINE 24
    LDA #$51
    STA SCREEN_PTR+999          ; LINE 25
    RTS

PATTERN3:
    LDA #$51
    STA SCREEN_PTR+39           ; LINE 1
    LDA #$20
    STA SCREEN_PTR+79           ; LINE 2
    STA SCREEN_PTR+119          ; LINE 3
    STA SCREEN_PTR+159          ; LINE 4
    STA SCREEN_PTR+199          ; LINE 5
    STA SCREEN_PTR+239          ; LINE 6
    STA SCREEN_PTR+279          ; LINE 7
    STA SCREEN_PTR+319          ; LINE 8
    STA SCREEN_PTR+359          ; LINE 9
    LDA #$51
    STA SCREEN_PTR+399          ; LINE 10
    STA SCREEN_PTR+439          ; LINE 11
    STA SCREEN_PTR+479          ; LINE 12
    STA SCREEN_PTR+519          ; LINE 13
    LDA #$20
    STA SCREEN_PTR+559          ; LINE 14
    STA SCREEN_PTR+599          ; LINE 15
    STA SCREEN_PTR+639          ; LINE 16
    STA SCREEN_PTR+679          ; LINE 17
    STA SCREEN_PTR+719          ; LINE 18
    STA SCREEN_PTR+759          ; LINE 19
    STA SCREEN_PTR+799          ; LINE 20
    STA SCREEN_PTR+839          ; LINE 21
    STA SCREEN_PTR+879          ; LINE 22
    STA SCREEN_PTR+919          ; LINE 23
    STA SCREEN_PTR+959          ; LINE 24
    LDA #$51
    STA SCREEN_PTR+999          ; LINE 25
    RTS

PATTERN4:
    LDA #$51
    STA SCREEN_PTR+39           ; LINE 1
    LDA #$20
    STA SCREEN_PTR+79           ; LINE 2
    STA SCREEN_PTR+119          ; LINE 3
    STA SCREEN_PTR+159          ; LINE 4
    STA SCREEN_PTR+199          ; LINE 5
    STA SCREEN_PTR+239          ; LINE 6
    STA SCREEN_PTR+279          ; LINE 7
    STA SCREEN_PTR+319          ; LINE 8
    STA SCREEN_PTR+359          ; LINE 9
    LDA #$51
    STA SCREEN_PTR+399          ; LINE 10
    LDA #$20
    STA SCREEN_PTR+439          ; LINE 11
    STA SCREEN_PTR+479          ; LINE 12
    LDA #$51
    STA SCREEN_PTR+519          ; LINE 13
    LDA #$20
    STA SCREEN_PTR+559          ; LINE 14
    STA SCREEN_PTR+599          ; LINE 15
    STA SCREEN_PTR+639          ; LINE 16
    STA SCREEN_PTR+679          ; LINE 17
    STA SCREEN_PTR+719          ; LINE 18
    STA SCREEN_PTR+759          ; LINE 19
    STA SCREEN_PTR+799          ; LINE 20
    STA SCREEN_PTR+839          ; LINE 21
    STA SCREEN_PTR+879          ; LINE 22
    STA SCREEN_PTR+919          ; LINE 23
    STA SCREEN_PTR+959          ; LINE 24
    LDA #$51
    STA SCREEN_PTR+999          ; LINE 25
    RTS

PATTERN5:
    LDA #$51
    STA SCREEN_PTR+39           ; LINE 1
    STA SCREEN_PTR+79           ; LINE 2
    STA SCREEN_PTR+119          ; LINE 3
    STA SCREEN_PTR+159          ; LINE 4
    STA SCREEN_PTR+199          ; LINE 5
    STA SCREEN_PTR+239          ; LINE 6
    STA SCREEN_PTR+279          ; LINE 7
    STA SCREEN_PTR+319          ; LINE 8
    STA SCREEN_PTR+359          ; LINE 9
    STA SCREEN_PTR+399          ; LINE 10
    STA SCREEN_PTR+439          ; LINE 11
    STA SCREEN_PTR+479          ; LINE 12
    STA SCREEN_PTR+519          ; LINE 13
    STA SCREEN_PTR+559          ; LINE 14
    STA SCREEN_PTR+599          ; LINE 15
    STA SCREEN_PTR+639          ; LINE 16
    STA SCREEN_PTR+679          ; LINE 17
    STA SCREEN_PTR+719          ; LINE 18
    STA SCREEN_PTR+759          ; LINE 19
    STA SCREEN_PTR+799          ; LINE 20
    STA SCREEN_PTR+839          ; LINE 21
    STA SCREEN_PTR+879          ; LINE 22
    STA SCREEN_PTR+919          ; LINE 23
    STA SCREEN_PTR+959          ; LINE 24
    STA SCREEN_PTR+999          ; LINE 25
    RTS

PATTERN:
    !byte 1, 2, 2, 2,  2, 3, 4, 3,  2, 2
    !byte 2, 2, 2, 2,  2, 2, 2, 3,  4, 4
    !byte 4, 4, 3, 2,  2, 2, 2, 2,  2, 2
    !byte 2, 2, 2, 2,  2, 2, 2, 2,  2, 5

PATTERN_COUNT:
    !byte 0

KEYSCANS:
    !byte 0, 0, 0, 0, 0, 0, 0, 0

KEYBOARD_ROW_MASKS:
    !byte $FE, $FD, $FB, $F7, $EF, $DF, $BF, $7F

SCAN_KEYBOARD:
    ; Scan the keyboard by controlling the CIA chips
    ; The keyboard is scanned by setting the appropriate bit in the CIA#1 port A register and reading the port B register.
    ; Each byte read is put into the KEYSCANS (an array of 8 bytes).
    ; Configure CIA#1 so port B drives keyboard rows and port A reads columns/joystick.
    LDA #$00
    STA CIA1_DDRA
    LDA #$FF
    STA CIA1_DDRB
    LDY #$00
SCAN_KEYBOARD_LOOP:
    ; Drive one row low (active low), leaving others high.
    LDA KEYBOARD_ROW_MASKS, Y
    STA $DC01
    ; Read columns (and shared joystick signals) from port A.
    LDA $DC00
    ; Store the result in the KEYSCANS offset by Y
    STA KEYSCANS, Y
    ; Increment the index register Y to the next keyboard scan byte
    INY
    CPY #$08
    BNE SCAN_KEYBOARD_LOOP

    ; Release all rows and restore port B to input mode.
    LDA #$FF
    STA $DC01
    LDA #$00
    STA CIA1_DDRB
    RTS


; Sprite data for a black and white man
* = SPRITE_DATA_ADDR0
SPRITE_DATA:
    !byte %00000000, %00000000, %00000000
    !byte %00000000, %00111111, %11000000
    !byte %00000000, %11111111, %11110000
    !byte %00000000, %11001100, %11110000
    !byte %00000000, %11111111, %11110000
    !byte %00000000, %00111111, %11000000
    !byte %00000000, %00111111, %11000000
    !byte %00000000, %00111111, %11000000
    !byte %00000000, %01111111, %11100000
    !byte %00000000, %11111111, %11110000
    !byte %00000001, %11111111, %11111000
    !byte %00000011, %11111111, %11111100
    !byte %00000011, %10011001, %10011100
    !byte %00000011, %00110011, %00110000
    !byte %00000011, %00011000, %11001100
    !byte %00000011, %00000000, %00011000
    !byte %00000011, %00000000, %00011000
    !byte %00000111, %00000000, %00111000
    !byte %00000110, %00000000, %00011000
    !byte %00000110, %00000000, %00011000
    !byte %00001110, %00000000, %00111000

* = SPRITE_DATA_ADDR1
SPRITE_DATA2:
    !byte %00000000, %00000000, %00000000
    !byte %00000000, %00111111, %11000000
    !byte %00000000, %11111111, %11110000
    !byte %00000000, %11001100, %11110000
    !byte %00000000, %11111111, %11110000
    !byte %00000000, %00111111, %11000000
    !byte %00000000, %00111111, %11000000
    !byte %00000000, %00111111, %11000000
    !byte %00000000, %01111111, %11100000
    !byte %00000000, %11111111, %11110000
    !byte %00000001, %11111111, %11111000
    !byte %00000011, %11111111, %11111100
    !byte %00000011, %10011001, %10011100
    !byte %00000011, %00110011, %00110000
    !byte %00000011, %00011000, %11001100
    !byte %00000011, %00000000, %00011000
    !byte %00000011, %00000000, %00011000
    !byte %00000111, %00000000, %00111000
    !byte %00000111, %00000000, %00111000
    !byte %00011111, %00000000, %11111000
    !byte %00011111, %00000000, %11111000

* = SPRITE_DATA_ADDR4
SPRITE_DATA3:
    !byte %00000000, %00000000, %00000000
    !byte %00000000, %00111111, %11000000
    !byte %00000000, %11111111, %11110000
    !byte %00000000, %11110011, %00110000
    !byte %00000000, %11111111, %11110000
    !byte %00000000, %00111111, %11000000
    !byte %00000000, %00111111, %11000000
    !byte %00000000, %00111111, %11000000
    !byte %00000000, %01111111, %11100000
    !byte %00000000, %11111111, %11110000
    !byte %00000001, %11111111, %11111000
    !byte %00000011, %11111111, %11111100
    !byte %00000011, %10011001, %10011100
    !byte %00000011, %00110011, %00110000
    !byte %00000011, %00011000, %11001100
    !byte %00000011, %00000000, %00011000
    !byte %00000011, %00000000, %00011000
    !byte %00000111, %00000000, %00111000
    !byte %00000110, %00000000, %00011000
    !byte %00000110, %00000000, %00011000
    !byte %00000111, %00000000, %00011100

* = SPRITE_DATA_ADDR5
SPRITE_DATA4:
    !byte %00000000, %00000000, %00000000
    !byte %00000000, %00111111, %11000000
    !byte %00000000, %11111111, %11110000
    !byte %00000000, %11110011, %00110000
    !byte %00000000, %11111111, %11110000
    !byte %00000000, %00111111, %11000000
    !byte %00000000, %00111111, %11000000
    !byte %00000000, %00111111, %11000000
    !byte %00000000, %01111111, %11100000
    !byte %00000000, %11111111, %11110000
    !byte %00000001, %11111111, %11111000
    !byte %00000011, %11111111, %11111100
    !byte %00000011, %10011001, %10011100
    !byte %00000011, %00110011, %00110000
    !byte %00000011, %00011000, %11001100
    !byte %00000011, %00000000, %00011000
    !byte %00000011, %00000000, %00011000
    !byte %00000111, %00000000, %00111000
    !byte %00000111, %00000000, %00111000
    !byte %00000111, %11000000, %00111110
    !byte %00000111, %11000000, %00111110
MOVE_COUNTER:
    !byte 0
MOVE_SPEED:
    !byte $00, $03
MOVE_FRACTION:
    !byte 0, 0 ; Move fraction
FIRE_ONCE
    !byte 0 ; Fire once flag  
TIMEOUT_TRIPPED
    !byte 0 ; Timeout tripped flag

; Reserve space for the 2nd screen memory
* = $3C00
SCREEN_PTR2:
    !byte 0x00, 0x00


