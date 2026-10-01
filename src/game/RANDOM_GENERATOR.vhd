library ieee;
use ieee.std_logic_1164.all;

entity RANDOM_GENERATOR is
    port(
        clk        : in  std_logic;
        reset_n    : in  std_logic;
        random_out : out std_logic_vector(7 downto 0)
    );
end entity;

architecture Behavioral of RANDOM_GENERATOR is
    signal random_reg : std_logic_vector(7 downto 0) := "10101101";
begin

    process(clk, reset_n)
        variable feedback : std_logic;
    begin
        if reset_n = '0' then
            random_reg <= "10101101";
        elsif rising_edge(clk) then
            feedback :=
                random_reg(7) xor
                random_reg(5) xor
                random_reg(4) xor
                random_reg(3);

            random_reg <= random_reg(6 downto 0) & feedback;
        end if;
    end process;

    random_out <= random_reg;

end architecture;
