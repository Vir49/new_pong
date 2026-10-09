library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity AUDIO_TOP is
port(
    -- System
    CLOCK_50 : in std_logic;
    reset_n  : in std_logic;

    -- Menu-controlled master sound enable
    sound_enable    : in std_logic;

    -- Game sound-effect event toggles
    bounce_toggle   : in std_logic;
    wall_toggle     : in std_logic;
    score_toggle    : in std_logic;
    gameover_toggle : in std_logic;
    serve_toggle    : in std_logic;

    -- WM8731 audio interface
    AUD_BCLK    : inout std_logic;
    AUD_DACLRCK : inout std_logic;
    AUD_DACDAT  : out   std_logic;
    AUD_XCK     : out   std_logic;

    -- WM8731 I2C
    FPGA_I2C_SCLK : out   std_logic;
    FPGA_I2C_SDAT : inout std_logic;

    -- Debug status exported to PONG_TOP and then synchronized to CLOCK_50.
    debug_audio_pll_locked     : out std_logic;
    debug_audio_clk_toggle     : out std_logic;
    debug_codec_configured     : out std_logic;
    debug_codec_error          : out std_logic;
    debug_codec_ready          : out std_logic;
    debug_event_synced_toggle  : out std_logic;
    debug_i2s_active_toggle    : out std_logic
);
end entity AUDIO_TOP;


architecture Behavioral of AUDIO_TOP is

    signal audio_clk        : std_logic;
    signal audio_pll_locked : std_logic;

    signal codec_ready : std_logic;
    signal codec_error : std_logic;

    signal debug_audio_clk_tgl : std_logic := '0';
    signal debug_audio_clk_cnt : unsigned(19 downto 0) := (others => '0');

    component audio_pll
    port(
        refclk   : in  std_logic;
        rst      : in  std_logic;
        outclk_0 : out std_logic;
        locked   : out std_logic
    );
    end component;

begin

    --------------------------------------------------------------------
    -- AUDIO PLL
    --------------------------------------------------------------------
    -- The PLL is reset from the independent CLOCK_50 power-up reset.
    -- It is deliberately NOT dependent on the 148.4375 MHz VGA PLL.

    audio_pll_inst : audio_pll
    port map(
        refclk   => CLOCK_50,
        rst      => not reset_n,
        outclk_0 => audio_clk,
        locked   => audio_pll_locked
    );


    --------------------------------------------------------------------
    -- WM8731 MASTER CLOCK
    --------------------------------------------------------------------

    AUD_XCK <= audio_clk;


    --------------------------------------------------------------------
    -- WM8731 I2C CONFIGURATION
    --------------------------------------------------------------------

    codec_cfg_inst : entity work.wm8731_i2c
    port map(
        clk          => audio_clk,
        reset_n      => reset_n and audio_pll_locked,
        i2c_scl      => FPGA_I2C_SCLK,
        i2c_sda      => FPGA_I2C_SDAT,
        config_done  => codec_ready,
        config_error => codec_error
    );


    --------------------------------------------------------------------
    -- AUDIO SFX / I2S GENERATOR
    --
    -- The existing waveform/DDS/SFX algorithm is retained.
    -- codec_ready is synchronized inside the AUD_BCLK domain.
    --------------------------------------------------------------------

    tone_inst : entity work.i2s_tone_generator
    port map(
        reset_n       => reset_n and audio_pll_locked,
        codec_ready   => codec_ready,

        melody_enable => '0',
        sound_enable  => sound_enable,

        bounce_toggle   => bounce_toggle,
        wall_toggle     => wall_toggle,
        score_toggle    => score_toggle,
        gameover_toggle => gameover_toggle,
        serve_toggle    => serve_toggle,

        aud_bclk    => AUD_BCLK,
        aud_daclrck => AUD_DACLRCK,
        aud_dacdat  => AUD_DACDAT,

        debug_codec_ready         => debug_codec_ready,
        debug_event_synced_toggle => debug_event_synced_toggle,
        debug_i2s_active_toggle   => debug_i2s_active_toggle
    );


    --------------------------------------------------------------------
    -- AUDIO CLOCK HEARTBEAT
    --------------------------------------------------------------------

    process(audio_clk, reset_n)
    begin
        if reset_n = '0' then
            debug_audio_clk_cnt <= (others => '0');
            debug_audio_clk_tgl <= '0';
        elsif rising_edge(audio_clk) then
            if debug_audio_clk_cnt = to_unsigned(1048575, 20) then
                debug_audio_clk_cnt <= (others => '0');
                debug_audio_clk_tgl <= not debug_audio_clk_tgl;
            else
                debug_audio_clk_cnt <= debug_audio_clk_cnt + 1;
            end if;
        end if;
    end process;

    debug_audio_pll_locked <= audio_pll_locked;
    debug_audio_clk_toggle <= debug_audio_clk_tgl;
    debug_codec_configured <= codec_ready;
    debug_codec_error      <= codec_error;

end architecture Behavioral;
