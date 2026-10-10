library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- Decorative help-page layout and font requests for the shared VGA text ROM.
-- help_page_i: 0=closed, 1=controls, 2=modes, 3=gameplay tips.
-- help_cursor_i: 0=NEXT, 1=BACK.
entity VGA_HELP_TEXT is
    port (
        help_page_i   : in integer range 0 to 3;
        help_cursor_i : in integer range 0 to 1;
        pixel_x       : in integer range 0 to 1919;
        pixel_y       : in integer range 0 to 1079;
        display_on    : in std_logic;

        sel_valid_o : out std_logic;
        sel_idx_o   : out integer range 0 to 81;
        sel_x_o     : out integer range 0 to 1919;
        sel_y_o     : out integer range 0 to 1079;
        sel_scale_o : out integer range 0 to 10;

        help_accent_hit_o : out std_logic;
        help_muted_hit_o  : out std_logic
    );
end entity VGA_HELP_TEXT;

architecture Combinational of VGA_HELP_TEXT is
    constant IDX_SPACE : integer := 62;

    function CHAR_CODE(C : character) return integer is
    begin
        if C >= 'A' and C <= 'Z' then
            return character'pos(C) - character'pos('A');
        elsif C >= '0' and C <= '9' then
            return 52 + character'pos(C) - character'pos('0');
        elsif C = ' ' then
            return 62;
        elsif C = '!' then
            return 63;
        elsif C = '?' then
            return 64;
        elsif C = '.' then
            return 65;
        elsif C = ',' then
            return 66;
        elsif C = ':' then
            return 67;
        elsif C = ';' then
            return 68;
        elsif C = '+' then
            return 69;
        elsif C = '-' then
            return 70;
        elsif C = '=' then
            return 71;
        elsif C = '_' then
            return 72;
        elsif C = '/' then
            return 73;
        elsif C = '(' then
            return 75;
        elsif C = ')' then
            return 76;
        elsif C = '[' then
            return 77;
        elsif C = ']' then
            return 78;
        elsif C = '<' then
            return 79;
        elsif C = '>' then
            return 80;
        elsif C = '&' then
            return 81;
        else
            return IDX_SPACE;
        end if;
    end function;

    function RECT_BORDER(
        PX, PY, X0, Y0, X1, Y1, THICKNESS : integer
    ) return boolean is
    begin
        return PX >= X0 and PX <= X1 and PY >= Y0 and PY <= Y1 and
               (PX < X0 + THICKNESS or PX > X1 - THICKNESS or
                PY < Y0 + THICKNESS or PY > Y1 - THICKNESS);
    end function;

    procedure DRAW_LINE(
        constant TXT       : in string;
        constant START_X   : in integer;
        constant START_Y   : in integer;
        constant SCALE     : in integer;
        constant PX        : in integer;
        constant PY        : in integer;
        variable HIT       : inout std_logic;
        variable IDX_OUT   : inout integer;
        variable X_OUT     : inout integer;
        variable Y_OUT     : inout integer;
        variable SCALE_OUT : inout integer
    ) is
        variable CHAR_X : integer;
        variable CODE   : integer;
    begin
        if HIT = '0' then
            for I in TXT'range loop
                CHAR_X := START_X + (I - TXT'low) * 60 * SCALE;
                if PX >= CHAR_X and PX < CHAR_X + 56 * SCALE and
                   PY >= START_Y and PY < START_Y + 64 * SCALE then
                    CODE := CHAR_CODE(TXT(I));
                    if CODE /= IDX_SPACE then
                        HIT       := '1';
                        IDX_OUT   := CODE;
                        X_OUT     := CHAR_X;
                        Y_OUT     := START_Y;
                        SCALE_OUT := SCALE;
                    end if;
                end if;
            end loop;
        end if;
    end procedure;

begin
    process(help_page_i, help_cursor_i, pixel_x, pixel_y, display_on)
        variable hit_v    : std_logic;
        variable accent_v : std_logic;
        variable muted_v  : std_logic;
        variable idx_v    : integer;
        variable x_v      : integer;
        variable y_v      : integer;
        variable scale_v  : integer;
    begin
        hit_v    := '0';
        accent_v := '0';
        muted_v  := '0';
        idx_v    := IDX_SPACE;
        x_v      := 0;
        y_v      := 0;
        scale_v  := 1;

        if display_on = '1' and help_page_i > 0 then
            -- Slim outer card frame.
            if RECT_BORDER(pixel_x, pixel_y, 230, 120, 1690, 975, 3) then
                accent_v := '1';
            end if;

            -- Dotted horizontal rules give the page a lightweight arcade HUD.
            if ((pixel_y >= 333 and pixel_y <= 335) or
                (pixel_y >= 833 and pixel_y <= 835)) and
               pixel_x >= 310 and pixel_x <= 1610 and
               (pixel_x mod 18) < 5 then
                muted_v := '1';
            end if;

            -- NEXT/BACK buttons: one bright outline follows the KEY1 cursor.
            if help_cursor_i = 0 then
                if RECT_BORDER(pixel_x, pixel_y, 590, 850, 890, 940, 4) then
                    accent_v := '1';
                end if;
                if RECT_BORDER(pixel_x, pixel_y, 1030, 850, 1330, 940, 2) then
                    muted_v := '1';
                end if;
            else
                if RECT_BORDER(pixel_x, pixel_y, 590, 850, 890, 940, 2) then
                    muted_v := '1';
                end if;
                if RECT_BORDER(pixel_x, pixel_y, 1030, 850, 1330, 940, 4) then
                    accent_v := '1';
                end if;
            end if;

            -- Decode by vertical band first so only one text row is active at a
            -- time. This keeps the character-selection logic compact.
            if pixel_y >= 135 and pixel_y < 263 then
                case help_page_i is
                    when 1 =>
                        DRAW_LINE("CONTROLS", 480, 135, 2, pixel_x, pixel_y,
                                  hit_v, idx_v, x_v, y_v, scale_v);
                    when 2 =>
                        DRAW_LINE("MODES", 660, 135, 2, pixel_x, pixel_y,
                                  hit_v, idx_v, x_v, y_v, scale_v);
                    when 3 =>
                        DRAW_LINE("TIPS", 720, 135, 2, pixel_x, pixel_y,
                                  hit_v, idx_v, x_v, y_v, scale_v);
                    when others => null;
                end case;

            elsif pixel_y >= 265 and pixel_y < 329 then
                case help_page_i is
                    when 1 =>
                        DRAW_LINE("PAGE 1/3", 720, 265, 1, pixel_x, pixel_y,
                                  hit_v, idx_v, x_v, y_v, scale_v);
                    when 2 =>
                        DRAW_LINE("PAGE 2/3", 720, 265, 1, pixel_x, pixel_y,
                                  hit_v, idx_v, x_v, y_v, scale_v);
                    when 3 =>
                        DRAW_LINE("PAGE 3/3", 720, 265, 1, pixel_x, pixel_y,
                                  hit_v, idx_v, x_v, y_v, scale_v);
                    when others => null;
                end case;

            elsif pixel_y >= 355 and pixel_y < 419 then
                case help_page_i is
                    when 1 => DRAW_LINE("PLAYER 1 SW0 RIGHT", 350, 355, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when 2 => DRAW_LINE("SINGLE PLAYER SOLO", 350, 355, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when 3 => DRAW_LINE("RETURN BALL TO OPPONENT", 300, 355, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when others => null;
                end case;

            elsif pixel_y >= 420 and pixel_y < 484 then
                case help_page_i is
                    when 1 => DRAW_LINE("PLAYER 1 SW1 LEFT", 350, 420, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when 2 => DRAW_LINE("VS CPU CHALLENGE BOT", 350, 420, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when 3 => DRAW_LINE("KEEP PADDLE IN ITS PATH", 300, 420, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when others => null;
                end case;

            elsif pixel_y >= 485 and pixel_y < 549 then
                case help_page_i is
                    when 1 => DRAW_LINE("PLAYER 2 SW2 RIGHT", 350, 485, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when 2 => DRAW_LINE("VS PLAYER TWO HUMANS", 350, 485, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when 3 => DRAW_LINE("MISS GIVES THE POINT", 300, 485, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when others => null;
                end case;

            elsif pixel_y >= 550 and pixel_y < 614 then
                case help_page_i is
                    when 1 => DRAW_LINE("PLAYER 2 SW3 LEFT", 350, 550, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when 2 => DRAW_LINE("RANKED TRACKS MISSES", 350, 550, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when 3 => DRAW_LINE("RANKED ENDS AT 10 MISSES", 300, 550, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when others => null;
                end case;

            elsif pixel_y >= 615 and pixel_y < 679 then
                case help_page_i is
                    when 1 => DRAW_LINE("SW4 PAUSE RESUME", 350, 615, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when 2 => DRAW_LINE("RANKED GAME ENDS AT 10", 350, 615, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when 3 => DRAW_LINE("SW4 PAUSES THE MATCH", 300, 615, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when others => null;
                end case;

            elsif pixel_y >= 680 and pixel_y < 744 then
                case help_page_i is
                    when 1 => DRAW_LINE("KEY1 MOVE KEY2 ENTER", 350, 680, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when 2 => DRAW_LINE("P1 SW0/SW1 P2 SW2/SW3", 350, 680, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when 3 => DRAW_LINE("KEEP EYES ON THE BALL", 300, 680, 1, pixel_x, pixel_y, hit_v, idx_v, x_v, y_v, scale_v);
                    when others => null;
                end case;

            elsif pixel_y >= 760 and pixel_y < 824 then
                DRAW_LINE("KEY1 CHOOSE KEY2 ENTER", 300, 760, 1, pixel_x, pixel_y,
                          hit_v, idx_v, x_v, y_v, scale_v);

            elsif pixel_y >= 865 and pixel_y < 929 then
                if pixel_x >= 610 and pixel_x < 870 then
                    DRAW_LINE("NEXT", 620, 865, 1, pixel_x, pixel_y,
                              hit_v, idx_v, x_v, y_v, scale_v);
                elsif pixel_x >= 1050 and pixel_x < 1310 then
                    DRAW_LINE("BACK", 1060, 865, 1, pixel_x, pixel_y,
                              hit_v, idx_v, x_v, y_v, scale_v);
                end if;
            end if;
        end if;

        sel_valid_o <= hit_v;
        sel_idx_o <= idx_v;
        sel_x_o <= x_v;
        sel_y_o <= y_v;
        sel_scale_o <= scale_v;
        help_accent_hit_o <= accent_v;
        help_muted_hit_o <= muted_v;
    end process;
end architecture Combinational;
