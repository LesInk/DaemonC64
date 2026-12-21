; Icon glyphs $41..4a, thin frames and slots. Screen codes 1..63
; come from the ROM header. Install icons permanently in the font.
ui_art:
    !byte $db,$99,$bd,$bd,$99,$db,$db,$ff
    !byte 1,3,6,76,56,48,72,128
    !byte 192,48,8,252,8,48,192,0
    !byte 24,60,36,66,66,36,24,0
    !byte 66,66,36,24,60,60,24,0
    !byte 102,255,189,60,60,126,126,0
    !byte 126,90,126,90,90,60,24,0
    !byte 60,126,255,219,129,129,0,0
    !byte 126,126,102,102,102,102,102,0
    !byte 0,0,255,165,255,0,0,0
    !byte 0,102,102,102,255,255,0,0
    !byte 255,128,128,128,128,128,128,128
    !byte 255,0,0,0,0,0,0,0
    !byte 255,1,1,1,1,1,1,1
    !fill 8,128
    !fill 8,1
    !byte 128,128,128,128,128,128,128,255
    !byte 0,0,0,0,0,0,0,255
    !byte 1,1,1,1,1,1,1,255
    !byte $ff,$ff,$81,$7e,$ff,$18,$ff,$ff
ui_art_end:
!if * != $4aa0 { !error "Icon allocation changed" }
* = $cf00
item_names:
    !scr "weapon  ","bow     ","ring 1  ","ring 2  ","amulet  "
    !scr "armor   ","shield  ","helmet  ","leggings","belt    ","shoes   "
ui_labels:
    !scr "  character   ","  inventory   ","    shop      "
    !scr " atk 0  def 0 "," gold         "," sell held +3 "
    !scr "  descend >>  "," scroll   3g  "," hp 2   mp 2  "
    !scr " drop on map  ","              "
panel_data_end:
!if * > $d000 { !error "Panel data overflow" }
