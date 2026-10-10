library ieee;
use ieee.std_logic_1164.all;

-- Coherent game-state snapshot bridge from CLOCK_50 to the pixel-clock domain.
-- A stable source snapshot is held while its update toggle crosses domains.
entity PONG_GAME_VGA_BRIDGE is
port (
    clk_sys_i        : in std_logic;
    clk_pixel_i      : in std_logic;
    pll_locked_i     : in std_logic;
    reset_n_i        : in std_logic;
    game_frame_tick_i : in std_logic;

    ball_x_i        : in integer range 0 to 1920;
    ball_y_i        : in integer range 0 to 1080;
    paddle_x_i      : in integer range 0 to 1920;
    paddle2_x_i     : in integer range 0 to 1920;
    game_state_i    : in integer range 0 to 9;
    player1_score_i : in integer range 0 to 10;
    player2_score_i : in integer range 0 to 10;
    menu_selection_i : in integer range 0 to 4;
    help_page_i      : in integer range 0 to 3;
    help_cursor_i    : in integer range 0 to 1;
    sound_enable_i   : in std_logic;
    animation_enable_i : in std_logic;
    game_mode_i      : in integer range 0 to 2;
    mode_page_i      : in std_logic;
    mode_cursor_i    : in integer range 0 to 5;
    mode_selection_i : in integer range 0 to 1;
    multiplayer_selection_i : in integer range 0 to 1;
    computer_difficulty_i : in integer range 0 to 2;
    ranked_mode_i    : in std_logic;
    ranked_selection_i : in std_logic;

    vga_ball_x_o    : out integer range 0 to 1920;
    vga_ball_y_o    : out integer range 0 to 1080;
    vga_paddle_x_o  : out integer range 0 to 1920;
    vga_paddle2_x_o : out integer range 0 to 1920;
    vga_game_state_o : out integer range 0 to 9;
    vga_p1_score_o  : out integer range 0 to 10;
    vga_p2_score_o  : out integer range 0 to 10;
    vga_menu_o      : out integer range 0 to 4;
    vga_help_page_o : out integer range 0 to 3;
    vga_help_cursor_o : out integer range 0 to 1;
    vga_sound_o     : out std_logic;
    vga_animation_o : out std_logic;
    vga_game_mode_o : out integer range 0 to 2;
    vga_mode_page_o : out std_logic;
    vga_mode_cursor_o : out integer range 0 to 5;
    vga_mode_sel_o  : out integer range 0 to 1;
    vga_multi_sel_o : out integer range 0 to 1;
    vga_computer_difficulty_o : out integer range 0 to 2;
    vga_ranked_mode_o : out std_logic;
    vga_ranked_selection_o : out std_logic
);
end entity PONG_GAME_VGA_BRIDGE;

architecture RTL of PONG_GAME_VGA_BRIDGE is
    signal snap_ball_x_game    : integer range 0 to 1920 := 0;
    signal snap_ball_y_game    : integer range 0 to 1080 := 0;
    signal snap_paddle_x_game  : integer range 0 to 1920 := 0;
    signal snap_paddle2_x_game : integer range 0 to 1920 := 0;
    signal snap_game_state_game : integer range 0 to 9 := 0;
    signal snap_p1_score_game   : integer range 0 to 10 := 0;
    signal snap_p2_score_game   : integer range 0 to 10 := 0;
    signal snap_menu_game       : integer range 0 to 4 := 0;
    signal snap_help_page_game  : integer range 0 to 3 := 0;
    signal snap_help_cursor_game : integer range 0 to 1 := 0;
    signal snap_sound_game      : std_logic := '1';
    signal snap_animation_game  : std_logic := '1';
    signal snap_game_mode_game  : integer range 0 to 2 := 0;
    signal snap_mode_page_game  : std_logic := '0';
    signal snap_mode_cursor_game : integer range 0 to 5 := 0;
    signal snap_mode_sel_game   : integer range 0 to 1 := 0;
    signal snap_multi_sel_game  : integer range 0 to 1 := 1;
    signal snap_computer_difficulty_game : integer range 0 to 2 := 0;
    signal snap_ranked_mode_game : std_logic := '0';
    signal snap_ranked_selection_game : std_logic := '0';
    signal snap_toggle_game     : std_logic := '0';

    signal snap_toggle_meta : std_logic := '0';
    signal snap_toggle_sync : std_logic := '0';
    signal snap_toggle_seen : std_logic := '0';

    signal vga_ball_x    : integer range 0 to 1920 := 0;
    signal vga_ball_y    : integer range 0 to 1080 := 0;
    signal vga_paddle_x  : integer range 0 to 1920 := 0;
    signal vga_paddle2_x : integer range 0 to 1920 := 0;
    signal vga_game_state : integer range 0 to 9 := 0;
    signal vga_p1_score   : integer range 0 to 10 := 0;
    signal vga_p2_score   : integer range 0 to 10 := 0;
    signal vga_menu       : integer range 0 to 4 := 0;
    signal vga_help_page  : integer range 0 to 3 := 0;
    signal vga_help_cursor : integer range 0 to 1 := 0;
    signal vga_sound      : std_logic := '1';
    signal vga_animation  : std_logic := '1';
    signal vga_game_mode  : integer range 0 to 2 := 0;
    signal vga_mode_page  : std_logic := '0';
    signal vga_mode_cursor : integer range 0 to 5 := 0;
    signal vga_mode_sel    : integer range 0 to 1 := 0;
    signal vga_multi_sel   : integer range 0 to 1 := 1;
    signal vga_computer_difficulty : integer range 0 to 2 := 0;
    signal vga_ranked_mode : std_logic := '0';
    signal vga_ranked_selection : std_logic := '0';
