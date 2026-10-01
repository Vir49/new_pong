library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity VGA_OUTPUT is
port(
    clk : in std_logic;

    background_hit    : in std_logic;
    scanline_hit      : in std_logic;
    border_hit        : in std_logic;
    ball_hit          : in std_logic;
    bottom_paddle_hit : in std_logic;
    top_paddle_hit    : in std_logic;

    text_hit   : in std_logic;
    go_hit     : in std_logic;
    paused_hit   : in std_logic;
    dim_text_hit : in std_logic;

    h_sync     : in std_logic;
    v_sync     : in std_logic;
    display_on : in std_logic;

    VGA_R     : out std_logic_vector(7 downto 0);
    VGA_G     : out std_logic_vector(7 downto 0);
    VGA_B     : out std_logic_vector(7 downto 0);

    VGA_HS    : out std_logic;
    VGA_VS    : out std_logic;
    VGA_BLANK : out std_logic
);
end entity VGA_OUTPUT;


architecture Behavioral of VGA_OUTPUT is

    signal VGA_R_reg : std_logic_vector(7 downto 0) := (others => '0');
    signal VGA_G_reg : std_logic_vector(7 downto 0) := (others => '0');
    signal VGA_B_reg : std_logic_vector(7 downto 0) := (others => '0');

    signal h_sync_reg : std_logic := '1';
    signal v_sync_reg : std_logic := '1';
    signal blank_reg  : std_logic := '0';

begin

    ------------------------------------------------------------
    -- REGISTERED VGA OUTPUT PIPELINE
    ------------------------------------------------------------

    process(clk)
    begin

        if rising_edge(clk) then

            ----------------------------------------------------
            -- Synchronize VGA timing outputs exactly as before.
            ----------------------------------------------------
            h_sync_reg <= h_sync;
            v_sync_reg <= v_sync;
            blank_reg  <= display_on;


            ----------------------------------------------------
            -- Default = BLACK
            ----------------------------------------------------
            VGA_R_reg <= x"00";
            VGA_G_reg <= x"00";
            VGA_B_reg <= x"00";


            ----------------------------------------------------
            -- BACKGROUND
            ----------------------------------------------------
            if background_hit = '1' then

                VGA_R_reg <= x"02";
                VGA_G_reg <= x"08";
                VGA_B_reg <= x"18";


                ------------------------------------------------
                -- SCANLINES
                ------------------------------------------------
                if scanline_hit = '1' then

                    VGA_R_reg <= x"01";
                    VGA_G_reg <= x"05";
                    VGA_B_reg <= x"1C";

                end if;

            end if;


            ----------------------------------------------------
            -- BORDER
            ----------------------------------------------------
            if border_hit = '1' then

                VGA_R_reg <= x"00";
                VGA_G_reg <= x"03";
                VGA_B_reg <= x"15";

            end if;


            ----------------------------------------------------
            -- BALL
            ----------------------------------------------------
            if ball_hit = '1' then

                VGA_R_reg <= x"FF";
                VGA_G_reg <= x"FF";
                VGA_B_reg <= x"FF";

            end if;


            ----------------------------------------------------
            -- PADDLES
            ----------------------------------------------------
            if bottom_paddle_hit = '1' or
               top_paddle_hit = '1' then

                VGA_R_reg <= x"FF";
                VGA_G_reg <= x"FF";
                VGA_B_reg <= x"FF";

            end if;


            ----------------------------------------------------
            -- TEXT
            ----------------------------------------------------
            if text_hit = '1' then

                ------------------------------------------------
                -- PAUSED = GREEN
                ------------------------------------------------
                if paused_hit = '1' then

                    VGA_R_reg <= x"00";
                    VGA_G_reg <= x"FF";
                    VGA_B_reg <= x"00";


                ------------------------------------------------
                -- GO = YELLOW
                ------------------------------------------------
                elsif go_hit = '1' then

                    VGA_R_reg <= x"FF";
                    VGA_G_reg <= x"FF";
                    VGA_B_reg <= x"00";


                ------------------------------------------------
                -- DISABLED TEXT = DIM WHITE
                ------------------------------------------------
                elsif dim_text_hit = '1' then

                    VGA_R_reg <= x"50";
                    VGA_G_reg <= x"50";
                    VGA_B_reg <= x"50";


                ------------------------------------------------
                -- NORMAL TEXT = WHITE
                ------------------------------------------------
                else

                    VGA_R_reg <= x"FF";
                    VGA_G_reg <= x"FF";
                    VGA_B_reg <= x"FF";

                end if;

            end if;

        end if;

    end process;


    ------------------------------------------------------------
    -- OUTPUT ASSIGNMENTS
    ------------------------------------------------------------

    VGA_R <= VGA_R_reg;
    VGA_G <= VGA_G_reg;
    VGA_B <= VGA_B_reg;

    VGA_HS <= h_sync_reg;
    VGA_VS <= v_sync_reg;
    VGA_BLANK <= blank_reg;

end architecture Behavioral;