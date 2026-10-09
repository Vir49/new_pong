library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity VGA_Controller is
port(
    clk        : in std_logic;
    reset_n    : in std_logic;

    pixel_x    : out integer range 0 to 1919;
    pixel_y    : out integer range 0 to 1079;

    display_on : out std_logic;

    VGA_HS     : out std_logic;
    VGA_VS     : out std_logic;

    frame_tick  : out std_logic;
    frame_toggle : out std_logic
);
end entity VGA_Controller;


architecture Behavioral of VGA_Controller is

    ------------------------------------------------------------
    -- VGA TIMING
    ------------------------------------------------------------

    constant H_FRONT : integer := 88;
    constant H_SYNC  : integer := 44;
    constant H_BACK  : integer := 148;
    constant H_TOTAL : integer := 2200;

    constant V_FRONT : integer := 4;
    constant V_SYNC  : integer := 5;
    constant V_BACK  : integer := 36;
    constant V_TOTAL : integer := 1125;


    ------------------------------------------------------------
    -- CURRENT COUNTERS
    ------------------------------------------------------------

    signal h_counter : integer range 0 to H_TOTAL-1 := 0;
    signal v_counter : integer range 0 to V_TOTAL-1 := 0;


    ------------------------------------------------------------
    -- SYNCHRONIZATION
    ------------------------------------------------------------

    signal h_syn : std_logic := '1';
    signal v_syn : std_logic := '1';


    ------------------------------------------------------------
    -- FRAME TICK
    ------------------------------------------------------------

    signal frame_tick_int   : std_logic := '0';
    signal frame_toggle_int : std_logic := '0';


    ------------------------------------------------------------
    -- CURRENT DISPLAY ENABLE
    ------------------------------------------------------------

    signal display_on_int : std_logic := '0';


begin

    ------------------------------------------------------------
    -- CURRENT DISPLAY ENABLE
    ------------------------------------------------------------

    process(h_counter, v_counter)
    begin

        display_on_int <= '0';

        if h_counter >= H_FRONT + H_SYNC + H_BACK and
           h_counter < H_TOTAL and
           v_counter >= V_FRONT + V_SYNC + V_BACK and
           v_counter < V_TOTAL then

            display_on_int <= '1';

        end if;

    end process;


    ------------------------------------------------------------
    -- ORIGINAL VGA TIMING PROCESS
    --
    -- DO NOT add reset behavior here.
    -- The original INTRO/frame_tick behavior depends on this.
    ------------------------------------------------------------

    process(clk)
    begin

        if rising_edge(clk) then

            frame_tick_int <= '0';

            if h_counter = 0 and v_counter = 0 then
                frame_toggle_int <= not frame_toggle_int;
            end if;


            --------------------------------------------------------
            -- FRAME TICK
            --------------------------------------------------------

            if h_counter = 0 and
               v_counter = 0 then

                frame_tick_int <= '1';

            end if;


            --------------------------------------------------------
            -- HORIZONTAL / VERTICAL COUNTERS
            --------------------------------------------------------

            if h_counter = H_TOTAL-1 then

                h_counter <= 0;

                if v_counter = V_TOTAL-1 then
                    v_counter <= 0;
                else
                    v_counter <= v_counter + 1;
                end if;

            else

                h_counter <= h_counter + 1;

            end if;


            --------------------------------------------------------
            -- HORIZONTAL SYNC
            --------------------------------------------------------

            if h_counter = H_FRONT-1 then

                h_syn <= '0';

            elsif h_counter =
                  H_FRONT + H_SYNC - 1 then

                h_syn <= '1';

            end if;


            --------------------------------------------------------
            -- VERTICAL SYNC
            --------------------------------------------------------

            if v_counter = V_FRONT-1 and
               h_counter = H_TOTAL-1 then

                v_syn <= '0';

            elsif v_counter =
                  V_FRONT + V_SYNC - 1 and
                  h_counter = H_TOTAL-1 then

                v_syn <= '1';

            end if;

        end if;

    end process;


    ------------------------------------------------------------
    -- CURRENT PIXEL OUTPUTS
    ------------------------------------------------------------

    display_on <= display_on_int;

    pixel_x <=
        h_counter - (H_FRONT + H_SYNC + H_BACK)
    when display_on_int = '1'
    else 0;

    pixel_y <=
        v_counter - (V_FRONT + V_SYNC + V_BACK)
    when display_on_int = '1'
    else 0;

    VGA_HS <= h_syn;
    VGA_VS <= v_syn;

    frame_tick  <= frame_tick_int;
    frame_toggle <= frame_toggle_int;


end architecture Behavioral;