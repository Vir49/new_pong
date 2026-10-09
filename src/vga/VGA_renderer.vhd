library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.FONT_PKG.all;

entity VGA_Renderer is
port(
    clk           : in std_logic;
    reset_n       : in std_logic;

    game_state      : in integer range 0 to 9;
    menu_selection  : in integer range 0 to 4;
    sound_enable    : in std_logic;
    animation_enable: in std_logic;

    game_mode             : in integer range 0 to 2;
    mode_page             : in std_logic;
    mode_cursor           : in integer range 0 to 4;
    mode_selection        : in integer range 0 to 1;
    multiplayer_selection : in integer range 0 to 1;
    computer_difficulty    : in integer range 0 to 2;

    player1_score : in integer range 0 to 10;
    player2_score : in integer range 0 to 10;

    pixel_x       : in integer range 0 to 1919;
    pixel_y       : in integer range 0 to 1079;

    display_on    : in std_logic;
    frame_tick    : in std_logic;

    text_hit      : out std_logic;
    go_hit        : out std_logic;
    paused_hit    : out std_logic;
    dim_text_hit  : out std_logic
);
end entity VGA_Renderer;


architecture Behavioral of VGA_Renderer is

    constant CX : integer := 960;
    constant CY : integer := 540;

    constant IDX_SPACE : integer := 62;
    constant IDX_EXCL  : integer := 63;
    constant IDX_AMP   : integer := 81;

    constant STATE_COUNT3 : integer := 1;
    constant STATE_COUNT2 : integer := 2;
    constant STATE_COUNT1 : integer := 3;
    constant STATE_GO     : integer := 4;
    constant STATE_PLAY   : integer := 5;
    constant STATE_IDLE   : integer := 6;
    constant STATE_OVER   : integer := 7;
    constant STATE_INTRO  : integer := 8;
	 constant STATE_PAUSED : integer := 9;

    signal zoom_size  : integer range 80 to 300 := 160;
    signal zoom_dir   : std_logic := '1';
    signal prev_state : integer range 0 to 9 := 0;
    signal text_scale : integer range 6 to 10 := 6;

    -- Frame-latched UI state/score inputs keep the pipelined pixel path
    -- spatially stable for the complete frame.
    signal game_state_draw    : integer range 0 to 9  := STATE_IDLE;
    signal menu_selection_draw  : integer range 0 to 4  := 0;
    signal sound_enable_draw     : std_logic := '1';
    signal animation_enable_draw : std_logic := '1';
    signal game_mode_draw             : integer range 0 to 2 := 0;
    signal mode_page_draw             : std_logic := '0';
    signal mode_cursor_draw           : integer range 0 to 4 := 0;
    signal mode_selection_draw        : integer range 0 to 1 := 0;
    signal multiplayer_selection_draw : integer range 0 to 1 := 1;
    signal computer_difficulty_draw    : integer range 0 to 2 := 0;
    signal player1_score_draw : integer range 0 to 10 := 0;
    signal player2_score_draw : integer range 0 to 10 := 0;

    -- Stage 1: character/region selection.  These signals are driven by the
    -- existing full renderer state machine, but no font row data is touched here.
    signal sel_valid_c  : std_logic := '0';
    signal sel_manual_c : std_logic := '0';
    signal sel_go_c     : std_logic := '0';
    signal sel_dim_c    : std_logic := '0';
	 signal sel_paused_c : std_logic := '0';
    signal sel_idx_c    : integer range 0 to 81 := IDX_SPACE;
    signal sel_x_c      : integer range 0 to 1919 := 0;
    signal sel_y_c      : integer range 0 to 1079 := 0;
    signal sel_scale_c  : integer range 0 to 10 := 1;

    signal sel_valid_r  : std_logic := '0';
    signal sel_manual_r : std_logic := '0';
    signal sel_go_r     : std_logic := '0';
    signal sel_dim_r    : std_logic := '0';
	 signal sel_paused_r : std_logic := '0';
    signal sel_idx_r    : integer range 0 to 81 := IDX_SPACE;
    signal sel_x_r      : integer range 0 to 1919 := 0;
    signal sel_y_r      : integer range 0 to 1079 := 0;
    signal sel_scale_r  : integer range 0 to 10 := 1;
    signal sel_px_r     : integer range 0 to 1919 := 0;
    signal sel_py_r     : integer range 0 to 1079 := 0;

    -- Compact synchronous font ROM.  FONT_PKG itself is NOT modified.
    constant FONT_COUNT : integer := 82;
    constant FONT_ROWS  : integer := 64;
    constant FONT_W     : integer := 56;
    constant FONT_DEPTH : integer := FONT_COUNT * FONT_ROWS;

    type FONT_ROM_T is array (0 to FONT_DEPTH-1) of std_logic_vector(FONT_W-1 downto 0);

    function PACK_ROW(R : SPAN_RECORD) return std_logic_vector is
        variable B : std_logic_vector(FONT_W-1 downto 0) := (others => '0');
    begin
        for X in 0 to FONT_W-1 loop
            if (R.left1 >= 0 and X >= R.left1 and X <= R.right1) or
               (R.left2 >= 0 and X >= R.left2 and X <= R.right2) or
               (R.left3 >= 0 and X >= R.left3 and X <= R.right3) or
               (R.left4 >= 0 and X >= R.left4 and X <= R.right4) then
                B(X) := '1';
            end if;
        end loop;
        return B;
    end function;

    constant AMP_SPANS : LETTER_LUT :=
    (
        (-1,-1,-1,-1,-1,-1,-1,-1),
        (-1,-1,-1,-1,-1,-1,-1,-1),
        (-1,-1,-1,-1,-1,-1,-1,-1),
        (-1,-1,-1,-1,-1,-1,-1,-1),
        (-1,-1,-1,-1,-1,-1,-1,-1),
        (-1,-1,-1,-1,-1,-1,-1,-1),
        (14,31,-1,-1,-1,-1,-1,-1),
        (10,35,-1,-1,-1,-1,-1,-1),
        (7,19,26,38,-1,-1,-1,-1),
        (6,19,26,39,-1,-1,-1,-1),
        (6,18,27,39,-1,-1,-1,-1),
        (7,18,27,38,-1,-1,-1,-1),
        (7,18,27,38,-1,-1,-1,-1),
        (7,18,27,38,-1,-1,-1,-1),
        (8,18,27,37,-1,-1,-1,-1),
        (9,18,27,36,-1,-1,-1,-1),
        (10,18,27,35,-1,-1,-1,-1),
        (11,19,26,34,-1,-1,-1,-1),
        (12,20,25,33,-1,-1,-1,-1),
        (13,21,24,32,-1,-1,-1,-1),
        (14,22,23,31,-1,-1,-1,-1),
        (15,22,23,30,-1,-1,-1,-1),
        (15,21,24,30,-1,-1,-1,-1),
        (14,20,25,31,-1,-1,-1,-1),
        (13,19,26,32,-1,-1,-1,-1),
        (12,18,27,33,-1,-1,-1,-1),
        (11,17,28,34,-1,-1,-1,-1),
        (10,16,29,35,-1,-1,-1,-1),
        (9,15,30,36,-1,-1,-1,-1),
        (8,14,31,37,-1,-1,-1,-1),
        (7,13,32,38,-1,-1,-1,-1),
        (6,12,33,39,-1,-1,-1,-1),
        (5,12,33,40,-1,-1,-1,-1),
        (5,12,33,40,-1,-1,-1,-1),
        (5,13,32,40,-1,-1,-1,-1),
        (6,14,31,39,-1,-1,-1,-1),
        (7,15,30,38,-1,-1,-1,-1),
        (8,16,29,37,-1,-1,-1,-1),
        (9,17,28,36,-1,-1,-1,-1),
        (10,18,27,35,-1,-1,-1,-1),
        (11,19,26,34,-1,-1,-1,-1),
        (12,20,25,33,-1,-1,-1,-1),
        (13,21,24,32,-1,-1,-1,-1),
        (14,22,23,31,-1,-1,-1,-1),
        (14,23,32,38,-1,-1,-1,-1),
        (13,24,31,39,-1,-1,-1,-1),
        (12,25,30,40,-1,-1,-1,-1),
        (11,26,29,41,-1,-1,-1,-1),
        (10,27,28,42,-1,-1,-1,-1),
        (9,28,-1,-1,-1,-1,-1,-1),
        (8,29,-1,-1,-1,-1,-1,-1),
        (7,30,-1,-1,-1,-1,-1,-1),
        (6,31,-1,-1,-1,-1,-1,-1),
        (7,32,-1,-1,-1,-1,-1,-1),
        (-1,-1,-1,-1,-1,-1,-1,-1),
        (-1,-1,-1,-1,-1,-1,-1,-1),
        (-1,-1,-1,-1,-1,-1,-1,-1),
        (-1,-1,-1,-1,-1,-1,-1,-1),
        (-1,-1,-1,-1,-1,-1,-1,-1),
        (-1,-1,-1,-1,-1,-1,-1,-1),
        (-1,-1,-1,-1,-1,-1,-1,-1),
        (-1,-1,-1,-1,-1,-1,-1,-1),
        (-1,-1,-1,-1,-1,-1,-1,-1),
        (-1,-1,-1,-1,-1,-1,-1,-1)
    );

    function BUILD_FONT_ROM return FONT_ROM_T is
        variable M : FONT_ROM_T := (others => (others => '0'));
    begin
        -- Keep the original FONT_PKG as the single source of truth for 0..80.
        for C in 0 to 80 loop
            for Y in 0 to FONT_ROWS-1 loop
                M(C*FONT_ROWS + Y) := PACK_ROW(FONT(C)(Y));
            end loop;
        end loop;

        -- The ampersand is local because the original FONT_PKG used by the
        -- current project is indexed 0..80.  This avoids FONT(81) entirely.
        for Y in 0 to FONT_ROWS-1 loop
            M(81*FONT_ROWS + Y) := PACK_ROW(AMP_SPANS(Y));
        end loop;
        return M;
    end function;

    constant FONT_ROM_INIT : FONT_ROM_T := BUILD_FONT_ROM;
    signal FONT_ROM : FONT_ROM_T := FONT_ROM_INIT;

    attribute ramstyle : string;
    attribute ramstyle of FONT_ROM : signal is "M10K";

    signal font_addr_c : integer range 0 to FONT_DEPTH-1 := 0;
    signal font_bit_c  : integer range 0 to FONT_W-1 := 0;
    signal font_valid_c : std_logic := '0';

    signal font_row_r : std_logic_vector(FONT_W-1 downto 0) := (others => '0');
    signal font_bit_r : integer range 0 to FONT_W-1 := 0;
    signal font_valid_r : std_logic := '0';

    function SCALE_DIV(N : integer; S : integer) return integer is
        variable U : unsigned(19 downto 0);
    begin
        if N <= 0 then
            return 0;
        end if;

        case S is
            when 1 =>
                return N;
            when 2 =>
                return N / 2;
            when 3 =>
                U := to_unsigned(N * 683, 20);
                return to_integer(shift_right(U, 11));
            when 6 =>
                U := to_unsigned(N * 683, 20);
                return to_integer(shift_right(U, 12));
            when 7 =>
                U := to_unsigned(N * 293, 20);
                return to_integer(shift_right(U, 11));
            when 8 =>
                U := to_unsigned(N, 20);
                return to_integer(shift_right(U, 3));
            when 9 =>
                U := to_unsigned(N * 911, 20);
                return to_integer(shift_right(U, 13));
            when 10 =>
                U := to_unsigned(N * 205, 20);
                return to_integer(shift_right(U, 11));
            when others =>
                return N;
        end case;
    end function;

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
    ------------------------------------------------------------
    -- FRAME-LATCHED UI INPUTS
    ------------------------------------------------------------

    process(clk, reset_n)
    begin
        if reset_n = '0' then
            game_state_draw     <= STATE_IDLE;
            menu_selection_draw  <= 0;
            sound_enable_draw     <= '1';
            animation_enable_draw <= '1';
            game_mode_draw        <= 0;
            mode_page_draw        <= '0';
            mode_cursor_draw      <= 0;
            mode_selection_draw   <= 0;
            multiplayer_selection_draw <= 1;
            computer_difficulty_draw    <= 0;
            player1_score_draw   <= 0;
            player2_score_draw  <= 0;
        elsif rising_edge(clk) then
            if frame_tick = '1' then
                game_state_draw     <= game_state;
                menu_selection_draw  <= menu_selection;
                sound_enable_draw     <= sound_enable;
                animation_enable_draw <= animation_enable;
                game_mode_draw        <= game_mode;
                mode_page_draw        <= mode_page;
                mode_cursor_draw      <= mode_cursor;
                mode_selection_draw   <= mode_selection;
                multiplayer_selection_draw <= multiplayer_selection;
                computer_difficulty_draw    <= computer_difficulty;
                player1_score_draw   <= player1_score;
                player2_score_draw  <= player2_score;
            end if;
        end if;
    end process;


    ------------------------------------------------------------
    -- ZOOM ANIMATION
    --
    -- Runs only on frame_tick.
    -- Not part of the pixel combinational path.
    ------------------------------------------------------------

    process(clk, reset_n)
    begin

        if reset_n = '0' then

            zoom_size  <= 160;
            zoom_dir   <= '1';
            prev_state <= 0;

        elsif rising_edge(clk) then

            if frame_tick = '1' then

                if game_state_draw /= prev_state then

                    zoom_size <= 160;
                    zoom_dir  <= '1';


                elsif animation_enable_draw = '1' and
                      game_state_draw >= STATE_COUNT3 and
                      game_state_draw <= STATE_GO then


                    if zoom_dir = '1' then

                        if zoom_size < 260 then

                            zoom_size <= zoom_size + 4;

                        else

                            zoom_dir <= '0';

                        end if;


                    else

                        if zoom_size > 160 then

                            zoom_size <= zoom_size - 4;

                        else

                            zoom_dir <= '1';

                        end if;

                    end if;


                else

                    zoom_size <= 160;

                end if;


                prev_state <= game_state_draw;

            end if;

        end if;

    end process;


    ------------------------------------------------------------
    -- CONVERT ZOOM SIZE TO ONE OF FIVE FIXED SCALES
    ------------------------------------------------------------

    process(zoom_size)
    begin

        if zoom_size < 180 then

            text_scale <= 6;

        elsif zoom_size < 200 then

            text_scale <= 7;

        elsif zoom_size < 220 then

            text_scale <= 8;

        elsif zoom_size < 240 then

            text_scale <= 9;

        else

            text_scale <= 10;

        end if;

    end process;


    ------------------------------------------------------------
    -- MAIN RENDERER
    ------------------------------------------------------------



    process(
        display_on,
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
        player1_score_draw,
        player2_score_draw,
        pixel_x,
        pixel_y,
        text_scale
    )

        variable hit_v     : std_logic;
        variable go_v      : std_logic;
        variable manual_v  : std_logic;
		  variable paused_v  : std_logic;

        variable idx_v : integer;
        variable x_v   : integer;
        variable y_v   : integer;

    begin

        hit_v := '0';
        go_v  := '0';
        manual_v := '0';
		  paused_v := '0';

        sel_valid_c  <= '0';
        sel_idx_c    <= IDX_SPACE;
        sel_x_c      <= 0;
        sel_y_c      <= 0;
        sel_scale_c  <= 1;
        sel_manual_c <= '0';
        sel_go_c     <= '0';
		  sel_paused_c <= '0';
        sel_dim_c    <= '0';

        idx_v := IDX_SPACE;
        x_v   := 0;
        y_v   := 0;


        if display_on = '1' then
            ------------------------------------------------------------
            -- INTRO
            --
            --                 Pong Game
            --          Designed & Developed
            --                  by
            --          Virochan R. Deshmukh
            --
            -- Compact centered layout.
            -- Uses ONLY existing DRAW_SCALE3 and DRAW_FONT_PIXEL.
            ------------------------------------------------------------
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

            elsif game_state_draw = STATE_PLAY then

                ------------------------------------------------
                -- SINGLE-PLAYER PLAYFIELD
                -- Gameplay graphics are supplied by VGA_Graphics.
                -- In SINGLE mode no score/player header text is drawn.
                ------------------------------------------------
                if game_mode_draw /= 0 then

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

                end if; -- game_mode_draw /= 0

            -- IDLE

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

                    -- SINGLE
                    if mode_selection_draw = 0 then
                        DRAW_CODE_TEXT(
                            (77,23,78,IDX_SPACE,18,8,13,6,11,4),
                            420,330,54,pixel_x,pixel_y,hit_v
                        );
                    else
                        DRAW_CODE_TEXT(
                            (77,IDX_SPACE,78,IDX_SPACE,18,8,13,6,11,4),
                            420,330,54,pixel_x,pixel_y,hit_v
                        );
                    end if;

                    -- MULTIPLAYER
                    if mode_selection_draw = 1 then
                        DRAW_CODE_TEXT(
                            (77,23,78,IDX_SPACE,12,20,11,19,8,15,11,0,24,4,17),
                            420,410,54,pixel_x,pixel_y,hit_v
                        );
                    else
                        DRAW_CODE_TEXT(
                            (77,IDX_SPACE,78,IDX_SPACE,12,20,11,19,8,15,11,0,24,4,17),
                            420,410,54,pixel_x,pixel_y,hit_v
                        );
                    end if;

                    -- MULTIPLAYER TYPE
                    if mode_selection_draw = 0 then
                        DRAW_CODE_TEXT_DIMMED(
                            (12,20,11,19,8,15,11,0,24,4,17,IDX_SPACE,19,24,15,4),
                            420,530,50,pixel_x,pixel_y,hit_v
                        );
                    else
                        DRAW_CODE_TEXT(
                            (12,20,11,19,8,15,11,0,24,4,17,IDX_SPACE,19,24,15,4),
                            420,530,50,pixel_x,pixel_y,hit_v
                        );
                    end if;

                    -- VS PLAYER: the selected subtype X is drawn inside the
                    -- dedicated leading brackets, exactly like [X] MULTIPLAYER.
                    if mode_selection_draw = 0 then
                        DRAW_CODE_TEXT_DIMMED(
                            (77,IDX_SPACE,78,IDX_SPACE,21,18,IDX_SPACE,15,11,0,24,4,17),
                            420,620,60,pixel_x,pixel_y,hit_v
                        );
                    elsif multiplayer_selection_draw = 1 then
                        DRAW_CODE_TEXT(
                            (77,23,78,IDX_SPACE,21,18,IDX_SPACE,15,11,0,24,4,17),
                            420,620,60,pixel_x,pixel_y,hit_v
                        );
                    else
                        DRAW_CODE_TEXT(
                            (77,IDX_SPACE,78,IDX_SPACE,21,18,IDX_SPACE,15,11,0,24,4,17),
                            420,620,60,pixel_x,pixel_y,hit_v
                        );
                    end if;

                    -- VS COMPUTER: selected marker goes inside the leading
                    -- brackets. Difficulty is a separate trailing [E]/[M]/[H].
                    if mode_selection_draw = 0 then
                        DRAW_CODE_TEXT_DIMMED(
                            (77,IDX_SPACE,78,IDX_SPACE,21,18,IDX_SPACE,2,14,12,15,20,19,4,17),
                            420,700,60,pixel_x,pixel_y,hit_v
                        );
                    elsif multiplayer_selection_draw = 0 then
                        DRAW_CODE_TEXT(
                            (77,23,78,IDX_SPACE,21,18,IDX_SPACE,2,14,12,15,20,19,4,17),
                            420,700,60,pixel_x,pixel_y,hit_v
                        );
                    else
                        DRAW_CODE_TEXT(
                            (77,IDX_SPACE,78,IDX_SPACE,21,18,IDX_SPACE,2,14,12,15,20,19,4,17),
                            420,700,60,pixel_x,pixel_y,hit_v
                        );
                    end if;

                    -- VS COMPUTER difficulty is rendered with the same normal
                    -- glyph size/spacing as [X] and the other menu text.
                    -- [E] = EASY, [M] = MEDIUM, [H] = HARD.
                    -- The hint belongs only to the multiplayer subtype page.
                    if mode_selection_draw = 1 and
                       (multiplayer_selection_draw = 0 or mode_cursor_draw = 3) then
                        if computer_difficulty_draw = 0 then
                            DRAW_CODE_TEXT((77,4,78),1360,700,60,pixel_x,pixel_y,hit_v);
                        elsif computer_difficulty_draw = 1 then
                            DRAW_CODE_TEXT((77,12,78),1360,700,60,pixel_x,pixel_y,hit_v);
                        else
                            DRAW_CODE_TEXT((77,7,78),1360,700,60,pixel_x,pixel_y,hit_v);
                        end if;
                    end if;

                    -- APPLY centred on the 1920-pixel display.
                    DRAW_CODE_TEXT(
                        (77,IDX_SPACE,0,15,15,11,24,IDX_SPACE,78),
                        690,820,60,pixel_x,pixel_y,hit_v
                    );

                    -- KEY1 cursor.
                    if mode_cursor_draw = 0 then
                        DRAW_FONT_PIXEL(80,350,330,pixel_x,pixel_y,hit_v);
                    elsif mode_cursor_draw = 1 then
                        DRAW_FONT_PIXEL(80,350,410,pixel_x,pixel_y,hit_v);
                    elsif mode_cursor_draw = 2 then
                        DRAW_FONT_PIXEL(80,350,620,pixel_x,pixel_y,hit_v);
                    elsif mode_cursor_draw = 3 then
                        DRAW_FONT_PIXEL(80,350,700,pixel_x,pixel_y,hit_v);
                    else
                        DRAW_FONT_PIXEL(80,620,820,pixel_x,pixel_y,hit_v);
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
                   pixel_y >= 270 and pixel_y < 334 and
                   pixel_x >= 700 and pixel_x < 732 then

                    DRAW_FONT_PIXEL(
                        80,
                        700,
                        270,
                        pixel_x,
                        pixel_y,
                        hit_v
                    );

                elsif menu_selection_draw = 1 and
                      pixel_y >= 350 and pixel_y < 414 and
                      pixel_x >= 700 and pixel_x < 732 then

                    DRAW_FONT_PIXEL(
                        80,
                        700,
                        350,
                        pixel_x,
                        pixel_y,
                        hit_v
                    );

                elsif menu_selection_draw = 2 and
                      pixel_y >= 430 and pixel_y < 494 and
                      pixel_x >= 700 and pixel_x < 732 then

                    DRAW_FONT_PIXEL(
                        80,
                        700,
                        430,
                        pixel_x,
                        pixel_y,
                        hit_v
                    );

                elsif menu_selection_draw = 3 and
                      pixel_y >= 510 and pixel_y < 574 and
                      pixel_x >= 700 and pixel_x < 732 then

                    DRAW_FONT_PIXEL(
                        80,
                        700,
                        510,
                        pixel_x,
                        pixel_y,
                        hit_v
                    );

                elsif menu_selection_draw = 4 and
                      pixel_y >= 590 and pixel_y < 654 and
                      pixel_x >= 700 and pixel_x < 732 then

                    DRAW_FONT_PIXEL(
                        80,
                        700,
                        590,
                        pixel_x,
                        pixel_y,
                        hit_v
                    );

                elsif pixel_y >= 80 and
                      pixel_y < 144 then

                    -- Main Menu title: PONG GAME.
                    DRAW_CODE_TEXT(
                        (15,14,13,6,IDX_SPACE,6,0,12,4),
                        760,
                        80,
                        60,
                        pixel_x,
                        pixel_y,
                        hit_v
                    );

                elsif pixel_y >= 180 and
                   pixel_y < 244 then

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
                            180,
                            pixel_x,
                            pixel_y,
                            hit_v
                        );
                    end if;

                -- > START
                elsif pixel_y >= 270 and pixel_y < 334 then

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
                        DRAW_FONT_PIXEL(idx_v, x_v, 270, pixel_x, pixel_y, hit_v);
                    end if;

                -- MODE
                elsif pixel_y >= 350 and pixel_y < 414 then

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
                        DRAW_FONT_PIXEL(idx_v, x_v, 350, pixel_x, pixel_y, hit_v);
                    end if;

                -- SOUND
                elsif pixel_y >= 430 and pixel_y < 494 then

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
                        DRAW_FONT_PIXEL(idx_v, x_v, 430, pixel_x, pixel_y, hit_v);
                    end if;

                    -- SOUND SUBMENU STATE
                    -- The ON/OFF value is shown only while SOUND is selected.
                    -- It is deliberately separated from the SOUND label.
                    if menu_selection_draw = 2 then
                        if sound_enable_draw = '1' then
                            if pixel_x >= 1280 and pixel_x < 1318 then
                                DRAW_FONT_PIXEL(77, 1280, 430, pixel_x, pixel_y, hit_v); -- [
                            elsif pixel_x >= 1320 and pixel_x < 1365 then
                                DRAW_FONT_PIXEL(14, 1320, 430, pixel_x, pixel_y, hit_v); -- O
                            elsif pixel_x >= 1370 and pixel_x < 1415 then
                                DRAW_FONT_PIXEL(13, 1370, 430, pixel_x, pixel_y, hit_v); -- N
                            elsif pixel_x >= 1420 and pixel_x < 1452 then
                                DRAW_FONT_PIXEL(78, 1420, 430, pixel_x, pixel_y, hit_v); -- ]
                            end if;
                        else
                            if pixel_x >= 1280 and pixel_x < 1318 then
                                DRAW_FONT_PIXEL(77, 1280, 430, pixel_x, pixel_y, hit_v); -- [
                            elsif pixel_x >= 1320 and pixel_x < 1365 then
                                DRAW_FONT_PIXEL(14, 1320, 430, pixel_x, pixel_y, hit_v); -- O
                            elsif pixel_x >= 1370 and pixel_x < 1415 then
                                DRAW_FONT_PIXEL(5, 1370, 430, pixel_x, pixel_y, hit_v); -- F
                            elsif pixel_x >= 1420 and pixel_x < 1465 then
                                DRAW_FONT_PIXEL(5, 1420, 430, pixel_x, pixel_y, hit_v); -- F
                            elsif pixel_x >= 1470 and pixel_x < 1502 then
                                DRAW_FONT_PIXEL(78, 1470, 430, pixel_x, pixel_y, hit_v); -- ]
                            end if;
                        end if;
                    end if;

                -- ANIMATION
                elsif pixel_y >= 510 and pixel_y < 574 then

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
                        DRAW_FONT_PIXEL(idx_v, x_v, 510, pixel_x, pixel_y, hit_v);
                    end if;

                    -- ANIMATION SUBMENU STATE
                    -- The ON/OFF value is shown only while ANIMATION is selected.
                    -- It uses the same indented submenu column as SOUND.
                    if menu_selection_draw = 3 then
                        if animation_enable_draw = '1' then
                            if pixel_x >= 1280 and pixel_x < 1318 then
                                DRAW_FONT_PIXEL(77, 1280, 510, pixel_x, pixel_y, hit_v); -- [
                            elsif pixel_x >= 1320 and pixel_x < 1365 then
                                DRAW_FONT_PIXEL(14, 1320, 510, pixel_x, pixel_y, hit_v); -- O
                            elsif pixel_x >= 1370 and pixel_x < 1415 then
                                DRAW_FONT_PIXEL(13, 1370, 510, pixel_x, pixel_y, hit_v); -- N
                            elsif pixel_x >= 1420 and pixel_x < 1452 then
                                DRAW_FONT_PIXEL(78, 1420, 510, pixel_x, pixel_y, hit_v); -- ]
                            end if;
                        else
                            if pixel_x >= 1280 and pixel_x < 1318 then
                                DRAW_FONT_PIXEL(77, 1280, 510, pixel_x, pixel_y, hit_v); -- [
                            elsif pixel_x >= 1320 and pixel_x < 1365 then
                                DRAW_FONT_PIXEL(14, 1320, 510, pixel_x, pixel_y, hit_v); -- O
                            elsif pixel_x >= 1370 and pixel_x < 1415 then
                                DRAW_FONT_PIXEL(5, 1370, 510, pixel_x, pixel_y, hit_v); -- F
                            elsif pixel_x >= 1420 and pixel_x < 1465 then
                                DRAW_FONT_PIXEL(5, 1420, 510, pixel_x, pixel_y, hit_v); -- F
                            elsif pixel_x >= 1470 and pixel_x < 1502 then
                                DRAW_FONT_PIXEL(78, 1470, 510, pixel_x, pixel_y, hit_v); -- ]
                            end if;
                        end if;
                    end if;

                -- HELP
                elsif pixel_y >= 590 and pixel_y < 654 then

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
                        DRAW_FONT_PIXEL(idx_v, x_v, 590, pixel_x, pixel_y, hit_v);
                    end if;

                end if;

                end if; -- mode_page_draw
            -- GAME OVER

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


                    ------------------------------------------------
                    -- PLAYER 1 WINNER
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


        ------------------------------------------------------------
        -- SELECTION-STAGE OUTPUTS
        ------------------------------------------------------------

        sel_valid_c  <= hit_v;
        sel_manual_c <= manual_v;
        sel_go_c     <= go_v;
		  sel_paused_c <= paused_v;

    end process;

    ------------------------------------------------------------
    -- STAGE 2: REGISTER THE SELECTED CHARACTER/REGION
    ------------------------------------------------------------

    process(clk)
    begin
        if rising_edge(clk) then
            sel_valid_r  <= sel_valid_c;
            sel_manual_r <= sel_manual_c;
            sel_go_r     <= sel_go_c;
				sel_paused_r <= sel_paused_c;
            sel_dim_r    <= sel_dim_c;
            sel_idx_r    <= sel_idx_c;
            sel_x_r      <= sel_x_c;
            sel_y_r      <= sel_y_c;
            sel_scale_r  <= sel_scale_c;
            sel_px_r     <= pixel_x;
            sel_py_r     <= pixel_y;
        end if;
    end process;


    ------------------------------------------------------------
    -- STAGE 3: FONT ADDRESS / BIT POSITION
    ------------------------------------------------------------

    process(
        sel_valid_r,
        sel_idx_r,
        sel_x_r,
        sel_y_r,
        sel_scale_r,
        sel_px_r,
        sel_py_r
    )
        variable lx : integer;
        variable ly : integer;
        variable dx : integer;
        variable dy : integer;
    begin
        font_addr_c  <= 0;
        font_bit_c   <= 0;
        font_valid_c <= '0';

        if sel_valid_r = '1' then
            dx := sel_px_r - sel_x_r;
            dy := sel_py_r - sel_y_r;

            if dx >= 0 and dy >= 0 then
                lx := SCALE_DIV(dx, sel_scale_r);
                ly := SCALE_DIV(dy, sel_scale_r);

                if lx >= 0 and lx < FONT_W and
                   ly >= 0 and ly < FONT_ROWS then
                    font_addr_c  <= sel_idx_r * FONT_ROWS + ly;
                    font_bit_c   <= lx;
                    font_valid_c <= '1';
                end if;
            end if;
        end if;
    end process;


    ------------------------------------------------------------
    -- STAGE 4: SYNCHRONOUS FONT ROM READ
    ------------------------------------------------------------

    process(clk)
    begin
        if rising_edge(clk) then
            font_bit_r   <= font_bit_c;
            font_valid_r <= font_valid_c;
            font_row_r   <= FONT_ROM(font_addr_c);
        end if;
    end process;


    ------------------------------------------------------------
    -- FINAL TEXT PIXEL
    ------------------------------------------------------------

    text_hit <=
        '1' when (sel_manual_r = '1') or
                   (font_valid_r = '1' and font_row_r(font_bit_r) = '1')
        else '0';

    go_hit <=
        '1' when sel_go_r = '1' and
                   ((sel_manual_r = '1') or
                    (font_valid_r = '1' and font_row_r(font_bit_r) = '1'))
        else '0';
	 
	 paused_hit <=
    '1' when sel_paused_r = '1' and
               ((sel_manual_r = '1') or
                (font_valid_r = '1' and font_row_r(font_bit_r) = '1'))
    else '0';


    dim_text_hit <=
        '1' when sel_dim_r = '1' and
                   ((sel_manual_r = '1') or
                    (font_valid_r = '1' and font_row_r(font_bit_r) = '1'))
        else '0';


end architecture Behavioral;