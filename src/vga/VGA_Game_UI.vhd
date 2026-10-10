library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.FONT_PKG.all;

entity VGA_GAME_UI is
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
end entity VGA_GAME_UI;

architecture Behavioral of VGA_GAME_UI is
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
            if game_state_draw = STATE_PLAY then

                ------------------------------------------------
                -- SINGLE-PLAYER PLAYFIELD
                -- Gameplay graphics are supplied by VGA_Graphics.
                -- In SINGLE mode no score/player header text is drawn.
                ------------------------------------------------
                if ranked_mode_draw = '1' and game_mode_draw /= 0 then

                ------------------------------------------------
                -- PLAYER 1 LABEL
                ------------------------------------------------

                if pixel_y >= 55 and
                   pixel_y < 119 then

                    if pixel_x >= 80 and pixel_x < 125 then

                        idx_v := 15;       -- P
                        x_v   := 80;

                    elsif pixel_x >= 130 and pixel_x < 168 then

                        idx_v := 11;       -- L
                        x_v   := 130;

                    elsif pixel_x >= 173 and pixel_x < 218 then

                        idx_v := 0;        -- A
                        x_v   := 173;

                    elsif pixel_x >= 223 and pixel_x < 268 then

                        idx_v := 24;       -- Y
                        x_v   := 223;

                    elsif pixel_x >= 273 and pixel_x < 318 then

                        idx_v := 4;        -- E
                        x_v   := 273;

                    elsif pixel_x >= 323 and pixel_x < 368 then

                        idx_v := 17;       -- R
                        x_v   := 323;

                    elsif pixel_x >= 373 and pixel_x < 418 then

                        idx_v := 53;       -- 1
                        x_v   := 373;

                    else

                        idx_v := IDX_SPACE;

                    end if;


                    if idx_v /= IDX_SPACE then

                        DRAW_FONT_PIXEL(
                            idx_v,
                            x_v,
                            55,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    end if;


                    ------------------------------------------------
                    -- PLAYER 1 SCORE
                    ------------------------------------------------

                    if hit_v = '0' and
                       pixel_x >= 473 and
                       pixel_x < 518 then

                        DRAW_SCORE_DIGIT(
                            player1_score_draw,
                            473,
                            55,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    end if;


                    ------------------------------------------------
                    -- PLAYER 2 LABEL
                    ------------------------------------------------

                    if hit_v = '0' then

                        if pixel_x >= 1445 and pixel_x < 1490 then

                            idx_v := 15;       -- P
                            x_v   := 1445;

                        elsif pixel_x >= 1495 and pixel_x < 1533 then

                            idx_v := 11;       -- L
                            x_v   := 1495;

                        elsif pixel_x >= 1538 and pixel_x < 1583 then

                            idx_v := 0;        -- A
                            x_v   := 1538;

                        elsif pixel_x >= 1588 and pixel_x < 1633 then

                            idx_v := 24;       -- Y
                            x_v   := 1588;

                        elsif pixel_x >= 1638 and pixel_x < 1683 then

                            idx_v := 4;        -- E
                            x_v   := 1638;

                        elsif pixel_x >= 1688 and pixel_x < 1733 then

                            idx_v := 17;       -- R
                            x_v   := 1688;

                        elsif pixel_x >= 1738 and pixel_x < 1776 then

                            idx_v := 54;       -- 2
                            x_v   := 1738;

                        else

                            idx_v := IDX_SPACE;

                        end if;


                        if idx_v /= IDX_SPACE then

                            DRAW_FONT_PIXEL(
                                idx_v,
                                x_v,
                                55,
                                pixel_x,
                                pixel_y,
                                hit_v
                            );

                        end if;

                    end if;


                    ------------------------------------------------
                    -- PLAYER 2 SCORE
                    ------------------------------------------------

                    if hit_v = '0' and
                       pixel_x >= 1866 and
                       pixel_x < 1911 then

                        DRAW_SCORE_DIGIT(
                            player2_score_draw,
                            1866,
                            55,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    end if;

                end if;

                end if; -- ranked multiplayer scoreboard

                -- Ranked SINGLE: display the number of missed balls.
                -- Unranked play has no scoreboard or miss count on VGA.
                if ranked_mode_draw = '1' and game_mode_draw = 0 then
                    DRAW_CODE_TEXT(
                        (1,0,11,11,IDX_SPACE,12,8,18,18,4,3,IDX_SPACE,67),
                        80,55,60,pixel_x,pixel_y,hit_v
                    );
                    if player2_score_draw = 10 then
                        DRAW_FONT_PIXEL(53,870,55,pixel_x,pixel_y,hit_v);
                        DRAW_FONT_PIXEL(52,930,55,pixel_x,pixel_y,hit_v);
                    else
                        DRAW_SCORE_DIGIT(player2_score_draw,870,55,pixel_x,pixel_y,hit_v);
                    end if;
                end if;

            -- IDLE

                        elsif game_state_draw = STATE_OVER then


                ------------------------------------------------
                -- GAME OVER
                --
                -- Exact text:
                --
                --     Game Over
                --
                -- Scale = 3
                --
                -- IMPORTANT:
                -- Positions are deliberately non-overlapping.
                --
                -- Widths from actual FONT_PKG:
                --
                -- G = 45
                -- a = 56
                -- m = 56
                -- e = 56
                -- O = 45
                -- v = 48
                -- e = 56
                -- r = 48
                --
                -- At scale 3:
                --
                -- 135 + 168 + 168 + 168
                -- +135 +144 +168 +144
                -- = 1230 pixels
                --
                -- 7 gaps × 20 = 140
                --
                -- Total = 1370
                --
                -- Centered:
                -- (1920 - 1370) / 2 = 275
                ------------------------------------------------

                if pixel_y >= 404 and
                   pixel_y < 596 then


                    ------------------------------------------------
                    -- G
                    ------------------------------------------------

                    if pixel_x >= 275 and
                       pixel_x < 410 then

                        DRAW_SCALE3(
                            6,
                            275,
                            404,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );


                    ------------------------------------------------
                    -- a
                    ------------------------------------------------

                    elsif pixel_x >= 430 and
                          pixel_x < 598 then

                        DRAW_SCALE3(
                            26,
                            430,
                            404,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );


                    ------------------------------------------------
                    -- m
                    ------------------------------------------------

                    elsif pixel_x >= 618 and
                          pixel_x < 786 then

                        DRAW_SCALE3(
                            38,
                            618,
                            404,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );


                    ------------------------------------------------
                    -- e
                    ------------------------------------------------

                    elsif pixel_x >= 806 and
                          pixel_x < 974 then

                        DRAW_SCALE3(
                            30,
                            806,
                            404,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );


                    ------------------------------------------------
                    -- O
                    ------------------------------------------------

                    elsif pixel_x >= 994 and
                          pixel_x < 1129 then

                        DRAW_SCALE3(
                            14,
                            994,
                            404,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );


                    ------------------------------------------------
                    -- v
                    ------------------------------------------------

                    elsif pixel_x >= 1149 and
                          pixel_x < 1293 then

                        DRAW_SCALE3(
                            47,
                            1149,
                            404,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );


                    ------------------------------------------------
                    -- e
                    ------------------------------------------------

                    elsif pixel_x >= 1313 and
                          pixel_x < 1481 then

                        DRAW_SCALE3(
                            30,
                            1313,
                            404,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );


                    ------------------------------------------------
                    -- r
                    ------------------------------------------------

                    elsif pixel_x >= 1501 and
                          pixel_x < 1645 then

                        DRAW_SCALE3(
                            43,
                            1501,
                            404,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    end if;

                end if;


                ------------------------------------------------
                -- WINNER TEXT
                ------------------------------------------------

                if hit_v = '0' and
                   pixel_y >= 620 and
                   pixel_y < 684 then

                    if ranked_mode_draw = '1' and game_mode_draw = 0 then
                        -- SINGLE Ranked: keep the GAME OVER screen clean; do not
                        -- repeat the Ball Missed counter after the game has ended.
                        null;
                    else

                    ------------------------------------------------
                    -- MULTIPLAYER WINNER
                    ------------------------------------------------

                    if player1_score_draw >= 10 then


                        if pixel_x >= 523 and pixel_x < 568 then
                            idx_v := 15; x_v := 523;

                        elsif pixel_x >= 573 and pixel_x < 611 then
                            idx_v := 11; x_v := 573;

                        elsif pixel_x >= 616 and pixel_x < 661 then
                            idx_v := 0; x_v := 616;

                        elsif pixel_x >= 666 and pixel_x < 711 then
                            idx_v := 24; x_v := 666;

                        elsif pixel_x >= 716 and pixel_x < 761 then
                            idx_v := 4; x_v := 716;

                        elsif pixel_x >= 766 and pixel_x < 811 then
                            idx_v := 17; x_v := 766;

                        elsif pixel_x >= 816 and pixel_x < 861 then
                            idx_v := IDX_SPACE; x_v := 816;

                        elsif pixel_x >= 866 and pixel_x < 911 then
                            idx_v := 53; x_v := 866;

                        elsif pixel_x >= 916 and pixel_x < 961 then
                            idx_v := IDX_SPACE; x_v := 916;

                        elsif pixel_x >= 966 and pixel_x < 1004 then
                            idx_v := 8; x_v := 966;

                        elsif pixel_x >= 1009 and pixel_x < 1054 then
                            idx_v := 18; x_v := 1009;

                        elsif pixel_x >= 1059 and pixel_x < 1104 then
                            idx_v := IDX_SPACE; x_v := 1059;

                        elsif pixel_x >= 1109 and pixel_x < 1154 then
                            idx_v := 22; x_v := 1109;

                        elsif pixel_x >= 1159 and pixel_x < 1197 then
                            idx_v := 8; x_v := 1159;

                        elsif pixel_x >= 1202 and pixel_x < 1247 then
                            idx_v := 13; x_v := 1202;

                        elsif pixel_x >= 1252 and pixel_x < 1297 then
                            idx_v := 13; x_v := 1252;

                        elsif pixel_x >= 1302 and pixel_x < 1347 then
                            idx_v := 4; x_v := 1302;

                        elsif pixel_x >= 1352 and pixel_x < 1397 then
                            idx_v := 17; x_v := 1352;

                        else
                            idx_v := IDX_SPACE;
                        end if;


                    ------------------------------------------------
                    -- PLAYER 2 WINNER
                    ------------------------------------------------

                    else


                        if pixel_x >= 527 and pixel_x < 572 then
                            idx_v := 15; x_v := 527;

                        elsif pixel_x >= 577 and pixel_x < 615 then
                            idx_v := 11; x_v := 577;

                        elsif pixel_x >= 620 and pixel_x < 665 then
                            idx_v := 0; x_v := 620;

                        elsif pixel_x >= 670 and pixel_x < 715 then
                            idx_v := 24; x_v := 670;

                        elsif pixel_x >= 720 and pixel_x < 765 then
                            idx_v := 4; x_v := 720;

                        elsif pixel_x >= 770 and pixel_x < 815 then
                            idx_v := 17; x_v := 770;

                        elsif pixel_x >= 820 and pixel_x < 865 then
                            idx_v := IDX_SPACE; x_v := 820;

                        elsif pixel_x >= 870 and pixel_x < 908 then
                            idx_v := 54; x_v := 870;

                        elsif pixel_x >= 913 and pixel_x < 958 then
                            idx_v := IDX_SPACE; x_v := 913;

                        elsif pixel_x >= 963 and pixel_x < 1001 then
                            idx_v := 8; x_v := 963;

                        elsif pixel_x >= 1006 and pixel_x < 1051 then
                            idx_v := 18; x_v := 1006;

                        elsif pixel_x >= 1056 and pixel_x < 1101 then
                            idx_v := IDX_SPACE; x_v := 1056;

                        elsif pixel_x >= 1106 and pixel_x < 1151 then
                            idx_v := 22; x_v := 1106;

                        elsif pixel_x >= 1156 and pixel_x < 1194 then
                            idx_v := 8; x_v := 1156;

                        elsif pixel_x >= 1199 and pixel_x < 1244 then
                            idx_v := 13; x_v := 1199;

                        elsif pixel_x >= 1249 and pixel_x < 1294 then
                            idx_v := 13; x_v := 1249;

                        elsif pixel_x >= 1299 and pixel_x < 1344 then
                            idx_v := 4; x_v := 1299;

                        elsif pixel_x >= 1349 and pixel_x < 1394 then
                            idx_v := 17; x_v := 1349;

                        else
                            idx_v := IDX_SPACE;
                        end if;

                    end if;


                    if idx_v /= IDX_SPACE then

                        DRAW_FONT_PIXEL(
                            idx_v,
                            x_v,
                            620,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                    end if;
                    end if; -- ranked single vs multiplayer winner

                end if;

            -- COUNTDOWN


                        elsif game_state_draw >= STATE_COUNT3 and
                  game_state_draw <= STATE_GO then


                ------------------------------------------------
                -- 3
                ------------------------------------------------

                if game_state_draw = STATE_COUNT3 then


                    case text_scale is

                        when 6 =>
                            x_v := 825;

                        when 7 =>
                            x_v := 803;

                        when 8 =>
                            x_v := 780;

                        when 9 =>
                            x_v := 758;

                        when 10 =>
                            x_v := 735;

                        when others =>
                            x_v := 825;

                    end case;


                    y_v := CY - (32 * text_scale);


                    DRAW_SCALED_COUNTDOWN(
                        55,
                        x_v,
                        y_v,
                        text_scale,
                        pixel_x,
                        pixel_y,
                        hit_v
                    );


                ------------------------------------------------
                -- 2
                ------------------------------------------------

                elsif game_state_draw = STATE_COUNT2 then


                    case text_scale is

                        when 6 =>
                            x_v := 846;

                        when 7 =>
                            x_v := 827;

                        when 8 =>
                            x_v := 808;

                        when 9 =>
                            x_v := 789;

                        when 10 =>
                            x_v := 770;

                        when others =>
                            x_v := 846;

                    end case;


                    y_v := CY - (32 * text_scale);


                    DRAW_SCALED_COUNTDOWN(
                        54,
                        x_v,
                        y_v,
                        text_scale,
                        pixel_x,
                        pixel_y,
                        hit_v
                    );


                ------------------------------------------------
                -- 1
                ------------------------------------------------

                elsif game_state_draw = STATE_COUNT1 then


                    case text_scale is

                        when 6 =>
                            x_v := 825;

                        when 7 =>
                            x_v := 803;

                        when 8 =>
                            x_v := 780;

                        when 9 =>
                            x_v := 758;

                        when 10 =>
                            x_v := 735;

                        when others =>
                            x_v := 825;

                    end case;


                    y_v := CY - (32 * text_scale);


                    DRAW_SCALED_COUNTDOWN(
                        53,
                        x_v,
                        y_v,
                        text_scale,
                        pixel_x,
                        pixel_y,
                        hit_v
                    );
			 
                ------------------------------------------------
                -- GO!
                ------------------------------------------------

                else

                    if text_scale = 6 then

                        if pixel_x >= 603 and
                           pixel_x < 873 then

                            DRAW_SCALED_COUNTDOWN(
                                6,
                                603,
                                348,
                                6,
                                pixel_x,
                                pixel_y,
                                hit_v
                            );


                        elsif pixel_x >= 903 and
                              pixel_x < 1173 then

                            DRAW_SCALED_COUNTDOWN(
                                14,
                                903,
                                348,
                                6,
                                pixel_x,
                                pixel_y,
                                hit_v
                            );


                        elsif pixel_x >= 1203 and
                              pixel_x < 1317 then

                            DRAW_SCALED_COUNTDOWN(
                                63,
                                1203,
                                348,
                                6,
                                pixel_x,
                                pixel_y,
                                hit_v
                            );

                        end if;


                    elsif text_scale = 7 then

                        if pixel_x >= 543 and
                           pixel_x < 858 then

                            DRAW_SCALED_COUNTDOWN(
                                6,
                                543,
                                316,
                                7,
                                pixel_x,
                                pixel_y,
                                hit_v
                            );


                        elsif pixel_x >= 893 and
                              pixel_x < 1208 then

                            DRAW_SCALED_COUNTDOWN(
                                14,
                                893,
                                316,
                                7,
                                pixel_x,
                                pixel_y,
                                hit_v
                            );


                        elsif pixel_x >= 1243 and
                              pixel_x < 1376 then

                            DRAW_SCALED_COUNTDOWN(
                                63,
                                1243,
                                316,
                                7,
                                pixel_x,
                                pixel_y,
                                hit_v
                            );

                        end if;


                    elsif text_scale = 8 then

                        if pixel_x >= 484 and
                           pixel_x < 844 then

                            DRAW_SCALED_COUNTDOWN(
                                6,
                                484,
                                284,
                                8,
                                pixel_x,
                                pixel_y,
                                hit_v
                            );


                        elsif pixel_x >= 884 and
                              pixel_x < 1244 then

                            DRAW_SCALED_COUNTDOWN(
                                14,
                                884,
                                284,
                                8,
                                pixel_x,
                                pixel_y,
                                hit_v
                            );


                        elsif pixel_x >= 1284 and
                              pixel_x < 1436 then

                            DRAW_SCALED_COUNTDOWN(
                                63,
                                1284,
                                284,
                                8,
                                pixel_x,
                                pixel_y,
                                hit_v
                            );

                        end if;


                    elsif text_scale = 9 then

                        if pixel_x >= 425 and
                           pixel_x < 830 then

                            DRAW_SCALED_COUNTDOWN(
                                6,
                                425,
                                252,
                                9,
                                pixel_x,
                                pixel_y,
                                hit_v
                            );


                        elsif pixel_x >= 875 and
                              pixel_x < 1280 then

                            DRAW_SCALED_COUNTDOWN(
                                14,
                                875,
                                252,
                                9,
                                pixel_x,
                                pixel_y,
                                hit_v
                            );


                        elsif pixel_x >= 1325 and
                              pixel_x < 1496 then

                            DRAW_SCALED_COUNTDOWN(
                                63,
                                1325,
                                252,
                                9,
                                pixel_x,
                                pixel_y,
                                hit_v
                            );

                        end if;


                    else

                        if pixel_x >= 365 and
                           pixel_x < 815 then

                            DRAW_SCALED_COUNTDOWN(
                                6,
                                365,
                                220,
                                10,
                                pixel_x,
                                pixel_y,
                                hit_v
                            );


                        elsif pixel_x >= 865 and
                              pixel_x < 1315 then

                            DRAW_SCALED_COUNTDOWN(
                                14,
                                865,
                                220,
                                10,
                                pixel_x,
                                pixel_y,
                                hit_v
                            );


                        elsif pixel_x >= 1365 and
                              pixel_x < 1555 then

                            DRAW_SCALED_COUNTDOWN(
                                63,
                                1365,
                                220,
                                10,
                                pixel_x,
                                pixel_y,
                                hit_v
                            );

                        end if;

                    end if;
		


                    ------------------------------------------------
                    -- GO! colour flag
                    ------------------------------------------------

                    if hit_v = '1' then
                        go_v := '1';
                    end if;

                end if;
					 
					------------------------------------------------
					-- PAUSED
					------------------------------------------------

					            elsif game_state_draw = STATE_PAUSED then

                        ------------------------------------------------
                        -- PAUSED branch uses the same text pipeline as the
                        -- rest of the UI, with explicit character codes.
                        ------------------------------------------------
                        DRAW_CODE_TEXT(
                            (15,0,20,18,4,3),
                            752,
                            500,
                            64,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );

                        if hit_v = '1' then
                            paused_v := '1';
                        end if;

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

