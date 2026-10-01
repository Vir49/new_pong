library ieee;
use ieee.std_logic_1164.all;

entity GAME_STATE_CONTROLLER is
    port(
        clk                 : in  std_logic;
        reset_n             : in  std_logic;  -- global PLL reset only
        frame_tick          : in  std_logic;

        -- Menu control
        menu_selected_start : in  std_logic;
        key0_active         : in  std_logic;

        -- Existing game events/inputs
        any_new_press       : in  std_logic;
        pause_switch        : in  std_logic;
        scoring_game_over   : in  std_logic;

        -- State/control outputs
        game_state_out      : out integer range 0 to 9;
        menu_enable         : out std_logic;
        intro_active        : out std_logic;
        play_active         : out std_logic;
        pause_active        : out std_logic;
        center_ball         : out std_logic;

        restart_cmd         : out std_logic;
        new_game            : out std_logic;
        gameover_event      : out std_logic;
        launch_ball         : out std_logic;
        serve_event         : out std_logic;

        -- Kept for compatibility with the existing state interface.
        -- AUDIO_TOP currently keeps the melody disabled.
        audio_melody_enable : out std_logic
    );
end entity;

architecture Behavioral of GAME_STATE_CONTROLLER is

    type game_state is
    (
        IDLE,
        STOPPED,
        COUNT3,
        COUNT2,
        COUNT1,
        GO,
        PLAYING,
        GAMEOVER,
        INTRO,
        PAUSED
    );

    signal state : game_state := INTRO;

    -- frame_tick is one pulse per VGA frame (~60 Hz).
    constant INTRO_FRAMES : integer := 300;  -- 5 seconds
    signal intro_timer : integer range 0 to INTRO_FRAMES-1 := 0;

    signal intro_done : std_logic := '0';
    signal timer      : integer range 0 to 1000 := 0;

begin

    ------------------------------------------------------------
    -- MENU is enabled only when the actual FSM state is IDLE.
    -- This is independent of KEY0.  KEY0 remains the master reset
    -- for the game FSM and forces the state back to IDLE.
    ------------------------------------------------------------
    menu_enable <= '1' when state = IDLE else '0';

    ------------------------------------------------------------
    -- STATE-DERIVED CONTROL SIGNALS.
    ------------------------------------------------------------
    intro_active <= '1' when state = INTRO   else '0';
    play_active  <= '1' when state = PLAYING else '0';
    pause_active <= '1' when state = PAUSED  else '0';

    center_ball <= '1' when
        (state = INTRO   or
         state = IDLE    or
         state = STOPPED or
         state = COUNT3  or
         state = COUNT2  or
         state = COUNT1  or
         state = GO)
        else '0';

    audio_melody_enable <= '1' when state = INTRO else '0';

    ------------------------------------------------------------
    -- Numeric encoding expected by VGA_RENDERER.
    ------------------------------------------------------------
    with state select
        game_state_out <=
            0 when STOPPED,
            1 when COUNT3,
            2 when COUNT2,
            3 when COUNT1,
            4 when GO,
            5 when PLAYING,
            6 when IDLE,
            7 when GAMEOVER,
            8 when INTRO,
            9 when PAUSED;

    ------------------------------------------------------------
    -- One-clock commands.
    ------------------------------------------------------------
    restart_cmd <= '1' when (state = GAMEOVER and any_new_press = '1') else '0';
    new_game    <= '1' when (state = GAMEOVER and any_new_press = '1') else '0';

    ------------------------------------------------------------
    -- MAIN FSM
    --
    -- INTRO is independent of KEY0/KEY1/KEY2 and lasts 300 VGA frames.
    -- After INTRO the FSM enters IDLE/MENU.  KEY1/KEY2 are then
    -- handled by Menu_ctrl because menu_enable follows state=IDLE.
    -- KEY0 remains the master reset and has priority over game states,
    -- forcing the FSM to IDLE.  START selection then enters
    -- STOPPED -> 3 -> 2 -> 1 -> GO -> PLAYING.
    ------------------------------------------------------------
    process(clk)
    begin
        if rising_edge(clk) then

            -- Event outputs are one-clock pulses.
            gameover_event <= '0';
            launch_ball    <= '0';
            serve_event    <= '0';

            --------------------------------------------------------
            -- POWER-UP INTRO: INPUTS IGNORED.
            --------------------------------------------------------
            if intro_done = '0' then

                state <= INTRO;
                timer <= 0;

                if frame_tick = '1' then
                    if intro_timer = INTRO_FRAMES-1 then
                        intro_timer <= 0;
                        intro_done  <= '1';
                        state       <= IDLE;
                    else
                        intro_timer <= intro_timer + 1;
                    end if;
                end if;

            else

                ----------------------------------------------------
                -- KEY0 LOW = MASTER RESET. This has priority over
                -- every normal game state and forces IDLE/MENU.
                -- KEY0 is NOT used as a menu selection signal.
                ----------------------------------------------------
                if key0_active = '0' then
                    state <= IDLE;
                    timer <= 0;

                elsif state = IDLE then
                    ------------------------------------------------
                    -- Menu_ctrl generates menu_selected_start only
                    -- while the FSM is actually in IDLE/MENU.
                    -- KEY2 is therefore the only selection input.
                    ------------------------------------------------
                    timer <= 0;

                    if menu_selected_start = '1' then
                        state <= STOPPED;
                    end if;

                elsif state = GAMEOVER then
                    ------------------------------------------------
                    -- Existing SW restart behavior.
                    ------------------------------------------------
                    if any_new_press = '1' then
                        state <= STOPPED;
                        timer <= 0;
                    end if;

                elsif frame_tick = '1' then

                    case state is

                        when INTRO =>
                            null;

                        when STOPPED =>
                            timer <= 0;
                            if scoring_game_over = '1' then
                                gameover_event <= '1';
                                state <= GAMEOVER;
                            else
                                state <= COUNT3;
                            end if;

                        when COUNT3 =>
                            if timer < 60 then
                                timer <= timer + 1;
                            else
                                timer <= 0;
                                state <= COUNT2;
                            end if;

                        when COUNT2 =>
                            if timer < 60 then
                                timer <= timer + 1;
                            else
                                timer <= 0;
                                state <= COUNT1;
                            end if;

                        when COUNT1 =>
                            if timer < 60 then
                                timer <= timer + 1;
                            else
                                timer <= 0;
                                state <= GO;
                            end if;

                        when GO =>
                            if timer < 45 then
                                timer <= timer + 1;
                            else
                                timer       <= 0;
                                launch_ball <= '1';
                                serve_event <= '1';
                                state       <= PLAYING;
                            end if;

                        when PLAYING =>
                            if scoring_game_over = '1' then
                                state <= GAMEOVER;
                                gameover_event <= '1';
                            elsif pause_switch = '1' then
                                state <= PAUSED;
                            end if;

                        when PAUSED =>
                            if pause_switch = '0' then
                                state <= PLAYING;
                            end if;

                        when IDLE =>
                            null;

                        when GAMEOVER =>
                            null;

                    end case;
                end if;
            end if;
        end if;
    end process;

end architecture Behavioral;
