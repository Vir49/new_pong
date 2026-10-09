library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity BOT_CONTROLLER is
    port(
        clk            : in  std_logic;
        reset_n        : in  std_logic;
        frame_tick     : in  std_logic;
        enable         : in  std_logic;
        pause_active   : in  std_logic;
        reset_bot      : in  std_logic;

        -- Difficulty is ONLY used by VS COMPUTER.
        -- 0 = EASY, 1 = MEDIUM, 2 = HARD.
        difficulty     : in  integer range 0 to 2;

        ball_x         : in  integer range 0 to 1920;
        ball_y         : in  integer range 0 to 1080;
        paddle2_x      : in  integer range 0 to 1920;

        bot_right      : out std_logic;
        bot_left       : out std_logic;
        bot_step       : out integer range 1 to 10
    );
end entity;

architecture rtl of BOT_CONTROLLER is
    signal prev_ball_x : integer range 0 to 1920 := 960;
    signal prev_ball_y : integer range 0 to 1080 := 540;
begin

    process(clk)
        variable vx_est       : integer;
        variable vy_est       : integer;
        variable target_x     : integer;
        variable paddle_ctr   : integer;
        variable error_x      : integer;
        variable ai_step      : integer;
        variable deadband     : integer;
        variable react_y      : integer;
        variable prediction   : integer;
    begin
        if rising_edge(clk) then

            -- These are frame-rate commands.  Hold them between frame_tick
            -- pulses because PADDLE_CONTROLLER samples only on frame_tick.
            if reset_n = '0' or reset_bot = '1' or enable = '0' then
                bot_right   <= '0';
                bot_left    <= '0';
                bot_step    <= 4;
                prev_ball_x <= ball_x;
                prev_ball_y <= ball_y;

            elsif frame_tick = '1' then

                vx_est := ball_x - prev_ball_x;
                vy_est := ball_y - prev_ball_y;

                prev_ball_x <= ball_x;
                prev_ball_y <= ball_y;

                if pause_active = '0' then

                    ------------------------------------------------
                    -- Difficulty is confined to the bot behaviour.
                    ------------------------------------------------
                    case difficulty is
                        when 0 =>
                            -- EASY: reacts late and moves slowly.
                            ai_step    := 4;
                            deadband   := 70;
                            react_y    := 720;
                            prediction := 4;

                        when 1 =>
                            -- MEDIUM: reacts earlier and predicts a little.
                            ai_step    := 7;
                            deadband   := 35;
                            react_y    := 850;
                            prediction := 8;

                        when others =>
                            -- HARD: reacts quickly and tracks aggressively.
                            ai_step    := 10;
                            deadband   := 16;
                            react_y    := 1080;
                            prediction := 12;
                    end case;
                    bot_step <= ai_step;

                    ------------------------------------------------
                    -- The bot controls PLAYER 2 (top paddle) against P1.
                    -- While the ball is travelling toward the top or has
                    -- entered the reaction zone, move toward its x position.
                    -- Otherwise return toward screen centre.
                    ------------------------------------------------
                    if (vy_est < 0) or (ball_y <= react_y) then
                        target_x := ball_x + (vx_est * prediction);
                    else
                        target_x := 960;
                    end if;

                    -- Keep the target within the paddle-centre range.
                    if target_x < 140 then
                        target_x := 140;
                    elsif target_x > 1780 then
                        target_x := 1780;
                    end if;

                    paddle_ctr := paddle2_x + 140;
                    error_x := target_x - paddle_ctr;

                    if error_x > deadband then
                        bot_right <= '1';
                        bot_left  <= '0';
                    elsif error_x < -deadband then
                        bot_right <= '0';
                        bot_left  <= '1';
                    else
                        bot_right <= '0';
                        bot_left  <= '0';
                    end if;

                else
                    bot_right <= '0';
                    bot_left  <= '0';
                end if;
            end if;
        end if;
    end process;

end architecture;
