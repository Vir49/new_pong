library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity Game_Engine is
port(
    clk            : in  std_logic;
    reset_n        : in  std_logic;
    frame_tick     : in  std_logic;
    SW             : in  std_logic_vector(4 downto 0);
    KEY0           : in  std_logic;
    KEY1           : in  std_logic;
    KEY2           : in  std_logic;

    menu_selection : out integer range 0 to 4;

    ball_x         : out integer range 0 to 1920;
    ball_y         : out integer range 0 to 1080;
    paddle_x       : out integer range 0 to 1920;
    paddle2_x      : out integer range 0 to 1920;

    game_state_out : out integer range 0 to 9;

    player1_score  : out integer range 0 to 10;
    player2_score  : out integer range 0 to 10;
    winner         : out std_logic_vector(1 downto 0);

    audio_bounce_toggle   : out std_logic;
    audio_wall_toggle     : out std_logic;
    audio_score_toggle    : out std_logic;
    audio_gameover_toggle : out std_logic;
    audio_serve_toggle    : out std_logic;

    audio_melody_enable : out std_logic;
    sound_enable        : out std_logic;
    animation_enable    : out std_logic;

    game_mode             : out integer range 0 to 2;
    mode_page             : out std_logic;
    mode_cursor           : out integer range 0 to 5;
    mode_selection        : out integer range 0 to 1;
    help_page             : out integer range 0 to 3;
    help_cursor           : out integer range 0 to 1;
    multiplayer_selection : out integer range 0 to 1;
    computer_difficulty    : out integer range 0 to 2;
    ranked_mode            : out std_logic;
    ranked_selection       : out std_logic
);
end entity;

architecture Behavioral of Game_Engine is

    ------------------------------------------------------------
    -- MENU
    ------------------------------------------------------------
    signal menu_ready       : std_logic;
    signal key0_active      : std_logic;
    signal menu_sel_int     : integer range 0 to 4;
    signal start_selected   : std_logic;
    signal sound_enable_int : std_logic;
    signal animation_enable_int : std_logic;

    signal game_mode_int             : integer range 0 to 2;
    signal mode_page_int             : std_logic;
    signal mode_cursor_int           : integer range 0 to 5;
    signal mode_selection_int        : integer range 0 to 1;
    signal help_page_int             : integer range 0 to 3;
    signal help_cursor_int           : integer range 0 to 1;
    signal multiplayer_selection_int : integer range 0 to 1;
    signal computer_difficulty_int    : integer range 0 to 2;
    signal ranked_mode_int            : std_logic;
    signal ranked_selection_int       : std_logic;
    signal computer_enable_int        : std_logic;
    signal bot_right_int              : std_logic;
    signal bot_left_int               : std_logic;
    signal bot_step_int               : integer range 1 to 10 := 4;
    signal previous_game_mode          : integer range 0 to 2 := 0;
    signal mode_change_pulse           : std_logic := '0';
    signal round_reset_paddles          : std_logic;

    ------------------------------------------------------------
    -- STATE CONTROLLER
    ------------------------------------------------------------
    signal intro_active     : std_logic;
    signal play_active      : std_logic;
    signal pause_active     : std_logic;
    signal center_ball      : std_logic;
    signal restart_cmd      : std_logic;
    signal new_game         : std_logic;
    signal gameover_event   : std_logic;
    signal launch_ball      : std_logic;
    signal serve_event      : std_logic;

    ------------------------------------------------------------
    -- INPUT CONTROLLER
    ------------------------------------------------------------
    signal sw_sync          : std_logic_vector(4 downto 0);
    signal p1_last_dir      : std_logic;
    signal p2_last_dir      : std_logic;
    signal any_new_press    : std_logic;
    signal p1_right         : std_logic;
    signal p1_left          : std_logic;
    signal p2_right         : std_logic;
    signal p2_left          : std_logic;
    signal pause_switch     : std_logic;

    ------------------------------------------------------------
    -- GAME DATA
    ------------------------------------------------------------
    signal ball_x_int       : integer range 0 to 1920;
    signal ball_y_int       : integer range 0 to 1080;
    signal paddle_x_int     : integer range 0 to 1920;
    signal paddle2_x_int    : integer range 0 to 1920;

    signal single_ball_x_int : integer range 0 to 1920;
    signal single_ball_y_int : integer range 0 to 1080;
    signal single_bounce_int : std_logic;
    signal single_wall_int   : std_logic;
    signal single_miss_int   : std_logic;
    signal single_mode_active : std_logic;
    signal single_miss_reset_paddles : std_logic;

    signal player1_miss     : std_logic;
    signal player2_miss     : std_logic;
    signal bounce_event     : std_logic;
    signal wall_event       : std_logic;
    signal round_end_event  : std_logic;

    -- These events feed the existing scoring FSM only in Ranked mode.
    -- In Ranked SINGLE, each bottom miss increments its miss counter.
    signal score_player1_miss : std_logic;
    signal score_player2_miss : std_logic;
    signal score_game_over    : std_logic;
    signal score_round_end   : std_logic;
    signal score_new_game_int : std_logic;

    -- Mode-selected audio events.  SINGLE still gets bounce/wall/serve
    -- sounds, while score/game-over remain silent for now.
    signal audio_bounce_event : std_logic;
    signal audio_wall_event   : std_logic;
    signal audio_score_event  : std_logic;

    signal random_reg       : std_logic_vector(7 downto 0);

    signal p1_score         : integer range 0 to 10;
    signal p2_score         : integer range 0 to 10;
    signal scoring_game_over: std_logic;
    signal winner_reg       : std_logic_vector(1 downto 0);

    signal audio_bounce_int : std_logic;
    signal audio_wall_int   : std_logic;
    signal audio_score_int  : std_logic;
    signal audio_gameover_int : std_logic;
    signal audio_serve_int  : std_logic;

