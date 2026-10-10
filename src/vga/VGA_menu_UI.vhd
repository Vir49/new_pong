library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.FONT_PKG.all;

entity VGA_MENU_UI is
port(

    game_state_draw  : in integer range 0 to 9;
    menu_selection_draw : in integer range 0 to 4;
    sound_enable_draw : in std_logic;
    animation_enable_draw : in std_logic;
    game_mode_draw : in integer range 0 to 2;
    mode_page_draw : in std_logic;
    mode_cursor_draw : in integer range 0 to 5;
    mode_selection_draw : in integer range 0 to 1;
    multiplayer_selection_draw : in integer range 0 to 1;
    computer_difficulty_draw : in integer range 0 to 2;
    ranked_mode_draw : in std_logic;
    ranked_selection_draw : in std_logic;
    player1_score_draw : in integer range 0 to 10;
    player2_score_draw : in integer range 0 to 10;
    pixel_x : in integer range 0 to 1919;
    pixel_y : in integer range 0 to 1079;
    display_on : in std_logic;
    text_scale : in integer range 6 to 10;
    sel_valid_o : out std_logic;
    sel_manual_o : out std_logic;
    sel_go_o : out std_logic;
    sel_dim_o : out std_logic;
    sel_paused_o : out std_logic;
    sel_idx_o : out integer range 0 to 81;
    sel_x_o : out integer range 0 to 1919;
    sel_y_o : out integer range 0 to 1079;
    sel_scale_o : out integer range 0 to 10
);
end entity VGA_MENU_UI;

