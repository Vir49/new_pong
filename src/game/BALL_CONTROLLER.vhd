library ieee;
use ieee.std_logic_1164.all;

entity BALL_CONTROLLER is
    port(
        clk                : in  std_logic;
        reset_n            : in  std_logic;
        frame_tick         : in  std_logic;

        intro_active       : in  std_logic;
        play_active        : in  std_logic;
        pause_switch       : in  std_logic;
        center_ball        : in  std_logic;
        restart_cmd        : in  std_logic;
        scoring_game_over  : in  std_logic;
        launch_ball        : in  std_logic;

        paddle_x           : in  integer range 0 to 1920;
        paddle2_x          : in  integer range 0 to 1920;

        random_reg         : in  std_logic_vector(7 downto 0);

        ball_x             : out integer range 0 to 1920;
        ball_y             : out integer range 0 to 1080;

        player1_miss       : out std_logic;
        player2_miss       : out std_logic;

        bounce_event       : out std_logic;
        wall_event         : out std_logic;

        serve_wait_active  : out std_logic;
        round_end_event    : out std_logic
    );
end entity;

architecture Behavioral of BALL_CONTROLLER is

    signal ball_x_pos : integer range 20 to 1900 := 960;
    signal ball_y_pos : integer range 20 to 1060 := 500;

    signal ball_dx : integer range -8 to 8 := 5;
    signal ball_dy : integer range -8 to 8 := 5;

    signal ball_speed : integer range 3 to 12 := 5;

    signal serve_wait : std_logic := '0';
    signal serve_timer : integer range 0 to 1000 := 0;

    -- Predicted next position. These are also used to create a
    -- same-frame round-end signal for the paddle/audio side.
    signal next_x_calc : integer;
    signal next_y_calc : integer;
    signal miss_predicted : std_logic;

