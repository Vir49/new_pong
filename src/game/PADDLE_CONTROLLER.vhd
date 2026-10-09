library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity PADDLE_CONTROLLER is
    port(
        clk            : in  std_logic;
        reset_n        : in  std_logic;
        frame_tick     : in  std_logic;
        intro_active   : in  std_logic;
        pause_active   : in  std_logic;
        reset_paddles  : in  std_logic;

        -- VS COMPUTER command interface.  The AI itself lives in
        -- BOT_CONTROLLER; this block only moves the paddle.
        computer_enable : in std_logic;
        bot_right       : in std_logic;
        bot_left        : in std_logic;
        bot_step        : in integer range 1 to 10;

        p1_right       : in std_logic;
        p1_left        : in std_logic;
        p1_last_dir    : in std_logic;

        p2_right       : in std_logic;
        p2_left        : in std_logic;
        p2_last_dir    : in std_logic;

        paddle_x       : out integer range 0 to 1920;
        paddle2_x      : out integer range 0 to 1920
    );
end entity;

architecture Behavioral of PADDLE_CONTROLLER is
    signal paddle_x_pos  : integer range 0 to 1920 := 820;
    signal paddle2_x_pos : integer range 0 to 1920 := 820;
begin

    process(clk)
    begin
        if rising_edge(clk) then

            if intro_active = '1' then
                paddle_x_pos  <= 820;
                paddle2_x_pos <= 820;

            elsif reset_n = '0' then
                paddle_x_pos  <= 820;
                paddle2_x_pos <= 820;

            elsif reset_paddles = '1' then
                paddle_x_pos  <= 820;
                paddle2_x_pos <= 820;

            elsif frame_tick = '1' then

                if pause_active = '0' then

                    ----------------------------------------------------
                    -- PLAYER 1 PADDLE
                    -- SW0 = RIGHT
                    -- SW1 = LEFT
                    ----------------------------------------------------
                    if p1_right = '1' and p1_left = '0' then
                        if paddle_x_pos < 1640 then
                            paddle_x_pos <= paddle_x_pos + 10;
                        end if;
                    elsif p1_left = '1' and p1_right = '0' then
                        if paddle_x_pos > 0 then
                            paddle_x_pos <= paddle_x_pos - 10;
                        end if;
                    elsif p1_right = '1' and p1_left = '1' then
                        if p1_last_dir = '1' then
                            if paddle_x_pos < 1640 then
                                paddle_x_pos <= paddle_x_pos + 10;
                            end if;
                        else
                            if paddle_x_pos > 0 then
                                paddle_x_pos <= paddle_x_pos - 10;
                            end if;
                        end if;
                    end if;

                    ----------------------------------------------------
                    -- PLAYER 2 / COMPUTER PADDLE
                    ----------------------------------------------------
                    if computer_enable = '1' then

                        if bot_right = '1' and bot_left = '0' then
                            if paddle2_x_pos < 1640 then
                                if paddle2_x_pos + bot_step > 1640 then
                                    paddle2_x_pos <= 1640;
                                else
                                    paddle2_x_pos <= paddle2_x_pos + bot_step;
                                end if;
                            end if;
                        elsif bot_left = '1' and bot_right = '0' then
                            if paddle2_x_pos > 0 then
                                if paddle2_x_pos - bot_step < 0 then
                                    paddle2_x_pos <= 0;
                                else
                                    paddle2_x_pos <= paddle2_x_pos - bot_step;
                                end if;
                            end if;
                        end if;

                    else

                        ------------------------------------------------
                        -- VS PLAYER: existing SW2/SW3 behaviour.
                        ------------------------------------------------
                        if p2_right = '1' and p2_left = '0' then
                            if paddle2_x_pos < 1640 then
                                paddle2_x_pos <= paddle2_x_pos + 10;
                            end if;

                        elsif p2_left = '1' and p2_right = '0' then
                            if paddle2_x_pos > 0 then
                                paddle2_x_pos <= paddle2_x_pos - 10;
                            end if;

                        elsif p2_right = '1' and p2_left = '1' then
                            if p2_last_dir = '1' then
                                if paddle2_x_pos < 1640 then
                                    paddle2_x_pos <= paddle2_x_pos + 10;
                                end if;
                            else
                                if paddle2_x_pos > 0 then
                                    paddle2_x_pos <= paddle2_x_pos - 10;
                                end if;
                            end if;
                        end if;

                    end if;

                end if;
            end if;
        end if;
    end process;

    paddle_x  <= paddle_x_pos;
    paddle2_x <= paddle2_x_pos;

end architecture;
