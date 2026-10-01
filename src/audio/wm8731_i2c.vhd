library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity wm8731_i2c is
    port (
        clk          : in    std_logic;  -- 18.432 MHz
        reset_n      : in    std_logic;  -- active low
        i2c_scl      : out   std_logic;
        i2c_sda      : inout std_logic;
        config_done  : out   std_logic;
        config_error : out   std_logic
    );
end entity;

architecture rtl of wm8731_i2c is

    -- WM8731 7-bit I2C address = 0x1A; write byte = 0x34.
    constant I2C_WRITE_ADDR  : std_logic_vector(7 downto 0) := x"34";

    -- 18.432 MHz / (2 * 92) = 100.174 kHz I2C clock.
    constant I2C_HALF_PERIOD : natural := 92;

    -- 50 ms wait, matching the timing margin used by the Terasic software
    -- reference after each WM8731 register write.
    constant WAIT_50MS       : natural := 921600;

    type config_array_t is array (0 to 11) of std_logic_vector(15 downto 0);

    -- Each word is {I2C register/control byte, register data byte}.
    -- These are the final playback settings used by Terasic's LINEOUT_PLAY path:
    --   reset, interface inactive, input volumes, line-out volume,
    --   analog path, digital path, power, I2S/master/16-bit,
    --   48-kHz sample-rate setting, interface active.
    constant CONFIG_WORDS : config_array_t := (
        0  => x"1E00", -- reg15 reset = 0
        1  => x"1200", -- reg9  inactive = 0
        2  => x"0017", -- reg0  left line-in volume
        3  => x"0217", -- reg1  right line-in volume
        4  => x"0479", -- reg2  left line-out volume, 0 dB
        5  => x"0679", -- reg3  right line-out volume, 0 dB
        6  => x"0816", -- reg4  DAC selected, mic muted, mic boost off
        7  => x"0A00", -- reg5  digital audio path, soft mute off
        8  => x"0C00", -- reg6  power management, blocks powered
        9  => x"0E42", -- reg7  I2S, 16-bit, codec master
        10 => x"1002", -- reg8  48 kHz with 18.432 MHz MCLK (BOSR=1)
        11 => x"1201"  -- reg9  interface active
    );

    type state_t is (
        ST_WAIT_BEFORE_START,
        ST_START_1,
        ST_START_2,
        ST_SEND_SETUP,
        ST_SEND_HIGH,
        ST_ACK_SETUP,
        ST_ACK_HIGH,
        ST_ACK_LOW,
        ST_STOP_1,
        ST_STOP_2,
        ST_STOP_3,
        ST_ERROR,
        ST_DONE
    );

    signal state : state_t := ST_WAIT_BEFORE_START;

    signal div_count  : natural range 0 to I2C_HALF_PERIOD := 0;
    signal wait_count : natural range 0 to WAIT_50MS := 0;

    signal cfg_index  : natural range 0 to 11 := 0;
    signal byte_index : natural range 0 to 2 := 0;
    signal bit_index  : natural range 0 to 7 := 7;

    signal tx_byte : std_logic_vector(7 downto 0) := I2C_WRITE_ADDR;

    signal scl_reg : std_logic := '1';
    signal sda_oe  : std_logic := '0';

    signal ack_bad : std_logic := '0';