begin

    next_x_calc <= ball_x_pos + ball_dx;
    next_y_calc <= ball_y_pos + ball_dy;

    ------------------------------------------------------------
    -- A miss is predicted only on a real PLAYING frame and when
    -- the game is not paused and is not waiting for a serve.
    -- This is a combinational event so PADDLE_CONTROLLER can
    -- reset on the same frame as the point is detected.
    ------------------------------------------------------------
    miss_predicted <= '1' when
        (play_active = '1' and
         pause_switch = '0' and
         serve_wait = '0' and
         scoring_game_over = '0' and
         frame_tick = '1' and
         ((next_y_calc >= 1060) or (next_y_calc <= 20)))
        else '0';

    round_end_event <= miss_predicted;
    serve_wait_active <= serve_wait;

    process(clk)
        variable next_x : integer;
        variable next_y : integer;
    begin
        if rising_edge(clk) then

            -- All event outputs are one-clock pulses.
            player1_miss <= '0';
            player2_miss <= '0';
            bounce_event <= '0';
            wall_event   <= '0';

            --------------------------------------------------------
            -- INTRO STARTUP
            --------------------------------------------------------
            if intro_active = '1' then
                ball_x_pos <= 960;
                ball_y_pos <= 500;

                ball_dx <= 5;
                ball_dy <= 5;
                ball_speed <= 5;

                serve_wait <= '0';
                serve_timer <= 0;

            --------------------------------------------------------
            -- NORMAL RESET AFTER INTRO
            --------------------------------------------------------
            elsif reset_n = '0' then
                ball_x_pos <= 960;
                ball_y_pos <= 500;

                ball_dx <= 5;
                ball_dy <= 5;
                ball_speed <= 5;

                serve_wait <= '0';
                serve_timer <= 0;

            --------------------------------------------------------
            -- GAMEOVER restart command
            --------------------------------------------------------
            elsif restart_cmd = '1' then
                ball_x_pos <= 960;
                ball_y_pos <= 500;

                ball_dx <= 5;
                ball_dy <= 5;
                ball_speed <= 5;

                serve_wait <= '0';
                serve_timer <= 0;

            --------------------------------------------------------
            -- Initial launch from GO -> PLAYING.
            --------------------------------------------------------
            elsif launch_ball = '1' then
                ball_x_pos <= 960;
                ball_y_pos <= 500;

                if random_reg(0) = '1' then
                    ball_dx <= 5;
                else
                    ball_dx <= -5;
                end if;

                if random_reg(1) = '1' then
                    ball_dy <= 5;
                else
                    ball_dy <= -5;
                end if;

                serve_wait <= '0';
                serve_timer <= 0;

            --------------------------------------------------------
            -- Pre-game states always hold the ball at centre.
            --------------------------------------------------------
            elsif center_ball = '1' then
                ball_x_pos <= 960;
                ball_y_pos <= 500;

            --------------------------------------------------------
            -- Once scoring reports GAMEOVER, stop all ball physics.
            --------------------------------------------------------
            elsif scoring_game_over = '1' then
                serve_wait <= '0';

            --------------------------------------------------------
            -- PLAYING
            --------------------------------------------------------
            elsif play_active = '1' then

                -- Pause has priority over ball movement.
                if pause_switch = '1' then
                    null;

                elsif serve_wait = '1' then

                    ------------------------------------------------
                    -- POST-SCORE SERVE WAIT
                    -- Ball remains at centre for 90 frame ticks.
                    ------------------------------------------------
                    ball_x_pos <= 960;
                    ball_y_pos <= 500;

                    if frame_tick = '1' then
                        serve_timer <= serve_timer + 1;

                        if serve_timer >= 89 then
                            serve_timer <= 0;

                            if random_reg(0) = '1' then
                                ball_dx <= ball_speed;
                            else
                                ball_dx <= -ball_speed;
                            end if;

                            if random_reg(1) = '1' then
                                ball_dy <= ball_speed;
                            else
                                ball_dy <= -ball_speed;
                            end if;

                            serve_wait <= '0';
                        end if;
                    end if;

                elsif frame_tick = '1' then

                    ------------------------------------------------
                    -- Calculate next ball position.
                    ------------------------------------------------
                    next_x := ball_x_pos + ball_dx;
                    next_y := ball_y_pos + ball_dy;

                    ------------------------------------------------
                    -- LEFT WALL
                    ------------------------------------------------
                    if next_x <= 20 then
                        wall_event <= '1';

                        if random_reg(2) = '1' then
                            ball_dx <= 5;
                        else
                            ball_dx <= 8;
                        end if;

                        next_x := 20;
                    end if;

                    ------------------------------------------------
                    -- RIGHT WALL
                    ------------------------------------------------
                    if next_x >= 1900 then
                        wall_event <= '1';

                        if random_reg(3) = '1' then
                            ball_dx <= -5;
                        else
                            ball_dx <= -8;
                        end if;

                        next_x := 1900;
                    end if;

                    ------------------------------------------------
                    -- PLAYER 1 BOTTOM PADDLE
                    ------------------------------------------------
                    if
                        (next_x + 20 >= paddle_x) and
                        (next_x - 20 <= paddle_x + 280) and
                        (next_y + 20 >= 840) and
                        (next_y - 20 <= 880) and
                        (ball_dy > 0)
                    then
                        bounce_event <= '1';

                        if next_x < paddle_x + 56 then
                            ball_dx <= -ball_speed;

                        elsif next_x < paddle_x + 112 then
                            ball_dx <= -(ball_speed / 2);

                        elsif next_x < paddle_x + 168 then
                            ball_dx <= 0;

                        elsif next_x < paddle_x + 224 then
                            ball_dx <= (ball_speed / 2);

                        else
                            ball_dx <= ball_speed;
                        end if;

                        if ball_speed < 12 then
                            ball_speed <= ball_speed + 1;
                        end if;

                        ball_dy <= -ball_speed;
                        next_y := 840;
                    end if;

                    ------------------------------------------------
                    -- PLAYER 2 TOP PADDLE
                    ------------------------------------------------
                    if
                        (next_x + 20 >= paddle2_x) and
                        (next_x - 20 <= paddle2_x + 280) and
                        (next_y - 20 <= 160) and
                        (next_y + 20 >= 120) and
                        (ball_dy < 0)
                    then
                        bounce_event <= '1';

                        if next_x < paddle2_x + 56 then
                            ball_dx <= -ball_speed;

                        elsif next_x < paddle2_x + 112 then
                            ball_dx <= -(ball_speed / 2);

                        elsif next_x < paddle2_x + 168 then
                            ball_dx <= 0;

                        elsif next_x < paddle2_x + 224 then
                            ball_dx <= (ball_speed / 2);

                        else
                            ball_dx <= ball_speed;
                        end if;

                        if ball_speed < 12 then
                            ball_speed <= ball_speed + 1;
                        end if;

                        ball_dy <= ball_speed;
                        next_y := 160;
                    end if;

                    ------------------------------------------------
                    -- BALL MISSED
                    ------------------------------------------------
                    if (next_y >= 1060) or (next_y <= 20) then

                        if next_y >= 1060 then
                            player1_miss <= '1';
                        elsif next_y <= 20 then
                            player2_miss <= '1';
                        end if;

                        -- Reset round immediately.
                        ball_x_pos <= 960;
                        ball_y_pos <= 500;

                        ball_speed <= 5;
                        serve_wait <= '1';
                        serve_timer <= 0;

                    else
                        ball_x_pos <= next_x;
                        ball_y_pos <= next_y;
                    end if;
                end if;
            end if;
        end if;
    end process;

    ball_x <= ball_x_pos;
    ball_y <= ball_y_pos;

end architecture;
