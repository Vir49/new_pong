library ieee;
use ieee.std_logic_1164.all;

-- Board-level top. Keep this entity limited to module interconnect so the
-- PONG_SYSTEM hierarchy contains the actual game, VGA, CDC, PLL and audio logic.
entity PONG_TOP is
port(
    CLOCK_50  : in std_logic;
    KEY       : in std_logic_vector(2 downto 0);
    SW        : in std_logic_vector(4 downto 0);

    VGA_R     : out std_logic_vector(7 downto 0);
    VGA_G     : out std_logic_vector(7 downto 0);
    VGA_B     : out std_logic_vector(7 downto 0);

    VGA_HS    : out std_logic;
    VGA_VS    : out std_logic;

    VGA_CLK   : out std_logic;
    VGA_BLANK : out std_logic;
    VGA_SYNC  : out std_logic;

    -- WM8731 audio interface
    AUD_BCLK      : inout std_logic;
    AUD_DACLRCK   : inout std_logic;
    AUD_DACDAT    : out std_logic;
    AUD_XCK       : out std_logic;

    -- FPGA side of DE1-SoC audio I2C multiplexer
    FPGA_I2C_SCLK : out std_logic;
    FPGA_I2C_SDAT : inout std_logic
);
end entity PONG_TOP;

architecture Structural of PONG_TOP is
begin
    system_inst : entity work.PONG_SYSTEM
        port map (
            CLOCK_50 => CLOCK_50,
            KEY => KEY,
            SW => SW,
            VGA_R => VGA_R,
            VGA_G => VGA_G,
            VGA_B => VGA_B,
            VGA_HS => VGA_HS,
            VGA_VS => VGA_VS,
            VGA_CLK => VGA_CLK,
            VGA_BLANK => VGA_BLANK,
            VGA_SYNC => VGA_SYNC,
            AUD_BCLK => AUD_BCLK,
            AUD_DACLRCK => AUD_DACLRCK,
            AUD_DACDAT => AUD_DACDAT,
            AUD_XCK => AUD_XCK,
            FPGA_I2C_SCLK => FPGA_I2C_SCLK,
            FPGA_I2C_SDAT => FPGA_I2C_SDAT
        );
end architecture Structural;
