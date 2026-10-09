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
    -- CLOCK / RESET
    ------------------------------------------------------------

    signal pixel_clk  : std_logic;
    signal pll_locked : std_logic;

    signal system_por_shift : std_logic_vector(5 downto 0) := (others => '0');
    signal system_reset_n   : std_logic;

    ------------------------------------------------------------
    -- VGA <-> GAME FRAME CDC
    --
    -- VGA produces one frame pulse in the 148.4375 MHz domain.
    -- It is converted to a toggle, synchronized into CLOCK_50,
    -- and reconstructed as a one-cycle GAME-domain frame tick.
    ------------------------------------------------------------

    signal frame_tick_sig     : std_logic;
    signal frame_req_toggle   : std_logic := '0';
    signal frame_req_meta     : std_logic := '0';
    signal frame_req_sync     : std_logic := '0';
    signal frame_req_seen     : std_logic := '0';
    signal game_frame_tick    : std_logic := '0';

    ------------------------------------------------------------
    -- GAME
    ------------------------------------------------------------

    signal ball_x_sig    : integer range 0 to 1920;
    signal ball_y_sig    : integer range 0 to 1080;
    signal paddle_x_sig  : integer range 0 to 1920;
    signal paddle2_x_sig : integer range 0 to 1920;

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
    signal computer_difficulty_sig    : integer range 0 to 2;

    ------------------------------------------------------------
    -- GAME -> AUDIO EVENT TOGGLES
    ------------------------------------------------------------

    signal audio_bounce_toggle   : std_logic;
    signal audio_wall_toggle     : std_logic;
    signal audio_score_toggle    : std_logic;
    signal audio_gameover_toggle : std_logic;
    signal audio_serve_toggle    : std_logic;

    ------------------------------------------------------------
    -- GAME -> VGA STABLE-BUS + TOGGLE CDC
    --
    -- These registers are written only once per game frame and then
    -- remain stable. The toggle is synchronized into VGA; VGA copies
    -- the stable snapshot only after observing the synchronized toggle.
    -- No individual bits of the multi-bit game buses are synchronized.
    ------------------------------------------------------------

    signal snap_ball_x_game    : integer range 0 to 1920 := 0;
    signal snap_ball_y_game    : integer range 0 to 1080 := 0;
    signal snap_paddle_x_game  : integer range 0 to 1920 := 0;
    signal snap_paddle2_x_game : integer range 0 to 1920 := 0;

    signal snap_game_state_game : integer range 0 to 9 := 0;
    signal snap_p1_score_game   : integer range 0 to 10 := 0;
    signal snap_p2_score_game   : integer range 0 to 10 := 0;
    signal snap_winner_game     : std_logic_vector(1 downto 0) := (others => '0');

    signal snap_menu_game        : integer range 0 to 4 := 0;
    signal snap_sound_game       : std_logic := '1';
    signal snap_animation_game   : std_logic := '1';
    signal snap_game_mode_game   : integer range 0 to 2 := 0;
    signal snap_mode_page_game   : std_logic := '0';
    signal snap_mode_cursor_game : integer range 0 to 4 := 0;
    signal snap_mode_sel_game    : integer range 0 to 1 := 0;
    signal snap_multi_sel_game   : integer range 0 to 1 := 1;
    signal snap_computer_difficulty_game : integer range 0 to 2 := 0;
    signal snap_toggle_game      : std_logic := '0';

    signal snap_toggle_meta      : std_logic := '0';
    signal snap_toggle_sync      : std_logic := '0';
    signal snap_toggle_seen      : std_logic := '0';

    signal vga_ball_x    : integer range 0 to 1920 := 0;
    signal vga_ball_y    : integer range 0 to 1080 := 0;
    signal vga_paddle_x  : integer range 0 to 1920 := 0;
    signal vga_paddle2_x : integer range 0 to 1920 := 0;
    signal vga_game_state : integer range 0 to 9 := 0;
    signal vga_p1_score   : integer range 0 to 10 := 0;
    signal vga_p2_score   : integer range 0 to 10 := 0;
    signal vga_menu       : integer range 0 to 4 := 0;
    signal vga_sound      : std_logic := '1';
    signal vga_animation  : std_logic := '1';
    signal vga_game_mode  : integer range 0 to 2 := 0;
    signal vga_mode_page  : std_logic := '0';
    signal vga_mode_cursor : integer range 0 to 4 := 0;
    signal vga_mode_sel    : integer range 0 to 1 := 0;
    signal vga_multi_sel   : integer range 0 to 1 := 1;
    signal vga_computer_difficulty : integer range 0 to 2 := 0;

    ------------------------------------------------------------
    -- VIDEO PLL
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
    -- INDEPENDENT POWER-UP RESET
    --
    -- This reset is generated entirely from the stable 50 MHz board
    -- oscillator. Neither GAME nor AUDIO depends on the VGA PLL lock.
    ------------------------------------------------------------

    process(CLOCK_50)
    begin
        if rising_edge(CLOCK_50) then
            if system_por_shift /= "111111" then
                system_por_shift <= system_por_shift(4 downto 0) & '1';
            end if;
        end if;
    end process;

    system_reset_n <= system_por_shift(5);


    ------------------------------------------------------------
    -- VIDEO PLL
    ------------------------------------------------------------

    pll_inst : pll
    port map(
        refclk   => CLOCK_50,
        rst      => not system_reset_n,
        outclk_0 => pixel_clk,
        locked   => pll_locked
    );

    VGA_CLK  <= pixel_clk;
    VGA_SYNC <= '0';


    ------------------------------------------------------------
    -- VGA -> GAME FRAME TOGGLE
    ------------------------------------------------------------

    process(pixel_clk)
    begin
        if rising_edge(pixel_clk) then
            if pll_locked = '0' then
                frame_req_toggle <= '0';
            elsif frame_tick_sig = '1' then
                frame_req_toggle <= not frame_req_toggle;
            end if;
        end if;
    end process;


    process(CLOCK_50)
    begin
        if rising_edge(CLOCK_50) then
            if system_reset_n = '0' then
                frame_req_meta <= '0';
                frame_req_sync <= '0';
                frame_req_seen <= '0';
                game_frame_tick <= '0';
            else
                frame_req_meta <= frame_req_toggle;
                frame_req_sync <= frame_req_meta;

                if frame_req_sync /= frame_req_seen then
                    frame_req_seen  <= frame_req_sync;
                    game_frame_tick <= '1';
                else
                    game_frame_tick <= '0';
                end if;
            end if;
        end if;
    end process;


    ------------------------------------------------------------
    -- GAME ENGINE
    --
    -- GAME now runs from the 50 MHz board clock. Its frame-rate
    -- operations are still driven by the VGA frame event crossing
    -- above, so game behaviour remains frame-synchronous.
    ------------------------------------------------------------

    game_inst : entity work.GAME_ENGINE
    port map(
        clk            => CLOCK_50,
        reset_n        => system_reset_n,
        frame_tick     => game_frame_tick,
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
        computer_difficulty    => computer_difficulty_sig,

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
    -- GAME -> VGA SNAPSHOT
    ------------------------------------------------------------

    process(CLOCK_50)
    begin
        if rising_edge(CLOCK_50) then
            if system_reset_n = '0' then
                snap_ball_x_game    <= 0;
                snap_ball_y_game    <= 0;
                snap_paddle_x_game  <= 0;
                snap_paddle2_x_game <= 0;
                snap_game_state_game <= 0;
                snap_p1_score_game   <= 0;
                snap_p2_score_game   <= 0;
                snap_winner_game     <= (others => '0');
                snap_menu_game       <= 0;
                snap_sound_game      <= '1';
                snap_animation_game  <= '1';
                snap_game_mode_game  <= 0;
                snap_mode_page_game  <= '0';
                snap_mode_cursor_game <= 0;
                snap_mode_sel_game    <= 0;
                snap_multi_sel_game   <= 1;
                snap_computer_difficulty_game <= 0;
                snap_toggle_game      <= '0';
            elsif game_frame_tick = '1' then
                snap_ball_x_game     <= ball_x_sig;
                snap_ball_y_game     <= ball_y_sig;
                snap_paddle_x_game   <= paddle_x_sig;
                snap_paddle2_x_game  <= paddle2_x_sig;
                snap_game_state_game <= game_state_sig;
                snap_p1_score_game   <= player1_score_sig;
                snap_p2_score_game   <= player2_score_sig;
                snap_winner_game     <= winner_sig;
                snap_menu_game       <= menu_selection_sig;
                snap_sound_game      <= sound_enable_sig;
                snap_animation_game  <= animation_enable_sig;
                snap_game_mode_game  <= game_mode_sig;
                snap_mode_page_game  <= mode_page_sig;
                snap_mode_cursor_game <= mode_cursor_sig;
                snap_mode_sel_game    <= mode_selection_sig;
                snap_multi_sel_game   <= multiplayer_selection_sig;
                snap_computer_difficulty_game <= computer_difficulty_sig;
                snap_toggle_game      <= not snap_toggle_game;
            end if;
        end if;
    end process;


    ------------------------------------------------------------
    -- VGA SIDE OF GAME SNAPSHOT CDC
    ------------------------------------------------------------

    process(pixel_clk)
    begin
        if rising_edge(pixel_clk) then
            if pll_locked = '0' then
                snap_toggle_meta <= '0';
                snap_toggle_sync <= '0';
                snap_toggle_seen <= '0';

                vga_ball_x     <= 0;
                vga_ball_y     <= 0;
                vga_paddle_x   <= 0;
                vga_paddle2_x  <= 0;
                vga_game_state <= 0;
                vga_p1_score   <= 0;
                vga_p2_score   <= 0;
                vga_menu       <= 0;
                vga_sound      <= '1';
                vga_animation  <= '1';
                vga_game_mode  <= 0;
                vga_mode_page  <= '0';
                vga_mode_cursor <= 0;
                vga_mode_sel    <= 0;
                vga_multi_sel   <= 1;
                vga_computer_difficulty <= 0;
            else
                snap_toggle_meta <= snap_toggle_game;
                snap_toggle_sync <= snap_toggle_meta;

                if snap_toggle_sync /= snap_toggle_seen then
                    snap_toggle_seen <= snap_toggle_sync;

                    -- Stable-bus + toggle CDC: the source snapshot has
                    -- been unchanged since the source toggled the marker.
                    vga_ball_x      <= snap_ball_x_game;
                    vga_ball_y      <= snap_ball_y_game;
                    vga_paddle_x    <= snap_paddle_x_game;
                    vga_paddle2_x   <= snap_paddle2_x_game;
                    vga_game_state  <= snap_game_state_game;
                    vga_p1_score    <= snap_p1_score_game;
                    vga_p2_score    <= snap_p2_score_game;
                    vga_menu        <= snap_menu_game;
                    vga_sound       <= snap_sound_game;
                    vga_animation   <= snap_animation_game;
                    vga_game_mode   <= snap_game_mode_game;
                    vga_mode_page   <= snap_mode_page_game;
                    vga_mode_cursor <= snap_mode_cursor_game;
                    vga_mode_sel    <= snap_mode_sel_game;
                    vga_multi_sel   <= snap_multi_sel_game;
                    vga_computer_difficulty <= snap_computer_difficulty_game;
                end if;
            end if;
        end if;
    end process;


    ------------------------------------------------------------
    -- AUDIO SUBSYSTEM
    ------------------------------------------------------------

    audio_top_inst : entity work.AUDIO_TOP
    port map(
        CLOCK_50 => CLOCK_50,
        reset_n  => system_reset_n,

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
        FPGA_I2C_SDAT => FPGA_I2C_SDAT,

        -- Diagnostic status ports are intentionally left open; no debug LEDs
        -- are currently used by this project.
        debug_audio_clk_toggle    => open,
        debug_audio_pll_locked    => open,
        debug_codec_configured    => open,
        debug_codec_error         => open,
        debug_codec_ready         => open,
        debug_event_synced_toggle => open,
        debug_i2s_active_toggle   => open
    );


    ------------------------------------------------------------
    -- VGA SUBSYSTEM
    ------------------------------------------------------------

    vga_top_inst : entity work.VGA_TOP
    port map(
        clk => pixel_clk,
        reset_n => pll_locked,

        game_state => vga_game_state,
        menu_selection   => vga_menu,
        sound_enable     => vga_sound,
        animation_enable => vga_animation,

        game_mode             => vga_game_mode,
        mode_page             => vga_mode_page,
        mode_cursor           => vga_mode_cursor,
        mode_selection        => vga_mode_sel,
        multiplayer_selection => vga_multi_sel,
        computer_difficulty    => vga_computer_difficulty,

        ball_x => vga_ball_x,
        ball_y => vga_ball_y,
        paddle_x  => vga_paddle_x,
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


    -- Audio diagnostic outputs are left open above. No debug LED logic is used.

end architecture Behavioral;
