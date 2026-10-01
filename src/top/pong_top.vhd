library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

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


architecture Behavioral of PONG_TOP is

    ------------------------------------------------------------
    -- VIDEO
    ------------------------------------------------------------

    signal pixel_clk  : std_logic;
    signal pll_locked : std_logic;

    signal audio_reset_n : std_logic;
    signal video_reset_n : std_logic;


    ------------------------------------------------------------
    -- GAME
    ------------------------------------------------------------

    signal ball_x_sig    : integer range 0 to 1920;
    signal ball_y_sig    : integer range 0 to 1080;

    signal paddle_x_sig  : integer range 0 to 1920;
    signal paddle2_x_sig : integer range 0 to 1920;

    signal frame_tick_sig : std_logic;
    signal game_state_sig : integer range 0 to 9;

    signal player1_score_sig : integer range 0 to 10;
    signal player2_score_sig : integer range 0 to 10;

    signal winner_sig : std_logic_vector(1 downto 0);

    signal menu_selection_sig : integer range 0 to 4;
    signal sound_enable_sig   : std_logic;
    signal animation_enable_sig : std_logic;

    signal game_mode_sig             : integer range 0 to 2;
    signal mode_page_sig             : std_logic;
    signal mode_cursor_sig           : integer range 0 to 4;
    signal mode_selection_sig        : integer range 0 to 1;
    signal multiplayer_selection_sig : integer range 0 to 1;


    ------------------------------------------------------------
    -- GAME -> AUDIO EVENT TOGGLES
    ------------------------------------------------------------

    signal audio_bounce_toggle   : std_logic;
    signal audio_wall_toggle     : std_logic;
    signal audio_score_toggle    : std_logic;
    signal audio_gameover_toggle : std_logic;
    signal audio_serve_toggle    : std_logic;


    ------------------------------------------------------------
    -- EXISTING VIDEO PLL
    ------------------------------------------------------------

    component pll
    port(
        refclk   : in std_logic;
        rst      : in std_logic;
        outclk_0 : out std_logic;
        locked   : out std_logic
    );
    end component;


begin

    ------------------------------------------------------------
    -- KEY0
    -- KEY[0] is the MENU/RUN control: 0 = MENU, 1 = RUN/SELECT.
    -- KEY[1] is the DOWN navigation pushbutton.
    ------------------------------------------------------------

    -- KEY0 is consumed by GAME_ENGINE for menu/game control.
    -- Audio and VGA stay initialized independently of KEY0.
    audio_reset_n  <= pll_locked;       -- audio initializes once, independent of KEY0
    video_reset_n <= pll_locked;   -- VGA must keep running while KEY0=0 menu


    ------------------------------------------------------------
    -- VIDEO PLL
    ------------------------------------------------------------

    pll_inst : pll
    port map(
        refclk   => CLOCK_50,
        rst      => '0',
        outclk_0 => pixel_clk,
        locked   => pll_locked
    );


    ------------------------------------------------------------
    -- VGA CLOCK
    ------------------------------------------------------------

    VGA_CLK  <= pixel_clk;
    VGA_SYNC <= '0';


    ------------------------------------------------------------
    -- GAME ENGINE
    ------------------------------------------------------------

    game_inst : entity work.GAME_ENGINE
    port map(
        clk            => pixel_clk,
        reset_n        => pll_locked,
        frame_tick     => frame_tick_sig,
        SW             => SW,

        KEY0           => KEY(0),
        KEY1           => KEY(1),
        KEY2           => KEY(2),

        menu_selection   => menu_selection_sig,
        sound_enable     => sound_enable_sig,
        animation_enable => animation_enable_sig,

        game_mode             => game_mode_sig,
        mode_page             => mode_page_sig,
        mode_cursor           => mode_cursor_sig,
        mode_selection        => mode_selection_sig,
        multiplayer_selection => multiplayer_selection_sig,

        ball_x         => ball_x_sig,
        ball_y         => ball_y_sig,

        paddle_x       => paddle_x_sig,
        paddle2_x      => paddle2_x_sig,

        game_state_out => game_state_sig,

        player1_score  => player1_score_sig,
        player2_score  => player2_score_sig,

        winner         => winner_sig,

        audio_bounce_toggle   => audio_bounce_toggle,
        audio_wall_toggle     => audio_wall_toggle,
        audio_score_toggle    => audio_score_toggle,
        audio_gameover_toggle => audio_gameover_toggle,
        audio_serve_toggle    => audio_serve_toggle,
        audio_melody_enable   => open
    );


    ------------------------------------------------------------
    -- AUDIO SUBSYSTEM
    --
    -- All audio internals are now inside AUDIO_TOP.
    ------------------------------------------------------------

		audio_top_inst : entity work.AUDIO_TOP
		port map(
			 CLOCK_50 => CLOCK_50,
			 reset_n  => audio_reset_n,

             sound_enable    => sound_enable_sig,

			 bounce_toggle   => audio_bounce_toggle,
			 wall_toggle     => audio_wall_toggle,
			 score_toggle    => audio_score_toggle,
			 gameover_toggle => audio_gameover_toggle,
			 serve_toggle    => audio_serve_toggle,

			 AUD_BCLK    => AUD_BCLK,
			 AUD_DACLRCK => AUD_DACLRCK,
			 AUD_DACDAT  => AUD_DACDAT,
			 AUD_XCK     => AUD_XCK,

			 FPGA_I2C_SCLK => FPGA_I2C_SCLK,
			 FPGA_I2C_SDAT => FPGA_I2C_SDAT
		);

    ------------------------------------------------------------
    -- VGA SUBSYSTEM
    ------------------------------------------------------------

    vga_top_inst : entity work.VGA_TOP
    port map(
        clk => pixel_clk,
        reset_n => video_reset_n,

        game_state => game_state_sig,
        menu_selection   => menu_selection_sig,
        sound_enable     => sound_enable_sig,
        animation_enable => animation_enable_sig,

        game_mode             => game_mode_sig,
        mode_page             => mode_page_sig,
        mode_cursor           => mode_cursor_sig,
        mode_selection        => mode_selection_sig,
        multiplayer_selection => multiplayer_selection_sig,

        ball_x => ball_x_sig,
        ball_y => ball_y_sig,

        paddle_x  => paddle_x_sig,
        paddle2_x => paddle2_x_sig,

        player1_score => player1_score_sig,
        player2_score => player2_score_sig,

        VGA_R => VGA_R,
        VGA_G => VGA_G,
        VGA_B => VGA_B,

        VGA_HS => VGA_HS,
        VGA_VS => VGA_VS,
        VGA_BLANK => VGA_BLANK,

        frame_tick => frame_tick_sig
    );

end architecture Behavioral;