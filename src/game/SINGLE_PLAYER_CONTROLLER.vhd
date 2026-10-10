library ieee;
use ieee.std_logic_1164.all;

entity SINGLE_PLAYER_CONTROLLER is
    port(
        clk            : in  std_logic;
        reset_n        : in  std_logic;
        frame_tick     : in  std_logic;
        active         : in  std_logic;
        intro_active   : in  std_logic;
        pause_active   : in  std_logic;
        center_ball    : in  std_logic;
        launch_ball    : in  std_logic;
        paddle_x       : in  integer range 0 to 1920;
        random_reg     : in  std_logic_vector(7 downto 0);

        ball_x         : out integer range 0 to 1920;
        ball_y         : out integer range 0 to 1080;
        bounce_event   : out std_logic;
        wall_event     : out std_logic;
        ball_miss      : out std_logic
    );
end entity;

architecture Behavioral of SINGLE_PLAYER_CONTROLLER is

    -- Ball centre limits.  The 20-pixel radius keeps the ball inside
    -- the visible playfield/border.
    constant BALL_X_MIN : integer := 70;
    constant BALL_X_MAX : integer := 1850;
    constant BALL_Y_MIN : integer := 50;
    constant BALL_Y_MAX : integer := 1060;

    constant PADDLE_Y_TOP    : integer := 880;
    constant PADDLE_Y_BOTTOM : integer := 920;
    constant BALL_RADIUS     : integer := 20;

    signal ball_x_pos : integer range 20 to 1900 := 960;
    signal ball_y_pos : integer range 20 to 1060 := 500;

    signal ball_dx    : integer range -12 to 12 := 5;
    signal ball_dy    : integer range -12 to 12 := 5;
    signal ball_speed : integer range 3 to 12 := 5;

begin

    process(clk)
        variable next_x : integer;
        variable next_y : integer;
    begin
        if rising_edge(clk) then

            -- One-clock event pulses.
            bounce_event <= '0';
            wall_event   <= '0';
            ball_miss    <= '0';

            --------------------------------------------------------
            -- Reset / pre-game states
            --------------------------------------------------------
            if reset_n = '0' then
                ball_x_pos <= 960;
                ball_y_pos <= 500;
                ball_dx    <= 5;
                ball_dy    <= 5;
                ball_speed <= 5;

            elsif active = '0' then
                -- Keep the dedicated single-player state inert when another
                -- mode is selected.
                ball_x_pos <= 960;
                ball_y_pos <= 500;
                ball_dx    <= 5;
                ball_dy    <= 5;
                ball_speed <= 5;

            elsif intro_active = '1' then
                ball_x_pos <= 960;
                ball_y_pos <= 500;
                ball_dx    <= 5;
                ball_dy    <= 5;
                ball_speed <= 5;

            elsif launch_ball = '1' then
                ball_x_pos <= 960;
                ball_y_pos <= 500;
                ball_speed <= 5;

                if random_reg(0) = '1' then
                    ball_dx <= 5;
                else
                    ball_dx <= -5;
                end if;

                -- Start the single-player ball towards either the top
                -- or the paddle, based on the same project RNG.
                if random_reg(1) = '1' then
                    ball_dy <= -5;
                else
                    ball_dy <= 5;
                end if;

            elsif center_ball = '1' then
                ball_x_pos <= 960;
                ball_y_pos <= 500;
                ball_speed <= 5;

            elsif active = '1' then

                ----------------------------------------------------
                -- PAUSE
                ----------------------------------------------------
                if pause_active = '1' then
                    null;

                elsif frame_tick = '1' then

                    next_x := ball_x_pos + ball_dx;
                    next_y := ball_y_pos + ball_dy;

                    ------------------------------------------------
                    -- LEFT WALL
                    ------------------------------------------------
                    if next_x <= BALL_X_MIN then
                        next_x := BALL_X_MIN;
                        ball_dx <= abs(ball_dx);
                        wall_event <= '1';
                    end if;

                    ------------------------------------------------
                    -- RIGHT WALL
                    ------------------------------------------------
                    if next_x >= BALL_X_MAX then
                        next_x := BALL_X_MAX;
                        ball_dx <= -abs(ball_dx);
                        wall_event <= '1';
                    end if;

                    ------------------------------------------------
                    -- TOP BOUNDARY: BOUNCE, DO NOT SCORE/END GAME
                    ------------------------------------------------
                    if next_y <= BALL_Y_MIN and ball_dy < 0 then
                        next_y := BALL_Y_MIN;
                        ball_dy <= abs(ball_dy);
                        wall_event <= '1';
                    end if;

                    ------------------------------------------------
                    -- PLAYER PADDLE AT THE BOTTOM
                    ------------------------------------------------
                    if
                        (next_x + BALL_RADIUS >= paddle_x) and
                        (next_x - BALL_RADIUS <= paddle_x + 280) and
                        (next_y + BALL_RADIUS >= PADDLE_Y_TOP) and
                        (next_y - BALL_RADIUS <= PADDLE_Y_BOTTOM) and
                        (ball_dy > 0)
                    then
                        bounce_event <= '1';
                        next_y := PADDLE_Y_TOP - BALL_RADIUS;

                        -- Same five-zone paddle response used by the
                        -- existing multiplayer ball controller.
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
                    end if;

                    ------------------------------------------------
                    -- BOTTOM MISS FOR NOW:
                    -- No score, no game-over.  Simply reset the ball
                    -- to centre and send it upward again.
                    ------------------------------------------------
                    if next_y >= BALL_Y_MAX then
                        ball_miss  <= '1';
                        ball_x_pos <= 960;
                        ball_y_pos <= 500;
                        ball_speed <= 5;

                        if random_reg(0) = '1' then
                            ball_dx <= 5;
                        else
                            ball_dx <= -5;
                        end if;

                        ball_dy <= -5;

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

end architecture Behavioral;
