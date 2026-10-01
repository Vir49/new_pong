library ieee;
use ieee.std_logic_1164.all;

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
    FPGA_I2C_SDAT : inout std_logic
);
end entity AUDIO_TOP;


architecture Behavioral of AUDIO_TOP is

    signal audio_clk        : std_logic;
    signal audio_pll_locked : std_logic;

    signal codec_ready : std_logic;
    signal codec_error : std_logic;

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
    -- Melody is permanently disabled.
    --------------------------------------------------------------------

    tone_inst : entity work.i2s_tone_generator
    port map(
        reset_n       => reset_n,
        codec_ready   => codec_ready,

        melody_enable => '0',

        -- Sound muting is performed in GAME_ENGINE by gating the
        -- audio event sources.  Keep the I2S generator enabled.
        sound_enable  => '1',

        bounce_toggle   => bounce_toggle,
        wall_toggle     => wall_toggle,
        score_toggle    => score_toggle,
        gameover_toggle => gameover_toggle,
        serve_toggle    => serve_toggle,

        aud_bclk    => AUD_BCLK,
        aud_daclrck => AUD_DACLRCK,
        aud_dacdat  => AUD_DACDAT
    );

end architecture Behavioral;