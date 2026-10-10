library ieee;
use ieee.std_logic_1164.all;

-- Low-cost system glue only: power-on reset and frame-pulse CDC.
-- Game/video buses are handled separately by PONG_GAME_VGA_BRIDGE.
entity PONG_SUPPORT_CIRCUITRY is
port (
    clk_sys_i        : in std_logic;
    clk_pixel_i      : in std_logic;
    pll_locked_i     : in std_logic;
    frame_tick_i     : in std_logic;
    reset_n_o        : out std_logic;
    game_frame_tick_o : out std_logic
);
end entity PONG_SUPPORT_CIRCUITRY;

architecture RTL of PONG_SUPPORT_CIRCUITRY is
    signal por_shift : std_logic_vector(5 downto 0) := (others => '0');
    signal reset_n   : std_logic;

    signal frame_req_toggle : std_logic := '0';
    signal frame_req_meta   : std_logic := '0';
    signal frame_req_sync   : std_logic := '0';
    signal frame_req_seen   : std_logic := '0';
    signal game_frame_tick  : std_logic := '0';
begin
    reset_n_o <= reset_n;
    reset_n <= por_shift(5);
    game_frame_tick_o <= game_frame_tick;

    -- Six-cycle power-on reset from the stable 50 MHz board oscillator.
    process(clk_sys_i)
    begin
        if rising_edge(clk_sys_i) then
            if por_shift /= "111111" then
                por_shift <= por_shift(4 downto 0) & '1';
            end if;
        end if;
    end process;

    -- Convert the pixel-domain frame pulse into a toggle.
    process(clk_pixel_i)
    begin
        if rising_edge(clk_pixel_i) then
            if pll_locked_i = '0' then
                frame_req_toggle <= '0';
            elsif frame_tick_i = '1' then
                frame_req_toggle <= not frame_req_toggle;
            end if;
        end if;
    end process;

    -- Synchronize the toggle into the 50 MHz game domain and recover a pulse.
    process(clk_sys_i)
    begin
        if rising_edge(clk_sys_i) then
            if reset_n = '0' then
                frame_req_meta <= '0';
                frame_req_sync <= '0';
                frame_req_seen <= '0';
                game_frame_tick <= '0';
            else
                frame_req_meta <= frame_req_toggle;
                frame_req_sync <= frame_req_meta;
                if frame_req_sync /= frame_req_seen then
                    frame_req_seen <= frame_req_sync;
                    game_frame_tick <= '1';
                else
                    game_frame_tick <= '0';
                end if;
            end if;
        end if;
    end process;
end architecture RTL;
