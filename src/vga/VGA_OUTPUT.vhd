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
    help_accent_hit   : in std_logic;
    help_muted_hit    : in std_logic;

    text_hit     : in std_logic;
    text_area_hit : in std_logic;
    go_hit       : in std_logic;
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
    process(clk)
    begin
        if rising_edge(clk) then
            h_sync_reg <= h_sync;
            v_sync_reg <= v_sync;
            blank_reg  <= display_on;

            VGA_R_reg <= x"00";
            VGA_G_reg <= x"00";
            VGA_B_reg <= x"00";

            if background_hit = '1' then
                -- Keep the scanline effect, but reduce its contrast to a
                -- one-code-value change and skip it throughout each text cell,
                -- including blank font rows immediately below the visible ink.
                if scanline_hit = '1' and text_area_hit = '0' then
                    VGA_R_reg <= x"02";
                    VGA_G_reg <= x"07";
                    VGA_B_reg <= x"17";
                else
                    VGA_R_reg <= x"02";
                    VGA_G_reg <= x"08";
                    VGA_B_reg <= x"18";
                end if;
            end if;

            if border_hit = '1' then
                VGA_R_reg <= x"00";
                VGA_G_reg <= x"03";
                VGA_B_reg <= x"15";
            end if;

            if ball_hit = '1' then
                VGA_R_reg <= x"FF";
                VGA_G_reg <= x"FF";
                VGA_B_reg <= x"FF";
            end if;

            if bottom_paddle_hit = '1' or top_paddle_hit = '1' then
                VGA_R_reg <= x"FF";
                VGA_G_reg <= x"FF";
                VGA_B_reg <= x"FF";
            end if;

            -- Help-card details sit above the game background/border but below
            -- text, so glyphs remain clean and easy to read.
            if help_muted_hit = '1' then
                VGA_R_reg <= x"24";
                VGA_G_reg <= x"4A";
                VGA_B_reg <= x"69";
            end if;

            if help_accent_hit = '1' then
                VGA_R_reg <= x"00";
                VGA_G_reg <= x"E8";
                VGA_B_reg <= x"C4";
            end if;

            if text_hit = '1' then
                if paused_hit = '1' then
                    -- PAUSED = GREEN (preserve original project colour).
                    VGA_R_reg <= x"00";
                    VGA_G_reg <= x"FF";
                    VGA_B_reg <= x"00";
                elsif go_hit = '1' then
                    VGA_R_reg <= x"FF";
                    VGA_G_reg <= x"FF";
                    VGA_B_reg <= x"00";
                elsif dim_text_hit = '1' then
                    VGA_R_reg <= x"55";
                    VGA_G_reg <= x"55";
                    VGA_B_reg <= x"55";
                else
                    VGA_R_reg <= x"FF";
                    VGA_G_reg <= x"FF";
                    VGA_B_reg <= x"FF";
                end if;
            end if;
        end if;
    end process;

    VGA_R <= VGA_R_reg;
    VGA_G <= VGA_G_reg;
    VGA_B <= VGA_B_reg;
    VGA_HS <= h_sync_reg;
    VGA_VS <= v_sync_reg;
    VGA_BLANK <= blank_reg;
end architecture Behavioral;
