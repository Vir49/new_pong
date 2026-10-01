library ieee;
use ieee.std_logic_1164.all;

entity AUDIO_EVENT_CONTROLLER is
    port(
        clk                    : in  std_logic;

        bounce_event           : in  std_logic;
        wall_event             : in  std_logic;
        score_event            : in  std_logic;
        gameover_event         : in  std_logic;
        serve_event            : in  std_logic;

        audio_bounce_toggle    : out std_logic;
        audio_wall_toggle      : out std_logic;
        audio_score_toggle     : out std_logic;
        audio_gameover_toggle  : out std_logic;
        audio_serve_toggle     : out std_logic
    );
end entity;

architecture Behavioral of AUDIO_EVENT_CONTROLLER is
    signal audio_bounce_tgl   : std_logic := '0';
    signal audio_wall_tgl     : std_logic := '0';
    signal audio_score_tgl    : std_logic := '0';
    signal audio_gameover_tgl : std_logic := '0';
    signal audio_serve_tgl    : std_logic := '0';
begin

    -- These toggle registers intentionally do not reset with reset_n,
    -- matching the original GAME_ENGINE behavior.
    process(clk)
    begin
        if rising_edge(clk) then

            if bounce_event = '1' then
                audio_bounce_tgl <= not audio_bounce_tgl;
            end if;

            if wall_event = '1' then
                audio_wall_tgl <= not audio_wall_tgl;
            end if;

            if score_event = '1' then
                audio_score_tgl <= not audio_score_tgl;
            end if;

            if gameover_event = '1' then
                audio_gameover_tgl <= not audio_gameover_tgl;
            end if;

            if serve_event = '1' then
                audio_serve_tgl <= not audio_serve_tgl;
            end if;
        end if;
    end process;

    audio_bounce_toggle   <= audio_bounce_tgl;
    audio_wall_toggle     <= audio_wall_tgl;
    audio_score_toggle    <= audio_score_tgl;
    audio_gameover_toggle <= audio_gameover_tgl;
    audio_serve_toggle    <= audio_serve_tgl;

end architecture;