architecture Behavioral of VGA_MENU_UI is
    constant CX : integer := 960;
    constant CY : integer := 540;
    constant IDX_SPACE : integer := 62;
    constant IDX_EXCL : integer := 63;
    constant IDX_AMP : integer := 81;
    constant STATE_COUNT3 : integer := 1;
    constant STATE_COUNT2 : integer := 2;
    constant STATE_COUNT1 : integer := 3;
    constant STATE_GO : integer := 4;
    constant STATE_PLAY : integer := 5;
    constant STATE_IDLE : integer := 6;
    constant STATE_OVER : integer := 7;
    constant STATE_INTRO : integer := 8;
    constant STATE_PAUSED : integer := 9;

    signal sel_valid_c : std_logic := '0';
    signal sel_manual_c : std_logic := '0';
    signal sel_go_c : std_logic := '0';
    signal sel_dim_c : std_logic := '0';
    signal sel_paused_c : std_logic := '0';
    signal sel_idx_c : integer range 0 to 81 := IDX_SPACE;
    signal sel_x_c : integer range 0 to 1919 := 0;
    signal sel_y_c : integer range 0 to 1079 := 0;
    signal sel_scale_c : integer range 0 to 10 := 1;

    procedure DRAW_FONT_PIXEL(
        constant IDX     : in integer;
        constant START_X : in integer;
        constant START_Y : in integer;
        constant PX      : in integer;
        constant PY      : in integer;
        variable HIT     : inout std_logic
    ) is
    begin
        if HIT = '0' then
            sel_idx_c   <= IDX;
            sel_x_c     <= START_X;
            sel_y_c     <= START_Y;
            sel_scale_c <= 1;
            sel_valid_c <= '1';
            HIT         := '1';
        end if;
    end procedure;

    procedure DRAW_SCALE3(
        constant IDX     : in integer;
        constant START_X : in integer;
        constant START_Y : in integer;
        constant PX      : in integer;
        constant PY      : in integer;
        variable HIT     : inout std_logic
    ) is
    begin
        if HIT = '0' then
            sel_idx_c   <= IDX;
            sel_x_c     <= START_X;
            sel_y_c     <= START_Y;
            sel_scale_c <= 3;
            sel_valid_c <= '1';
            HIT         := '1';
        end if;
    end procedure;

    procedure DRAW_SCALED_COUNTDOWN(
        constant IDX      : in integer;
        constant START_X  : in integer;
        constant START_Y  : in integer;
        constant SCALE    : in integer;
        constant PX       : in integer;
        constant PY       : in integer;
        variable HIT      : inout std_logic
    ) is
        variable CW : integer;
        variable CH : integer;
    begin
        if HIT = '0' then
            CW := CHAR_WIDTH(IDX) * SCALE;
            CH := FONT_HEIGHT * SCALE;
            if PX >= START_X and PX < START_X + CW and
               PY >= START_Y and PY < START_Y + CH then
                sel_idx_c   <= IDX;
                sel_x_c     <= START_X;
                sel_y_c     <= START_Y;
                sel_scale_c <= SCALE;
                sel_valid_c <= '1';
                HIT         := '1';
            end if;
        end if;
    end procedure;

    procedure DRAW_SCORE_DIGIT(
        constant SCORE_VALUE : in integer;
        constant START_X     : in integer;
        constant START_Y     : in integer;
        constant PX          : in integer;
        constant PY          : in integer;
        variable HIT         : inout std_logic
    ) is
    begin
        if HIT = '0' and SCORE_VALUE >= 0 and SCORE_VALUE <= 9 then
            sel_idx_c   <= SCORE_VALUE + 52;
            sel_x_c     <= START_X;
            sel_y_c     <= START_Y;
            sel_scale_c <= 1;
            sel_valid_c <= '1';
            HIT         := '1';
        end if;
    end procedure;

    type INT_CODE_ARRAY is array (natural range <>) of integer;

    procedure DRAW_DIM_FONT_PIXEL(
        constant IDX     : in integer;
        constant START_X : in integer;
        constant START_Y : in integer;
        constant PX      : in integer;
        constant PY      : in integer;
        variable HIT     : inout std_logic
    ) is
    begin
        if HIT = '0' then
            sel_idx_c   <= IDX;
            sel_x_c     <= START_X;
            sel_y_c     <= START_Y;
            sel_scale_c <= 1;
            sel_valid_c <= '1';
            sel_dim_c   <= '1';
            HIT         := '1';
        end if;
    end procedure;

    procedure DRAW_CODE_TEXT_DIMMED(
        constant CODES    : in INT_CODE_ARRAY;
        constant START_X  : in integer;
        constant START_Y  : in integer;
        constant SPACING  : in integer;
        constant PX       : in integer;
        constant PY       : in integer;
        variable HIT      : inout std_logic
    ) is
        variable I      : integer;
        variable CHAR_X : integer;
    begin
        if HIT = '0' then
            for I in CODES'range loop
                CHAR_X := START_X + (I - CODES'low) * SPACING;
                if PX >= CHAR_X and PX < CHAR_X + 56 and
                   PY >= START_Y and PY < START_Y + 64 then
                    if CODES(I) /= IDX_SPACE then
                        DRAW_DIM_FONT_PIXEL(
                            CODES(I), CHAR_X, START_Y, PX, PY, HIT
                        );
                    end if;
                end if;
            end loop;
        end if;
    end procedure;

    procedure DRAW_CODE_TEXT(
        constant CODES    : in INT_CODE_ARRAY;
        constant START_X  : in integer;
        constant START_Y  : in integer;
        constant SPACING  : in integer;
        constant PX       : in integer;
        constant PY       : in integer;
        variable HIT      : inout std_logic
    ) is
        variable I      : integer;
        variable CHAR_X : integer;
    begin
        if HIT = '0' then
            for I in CODES'range loop
                CHAR_X := START_X + (I - CODES'low) * SPACING;

                if PX >= CHAR_X and PX < CHAR_X + 56 and
                   PY >= START_Y and PY < START_Y + 64 then

                    if CODES(I) /= IDX_SPACE then
                        DRAW_FONT_PIXEL(
                            CODES(I),
                            CHAR_X,
                            START_Y,
                            PX,
                            PY,
                            HIT
                        );
                    end if;
                end if;
            end loop;
        end if;
    end procedure;

begin
    process(

        game_state_draw,
        menu_selection_draw,
        sound_enable_draw,
        animation_enable_draw,
        game_mode_draw,
        mode_page_draw,
        mode_cursor_draw,
        mode_selection_draw,
        multiplayer_selection_draw,
        computer_difficulty_draw,
        ranked_mode_draw,
        ranked_selection_draw,
        player1_score_draw,
        player2_score_draw,
        pixel_x,
        pixel_y,
        display_on,
        text_scale
    )
        variable hit_v : std_logic;
        variable go_v : std_logic;
        variable manual_v : std_logic;
        variable paused_v : std_logic;
        variable idx_v : integer;
        variable x_v : integer;
        variable y_v : integer;
    begin

        hit_v := '0';
        go_v := '0';
        manual_v := '0';
        paused_v := '0';
        sel_valid_c <= '0';
        sel_idx_c <= IDX_SPACE;
        sel_x_c <= 0;
        sel_y_c <= 0;
        sel_scale_c <= 1;
        sel_manual_c <= '0';
        sel_go_c <= '0';
        sel_paused_c <= '0';
        sel_dim_c <= '0';
        idx_v := IDX_SPACE;
        x_v := 0;
        y_v := 0;
        if display_on = '1' then
            if game_state_draw = STATE_INTRO then

                --------------------------------------------------------
                -- ====================================================
                -- INTRO SCREEN
                -- ====================================================
                --
                -- Compact, centered layout with small visual gaps
                -- between each line.
                --
                -- Line 1 : Pong Game
                -- Line 2 : Designed & Developed
                -- Line 3 : by
                -- Line 4 : Virochan R. Deshmukh
                --
                -- Y positions:
                --   Title       = 300
                --   Designed    = 510
                --   by          = 590
                --   Name        = 670
                --
                --------------------------------------------------------

                --------------------------------------------------------
                -- LINE 1 : Pong Game
                --------------------------------------------------------

                if pixel_y >= 300 and
                   pixel_y < 492 then

                    if pixel_x >= 275 and pixel_x < 410 then
                        DRAW_SCALE3(
                            15,
                            275,
                            300,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 430 and pixel_x < 598 then
                        DRAW_SCALE3(
                            40,
                            430,
                            300,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 618 and pixel_x < 786 then
                        DRAW_SCALE3(
                            39,
                            618,
                            300,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 806 and pixel_x < 974 then
                        DRAW_SCALE3(
                            32,
                            806,
                            300,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 1044 and pixel_x < 1179 then
                        DRAW_SCALE3(
                            6,
                            1044,
                            300,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 1199 and pixel_x < 1367 then
                        DRAW_SCALE3(
                            26,
                            1199,
                            300,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 1387 and pixel_x < 1555 then
                        DRAW_SCALE3(
                            38,
                            1387,
                            300,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 1575 and pixel_x < 1743 then
                        DRAW_SCALE3(
                            30,
                            1575,
                            300,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );
                    end if;

                end if;


                --------------------------------------------------------
                -- LINE 2 : Designed & Developed
                --------------------------------------------------------

                if hit_v = '0' and
                   pixel_y >= 510 and
                   pixel_y < 574 then

                    if pixel_x >= 430 and pixel_x < 475 then
                        DRAW_FONT_PIXEL(3,430,510,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 480 and pixel_x < 536 then
                        DRAW_FONT_PIXEL(30,480,510,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 541 and pixel_x < 597 then
                        DRAW_FONT_PIXEL(44,541,510,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 602 and pixel_x < 640 then
                        DRAW_FONT_PIXEL(34,602,510,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 645 and pixel_x < 701 then
                        DRAW_FONT_PIXEL(32,645,510,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 706 and pixel_x < 762 then
                        DRAW_FONT_PIXEL(39,706,510,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 767 and pixel_x < 823 then
                        DRAW_FONT_PIXEL(30,767,510,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 828 and pixel_x < 873 then
                        DRAW_FONT_PIXEL(29,828,510,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 893 and pixel_x < 957 then
                        DRAW_FONT_PIXEL(IDX_AMP,893,510,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 977 and pixel_x < 1022 then
                        DRAW_FONT_PIXEL(3,977,510,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 1027 and pixel_x < 1083 then
                        DRAW_FONT_PIXEL(30,1027,510,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 1088 and pixel_x < 1136 then
                        DRAW_FONT_PIXEL(47,1088,510,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 1141 and pixel_x < 1197 then
                        DRAW_FONT_PIXEL(30,1141,510,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 1202 and pixel_x < 1240 then
                        DRAW_FONT_PIXEL(37,1202,510,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 1245 and pixel_x < 1301 then
                        DRAW_FONT_PIXEL(40,1245,510,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 1306 and pixel_x < 1362 then
                        DRAW_FONT_PIXEL(41,1306,510,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 1367 and pixel_x < 1423 then
                        DRAW_FONT_PIXEL(30,1367,510,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 1428 and pixel_x < 1473 then
                        DRAW_FONT_PIXEL(29,1428,510,pixel_x,pixel_y,hit_v);
                    end if;

                end if;


                --------------------------------------------------------
                -- LINE 3 : by
                --------------------------------------------------------

                if hit_v = '0' and
                   pixel_y >= 590 and
                   pixel_y < 654 then

                    if pixel_x >= 925 and pixel_x < 970 then
                        DRAW_FONT_PIXEL(27,925,590,pixel_x,pixel_y,hit_v);

                    elsif pixel_x >= 980 and pixel_x < 1036 then
                        DRAW_FONT_PIXEL(50,980,590,pixel_x,pixel_y,hit_v);
                    end if;

                end if;

                --------------------------------------------------------
                -- LINE 4 : Virochan R. Deshmukh
                --------------------------------------------------------

                if hit_v = '0' and
                   pixel_y >= 670 and
                   pixel_y < 734 then

                    if pixel_x >= 455 and pixel_x < 500 then
                        DRAW_FONT_PIXEL(
                            21,
                            455,
                            670,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 505 and pixel_x < 543 then
                        DRAW_FONT_PIXEL(
                            34,
                            505,
                            670,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 548 and pixel_x < 596 then
                        DRAW_FONT_PIXEL(
                            43,
                            548,
                            670,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 601 and pixel_x < 657 then
                        DRAW_FONT_PIXEL(
                            40,
                            601,
                            670,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 662 and pixel_x < 718 then
                        DRAW_FONT_PIXEL(
                            28,
                            662,
                            670,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 723 and pixel_x < 768 then
                        DRAW_FONT_PIXEL(
                            33,
                            723,
                            670,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 773 and pixel_x < 829 then
                        DRAW_FONT_PIXEL(
                            26,
                            773,
                            670,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 834 and pixel_x < 890 then
                        DRAW_FONT_PIXEL(
                            39,
                            834,
                            670,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                                        ----------------------------------------------------
                    -- R
                    ----------------------------------------------------

                    elsif pixel_x >= 920 and pixel_x < 965 then
                        DRAW_FONT_PIXEL(
                            17,
                            920,
                            670,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );


                    ----------------------------------------------------
                    -- PERIOD AFTER R
                    -- Slightly lower than the normal text baseline
                    ----------------------------------------------------

                    elsif pixel_x >= 975 and pixel_x < 995 then
                        if pixel_y >= 715 and pixel_y < 725 then
                            manual_v := '1';
                            hit_v := '1';
                        end if;


                    ----------------------------------------------------
                    -- D
                    -- Extra small gap after the period
                    ----------------------------------------------------

                    elsif pixel_x >= 1005 and pixel_x < 1050 then
                        DRAW_FONT_PIXEL(
                            3,
                            1010,
                            670,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 1045 and pixel_x < 1101 then
                        DRAW_FONT_PIXEL(
                            30,
                            1045,
                            670,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 1106 and pixel_x < 1162 then
                        DRAW_FONT_PIXEL(
                            44,
                            1106,
                            670,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 1167 and pixel_x < 1212 then
                        DRAW_FONT_PIXEL(
                            33,
                            1167,
                            670,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 1217 and pixel_x < 1273 then
                        DRAW_FONT_PIXEL(
                            38,
                            1217,
                            670,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 1278 and pixel_x < 1334 then
                        DRAW_FONT_PIXEL(
                            46,
                            1278,
                            670,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 1339 and pixel_x < 1395 then
                        DRAW_FONT_PIXEL(
                            36,
                            1339,
                            670,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    elsif pixel_x >= 1400 and pixel_x < 1445 then
                        DRAW_FONT_PIXEL(
                            33,
                            1400,
                            670,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    end if;

                end if;
            -- PLAYING

                        elsif game_state_draw = STATE_IDLE then

                ------------------------------------------------
                -- DEDICATED MODE PAGE
                ------------------------------------------------
                if mode_page_draw = '1' then

                    -- GAME MODE is the sole title on this page.
                    -- Keep it at the top; do not repeat the PONG brand here.
                    DRAW_CODE_TEXT(
                        (6,0,12,4,IDX_SPACE,12,14,3,4),
                        760,
                        80,
                        60,
                        pixel_x,
                        pixel_y,
                        hit_v
                    );

                    -- MODE PAGE: submenu content shifted left.

                    -- RANKED row: ENTER toggles the staged YES/NO choice.
                    DRAW_CODE_TEXT((17,0,13,10,4,3),420,245,60,pixel_x,pixel_y,hit_v);
                    if ranked_selection_draw = '1' then
                        DRAW_CODE_TEXT((77,24,4,18,78),820,245,60,pixel_x,pixel_y,hit_v);
                    else
                        DRAW_CODE_TEXT((77,13,14,78),820,245,60,pixel_x,pixel_y,hit_v);
                    end if;

                    -- SINGLE
                    if mode_selection_draw = 0 then
                        DRAW_CODE_TEXT((77,23,78,IDX_SPACE,18,8,13,6,11,4),420,350,54,pixel_x,pixel_y,hit_v);
                    else
                        DRAW_CODE_TEXT((77,IDX_SPACE,78,IDX_SPACE,18,8,13,6,11,4),420,350,54,pixel_x,pixel_y,hit_v);
                    end if;

                    -- MULTIPLAYER
                    if mode_selection_draw = 1 then
                        DRAW_CODE_TEXT((77,23,78,IDX_SPACE,12,20,11,19,8,15,11,0,24,4,17),420,430,54,pixel_x,pixel_y,hit_v);
                    else
                        DRAW_CODE_TEXT((77,IDX_SPACE,78,IDX_SPACE,12,20,11,19,8,15,11,0,24,4,17),420,430,54,pixel_x,pixel_y,hit_v);
                    end if;

                    -- MULTIPLAYER TYPE
                    if mode_selection_draw = 0 then
                        DRAW_CODE_TEXT_DIMMED((12,20,11,19,8,15,11,0,24,4,17,IDX_SPACE,19,24,15,4),420,540,50,pixel_x,pixel_y,hit_v);
                    else
                        DRAW_CODE_TEXT((12,20,11,19,8,15,11,0,24,4,17,IDX_SPACE,19,24,15,4),420,540,50,pixel_x,pixel_y,hit_v);
                    end if;

                    -- VS PLAYER
                    if mode_selection_draw = 0 then
                        DRAW_CODE_TEXT_DIMMED((77,IDX_SPACE,78,IDX_SPACE,21,18,IDX_SPACE,15,11,0,24,4,17),420,635,60,pixel_x,pixel_y,hit_v);
                    elsif multiplayer_selection_draw = 1 then
                        DRAW_CODE_TEXT((77,23,78,IDX_SPACE,21,18,IDX_SPACE,15,11,0,24,4,17),420,635,60,pixel_x,pixel_y,hit_v);
                    else
                        DRAW_CODE_TEXT((77,IDX_SPACE,78,IDX_SPACE,21,18,IDX_SPACE,15,11,0,24,4,17),420,635,60,pixel_x,pixel_y,hit_v);
                    end if;

                    -- VS COMPUTER
                    if mode_selection_draw = 0 then
                        DRAW_CODE_TEXT_DIMMED((77,IDX_SPACE,78,IDX_SPACE,21,18,IDX_SPACE,2,14,12,15,20,19,4,17),420,715,60,pixel_x,pixel_y,hit_v);
                    elsif multiplayer_selection_draw = 0 then
                        DRAW_CODE_TEXT((77,23,78,IDX_SPACE,21,18,IDX_SPACE,2,14,12,15,20,19,4,17),420,715,60,pixel_x,pixel_y,hit_v);
                    else
                        DRAW_CODE_TEXT((77,IDX_SPACE,78,IDX_SPACE,21,18,IDX_SPACE,2,14,12,15,20,19,4,17),420,715,60,pixel_x,pixel_y,hit_v);
                    end if;

                    -- Difficulty applies only to VS COMPUTER.
                    if mode_selection_draw = 1 and
                       (multiplayer_selection_draw = 0 or mode_cursor_draw = 4) then
                        if computer_difficulty_draw = 0 then
                            DRAW_CODE_TEXT((77,4,78),1360,715,60,pixel_x,pixel_y,hit_v);
                        elsif computer_difficulty_draw = 1 then
                            DRAW_CODE_TEXT((77,12,78),1360,715,60,pixel_x,pixel_y,hit_v);
                        else
                            DRAW_CODE_TEXT((77,7,78),1360,715,60,pixel_x,pixel_y,hit_v);
                        end if;
                    end if;

                    -- APPLY centered near the bottom.
                    DRAW_CODE_TEXT((77,IDX_SPACE,0,15,15,11,24,IDX_SPACE,78),690,835,60,pixel_x,pixel_y,hit_v);

                    -- KEY1 cursor: Ranked, SINGLE, MULTIPLAYER, VS PLAYER,
                    -- VS COMPUTER, APPLY.
                    if mode_cursor_draw = 0 then
                        DRAW_FONT_PIXEL(80,350,245,pixel_x,pixel_y,hit_v);
                    elsif mode_cursor_draw = 1 then
                        DRAW_FONT_PIXEL(80,350,350,pixel_x,pixel_y,hit_v);
                    elsif mode_cursor_draw = 2 then
                        DRAW_FONT_PIXEL(80,350,430,pixel_x,pixel_y,hit_v);
                    elsif mode_cursor_draw = 3 then
                        DRAW_FONT_PIXEL(80,350,635,pixel_x,pixel_y,hit_v);
                    elsif mode_cursor_draw = 4 then
                        DRAW_FONT_PIXEL(80,350,715,pixel_x,pixel_y,hit_v);
                    else
                        DRAW_FONT_PIXEL(80,620,835,pixel_x,pixel_y,hit_v);
                    end if;
                else

                ------------------------------------------------
                -- MENU
                -- Static rendering only for now.
                -- The selector is fixed on the LHS of START.
                ------------------------------------------------

                -- MENU HEADER
                 -- Options are arranged evenly below the header.
                -- The selector is tied to MENU_CTRL's current row.
                if menu_selection_draw = 0 and
                   pixel_y >= 310 and pixel_y < 374 and
                   pixel_x >= 700 and pixel_x < 732 then

                    DRAW_FONT_PIXEL(
                        80,
                        700,
                        310,
                        pixel_x,
                        pixel_y,
                        hit_v
                    );

                elsif menu_selection_draw = 1 and
                      pixel_y >= 390 and pixel_y < 454 and
                      pixel_x >= 700 and pixel_x < 732 then

                    DRAW_FONT_PIXEL(
                        80,
                        700,
                        390,
                        pixel_x,
                        pixel_y,
                        hit_v
                    );

                elsif menu_selection_draw = 2 and
                      pixel_y >= 470 and pixel_y < 534 and
                      pixel_x >= 700 and pixel_x < 732 then

                    DRAW_FONT_PIXEL(
                        80,
                        700,
                        470,
                        pixel_x,
                        pixel_y,
                        hit_v
                    );

                elsif menu_selection_draw = 3 and
                      pixel_y >= 550 and pixel_y < 614 and
                      pixel_x >= 700 and pixel_x < 732 then

                    DRAW_FONT_PIXEL(
                        80,
                        700,
                        550,
                        pixel_x,
                        pixel_y,
                        hit_v
                    );

                elsif menu_selection_draw = 4 and
                      pixel_y >= 630 and pixel_y < 694 and
                      pixel_x >= 700 and pixel_x < 732 then

                    DRAW_FONT_PIXEL(
                        80,
                        700,
                        630,
                        pixel_x,
                        pixel_y,
                        hit_v
                    );

                elsif pixel_y >= 80 and
                      pixel_y < 144 then

                    -- Main Menu title: PONG GAME, centered (536 px total width).
                    DRAW_CODE_TEXT(
                        (15,14,13,6,IDX_SPACE,6,0,12,4),
                        692,
                        80,
                        60,
                        pixel_x,
                        pixel_y,
                        hit_v
                    );

                elsif pixel_y >= 150 and pixel_y < 155 and
                      pixel_x >= 692 and pixel_x < 1228 then
                    -- Solid underline, using the manual pixel path.
                    manual_v := '1';
                    hit_v := '1';

                elsif pixel_y >= 220 and
                   pixel_y < 284 then

                    if pixel_x >= 850 and pixel_x < 906 then
                        idx_v := 12;       -- M
                        x_v   := 850;

                    elsif pixel_x >= 911 and pixel_x < 956 then
                        idx_v := 4;        -- E
                        x_v   := 911;

                    elsif pixel_x >= 961 and pixel_x < 1006 then
                        idx_v := 13;       -- N
                        x_v   := 961;

                    elsif pixel_x >= 1011 and pixel_x < 1067 then
                        idx_v := 20;       -- U
                        x_v   := 1011;

                    else
                        idx_v := IDX_SPACE;
                    end if;

                    if idx_v /= IDX_SPACE then
                        DRAW_FONT_PIXEL(
                            idx_v,
                            x_v,
                            220,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );
                    end if;

                -- > START
                elsif pixel_y >= 310 and pixel_y < 374 then

                    if pixel_x >= 760 and pixel_x < 805 then
                        idx_v := 18;       -- S
                        x_v   := 760;
                    elsif pixel_x >= 810 and pixel_x < 855 then
                        idx_v := 19;       -- T
                        x_v   := 810;
                    elsif pixel_x >= 860 and pixel_x < 905 then
                        idx_v := 0;        -- A
                        x_v   := 860;
                    elsif pixel_x >= 910 and pixel_x < 955 then
                        idx_v := 17;       -- R
                        x_v   := 910;
                    elsif pixel_x >= 960 and pixel_x < 1005 then
                        idx_v := 19;       -- T
                        x_v   := 960;
                    else
                        idx_v := IDX_SPACE;
                    end if;

                    if idx_v /= IDX_SPACE then
                        DRAW_FONT_PIXEL(idx_v, x_v, 310, pixel_x, pixel_y, hit_v);
                    end if;

                -- MODE
                elsif pixel_y >= 390 and pixel_y < 454 then

                    if pixel_x >= 760 and pixel_x < 805 then
                        idx_v := 12;       -- M
                        x_v   := 760;
                    elsif pixel_x >= 810 and pixel_x < 855 then
                        idx_v := 14;       -- O
                        x_v   := 810;
                    elsif pixel_x >= 860 and pixel_x < 905 then
                        idx_v := 3;        -- D
                        x_v   := 860;
                    elsif pixel_x >= 910 and pixel_x < 955 then
                        idx_v := 4;        -- E
                        x_v   := 910;
                    else
                        idx_v := IDX_SPACE;
                    end if;

                    if idx_v /= IDX_SPACE then
                        DRAW_FONT_PIXEL(idx_v, x_v, 390, pixel_x, pixel_y, hit_v);
                    end if;

                -- SOUND
                elsif pixel_y >= 470 and pixel_y < 534 then

                    if pixel_x >= 760 and pixel_x < 805 then
                        idx_v := 18;       -- S
                        x_v   := 760;
                    elsif pixel_x >= 810 and pixel_x < 855 then
                        idx_v := 14;       -- O
                        x_v   := 810;
                    elsif pixel_x >= 860 and pixel_x < 905 then
                        idx_v := 20;       -- U
                        x_v   := 860;
                    elsif pixel_x >= 910 and pixel_x < 955 then
                        idx_v := 13;       -- N
                        x_v   := 910;
                    elsif pixel_x >= 960 and pixel_x < 1005 then
                        idx_v := 3;        -- D
                        x_v   := 960;
                    else
                        idx_v := IDX_SPACE;
                    end if;

                    if idx_v /= IDX_SPACE then
                        DRAW_FONT_PIXEL(idx_v, x_v, 470, pixel_x, pixel_y, hit_v);
                    end if;

                    -- SOUND SUBMENU STATE
                    -- The ON/OFF value is shown only while SOUND is selected.
                    -- It is deliberately separated from the SOUND label.
                    if menu_selection_draw = 2 then
                        if sound_enable_draw = '1' then
                            if pixel_x >= 1280 and pixel_x < 1318 then
                                DRAW_FONT_PIXEL(77, 1280, 470, pixel_x, pixel_y, hit_v); -- [
                            elsif pixel_x >= 1320 and pixel_x < 1365 then
                                DRAW_FONT_PIXEL(14, 1320, 470, pixel_x, pixel_y, hit_v); -- O
                            elsif pixel_x >= 1370 and pixel_x < 1415 then
                                DRAW_FONT_PIXEL(13, 1370, 470, pixel_x, pixel_y, hit_v); -- N
                            elsif pixel_x >= 1420 and pixel_x < 1452 then
                                DRAW_FONT_PIXEL(78, 1420, 470, pixel_x, pixel_y, hit_v); -- ]
                            end if;
                        else
                            if pixel_x >= 1280 and pixel_x < 1318 then
                                DRAW_FONT_PIXEL(77, 1280, 470, pixel_x, pixel_y, hit_v); -- [
                            elsif pixel_x >= 1320 and pixel_x < 1365 then
                                DRAW_FONT_PIXEL(14, 1320, 470, pixel_x, pixel_y, hit_v); -- O
                            elsif pixel_x >= 1370 and pixel_x < 1415 then
                                DRAW_FONT_PIXEL(5, 1370, 470, pixel_x, pixel_y, hit_v); -- F
                            elsif pixel_x >= 1420 and pixel_x < 1465 then
                                DRAW_FONT_PIXEL(5, 1420, 470, pixel_x, pixel_y, hit_v); -- F
                            elsif pixel_x >= 1470 and pixel_x < 1502 then
                                DRAW_FONT_PIXEL(78, 1470, 470, pixel_x, pixel_y, hit_v); -- ]
                            end if;
                        end if;
                    end if;

                -- ANIMATION
                elsif pixel_y >= 550 and pixel_y < 614 then

                    if pixel_x >= 760 and pixel_x < 805 then
                        idx_v := 0;        -- A
                        x_v   := 760;
                    elsif pixel_x >= 810 and pixel_x < 855 then
                        idx_v := 13;       -- N
                        x_v   := 810;
                    elsif pixel_x >= 860 and pixel_x < 898 then
                        idx_v := 8;        -- I
                        x_v   := 860;
                    elsif pixel_x >= 900 and pixel_x < 945 then
                        idx_v := 12;       -- M
                        x_v   := 900;
                    elsif pixel_x >= 950 and pixel_x < 995 then
                        idx_v := 0;        -- A
                        x_v   := 950;
                    elsif pixel_x >= 1000 and pixel_x < 1045 then
                        idx_v := 19;       -- T
                        x_v   := 1000;
                    elsif pixel_x >= 1050 and pixel_x < 1088 then
                        idx_v := 8;        -- I
                        x_v   := 1050;
                    elsif pixel_x >= 1090 and pixel_x < 1135 then
                        idx_v := 14;       -- O
                        x_v   := 1090;
                    elsif pixel_x >= 1140 and pixel_x < 1185 then
                        idx_v := 13;       -- N
                        x_v   := 1140;
                    else
                        idx_v := IDX_SPACE;
                    end if;

                    if idx_v /= IDX_SPACE then
                        DRAW_FONT_PIXEL(idx_v, x_v, 550, pixel_x, pixel_y, hit_v);
                    end if;

                    -- ANIMATION SUBMENU STATE
                    -- The ON/OFF value is shown only while ANIMATION is selected.
                    -- It uses the same indented submenu column as SOUND.
                    if menu_selection_draw = 3 then
                        if animation_enable_draw = '1' then
                            if pixel_x >= 1280 and pixel_x < 1318 then
                                DRAW_FONT_PIXEL(77, 1280, 550, pixel_x, pixel_y, hit_v); -- [
                            elsif pixel_x >= 1320 and pixel_x < 1365 then
                                DRAW_FONT_PIXEL(14, 1320, 550, pixel_x, pixel_y, hit_v); -- O
                            elsif pixel_x >= 1370 and pixel_x < 1415 then
                                DRAW_FONT_PIXEL(13, 1370, 550, pixel_x, pixel_y, hit_v); -- N
                            elsif pixel_x >= 1420 and pixel_x < 1452 then
                                DRAW_FONT_PIXEL(78, 1420, 550, pixel_x, pixel_y, hit_v); -- ]
                            end if;
                        else
                            if pixel_x >= 1280 and pixel_x < 1318 then
                                DRAW_FONT_PIXEL(77, 1280, 550, pixel_x, pixel_y, hit_v); -- [
                            elsif pixel_x >= 1320 and pixel_x < 1365 then
                                DRAW_FONT_PIXEL(14, 1320, 550, pixel_x, pixel_y, hit_v); -- O
                            elsif pixel_x >= 1370 and pixel_x < 1415 then
                                DRAW_FONT_PIXEL(5, 1370, 550, pixel_x, pixel_y, hit_v); -- F
                            elsif pixel_x >= 1420 and pixel_x < 1465 then
                                DRAW_FONT_PIXEL(5, 1420, 550, pixel_x, pixel_y, hit_v); -- F
                            elsif pixel_x >= 1470 and pixel_x < 1502 then
                                DRAW_FONT_PIXEL(78, 1470, 550, pixel_x, pixel_y, hit_v); -- ]
                            end if;
                        end if;
                    end if;

                -- HELP
                elsif pixel_y >= 630 and pixel_y < 694 then

                    if pixel_x >= 760 and pixel_x < 805 then
                        idx_v := 7;        -- H
                        x_v   := 760;
                    elsif pixel_x >= 810 and pixel_x < 855 then
                        idx_v := 4;        -- E
                        x_v   := 810;
                    elsif pixel_x >= 860 and pixel_x < 905 then
                        idx_v := 11;       -- L
                        x_v   := 860;
                    elsif pixel_x >= 910 and pixel_x < 955 then
                        idx_v := 15;       -- P
                        x_v   := 910;
                    else
                        idx_v := IDX_SPACE;
                    end if;

                    if idx_v /= IDX_SPACE then
                        DRAW_FONT_PIXEL(idx_v, x_v, 630, pixel_x, pixel_y, hit_v);
                    end if;

                end if;

                end if; -- mode_page_draw
            -- GAME OVER

                        end if;
        end if;
        sel_valid_c <= hit_v;
        sel_manual_c <= manual_v;
        sel_go_c <= go_v;
        sel_paused_c <= paused_v;
    end process;

    sel_valid_o <= sel_valid_c;
    sel_manual_o <= sel_manual_c;
    sel_go_o <= sel_go_c;
    sel_dim_o <= sel_dim_c;
    sel_paused_o <= sel_paused_c;
    sel_idx_o <= sel_idx_c;
    sel_x_o <= sel_x_c;
    sel_y_o <= sel_y_c;
    sel_scale_o <= sel_scale_c;
end architecture Behavioral;

