library ieee;
use ieee.std_logic_1164.all;
-- System integration layer. Large datapaths stay inside their own modules;
-- reset and clock-domain handshakes are isolated in PONG_SUPPORT_CIRCUITRY.
entity PONG_SYSTEM is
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

    AUD_BCLK      : inout std_logic;
    AUD_DACLRCK   : inout std_logic;
    AUD_DACDAT    : out std_logic;
    AUD_XCK       : out std_logic;
    FPGA_I2C_SCLK : out std_logic;
    FPGA_I2C_SDAT : inout std_logic
);
end entity PONG_SYSTEM;

architecture Structural of PONG_SYSTEM is
    signal pixel_clk  : std_logic;
    signal pll_locked : std_logic;
    signal reset_n    : std_logic;
    signal frame_tick_sig  : std_logic;
    signal game_frame_tick : std_logic;

    -- GAME_ENGINE outputs.
    signal ball_x_sig    : integer range 0 to 1920;
    signal ball_y_sig    : integer range 0 to 1080;
    signal paddle_x_sig  : integer range 0 to 1920;
    signal paddle2_x_sig : integer range 0 to 1920;
    signal game_state_sig : integer range 0 to 9;
    signal player1_score_sig : integer range 0 to 10;
    signal player2_score_sig : integer range 0 to 10;
    signal menu_selection_sig : integer range 0 to 4;
    signal help_page_sig : integer range 0 to 3;
    signal help_cursor_sig : integer range 0 to 1;
    signal sound_enable_sig : std_logic;
    signal animation_enable_sig : std_logic;
    signal game_mode_sig : integer range 0 to 2;
    signal mode_page_sig : std_logic;
    signal mode_cursor_sig : integer range 0 to 5;
    signal mode_selection_sig : integer range 0 to 1;
    signal multiplayer_selection_sig : integer range 0 to 1;
    signal computer_difficulty_sig : integer range 0 to 2;
    signal ranked_mode_sig : std_logic;
    signal ranked_selection_sig : std_logic;

    -- GAME_ENGINE -> AUDIO_TOP event toggles.
    signal audio_bounce_toggle   : std_logic;
    signal audio_wall_toggle     : std_logic;
    signal audio_score_toggle    : std_logic;
    signal audio_gameover_toggle : std_logic;
    signal audio_serve_toggle    : std_logic;

    -- Frame-coherent game state from support/CDC module into VGA_TOP.
    signal vga_ball_x    : integer range 0 to 1920;
    signal vga_ball_y    : integer range 0 to 1080;
    signal vga_paddle_x  : integer range 0 to 1920;
    signal vga_paddle2_x : integer range 0 to 1920;
    signal vga_game_state : integer range 0 to 9;
    signal vga_p1_score   : integer range 0 to 10;
    signal vga_p2_score   : integer range 0 to 10;
    signal vga_menu       : integer range 0 to 4;
    signal vga_help_page  : integer range 0 to 3;
    signal vga_help_cursor : integer range 0 to 1;
    signal vga_sound      : std_logic;
    signal vga_animation  : std_logic;
    signal vga_game_mode  : integer range 0 to 2;
    signal vga_mode_page  : std_logic;
    signal vga_mode_cursor : integer range 0 to 5;
    signal vga_mode_sel    : integer range 0 to 1;
    signal vga_multi_sel   : integer range 0 to 1;
    signal vga_computer_difficulty : integer range 0 to 2;
    signal vga_ranked_mode : std_logic;
    signal vga_ranked_selection : std_logic;

    component pll is
        port(
            refclk   : in std_logic;
            rst      : in std_logic;
            outclk_0 : out std_logic;
            locked   : out std_logic
        );
    end component;
