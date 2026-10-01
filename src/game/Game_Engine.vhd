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
    mode_cursor           : out integer range 0 to 4;
    mode_selection        : out integer range 0 to 1;
    multiplayer_selection : out integer range 0 to 1
);
end entity;

architecture Behavioral of Game_Engine is

    ------------------------------------------------------------
    -- MENU
    ------------------------------------------------------------
    signal menu_ready           : std_logic;
    signal key0_active          : std_logic;
    signal menu_sel_int         : integer range 0 to 4;
    signal start_selected       : std_logic;
    signal sound_enable_int     : std_logic;
    signal animation_enable_int : std_logic;

    signal game_mode_int             : integer range 0 to 2;
    signal mode_page_int             : std_logic;
    signal mode_cursor_int           : integer range 0 to 4;
    signal mode_selection_int        : integer range 0 to 1;
    signal multiplayer_selection_int : integer range 0 to 1;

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
    signal sw_sync       : std_logic_vector(4 downto 0);
    signal p1_last_dir   : std_logic;
    signal p2_last_dir   : std_logic;
    signal any_new_press : std_logic;
    signal p1_right      : std_logic;
    signal p1_left       : std_logic;
    signal p2_right      : std_logic;
    signal p2_left       : std_logic;
    signal pause_switch  : std_logic;

    ------------------------------------------------------------
    -- GAME DATA
    ------------------------------------------------------------
    signal ball_x_int    : integer range 0 to 1920;
    signal ball_y_int    : integer range 0 to 1080;
    signal paddle_x_int  : integer range 0 to 1920;
    signal paddle2_x_int : integer range 0 to 1920;

    ------------------------------------------------------------
    -- SINGLE PLAYER DATA
    ------------------------------------------------------------
    signal single_ball_x_int  : integer range 0 to 1920;
    signal single_ball_y_int  : integer range 0 to 1080;
    signal single_bounce_int  : std_logic;
    signal single_wall_int    : std_logic;
    signal single_mode_active : std_logic;

    ------------------------------------------------------------
    -- PADDLE RESET
    ------------------------------------------------------------
    signal paddle_reset_int : std_logic;

    ------------------------------------------------------------
    -- MULTIPLAYER BALL EVENTS
    ------------------------------------------------------------
    signal player1_miss    : std_logic;
    signal player2_miss    : std_logic;
    signal bounce_event    : std_logic;
    signal wall_event      : std_logic;
    signal round_end_event : std_logic;

    ------------------------------------------------------------
    -- SCORING GATING
    -- No score/game-over contribution from SINGLE mode.
    ------------------------------------------------------------
    signal score_player1_miss : std_logic;
    signal score_player2_miss : std_logic;
    signal score_game_over    : std_logic;
    signal score_round_end    : std_logic;

    ------------------------------------------------------------
    -- AUDIO EVENTS
    ------------------------------------------------------------
    signal audio_bounce_event : std_logic;
    signal audio_wall_event   : std_logic;

    ------------------------------------------------------------
    -- RANDOM
    ------------------------------------------------------------
    signal random_reg : std_logic_vector(7 downto 0);

    ------------------------------------------------------------
    -- SCORE DATA
    ------------------------------------------------------------
    signal p1_score          : integer range 0 to 10;
    signal p2_score          : integer range 0 to 10;
    signal scoring_game_over : std_logic;
    signal winner_reg        : std_logic_vector(1 downto 0);

    ------------------------------------------------------------
    -- AUDIO TOGGLE REGISTERS
    ------------------------------------------------------------
    signal audio_bounce_int   : std_logic;
    signal audio_wall_int     : std_logic;
    signal audio_score_int    : std_logic;
    signal audio_gameover_int : std_logic;
    signal audio_serve_int    : std_logic;

