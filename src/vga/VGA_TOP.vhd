library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;


entity VGA_TOP is
port(
    clk       : in std_logic;
    reset_n   : in std_logic;

    game_state : in integer range 0 to 9;
    menu_selection : in integer range 0 to 4;
    sound_enable   : in std_logic;
    animation_enable : in std_logic;

    game_mode             : in integer range 0 to 2;
    mode_page             : in std_logic;
    mode_cursor           : in integer range 0 to 4;
    mode_selection        : in integer range 0 to 1;
    multiplayer_selection : in integer range 0 to 1;
    computer_difficulty    : in integer range 0 to 2;

    ball_x     : in integer range 0 to 1920;
    ball_y     : in integer range 0 to 1080;

    paddle_x   : in integer range 0 to 1920;
    paddle2_x  : in integer range 0 to 1920;

    player1_score : in integer range 0 to 10;
    player2_score : in integer range 0 to 10;

    VGA_R     : out std_logic_vector(7 downto 0);
    VGA_G     : out std_logic_vector(7 downto 0);
    VGA_B     : out std_logic_vector(7 downto 0);

    VGA_HS    : out std_logic;
    VGA_VS    : out std_logic;
    VGA_BLANK : out std_logic;

    frame_tick : out std_logic
);
end entity VGA_TOP;


architecture Behavioral of VGA_TOP is

    signal pixel_x : integer range 0 to 1919;
    signal pixel_y : integer range 0 to 1079;

    signal display_on : std_logic;

    signal h_sync : std_logic;
    signal v_sync : std_logic;

    signal frame_tick_int : std_logic;

    signal background_hit    : std_logic;
    signal scanline_hit      : std_logic;
    signal border_hit        : std_logic;
    signal ball_hit          : std_logic;
    signal bottom_paddle_hit : std_logic;
    signal top_paddle_hit    : std_logic;

    signal text_hit   : std_logic;
    signal go_hit     : std_logic;
    signal paused_hit : std_logic;
	 signal dim_text_hit : std_logic;

begin

    controller_inst : entity work.VGA_Controller
    port map(
        clk        => clk,
        reset_n    => reset_n,
        pixel_x    => pixel_x,
        pixel_y    => pixel_y,
        display_on => display_on,
        VGA_HS     => h_sync,
        VGA_VS     => v_sync,
        frame_tick => frame_tick_int
    );


    graphics_inst : entity work.VGA_Graphics
    port map(
        clk        => clk,
        reset_n    => reset_n,
        game_state => game_state,
        game_mode  => game_mode,

        ball_x     => ball_x,
        ball_y     => ball_y,

        paddle_x   => paddle_x,
        paddle2_x  => paddle2_x,

        pixel_x    => pixel_x,
        pixel_y    => pixel_y,

        display_on => display_on,
        frame_tick => frame_tick_int,

        background_hit    => background_hit,
        scanline_hit      => scanline_hit,
        border_hit        => border_hit,
        ball_hit          => ball_hit,
        bottom_paddle_hit => bottom_paddle_hit,
        top_paddle_hit    => top_paddle_hit
    );


    renderer_inst : entity work.VGA_Renderer
    port map(
        clk => clk,
        reset_n => reset_n,

        game_state => game_state,
        menu_selection => menu_selection,
        sound_enable => sound_enable,
        animation_enable => animation_enable,

        game_mode             => game_mode,
        mode_page             => mode_page,
        mode_cursor           => mode_cursor,
        mode_selection        => mode_selection,
        multiplayer_selection => multiplayer_selection,
        computer_difficulty    => computer_difficulty,

        player1_score => player1_score,
        player2_score => player2_score,

        pixel_x => pixel_x,
        pixel_y => pixel_y,

        display_on => display_on,
        frame_tick => frame_tick_int,

        text_hit     => text_hit,
        go_hit       => go_hit,
        paused_hit   => paused_hit,
        dim_text_hit => dim_text_hit
    );


    output_inst : entity work.VGA_OUTPUT
    port map(
        clk => clk,

        background_hit    => background_hit,
        scanline_hit      => scanline_hit,
        border_hit        => border_hit,
        ball_hit          => ball_hit,
        bottom_paddle_hit => bottom_paddle_hit,
        top_paddle_hit    => top_paddle_hit,

        text_hit   => text_hit,
        go_hit     => go_hit,
        paused_hit => paused_hit,
		  dim_text_hit => dim_text_hit,

        h_sync     => h_sync,
        v_sync     => v_sync,
        display_on => display_on,

        VGA_R     => VGA_R,
        VGA_G     => VGA_G,
        VGA_B     => VGA_B,

        VGA_HS    => VGA_HS,
        VGA_VS    => VGA_VS,
        VGA_BLANK => VGA_BLANK
    );


    frame_tick <= frame_tick_int;

end architecture Behavioral;