; Resident state for the interactive game. ACME must see the zero-page
; labels before the first reference to select the two-byte opcodes.
; Assemble initial values in boot-only RAM. The generator reclaims that
; memory after the copy. $00/$01, the IRQ stack, and all indirect
; pointers are outside these ranges.
;
; $28..$3e movement, $46..$55 generation and combat, $56..$60 UI and loot,
; $90..$bf borrowed KERNAL serial I/O, $ca..$cc cell scratch, $f7..$fe pointers.
; The disk bridge saves and restores zero page around in-game ROM calls.
* = $8800

zp_image_02:
!pseudopc $02 {
; Save format v1, metadata offsets 13..35. Keep both potions together
; and health immediately before mana for indexed HUD and potion code.
depth: !byte 1
difficulty: !byte 1
walk_power: !byte 0
scrolls: !byte 2
campaign: !word 1
gold: !byte 0,0,0
potions: !byte 2,2
char_level: !byte 1
xp: !word 0
unspent: !byte 0
permanent: !fill 4,4
health: !byte 20
mana: !byte 100
town_ready: !byte 0
stock_depth: !byte 0
SAVE_FIELDS = *-depth
    !if mana != health+1 { !error "Indexed potion use needs adjacent HP and MP" }
    !if SAVE_FIELDS != 23 { !error "Save metadata layout changed" }

; Overlay state, including the options shared with the title screen.
panel: !byte 0
repaint: !byte 0
held: !byte 0
origin: !byte 0
ui_x: !byte 0
ui_y: !byte 0
ui_line: !byte 0
panel_keys: !byte 0
panel_last: !byte 0
fitting: !byte 0
gear_level: !byte 0
item_type: !byte 0
item_rank: !byte 0
tip: !byte 0
tip_rows: !byte 0
    !if * > $28 { !error "Zero page overlaps $28" }
}
zp_size_02 = *-zp_image_02

zp_image_3f:
!pseudopc $3f {
; Floor generation and travel.
seed: !word 1
gen_n: !byte 0
generating: !byte 0
room_style: !byte 0
stair_cmd: !byte 0
travel_edge: !byte 0
    !if * > $46 { !error "Zero page overlaps $46" }
}
zp_size_3f = *-zp_image_3f

zp_image_61:
!pseudopc $61 {
; Input latches and player control. Mouse X is a nine-bit coordinate.
mouse_x: !word 160
mouse_y: !byte 88
mouse_right: !byte 0
mouse_down: !byte 0
mouse_click: !byte 0
mouse_target: !byte 0
mouse_fire: !byte 0
in_field: !byte 0
mouse_cell_x: !byte 0
mouse_cell_y: !byte 0
action_keys: !byte 0
held_keys: !byte 0
queued_drinks: !byte 0
walk_keys: !byte 0
walk_cast: !byte 0
walk_auto: !byte 0
walk_retry: !byte 0
walk_pick: !byte 0
walk_tap: !byte 0
; Playback continues across menus and camera updates.
music_loops: !byte 4
music_clock: !byte 1
music_index: !byte 255
music_rest: !byte 0             ; number of half seconds remaining
music_volume: !byte 1
fx_pending: !byte 0
fx_time: !byte 0
fx_priority: !byte 0
music_on: !byte 1
master: !byte 11
song: !byte 0
; World and camera state visible to the frame loop.
coarse_x: !byte 0
coarse_y: !byte 0
a_mode: !byte 0
a_queue: !byte 0
a_play: !word 0
a_target: !byte 0
a_anchor: !byte 0
a_progress: !byte 0
a_len: !byte 0
a_min_x: !byte 0
a_min_y: !byte 0
a_prep_row: !byte 0
a_vertical_pan: !byte 0
game_started: !byte 0
invincible: !byte 0
    !if * > $90 { !error "Zero page overlaps $90" }
}
zp_size_61 = *-zp_image_61

