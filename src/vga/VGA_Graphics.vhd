library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity VGA_Graphics is
port(
    clk        : in std_logic;
    reset_n    : in std_logic;

    game_state : in integer range 0 to 9;
    game_mode  : in integer range 0 to 2;

    ball_x     : in integer range 0 to 1920;
    ball_y     : in integer range 0 to 1080;

    paddle_x   : in integer range 0 to 1920;
    paddle2_x  : in integer range 0 to 1920;

    pixel_x    : in integer range 0 to 1919;
    pixel_y    : in integer range 0 to 1079;

    display_on : in std_logic;
    frame_tick : in std_logic;

    background_hit    : out std_logic;
    scanline_hit      : out std_logic;
    border_hit        : out std_logic;
    ball_hit          : out std_logic;
    bottom_paddle_hit : out std_logic;
    top_paddle_hit    : out std_logic
);
end entity VGA_Graphics;


architecture Behavioral of VGA_Graphics is

    ------------------------------------------------------------
    -- BALL CIRCLE WIDTH LOOKUP
    --
    -- Index = |dy|
    -- Value = maximum |dx|
    --
    -- Radius = 20 pixels
    ------------------------------------------------------------

    type circle_width_array is array (0 to 20) of integer;

    constant CIRCLE_WIDTH : circle_width_array := (
         20, 20, 20, 20, 19,
         19, 19, 18, 18, 18,
         17, 17, 16, 16, 14,
         14, 12, 11,  9,  7,
          0
    );


    ------------------------------------------------------------
    -- FRAME-LATCHED GAME OBJECT POSITIONS
    ------------------------------------------------------------

    signal ball_x_draw  : integer range 0 to 1920 := 0;
    signal ball_y_draw  : integer range 0 to 1080 := 0;

    signal paddle1_draw : integer range 0 to 1920 := 0;
    signal paddle2_draw : integer range 0 to 1920 := 0;


    ------------------------------------------------------------
    -- COMBINATIONAL GRAPHICS SIGNALS
    ------------------------------------------------------------

    signal background_c : std_logic := '0';
    signal scanline_c   : std_logic := '0';
    signal border_c     : std_logic := '0';
    signal ball_c       : std_logic := '0';
    signal bottom_c     : std_logic := '0';
    signal top_c        : std_logic := '0';




begin


    ------------------------------------------------------------
    -- FRAME-LATCHED GAME OBJECT POSITIONS
    ------------------------------------------------------------

    process(clk)
    begin

        if rising_edge(clk) then

            if frame_tick = '1' then

                ball_x_draw  <= ball_x;
                ball_y_draw  <= ball_y;

                paddle1_draw <= paddle_x;
                paddle2_draw <= paddle2_x;

            end if;

        end if;

    end process;


    ------------------------------------------------------------
    -- PIXEL GRAPHICS COMBINATIONAL STAGE
    ------------------------------------------------------------

    process(
        display_on,
        game_state,
        game_mode,
        pixel_x,
        pixel_y,
        ball_x_draw,
        ball_y_draw,
        paddle1_draw,
        paddle2_draw
    )

        variable dx            : integer;
        variable dy            : integer;
        variable paddle_offset : integer;


        variable bg_v  : std_logic;
        variable sc_v  : std_logic;
        variable bd_v  : std_logic;
        variable bl_v  : std_logic;
        variable bot_v : std_logic;
        variable top_v : std_logic;
        variable y_bits : unsigned(10 downto 0);

    begin

        --------------------------------------------------------
        -- DEFAULT VALUES
        --------------------------------------------------------

        bg_v  := '0';
        sc_v  := '0';
        bd_v  := '0';
        bl_v  := '0';
        bot_v := '0';
        top_v := '0';
        y_bits := to_unsigned(pixel_y, y_bits'length);

        --------------------------------------------------------
        -- ACTIVE DISPLAY AREA
        --------------------------------------------------------

        if display_on = '1' then

            ----------------------------------------------------
            -- BACKGROUND
            ----------------------------------------------------

            bg_v := '1';


            -- Very subtle scanlines: one row in every 16.  Check the low
            -- coordinate bits directly so this remains small combinational
            -- logic rather than a divider/modulo datapath.
            if y_bits(3 downto 0) = "0000" then
                sc_v := '1';
            end if;


            ----------------------------------------------------
            -- BORDER
            ----------------------------------------------------

            if pixel_x < 50 or
               pixel_x > 1870 or
               pixel_y < 30 or
               pixel_y > 1050 then

                bd_v := '1';

            end if;


            ----------------------------------------------------
            -- GAME OBJECTS
            ----------------------------------------------------

            if game_state = 5 then

                ------------------------------------------------
                -- BALL
                ------------------------------------------------

                if pixel_x >= ball_x_draw - 20 and
                   pixel_x <= ball_x_draw + 20 and
                   pixel_y >= ball_y_draw - 20 and
                   pixel_y <= ball_y_draw + 20 then

                    dx := pixel_x - ball_x_draw;
                    dy := pixel_y - ball_y_draw;

                    if dx < 0 then
                        dx := -dx;
                    end if;

                    if dy < 0 then
                        dy := -dy;
                    end if;

                    if dy <= 20 and
                       dx <= CIRCLE_WIDTH(dy) then

                        bl_v := '1';

                    end if;

                end if;


                ------------------------------------------------
                -- BOTTOM PADDLE
                ------------------------------------------------

                if pixel_y >= 880 and
                   pixel_y <= 920 then

                    paddle_offset :=
                        to_integer(
                            shift_right(
                                to_unsigned(pixel_y - 880, 11),
                                1
                            )
                        );

                    if pixel_x >= paddle1_draw + paddle_offset and
                       pixel_x <= paddle1_draw + 280 - paddle_offset then

                        bot_v := '1';

                    end if;

                end if;


                ------------------------------------------------
                -- TOP PADDLE
                ------------------------------------------------

                if game_mode /= 0 and
                   pixel_y >= 120 and
                   pixel_y <= 160 then

                    paddle_offset :=
                        to_integer(
                            shift_right(
                                to_unsigned(160 - pixel_y, 11),
                                1
                            )
                        );

                    if pixel_x >= paddle2_draw + paddle_offset and
                       pixel_x <= paddle2_draw + 280 - paddle_offset then

                        top_v := '1';

                    end if;

                end if;

            end if;

        end if;


        --------------------------------------------------------
        -- COMBINATIONAL OUTPUTS
        --------------------------------------------------------

        background_c <= bg_v;
        scanline_c   <= sc_v;
        border_c     <= bd_v;
        ball_c       <= bl_v;
        bottom_c     <= bot_v;
        top_c        <= top_v;

    end process;


    ------------------------------------------------------------
    -- OUTPUTS
    ------------------------------------------------------------

    background_hit    <= background_c;
    scanline_hit      <= scanline_c;
    border_hit        <= border_c;
    ball_hit          <= ball_c;
    bottom_paddle_hit <= bottom_c;
    top_paddle_hit    <= top_c;


end architecture Behavioral;