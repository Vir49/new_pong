library ieee;
use ieee.std_logic_1164.all;

entity INPUT_CONTROLLER is
    port(
        clk           : in  std_logic;
        reset_n       : in  std_logic;
        intro_active  : in  std_logic;
        SW            : in  std_logic_vector(4 downto 0);

        sw_sync       : out std_logic_vector(4 downto 0);
        p1_last_dir   : out std_logic;
        p2_last_dir   : out std_logic;
        any_new_press : out std_logic;

        p1_right      : out std_logic;
        p1_left       : out std_logic;
        p2_right      : out std_logic;
        p2_left       : out std_logic;
        pause_switch  : out std_logic
    );
end entity;

architecture Behavioral of INPUT_CONTROLLER is
    signal sw_meta_reg : std_logic_vector(4 downto 0) := (others => '0');
    signal sw_sync_reg : std_logic_vector(4 downto 0) := (others => '0');
    signal sw_prev_reg : std_logic_vector(4 downto 0) := (others => '0');

    signal p1_last_dir_reg : std_logic := '0';
    signal p2_last_dir_reg : std_logic := '0';
begin

    process(clk)
    begin
        if rising_edge(clk) then

            -- During INTRO, keep the switch pipeline quiet while still
            -- tracking the physical switch level, exactly like the
            -- original GAME_ENGINE did.
            if intro_active = '1' then
                sw_meta_reg <= SW;
                sw_sync_reg <= SW;
                sw_prev_reg <= SW;

                p1_last_dir_reg <= '0';
                p2_last_dir_reg <= '0';
                any_new_press   <= '0';

            elsif reset_n = '0' then
                sw_meta_reg <= (others => '0');
                sw_sync_reg <= (others => '0');
                sw_prev_reg <= (others => '0');

                p1_last_dir_reg <= '0';
                p2_last_dir_reg <= '0';
                any_new_press   <= '0';

            else
                -- Two-stage switch synchronization.
                sw_meta_reg <= SW;
                sw_sync_reg <= sw_meta_reg;

                -- Default: no new switch press this clock.
                any_new_press <= '0';

                -- Player 1 latest-pressed direction.
                if sw_sync_reg(0) = '1' and sw_prev_reg(0) = '0' then
                    p1_last_dir_reg <= '1';       -- RIGHT
                elsif sw_sync_reg(1) = '1' and sw_prev_reg(1) = '0' then
                    p1_last_dir_reg <= '0';       -- LEFT
                end if;

                -- Player 2 latest-pressed direction.
                if sw_sync_reg(2) = '1' and sw_prev_reg(2) = '0' then
                    p2_last_dir_reg <= '1';       -- RIGHT
                elsif sw_sync_reg(3) = '1' and sw_prev_reg(3) = '0' then
                    p2_last_dir_reg <= '0';       -- LEFT
                end if;

                -- Any NEW gameplay switch press. SW4 is not included;
                -- SW4 is the pause switch.
                if ((sw_sync_reg(0) = '1' and sw_prev_reg(0) = '0') or
                    (sw_sync_reg(1) = '1' and sw_prev_reg(1) = '0') or
                    (sw_sync_reg(2) = '1' and sw_prev_reg(2) = '0') or
                    (sw_sync_reg(3) = '1' and sw_prev_reg(3) = '0')) then
                    any_new_press <= '1';
                end if;

                -- Save previous synchronized switch state.
                sw_prev_reg <= sw_sync_reg;
            end if;
        end if;
    end process;

    sw_sync      <= sw_sync_reg;
    p1_last_dir  <= p1_last_dir_reg;
    p2_last_dir  <= p2_last_dir_reg;

    p1_right     <= sw_sync_reg(0);
    p1_left      <= sw_sync_reg(1);
    p2_right     <= sw_sync_reg(2);
    p2_left      <= sw_sync_reg(3);
    pause_switch <= sw_sync_reg(4);

end architecture;