; The IRQ and foreground can use the serial workspace after the title
; closes. Preserve its contents in the final 48 bytes before the cursor.
; disk_pause saves the live game first, borrows the KERNAL copy only for
; the synchronous ROM call, then restores the entire live zero page.
zp_image_90:
!pseudopc $90 {
serial_workspace:
tick_valid: !byte 0
tick_now: !word 0
tick_previous: !word 0
tick_interval: !word 0
pending: !byte 0
measuring: !byte 0
step_count: !word 0
row_index: !byte 0
start_timer: !fill 4,0

; Panel, camera and sprite state shared with the frame loop.
mouse_pot: !byte 0,0
rounds: !byte 0
grid_fx_msb: !byte 0
grid_fx_enable: !byte 0
s_phase_back: !byte 0
s_phase_front: !byte 0

; Ordinary gameplay, travel and attack state. These have no ROM users.
skip_step: !byte 0
return_glow: !byte 0
portal_live: !byte 0
portal_trip: !byte 0
collect_plane: !byte >A_SAVED
shot_cursor: !byte 0
boss_phase: !byte 1
phase_rest: !byte 0
attack_number: !byte 0
eruption: !byte 0
extra_rays: !byte 0
ember_life: !byte 0
must_generate: !byte 0
a_pan_height: !byte 0
incoming_type: !byte 0
outgoing_type: !byte 0
walk_move: !byte 0
chill: !byte 0
fire_clock: !byte 0
before_claw: !byte 0
blast_alert: !byte 0
stair_lock: !byte 0
ascending: !byte 0
map_line: !byte 0
recovery_phase: !byte 0
    !if * != $c0 { !error "Serial workspace must occupy exactly $90-$bf" }
}
zp_size_90 = *-zp_image_90

zp_image_c0:
!pseudopc $c0 {
; AI scratch is live only while processing an enemy turn.
ai_x: !byte 0
ai_y: !byte 0
ai_dx: !byte 0
ai_dy: !byte 0
ai_range: !byte 0
ai_dir: !byte 0
ai_alt: !byte 0
ai_actor: !byte 0
damage: !byte 0
turn_trait: !byte 255
    !if * > $ca { !error "Zero page overlaps $ca" }
}
zp_size_c0 = *-zp_image_c0

zp_image_cd:
!pseudopc $cd {
; Shot setup and combat.
cast_type: !byte 0
spread: !byte 0
shooter: !byte 0
aim_x: !byte 0
aim_y: !byte 0
aim_dx: !byte 0
aim_dy: !byte 0
aim_sign_x: !byte 0
aim_sign_y: !byte 0
aim_major: !byte 0
aim_minor: !byte 0
aim_speed: !byte 0
aim_vx: !byte 0
aim_vy: !byte 0
aim_octant: !byte 0
aim_ratio: !byte 0
shield_clock: !byte 0
swing_delay: !byte 0
player_flash: !byte 0
victory: !byte 0
blast_clock: !byte 0
red_bit: !byte 0
; HUD and exploration.
map_mode: !byte 0                  ; 0 play, 4 building, 3 opening, 1 open, 2 closing
map_col: !byte 0
map_row: !byte 0
map_index: !byte 0
hud_target: !byte 0
hud_time: !byte 0
hud_cursor: !byte 0
max_hp: !byte 0
max_mp: !byte 0
item_step: !byte 0
xp_target: !word 0
xp_scaled: !word 0
draft_left: !byte 0
ui_index: !byte 0
shop_price: !word 0
elite_slot: !byte 255
harm_band: !byte 0
    !if max_mp != max_hp+1 { !error "Indexed potion use needs adjacent HP and MP limits" }
    !if * > $f7 { !error "Zero page overlaps $f7" }
}
zp_size_cd = *-zp_image_cd

; Initialize each disjoint range without touching the I/O port, the
; movement pointers, or the KERNAL workspace needed by the title loader.
!macro init_zp .src, .dst, .len {
    !if (.len < 1) | (.len > 128) { !error "Zero-page initializer requires 1..128 bytes" }
    ldx #.len-1
-
    lda .src,x
    sta .dst,x
    dex
    bpl -
}
    !if * > $8c00 { !error "Initial state overlaps title screen" }