begin
    ------------------------------------------------------------
    -- PLL and board-level clock outputs
    ------------------------------------------------------------
    pll_inst : pll
        port map (
            refclk => CLOCK_50,
            rst => not reset_n,
            outclk_0 => pixel_clk,
            locked => pll_locked
        );

    VGA_CLK  <= pixel_clk;
    VGA_SYNC <= '0';

    ------------------------------------------------------------
    -- Low-cost support block: power-on reset and frame-pulse CDC
    ------------------------------------------------------------
    support_inst : entity work.PONG_SUPPORT_CIRCUITRY
        port map (
            clk_sys_i => CLOCK_50,
            clk_pixel_i => pixel_clk,
            pll_locked_i => pll_locked,
            frame_tick_i => frame_tick_sig,
            reset_n_o => reset_n,
            game_frame_tick_o => game_frame_tick
        );

    -- Dedicated wide-bus bridge keeps multi-bit CDC logic out of PONG_SYSTEM.
    game_vga_bridge_inst : entity work.PONG_GAME_VGA_BRIDGE
        port map (
            clk_sys_i => CLOCK_50,
            clk_pixel_i => pixel_clk,
            pll_locked_i => pll_locked,
            reset_n_i => reset_n,
            game_frame_tick_i => game_frame_tick,

            ball_x_i => ball_x_sig,
            ball_y_i => ball_y_sig,
            paddle_x_i => paddle_x_sig,
            paddle2_x_i => paddle2_x_sig,
            game_state_i => game_state_sig,
            player1_score_i => player1_score_sig,
            player2_score_i => player2_score_sig,
            menu_selection_i => menu_selection_sig,
            help_page_i => help_page_sig,
            help_cursor_i => help_cursor_sig,
            sound_enable_i => sound_enable_sig,
            animation_enable_i => animation_enable_sig,
            game_mode_i => game_mode_sig,
            mode_page_i => mode_page_sig,
            mode_cursor_i => mode_cursor_sig,
            mode_selection_i => mode_selection_sig,
            multiplayer_selection_i => multiplayer_selection_sig,
            computer_difficulty_i => computer_difficulty_sig,
            ranked_mode_i => ranked_mode_sig,
            ranked_selection_i => ranked_selection_sig,

            vga_ball_x_o => vga_ball_x,
            vga_ball_y_o => vga_ball_y,
            vga_paddle_x_o => vga_paddle_x,
            vga_paddle2_x_o => vga_paddle2_x,
            vga_game_state_o => vga_game_state,
            vga_p1_score_o => vga_p1_score,
            vga_p2_score_o => vga_p2_score,
            vga_menu_o => vga_menu,
            vga_help_page_o => vga_help_page,
            vga_help_cursor_o => vga_help_cursor,
            vga_sound_o => vga_sound,
            vga_animation_o => vga_animation,
            vga_game_mode_o => vga_game_mode,
            vga_mode_page_o => vga_mode_page,
            vga_mode_cursor_o => vga_mode_cursor,
            vga_mode_sel_o => vga_mode_sel,
            vga_multi_sel_o => vga_multi_sel,
            vga_computer_difficulty_o => vga_computer_difficulty,
            vga_ranked_mode_o => vga_ranked_mode,
            vga_ranked_selection_o => vga_ranked_selection
        );

    ------------------------------------------------------------
    -- Main functional top modules
    ------------------------------------------------------------
    game_inst : entity work.GAME_ENGINE
        port map (
            clk => CLOCK_50,
            reset_n => reset_n,
            frame_tick => game_frame_tick,
            SW => SW,
            KEY0 => KEY(0),
            KEY1 => KEY(1),
            KEY2 => KEY(2),

            menu_selection => menu_selection_sig,
            help_page => help_page_sig,
            help_cursor => help_cursor_sig,
            sound_enable => sound_enable_sig,
            animation_enable => animation_enable_sig,
            game_mode => game_mode_sig,
            mode_page => mode_page_sig,
            mode_cursor => mode_cursor_sig,
            mode_selection => mode_selection_sig,
            multiplayer_selection => multiplayer_selection_sig,
            computer_difficulty => computer_difficulty_sig,
            ranked_mode => ranked_mode_sig,
            ranked_selection => ranked_selection_sig,

            ball_x => ball_x_sig,
            ball_y => ball_y_sig,
            paddle_x => paddle_x_sig,
            paddle2_x => paddle2_x_sig,
            game_state_out => game_state_sig,
            player1_score => player1_score_sig,
            player2_score => player2_score_sig,
            winner => open,

            audio_bounce_toggle => audio_bounce_toggle,
            audio_wall_toggle => audio_wall_toggle,
            audio_score_toggle => audio_score_toggle,
            audio_gameover_toggle => audio_gameover_toggle,
            audio_serve_toggle => audio_serve_toggle,
            audio_melody_enable => open
        );

    audio_top_inst : entity work.AUDIO_TOP
        port map (
            CLOCK_50 => CLOCK_50,
            reset_n => reset_n,
            sound_enable => sound_enable_sig,
            bounce_toggle => audio_bounce_toggle,
            wall_toggle => audio_wall_toggle,
            score_toggle => audio_score_toggle,
            gameover_toggle => audio_gameover_toggle,
            serve_toggle => audio_serve_toggle,
            AUD_BCLK => AUD_BCLK,
            AUD_DACLRCK => AUD_DACLRCK,
            AUD_DACDAT => AUD_DACDAT,
            AUD_XCK => AUD_XCK,
            FPGA_I2C_SCLK => FPGA_I2C_SCLK,
            FPGA_I2C_SDAT => FPGA_I2C_SDAT,
            debug_audio_clk_toggle => open,
            debug_audio_pll_locked => open,
            debug_codec_configured => open,
            debug_codec_error => open,
            debug_codec_ready => open,
            debug_event_synced_toggle => open,
            debug_i2s_active_toggle => open
        );

    vga_top_inst : entity work.VGA_TOP
        port map (
            clk => pixel_clk,
            reset_n => pll_locked,
            game_state => vga_game_state,
            menu_selection => vga_menu,
            help_page => vga_help_page,
            help_cursor => vga_help_cursor,
            sound_enable => vga_sound,
            animation_enable => vga_animation,
            game_mode => vga_game_mode,
            mode_page => vga_mode_page,
            mode_cursor => vga_mode_cursor,
            mode_selection => vga_mode_sel,
            multiplayer_selection => vga_multi_sel,
            computer_difficulty => vga_computer_difficulty,
            ranked_mode => vga_ranked_mode,
            ranked_selection => vga_ranked_selection,
            ball_x => vga_ball_x,
            ball_y => vga_ball_y,
            paddle_x => vga_paddle_x,
            paddle2_x => vga_paddle2_x,
            player1_score => vga_p1_score,
            player2_score => vga_p2_score,
            VGA_R => VGA_R,
            VGA_G => VGA_G,
            VGA_B => VGA_B,
            VGA_HS => VGA_HS,
            VGA_VS => VGA_VS,
            VGA_BLANK => VGA_BLANK,
            frame_tick => frame_tick_sig
        );
end architecture Structural;