begin

    i2c_scl <= scl_reg;
    i2c_sda <= '0' when sda_oe = '1' else 'Z';

    config_done  <= '1' when state = ST_DONE else '0';
    config_error <= '1' when state = ST_ERROR else '0';

    process(clk, reset_n)
    begin
        if reset_n = '0' then
            state      <= ST_WAIT_BEFORE_START;
            div_count  <= 0;
            wait_count <= 0;
            cfg_index  <= 0;
            byte_index <= 0;
            bit_index  <= 7;
            tx_byte    <= I2C_WRITE_ADDR;
            scl_reg    <= '1';
            sda_oe     <= '0';
            ack_bad    <= '0';

        elsif rising_edge(clk) then

            case state is

                -- Wait 50 ms before the first transaction.
                when ST_WAIT_BEFORE_START =>
                    scl_reg <= '1';
                    sda_oe  <= '0';
                    div_count <= 0;

                    if wait_count < WAIT_50MS then
                        wait_count <= wait_count + 1;
                    else
                        wait_count <= 0;
                        byte_index <= 0;
                        bit_index <= 7;
                        tx_byte <= I2C_WRITE_ADDR;
                        state <= ST_START_1;
                    end if;

                -- START: SDA high -> low while SCL is high.
                when ST_START_1 =>
                    scl_reg <= '1';
                    sda_oe  <= '0';

                    if div_count < I2C_HALF_PERIOD then
                        div_count <= div_count + 1;
                    else
                        div_count <= 0;
                        sda_oe <= '1';
                        state <= ST_START_2;
                    end if;

                when ST_START_2 =>
                    scl_reg <= '1';

                    if div_count < I2C_HALF_PERIOD then
                        div_count <= div_count + 1;
                    else
                        div_count <= 0;
                        scl_reg <= '0';
                        state <= ST_SEND_SETUP;
                    end if;

                -- Put the next data bit on SDA while SCL is low.
                when ST_SEND_SETUP =>
                    scl_reg <= '0';

                    if tx_byte(bit_index) = '0' then
                        sda_oe <= '1';
                    else
                        sda_oe <= '0';
                    end if;

                    if div_count < I2C_HALF_PERIOD then
                        div_count <= div_count + 1;
                    else
                        div_count <= 0;
                        scl_reg <= '1';
                        state <= ST_SEND_HIGH;
                    end if;

                -- Keep SCL high for half a period; receiver samples here.
                when ST_SEND_HIGH =>
                    scl_reg <= '1';

                    if div_count < I2C_HALF_PERIOD then
                        div_count <= div_count + 1;
                    else
                        div_count <= 0;
                        scl_reg <= '0';

                        if bit_index = 0 then
                            state <= ST_ACK_SETUP;
                        else
                            bit_index <= bit_index - 1;
                            state <= ST_SEND_SETUP;
                        end if;
                    end if;

                -- Release SDA for the slave ACK bit.
                when ST_ACK_SETUP =>
                    scl_reg <= '0';
                    sda_oe  <= '0';

                    if div_count < I2C_HALF_PERIOD then
                        div_count <= div_count + 1;
                    else
                        div_count <= 0;
                        scl_reg <= '1';
                        state <= ST_ACK_HIGH;
                    end if;

                -- Sample ACK while SCL is high.
                when ST_ACK_HIGH =>
                    scl_reg <= '1';

                    if div_count < I2C_HALF_PERIOD then
                        div_count <= div_count + 1;
                    else
                        div_count <= 0;
                        scl_reg <= '0';

                        if i2c_sda /= '0' then
                            ack_bad <= '1';
                        end if;

                        state <= ST_ACK_LOW;
                    end if;

                when ST_ACK_LOW =>
                    scl_reg <= '0';
                    sda_oe  <= '0';

                    if div_count < I2C_HALF_PERIOD then
                        div_count <= div_count + 1;
                    else
                        div_count <= 0;

                        if ack_bad = '1' then
                            state <= ST_ERROR;
                        elsif byte_index = 0 then
                            byte_index <= 1;
                            bit_index <= 7;
                            tx_byte <= CONFIG_WORDS(cfg_index)(15 downto 8);
                            state <= ST_SEND_SETUP;
                        elsif byte_index = 1 then
                            byte_index <= 2;
                            bit_index <= 7;
                            tx_byte <= CONFIG_WORDS(cfg_index)(7 downto 0);
                            state <= ST_SEND_SETUP;
                        else
                            state <= ST_STOP_1;
                        end if;
                    end if;

                -- STOP: SDA low, then SCL high, then SDA high.
                when ST_STOP_1 =>
                    scl_reg <= '0';
                    sda_oe  <= '1';

                    if div_count < I2C_HALF_PERIOD then
                        div_count <= div_count + 1;
                    else
                        div_count <= 0;
                        scl_reg <= '1';
                        state <= ST_STOP_2;
                    end if;

                when ST_STOP_2 =>
                    scl_reg <= '1';
                    sda_oe  <= '1';

                    if div_count < I2C_HALF_PERIOD then
                        div_count <= div_count + 1;
                    else
                        div_count <= 0;
                        sda_oe <= '0';
                        state <= ST_STOP_3;
                    end if;

                when ST_STOP_3 =>
                    scl_reg <= '1';
                    sda_oe  <= '0';

                    if div_count < I2C_HALF_PERIOD then
                        div_count <= div_count + 1;
                    else
                        div_count <= 0;

                        if cfg_index = 11 then
                            -- Mark completion only after the interface-active
                            -- register has also received its ACK and STOP.
                            state <= ST_DONE;
                        else
                            cfg_index <= cfg_index + 1;
                            wait_count <= 0;
                            state <= ST_WAIT_BEFORE_START;
                        end if;
                    end if;

                when ST_ERROR =>
                    scl_reg <= '1';
                    sda_oe  <= '0';

                when ST_DONE =>
                    scl_reg <= '1';
                    sda_oe  <= '0';

            end case;
        end if;
    end process;

end architecture;
