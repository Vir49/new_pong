library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.FONT_PKG.all;

entity VGA_TEXT_RENDERER is
    port (
        clk          : in std_logic;
        pixel_x      : in integer range 0 to 1919;
        pixel_y      : in integer range 0 to 1079;
        sel_valid_i  : in std_logic;
        sel_manual_i : in std_logic;
        sel_go_i     : in std_logic;
        sel_dim_i    : in std_logic;
        sel_paused_i : in std_logic;
        sel_idx_i    : in integer range 0 to 81;
        sel_x_i      : in integer range 0 to 1919;
        sel_y_i      : in integer range 0 to 1079;
        sel_scale_i  : in integer range 0 to 10;
        text_hit     : out std_logic;
        -- Character-cell mask has the same latency as text_hit. This keeps
        -- the subtle background scanline out of empty rows below glyph ink.
        text_area_hit : out std_logic;
        go_hit       : out std_logic;
        paused_hit   : out std_logic;
        dim_text_hit : out std_logic
    );
end entity VGA_TEXT_RENDERER;

architecture Pipeline of VGA_TEXT_RENDERER is
    -- Compact synchronous font ROM.  FONT_PKG itself is NOT modified.
    constant FONT_COUNT : integer := 82;
    -- FONT_PKG glyph index used for a blank character (shared by VGA_MENU_UI).
    constant IDX_SPACE  : integer := 62;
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

    -- Flags must have the same latency as the synchronous font-ROM result.
    -- Without this stage, flags for pixel N were combined with glyph data for
    -- pixel N-1, producing one-pixel streaks at some text edges.
    signal sel_area_r2   : std_logic := '0';
    signal sel_manual_r2 : std_logic := '0';
    signal sel_go_r2     : std_logic := '0';
    signal sel_dim_r2    : std_logic := '0';
    signal sel_paused_r2 : std_logic := '0';

    -- The caller bounds coordinates to a glyph rectangle before calling this
    -- function, so 10 bits cover all supported scale values (maximum 640 px).
    function SCALE_DIV(N : integer range 0 to 1023; S : integer) return integer is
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
            when 4 =>
                return N / 4;
            when 5 =>
                U := to_unsigned(N * 205, 20);
                return to_integer(shift_right(U, 10));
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


    -- Stage 2: register the selected glyph request and matching pixel.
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

begin
    process(clk)
    begin
        if rising_edge(clk) then
            sel_valid_r  <= sel_valid_i;
            sel_manual_r <= sel_manual_i;
            sel_go_r     <= sel_go_i;
            sel_paused_r <= sel_paused_i;
            sel_dim_r    <= sel_dim_i;
            sel_idx_r    <= sel_idx_i;
            sel_x_r      <= sel_x_i;
            sel_y_r      <= sel_y_i;
            sel_scale_r  <= sel_scale_i;
            sel_px_r     <= pixel_x;
            sel_py_r     <= pixel_y;
        end if;
    end process;

    -- Stage 3: font address and glyph bit calculation.
    process(sel_valid_r, sel_idx_r, sel_x_r, sel_y_r, sel_scale_r, sel_px_r, sel_py_r)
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
                -- Reject pixels outside this glyph before reciprocal
                -- multiply/shift scaling. The bounded SCALE_DIV input keeps
                -- the arithmetic narrow and prevents fixed-width intermediates
                -- from wrapping on coordinates far past the glyph, which could
                -- otherwise produce repeated/stray text pixels.
                if (sel_scale_r = 0 and dx < FONT_W and dy < FONT_ROWS) or
                   (sel_scale_r > 0 and
                    dx < FONT_W * sel_scale_r and
                    dy < FONT_ROWS * sel_scale_r) then
                    lx := SCALE_DIV(dx, sel_scale_r);
                    ly := SCALE_DIV(dy, sel_scale_r);
                    if lx < FONT_W and ly < FONT_ROWS then
                        font_addr_c  <= sel_idx_r * FONT_ROWS + ly;
                        font_bit_c   <= lx;
                        font_valid_c <= '1';
                    end if;
                end if;
            end if;
        end if;
    end process;

    -- Stage 4: synchronous font-ROM read. Delay matching metadata in parallel.
    process(clk)
    begin
        if rising_edge(clk) then
            font_bit_r   <= font_bit_c;
            font_valid_r <= font_valid_c;
            font_row_r   <= FONT_ROM(font_addr_c);

            sel_area_r2   <= sel_valid_r;
            sel_manual_r2 <= sel_manual_r;
            sel_go_r2     <= sel_go_r;
            sel_dim_r2    <= sel_dim_r;
            sel_paused_r2 <= sel_paused_r;
        end if;
    end process;

    text_area_hit <= sel_area_r2;

    text_hit <= '1' when (sel_manual_r2 = '1') or
        (font_valid_r = '1' and font_row_r(font_bit_r) = '1') else '0';

    go_hit <= '1' when sel_go_r2 = '1' and
        ((sel_manual_r2 = '1') or
         (font_valid_r = '1' and font_row_r(font_bit_r) = '1')) else '0';

    paused_hit <= '1' when sel_paused_r2 = '1' and
        ((sel_manual_r2 = '1') or
         (font_valid_r = '1' and font_row_r(font_bit_r) = '1')) else '0';

    dim_text_hit <= '1' when sel_dim_r2 = '1' and
        ((sel_manual_r2 = '1') or
         (font_valid_r = '1' and font_row_r(font_bit_r) = '1')) else '0';
end architecture Pipeline;
