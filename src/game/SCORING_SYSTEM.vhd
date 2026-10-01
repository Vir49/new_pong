library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity SCORING_SYSTEM is
port(
    clk           : in  std_logic;
    reset_n       : in  std_logic;

    player1_miss  : in  std_logic;
    player2_miss  : in  std_logic;

    new_game      : in  std_logic;

    player1_score : out integer range 0 to 10;
    player2_score : out integer range 0 to 10;

    game_over     : out std_logic;

    -- "00" = no winner
    -- "01" = player 1
    -- "10" = player 2
    winner        : out std_logic_vector(1 downto 0)
);
end entity;


architecture Behavioral of SCORING_SYSTEM is

    signal p1_score_reg : integer range 0 to 10 := 0;
    signal p2_score_reg : integer range 0 to 10 := 0;

    signal game_over_reg : std_logic := '0';

    signal winner_reg : std_logic_vector(1 downto 0) := "00";

begin

    player1_score <= p1_score_reg;
    player2_score <= p2_score_reg;

    game_over <= game_over_reg;

    winner <= winner_reg;


    process(clk, reset_n)

    begin

        if reset_n = '0' then

            p1_score_reg <= 0;
            p2_score_reg <= 0;

            game_over_reg <= '0';

            winner_reg <= "00";


        elsif rising_edge(clk) then

            ----------------------------------------------------
            -- START COMPLETELY NEW GAME
            ----------------------------------------------------

            if new_game = '1' then

                p1_score_reg <= 0;
                p2_score_reg <= 0;

                game_over_reg <= '0';

                winner_reg <= "00";


            ----------------------------------------------------
            -- NORMAL SCORING
            ----------------------------------------------------

            elsif game_over_reg = '0' then

                ------------------------------------------------
                -- PLAYER 1 MISSED
                -- PLAYER 2 GETS POINT
                ------------------------------------------------

                if player1_miss = '1' then

                    if p2_score_reg < 10 then

                        p2_score_reg <= p2_score_reg + 1;

                    end if;

                    -- 9 -> 10
                    if p2_score_reg = 9 then

                        game_over_reg <= '1';

                        winner_reg <= "10";

                    end if;


                ------------------------------------------------
                -- PLAYER 2 MISSED
                -- PLAYER 1 GETS POINT
                ------------------------------------------------

                elsif player2_miss = '1' then

                    if p1_score_reg < 10 then

                        p1_score_reg <= p1_score_reg + 1;

                    end if;

                    -- 9 -> 10
                    if p1_score_reg = 9 then

                        game_over_reg <= '1';

                        winner_reg <= "01";

                    end if;

                end if;

            end if;

        end if;

    end process;

end architecture;