begin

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
            multiplayer_selection => multiplayer_selection_int
        );

    ------------------------------------------------------------
    -- GAME STATE CONTROLLER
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

    ------------------------------------------------------------
    -- MENU OUTPUT
    ------------------------------------------------------------
    menu_selection <= menu_sel_int;

    ------------------------------------------------------------
    -- INPUT CONTROLLER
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
    -- RANDOM GENERATOR
    ------------------------------------------------------------
    RANDOM_GEN : entity work.RANDOM_GENERATOR
        port map(
            clk        => clk,
            reset_n    => key0_active,
            random_out => random_reg
        );

    ------------------------------------------------------------
    -- SINGLE PLAYER MODE DETECTION
    --
    -- game_mode:
    -- 0 = SINGLE
    -- 1 = MULTIPLAYER / VS COMPUTER
    -- 2 = MULTIPLAYER / VS PLAYER
    ------------------------------------------------------------
    single_mode_active <= '1' when game_mode_int = 0 else '0';

    ------------------------------------------------------------
    -- PADDLE RESET
    --
    -- SINGLE:
    --   Only restart_cmd recentres paddle.
    --
    -- MULTIPLAYER:
    --   Preserve the original reset behaviour.
    ------------------------------------------------------------
    paddle_reset_int <= restart_cmd
                        when game_mode_int = 0 else
                        (round_end_event or restart_cmd);

    ------------------------------------------------------------
    -- PADDLE CONTROLLER
    ------------------------------------------------------------
    PADDLES : entity work.PADDLE_CONTROLLER
        port map(
            clk           => clk,
            reset_n       => key0_active,
            frame_tick    => frame_tick,
            intro_active  => intro_active,
            pause_active  => pause_active,
            reset_paddles => paddle_reset_int,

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
    --
    -- This remains unchanged so the existing working game and
    -- audio event generation are preserved.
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
            scoring_game_over => scoring_game_over,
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
    -- SINGLE PLAYER BALL CONTROLLER
    ------------------------------------------------------------
    SINGLE_BALL_CTRL : entity work.SINGLE_PLAYER_CONTROLLER
        port map(
            clk          => clk,
            reset_n      => key0_active,
            frame_tick   => frame_tick,
            active       => single_mode_active,
            intro_active => intro_active,
            pause_active => pause_active,
            center_ball  => center_ball,
            launch_ball  => launch_ball,
            paddle_x     => paddle_x_int,
            random_reg   => random_reg,

            ball_x       => single_ball_x_int,
            ball_y       => single_ball_y_int,

            bounce_event => single_bounce_int,
            wall_event   => single_wall_int
        );

    ------------------------------------------------------------
    -- SCORING / GAME-OVER GATING
    --
    -- SINGLE mode has no score/game-over yet.
    ------------------------------------------------------------
    score_player1_miss <= player1_miss
                          when game_mode_int /= 0 else
                          '0';

    score_player2_miss <= player2_miss
                          when game_mode_int /= 0 else
                          '0';

    score_round_end <= round_end_event
                       when game_mode_int /= 0 else
                       '0';

    score_game_over <= scoring_game_over
                       when game_mode_int /= 0 else
                       '0';

    ------------------------------------------------------------
    -- SCORING SYSTEM
    ------------------------------------------------------------
    SCORE_SYSTEM : entity work.SCORING_SYSTEM
        port map(
            clk           => clk,
            reset_n       => key0_active,

            player1_miss  => score_player1_miss,
            player2_miss  => score_player2_miss,

            new_game      => new_game,

            player1_score => p1_score,
            player2_score => p2_score,

            game_over     => scoring_game_over,
            winner        => winner_reg
        );

    ------------------------------------------------------------
    -- AUDIO EVENT PATH
    --
    -- IMPORTANT:
    -- The original working events remain connected.
    --
    -- Multiplayer:
    --   bounce_event / wall_event
    --
    -- Single:
    --   the single-player collision events are added with OR.
    --
    -- score_event remains the ORIGINAL round_end_event.
    -- gameover_event and serve_event remain ORIGINAL.
    ------------------------------------------------------------
    audio_bounce_event <= single_bounce_int
                          when game_mode_int = 0 else
                          bounce_event;

    audio_wall_event <= single_wall_int
                        when game_mode_int = 0 else
                        wall_event;

    AUDIO_CTRL : entity work.AUDIO_EVENT_CONTROLLER
        port map(
            clk                   => clk,

            bounce_event          => audio_bounce_event,
            wall_event            => audio_wall_event,

            score_event           => round_end_event,
            gameover_event        => gameover_event,
            serve_event           => serve_event,

            audio_bounce_toggle   => audio_bounce_int,
            audio_wall_toggle     => audio_wall_int,
            audio_score_toggle    => audio_score_int,
            audio_gameover_toggle => audio_gameover_int,
            audio_serve_toggle    => audio_serve_int
        );

    ------------------------------------------------------------
    -- BALL OUTPUT SELECTION
    --
    -- SINGLE mode:
    --   use SINGLE_PLAYER_CONTROLLER ball
    --
    -- MULTIPLAYER:
    --   use original BALL_CONTROLLER ball
    ------------------------------------------------------------
    ball_x <= single_ball_x_int
              when game_mode_int = 0 else
              ball_x_int;

    ball_y <= single_ball_y_int
              when game_mode_int = 0 else
              ball_y_int;

    ------------------------------------------------------------
    -- PADDLE OUTPUTS
    ------------------------------------------------------------
    paddle_x  <= paddle_x_int;
    paddle2_x <= paddle2_x_int;

    ------------------------------------------------------------
    -- SCORE OUTPUTS
    ------------------------------------------------------------
    player1_score <= p1_score;
    player2_score <= p2_score;
    winner        <= winner_reg;

    ------------------------------------------------------------
    -- AUDIO OUTPUTS
    ------------------------------------------------------------
    audio_bounce_toggle   <= audio_bounce_int;
    audio_wall_toggle     <= audio_wall_int;
    audio_score_toggle    <= audio_score_int;
    audio_gameover_toggle <= audio_gameover_int;
    audio_serve_toggle    <= audio_serve_int;

    ------------------------------------------------------------
    -- MENU OPTIONS
    --
    -- These remain completely independent from game_mode.
    -- SOUND is controlled only by Menu_ctrl.
    ------------------------------------------------------------
    sound_enable     <= sound_enable_int;
    animation_enable <= animation_enable_int;

    ------------------------------------------------------------
    -- MODE UI OUTPUTS
    ------------------------------------------------------------
    game_mode             <= game_mode_int;
    mode_page             <= mode_page_int;
    mode_cursor           <= mode_cursor_int;
    mode_selection        <= mode_selection_int;
    multiplayer_selection <= multiplayer_selection_int;

end architecture Behavioral;