begin

    ------------------------------------------------------------
    -- One-cycle pulse when the committed game mode changes.
    -- START also resets the paddles directly below.
    ------------------------------------------------------------
    process(clk)
    begin
        if rising_edge(clk) then
            if reset_n = '0' then
                previous_game_mode <= 0;
                mode_change_pulse <= '0';
            else
                mode_change_pulse <= '0';
                if game_mode_int /= previous_game_mode then
                    previous_game_mode <= game_mode_int;
                    mode_change_pulse <= '1';
                end if;
            end if;
        end if;
    end process;

    -- VS COMPUTER is enabled only when GAME MODE is multiplayer and
    -- VS COMPUTER is the selected multiplayer type.
    -- Committed game mode: 0 = SINGLE, 1 = VS COMPUTER, 2 = VS PLAYER.
    -- The staged multiplayer selection is a menu-only value and must not
    -- disable the bot once VS COMPUTER has been applied.
    computer_enable_int <= '1' when game_mode_int = 1 else '0';
    -- The multiplayer BALL_CONTROLLER can produce round_end_event even while
    -- SINGLE mode is selected. Do not let that unrelated event reset P1's paddle.
    round_reset_paddles <= round_end_event when game_mode_int /= 0 else '0';

    -- In SINGLE mode, return the paddle to centre after every bottom miss.
    single_miss_reset_paddles <= single_miss_int when game_mode_int = 0 else '0';

    BOT_I : entity work.BOT_CONTROLLER
        port map(
            clk        => clk,
            reset_n    => reset_n,
            frame_tick => frame_tick,
            enable     => computer_enable_int,
            pause_active => pause_active,
            reset_bot  => round_end_event or restart_cmd or start_selected or mode_change_pulse,
            difficulty => computer_difficulty_int,
            ball_x     => ball_x_int,
            ball_y     => ball_y_int,
            paddle2_x  => paddle2_x_int,
            bot_right  => bot_right_int,
            bot_left   => bot_left_int,
            bot_step   => bot_step_int
        );

    ------------------------------------------------------------
    -- MENU CONTROLLER
    ------------------------------------------------------------
    MENU_CTRL_I : entity work.Menu_ctrl
        port map(
            clk              => clk,
            reset_n          => reset_n,
            key0             => KEY0,
            key1             => KEY1,
            key2             => KEY2,
            menu_enable      => menu_ready,

            key0_active      => key0_active,
            menu_selection   => menu_sel_int,
            start_selected   => start_selected,

            sound_enable     => sound_enable_int,
            animation_enable => animation_enable_int,

            game_mode             => game_mode_int,
            mode_page             => mode_page_int,
            mode_cursor           => mode_cursor_int,
            mode_selection        => mode_selection_int,
            help_page             => help_page_int,
            help_cursor           => help_cursor_int,
            multiplayer_selection => multiplayer_selection_int,
            computer_difficulty    => computer_difficulty_int,
            ranked_mode            => ranked_mode_int,
            ranked_selection       => ranked_selection_int
        );

    ------------------------------------------------------------
    -- STATE CONTROLLER
    ------------------------------------------------------------
    STATE_CTRL : entity work.GAME_STATE_CONTROLLER
        port map(
            clk                 => clk,
            reset_n             => reset_n,
            frame_tick          => frame_tick,

            menu_selected_start => start_selected,
            key0_active         => key0_active,

            any_new_press       => any_new_press,
            pause_switch        => pause_switch,
            scoring_game_over   => score_game_over,

            game_state_out      => game_state_out,
            menu_enable         => menu_ready,
            intro_active        => intro_active,
            play_active         => play_active,
            pause_active        => pause_active,
            center_ball         => center_ball,

            restart_cmd         => restart_cmd,
            new_game            => new_game,
            gameover_event      => gameover_event,
            launch_ball         => launch_ball,
            serve_event         => serve_event,
            audio_melody_enable => audio_melody_enable
        );

    menu_selection <= menu_sel_int;

    ------------------------------------------------------------
    -- EXISTING INPUT CONTROLLER
    ------------------------------------------------------------
    INPUT_CTRL : entity work.INPUT_CONTROLLER
        port map(
            clk           => clk,
            reset_n       => key0_active,
            intro_active  => intro_active,
            SW            => SW,

            sw_sync       => sw_sync,
            p1_last_dir   => p1_last_dir,
            p2_last_dir   => p2_last_dir,
            any_new_press => any_new_press,

            p1_right      => p1_right,
            p1_left       => p1_left,
            p2_right      => p2_right,
            p2_left       => p2_left,
            pause_switch  => pause_switch
        );

    ------------------------------------------------------------
    -- EXISTING RANDOM GENERATOR
    ------------------------------------------------------------
    RANDOM_GEN : entity work.RANDOM_GENERATOR
        port map(
            clk        => clk,
            reset_n    => key0_active,
            random_out => random_reg
        );

    ------------------------------------------------------------
    -- EXISTING PADDLE CONTROLLER
    -- P1 remains the single-player paddle. P2 is retained for
    -- the existing multiplayer modes and hidden by VGA in SINGLE.
    ------------------------------------------------------------
    PADDLES : entity work.PADDLE_CONTROLLER
        port map(
            clk           => clk,
            -- Physical KEY0 is active-low. Use the debounced reset/run gate
            -- here as well so a reset returns both paddles to their starts.
            reset_n       => key0_active,
            frame_tick    => frame_tick,
            intro_active  => intro_active,
            pause_active  => pause_active,
            reset_paddles => round_reset_paddles or restart_cmd or start_selected or mode_change_pulse or single_miss_reset_paddles,

            computer_enable => computer_enable_int,
            bot_right       => bot_right_int,
            bot_left        => bot_left_int,
            bot_step        => bot_step_int,

            p1_right      => p1_right,
            p1_left       => p1_left,
            p1_last_dir   => p1_last_dir,

            p2_right      => p2_right,
            p2_left       => p2_left,
            p2_last_dir   => p2_last_dir,

            paddle_x      => paddle_x_int,
            paddle2_x     => paddle2_x_int
        );

    ------------------------------------------------------------
    -- EXISTING MULTIPLAYER BALL CONTROLLER
    ------------------------------------------------------------
    BALL_CTRL : entity work.BALL_CONTROLLER
        port map(
            clk               => clk,
            reset_n           => key0_active,
            frame_tick        => frame_tick,
            intro_active      => intro_active,
            play_active       => play_active,
            pause_switch      => pause_switch,
            center_ball       => center_ball,
            restart_cmd       => restart_cmd,
            scoring_game_over => score_game_over,
            launch_ball       => launch_ball,

            paddle_x          => paddle_x_int,
            paddle2_x         => paddle2_x_int,
            random_reg        => random_reg,

            ball_x            => ball_x_int,
            ball_y            => ball_y_int,
            player1_miss      => player1_miss,
            player2_miss      => player2_miss,
            bounce_event      => bounce_event,
            wall_event        => wall_event,
            serve_wait_active => open,
            round_end_event   => round_end_event
        );

    ------------------------------------------------------------
    -- SINGLE-PLAYER BALL CONTROLLER
    ------------------------------------------------------------
    single_mode_active <= '1' when game_mode_int = 0 else '0';

    SINGLE_BALL_CTRL : entity work.SINGLE_PLAYER_CONTROLLER
        port map(
            clk          => clk,
            reset_n      => key0_active,
            frame_tick   => frame_tick,
            active       => single_mode_active,
            intro_active => intro_active,
            -- Freeze single-player motion as soon as the ranked miss limit
            -- is reached; the state controller enters GAMEOVER concurrently.
            pause_active => (pause_active or score_game_over),
            center_ball  => center_ball,
            launch_ball  => launch_ball,
            paddle_x     => paddle_x_int,
            random_reg   => random_reg,

            ball_x       => single_ball_x_int,
            ball_y       => single_ball_y_int,
            bounce_event => single_bounce_int,
            wall_event   => single_wall_int,
            ball_miss    => single_miss_int
        );

    ------------------------------------------------------------
    -- RANKED / UNRANKED SCORING GATE
    -- Ranked MP counts either player's miss in the normal score registers.
    -- Ranked SINGLE routes its miss pulse into the same 0..10 score FSM;
    -- player2_score then serves as the displayed Ball Missed count.
    -- Unranked ignores all miss events and cannot enter GAMEOVER.
    ------------------------------------------------------------
    score_player1_miss <= player1_miss
        when (ranked_mode_int = '1' and game_mode_int /= 0) else
        single_miss_int
        when (ranked_mode_int = '1' and game_mode_int = 0) else
        '0';

    score_player2_miss <= player2_miss
        when (ranked_mode_int = '1' and game_mode_int /= 0) else '0';

    -- Preserve the existing multiplayer score/miss sound in both modes;
    -- only the score registers and GAMEOVER transition are ranked-gated.
    score_round_end <= round_end_event when game_mode_int /= 0 else '0';

    score_game_over <= scoring_game_over when ranked_mode_int = '1' else '0';
    score_new_game_int <= new_game or start_selected;

    SCORE_SYSTEM : entity work.SCORING_SYSTEM
        port map(
            clk           => clk,
            reset_n       => key0_active,
            player1_miss  => score_player1_miss,
            player2_miss  => score_player2_miss,
            new_game      => score_new_game_int,
            player1_score => p1_score,
            player2_score => p2_score,
            game_over     => scoring_game_over,
            winner        => winner_reg
        );

    ------------------------------------------------------------
    -- AUDIO EVENT CONTROLLER
    -- Single-player uses its own bounce/wall events and plays the
    -- existing score sound whenever the ball is missed.
    ------------------------------------------------------------
    audio_bounce_event <= single_bounce_int when game_mode_int = 0 else bounce_event;
    audio_wall_event   <= single_wall_int   when game_mode_int = 0 else wall_event;

    -- A missed single-player ball triggers the existing score SFX toggle.
    -- Multiplayer keeps its existing round-end score sound.
    audio_score_event <= single_miss_int when game_mode_int = 0 else score_round_end;

    AUDIO_CTRL : entity work.AUDIO_EVENT_CONTROLLER
        port map(
            clk                   => clk,
            bounce_event          => audio_bounce_event,
            wall_event            => audio_wall_event,
            score_event           => audio_score_event,
            gameover_event        => gameover_event,
            serve_event           => serve_event,

            audio_bounce_toggle   => audio_bounce_int,
            audio_wall_toggle     => audio_wall_int,
            audio_score_toggle    => audio_score_int,
            audio_gameover_toggle => audio_gameover_int,
            audio_serve_toggle    => audio_serve_int
        );

    ------------------------------------------------------------
    -- OUTPUT WIRING
    ------------------------------------------------------------
    ball_x    <= single_ball_x_int when game_mode_int = 0 else ball_x_int;
    ball_y    <= single_ball_y_int when game_mode_int = 0 else ball_y_int;
    paddle_x  <= paddle_x_int;
    paddle2_x <= paddle2_x_int;

    player1_score <= p1_score;
    player2_score <= p2_score;
    winner        <= winner_reg;

    audio_bounce_toggle   <= audio_bounce_int;
    audio_wall_toggle     <= audio_wall_int;
    audio_score_toggle    <= audio_score_int;
    audio_gameover_toggle <= audio_gameover_int;
    audio_serve_toggle    <= audio_serve_int;

    ------------------------------------------------------------
    -- MENU OPTION OUTPUTS.  SOUND/ANIMATION ARE KEPT SEPARATE
    -- FROM THE NEW GAME-MODE LOGIC.
    ------------------------------------------------------------
    sound_enable     <= sound_enable_int;
    animation_enable <= animation_enable_int;

    game_mode             <= game_mode_int;
    mode_page             <= mode_page_int;
    mode_cursor           <= mode_cursor_int;
    mode_selection        <= mode_selection_int;
    help_page             <= help_page_int;
    help_cursor           <= help_cursor_int;
    multiplayer_selection <= multiplayer_selection_int;
    computer_difficulty    <= computer_difficulty_int;
    ranked_mode            <= ranked_mode_int;
    ranked_selection       <= ranked_selection_int;

end architecture Behavioral;