begin
    vga_ball_x_o <= vga_ball_x;
    vga_ball_y_o <= vga_ball_y;
    vga_paddle_x_o <= vga_paddle_x;
    vga_paddle2_x_o <= vga_paddle2_x;
    vga_game_state_o <= vga_game_state;
    vga_p1_score_o <= vga_p1_score;
    vga_p2_score_o <= vga_p2_score;
    vga_menu_o <= vga_menu;
    vga_help_page_o <= vga_help_page;
    vga_help_cursor_o <= vga_help_cursor;
    vga_sound_o <= vga_sound;
    vga_animation_o <= vga_animation;
    vga_game_mode_o <= vga_game_mode;
    vga_mode_page_o <= vga_mode_page;
    vga_mode_cursor_o <= vga_mode_cursor;
    vga_mode_sel_o <= vga_mode_sel;
    vga_multi_sel_o <= vga_multi_sel;
    vga_computer_difficulty_o <= vga_computer_difficulty;
    vga_ranked_mode_o <= vga_ranked_mode;
    vga_ranked_selection_o <= vga_ranked_selection;

    process(clk_sys_i)
    begin
        if rising_edge(clk_sys_i) then
            if reset_n_i = '0' then
                snap_ball_x_game <= 0;
                snap_ball_y_game <= 0;
                snap_paddle_x_game <= 0;
                snap_paddle2_x_game <= 0;
                snap_game_state_game <= 0;
                snap_p1_score_game <= 0;
                snap_p2_score_game <= 0;
                snap_menu_game <= 0;
                snap_help_page_game <= 0;
                snap_help_cursor_game <= 0;
                snap_sound_game <= '1';
                snap_animation_game <= '1';
                snap_game_mode_game <= 0;
                snap_mode_page_game <= '0';
                snap_mode_cursor_game <= 0;
                snap_mode_sel_game <= 0;
                snap_multi_sel_game <= 1;
                snap_computer_difficulty_game <= 0;
                snap_ranked_mode_game <= '0';
                snap_ranked_selection_game <= '0';
                snap_toggle_game <= '0';
            elsif game_frame_tick_i = '1' then
                snap_ball_x_game <= ball_x_i;
                snap_ball_y_game <= ball_y_i;
                snap_paddle_x_game <= paddle_x_i;
                snap_paddle2_x_game <= paddle2_x_i;
                snap_game_state_game <= game_state_i;
                snap_p1_score_game <= player1_score_i;
                snap_p2_score_game <= player2_score_i;
                snap_menu_game <= menu_selection_i;
                snap_help_page_game <= help_page_i;
                snap_help_cursor_game <= help_cursor_i;
                snap_sound_game <= sound_enable_i;
                snap_animation_game <= animation_enable_i;
                snap_game_mode_game <= game_mode_i;
                snap_mode_page_game <= mode_page_i;
                snap_mode_cursor_game <= mode_cursor_i;
                snap_mode_sel_game <= mode_selection_i;
                snap_multi_sel_game <= multiplayer_selection_i;
                snap_computer_difficulty_game <= computer_difficulty_i;
                snap_ranked_mode_game <= ranked_mode_i;
                snap_ranked_selection_game <= ranked_selection_i;
                snap_toggle_game <= not snap_toggle_game;
            end if;
        end if;
    end process;

    process(clk_pixel_i)
    begin
        if rising_edge(clk_pixel_i) then
            if pll_locked_i = '0' then
                snap_toggle_meta <= '0';
                snap_toggle_sync <= '0';
                snap_toggle_seen <= '0';
                vga_ball_x <= 0;
                vga_ball_y <= 0;
                vga_paddle_x <= 0;
                vga_paddle2_x <= 0;
                vga_game_state <= 0;
                vga_p1_score <= 0;
                vga_p2_score <= 0;
                vga_menu <= 0;
                vga_help_page <= 0;
                vga_help_cursor <= 0;
                vga_sound <= '1';
                vga_animation <= '1';
                vga_game_mode <= 0;
                vga_mode_page <= '0';
                vga_mode_cursor <= 0;
                vga_mode_sel <= 0;
                vga_multi_sel <= 1;
                vga_computer_difficulty <= 0;
                vga_ranked_mode <= '0';
                vga_ranked_selection <= '0';
            else
                snap_toggle_meta <= snap_toggle_game;
                snap_toggle_sync <= snap_toggle_meta;
                if snap_toggle_sync /= snap_toggle_seen then
                    snap_toggle_seen <= snap_toggle_sync;
                    vga_ball_x <= snap_ball_x_game;
                    vga_ball_y <= snap_ball_y_game;
                    vga_paddle_x <= snap_paddle_x_game;
                    vga_paddle2_x <= snap_paddle2_x_game;
                    vga_game_state <= snap_game_state_game;
                    vga_p1_score <= snap_p1_score_game;
                    vga_p2_score <= snap_p2_score_game;
                    vga_menu <= snap_menu_game;
                    vga_help_page <= snap_help_page_game;
                    vga_help_cursor <= snap_help_cursor_game;
                    vga_sound <= snap_sound_game;
                    vga_animation <= snap_animation_game;
                    vga_game_mode <= snap_game_mode_game;
                    vga_mode_page <= snap_mode_page_game;
                    vga_mode_cursor <= snap_mode_cursor_game;
                    vga_mode_sel <= snap_mode_sel_game;
                    vga_multi_sel <= snap_multi_sel_game;
                    vga_computer_difficulty <= snap_computer_difficulty_game;
                    vga_ranked_mode <= snap_ranked_mode_game;
                    vga_ranked_selection <= snap_ranked_selection_game;
                end if;
            end if;
        end if;
    end process;
end architecture RTL;
