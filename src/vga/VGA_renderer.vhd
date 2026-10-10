library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity VGA_Renderer is
port(
    clk           : in std_logic;
    reset_n       : in std_logic;

    game_state      : in integer range 0 to 9;
    menu_selection  : in integer range 0 to 4;
    sound_enable    : in std_logic;
    animation_enable: in std_logic;

    game_mode             : in integer range 0 to 2;
    mode_page             : in std_logic;
    mode_cursor           : in integer range 0 to 5;
    mode_selection        : in integer range 0 to 1;
    multiplayer_selection : in integer range 0 to 1;
    computer_difficulty    : in integer range 0 to 2;
    ranked_mode            : in std_logic;
    ranked_selection       : in std_logic;
    help_page              : in integer range 0 to 3;
    help_cursor            : in integer range 0 to 1;

    player1_score : in integer range 0 to 10;
    player2_score : in integer range 0 to 10;

    pixel_x       : in integer range 0 to 1919;
    pixel_y       : in integer range 0 to 1079;

    display_on    : in std_logic;
    frame_tick    : in std_logic;

    text_hit      : out std_logic;
    text_area_hit : out std_logic;
    go_hit        : out std_logic;
    paused_hit    : out std_logic;
    dim_text_hit  : out std_logic;
    help_accent_hit : out std_logic;
    help_muted_hit  : out std_logic
);
end entity VGA_Renderer;


architecture Behavioral of VGA_Renderer is



    constant STATE_COUNT3 : integer := 1;
    constant STATE_COUNT2 : integer := 2;
    constant STATE_COUNT1 : integer := 3;
    constant STATE_GO     : integer := 4;
    constant STATE_PLAY   : integer := 5;
    constant STATE_IDLE   : integer := 6;
    constant STATE_OVER   : integer := 7;
    constant STATE_INTRO  : integer := 8;
	 constant STATE_PAUSED : integer := 9;

    signal zoom_size  : integer range 80 to 300 := 160;
    signal zoom_dir   : std_logic := '1';
    signal prev_state : integer range 0 to 9 := 0;
    signal text_scale : integer range 6 to 10 := 6;

    -- Frame-latched UI state/score inputs keep the pipelined pixel path
    -- spatially stable for the complete frame.
    signal game_state_draw    : integer range 0 to 9  := STATE_IDLE;
    signal menu_selection_draw  : integer range 0 to 4  := 0;
    signal sound_enable_draw     : std_logic := '1';
    signal animation_enable_draw : std_logic := '1';
    signal game_mode_draw             : integer range 0 to 2 := 0;
    signal mode_page_draw             : std_logic := '0';
    signal mode_cursor_draw           : integer range 0 to 5 := 0;
    signal mode_selection_draw        : integer range 0 to 1 := 0;
    signal multiplayer_selection_draw : integer range 0 to 1 := 1;
    signal computer_difficulty_draw    : integer range 0 to 2 := 0;
    signal ranked_mode_draw             : std_logic := '0';
    signal ranked_selection_draw        : std_logic := '0';
    signal help_page_draw               : integer range 0 to 3 := 0;
    signal help_cursor_draw             : integer range 0 to 1 := 0;
    signal player1_score_draw : integer range 0 to 10 := 0;
    signal player2_score_draw : integer range 0 to 10 := 0;

    -- Screen-specific selection requests. The UI layers share one text engine.
    signal menu_sel_valid : std_logic := '0';
    signal menu_sel_manual : std_logic := '0';
    signal menu_sel_go : std_logic := '0';
    signal menu_sel_dim : std_logic := '0';
    signal menu_sel_paused : std_logic := '0';
    signal menu_sel_idx : integer range 0 to 81 := 62;
    signal menu_sel_x : integer range 0 to 1919 := 0;
    signal menu_sel_y : integer range 0 to 1079 := 0;
    signal menu_sel_scale : integer range 0 to 10 := 1;

    signal game_sel_valid : std_logic := '0';
    signal game_sel_manual : std_logic := '0';
    signal game_sel_go : std_logic := '0';
    signal game_sel_dim : std_logic := '0';
    signal game_sel_paused : std_logic := '0';
    signal game_sel_idx : integer range 0 to 81 := 62;
    signal game_sel_x : integer range 0 to 1919 := 0;
    signal game_sel_y : integer range 0 to 1079 := 0;
    signal game_sel_scale : integer range 0 to 10 := 1;

    signal help_sel_valid : std_logic := '0';
    signal help_sel_idx   : integer range 0 to 81 := 62;
    signal help_sel_x     : integer range 0 to 1919 := 0;
    signal help_sel_y     : integer range 0 to 1079 := 0;
    signal help_sel_scale : integer range 0 to 10 := 1;
    signal help_accent_c  : std_logic := '0';
    signal help_muted_c   : std_logic := '0';

    signal render_sel_valid : std_logic := '0';
    signal render_sel_manual : std_logic := '0';
    signal render_sel_go : std_logic := '0';
    signal render_sel_dim : std_logic := '0';
    signal render_sel_paused : std_logic := '0';
    signal render_sel_idx : integer range 0 to 81 := 62;
    signal render_sel_x : integer range 0 to 1919 := 0;
    signal render_sel_y : integer range 0 to 1079 := 0;
    signal render_sel_scale : integer range 0 to 10 := 1;


begin
    ------------------------------------------------------------
    -- FRAME-LATCHED UI INPUTS
    ------------------------------------------------------------

    process(clk, reset_n)
    begin
        if reset_n = '0' then
            game_state_draw     <= STATE_IDLE;
            menu_selection_draw  <= 0;
            sound_enable_draw     <= '1';
            animation_enable_draw <= '1';
            game_mode_draw        <= 0;
            mode_page_draw        <= '0';
            mode_cursor_draw      <= 0;
            mode_selection_draw   <= 0;
            multiplayer_selection_draw <= 1;
            computer_difficulty_draw    <= 0;
            ranked_mode_draw             <= '0';
            ranked_selection_draw        <= '0';
            help_page_draw               <= 0;
            help_cursor_draw             <= 0;
            player1_score_draw   <= 0;
            player2_score_draw  <= 0;
        elsif rising_edge(clk) then
            if frame_tick = '1' then
                game_state_draw     <= game_state;
                menu_selection_draw  <= menu_selection;
                sound_enable_draw     <= sound_enable;
                animation_enable_draw <= animation_enable;
                game_mode_draw        <= game_mode;
                mode_page_draw        <= mode_page;
                mode_cursor_draw      <= mode_cursor;
                mode_selection_draw   <= mode_selection;
                multiplayer_selection_draw <= multiplayer_selection;
                computer_difficulty_draw    <= computer_difficulty;
                ranked_mode_draw             <= ranked_mode;
                ranked_selection_draw        <= ranked_selection;
                help_page_draw               <= help_page;
                help_cursor_draw             <= help_cursor;
                player1_score_draw   <= player1_score;
                player2_score_draw  <= player2_score;
            end if;
        end if;
    end process;


    ------------------------------------------------------------
    -- ZOOM ANIMATION
    --
    -- Runs only on frame_tick.
    -- Not part of the pixel combinational path.
    ------------------------------------------------------------

    process(clk, reset_n)
    begin

        if reset_n = '0' then

            zoom_size  <= 160;
            zoom_dir   <= '1';
            prev_state <= 0;

        elsif rising_edge(clk) then

            if frame_tick = '1' then

                if game_state_draw /= prev_state then

                    zoom_size <= 160;
                    zoom_dir  <= '1';


                elsif animation_enable_draw = '1' and
                      game_state_draw >= STATE_COUNT3 and
                      game_state_draw <= STATE_GO then


                    if zoom_dir = '1' then

                        if zoom_size < 260 then

                            zoom_size <= zoom_size + 4;

                        else

                            zoom_dir <= '0';

                        end if;


                    else

                        if zoom_size > 160 then

                            zoom_size <= zoom_size - 4;

                        else

                            zoom_dir <= '1';

                        end if;

                    end if;


                else

                    zoom_size <= 160;

                end if;


                prev_state <= game_state_draw;

            end if;

        end if;

    end process;


    ------------------------------------------------------------
    -- CONVERT ZOOM SIZE TO ONE OF FIVE FIXED SCALES
    ------------------------------------------------------------

    process(zoom_size)
    begin

        if zoom_size < 180 then

            text_scale <= 6;

        elsif zoom_size < 200 then

            text_scale <= 7;

        elsif zoom_size < 220 then

            text_scale <= 8;

        elsif zoom_size < 240 then

            text_scale <= 9;

        else

            text_scale <= 10;

        end if;

    end process;


    ------------------------------------------------------------
    -- MENU / INTRO text-layout layer
    ------------------------------------------------------------
    menu_ui_inst : entity work.VGA_MENU_UI
        port map (
            game_state_draw => game_state_draw,
            menu_selection_draw => menu_selection_draw,
            sound_enable_draw => sound_enable_draw,
            animation_enable_draw => animation_enable_draw,
            game_mode_draw => game_mode_draw,
            mode_page_draw => mode_page_draw,
            mode_cursor_draw => mode_cursor_draw,
            mode_selection_draw => mode_selection_draw,
            multiplayer_selection_draw => multiplayer_selection_draw,
            computer_difficulty_draw => computer_difficulty_draw,
            ranked_mode_draw => ranked_mode_draw,
            ranked_selection_draw => ranked_selection_draw,
            player1_score_draw => player1_score_draw,
            player2_score_draw => player2_score_draw,
            pixel_x => pixel_x, pixel_y => pixel_y,
            display_on => display_on,
            text_scale => text_scale,
            sel_valid_o => menu_sel_valid,
            sel_manual_o => menu_sel_manual,
            sel_go_o => menu_sel_go,
            sel_dim_o => menu_sel_dim,
            sel_paused_o => menu_sel_paused,
            sel_idx_o => menu_sel_idx,
            sel_x_o => menu_sel_x,
            sel_y_o => menu_sel_y,
            sel_scale_o => menu_sel_scale
        );

    ------------------------------------------------------------
    -- Dedicated multi-page help layout. Text is sent through the same
    -- shared VGA_TEXT_RENDERER as menu/game text; only decoration is separate.
    ------------------------------------------------------------
    help_text_inst : entity work.VGA_HELP_TEXT
        port map (
            help_page_i => help_page_draw,
            help_cursor_i => help_cursor_draw,
            pixel_x => pixel_x,
            pixel_y => pixel_y,
            display_on => display_on,
            sel_valid_o => help_sel_valid,
            sel_idx_o => help_sel_idx,
            sel_x_o => help_sel_x,
            sel_y_o => help_sel_y,
            sel_scale_o => help_sel_scale,
            help_accent_hit_o => help_accent_c,
            help_muted_hit_o => help_muted_c
        );

    help_accent_hit <= help_accent_c;
    help_muted_hit <= help_muted_c;

    ------------------------------------------------------------
    -- GAME HUD / countdown / pause / game-over text-layout layer
    ------------------------------------------------------------
    game_ui_inst : entity work.VGA_GAME_UI
        port map (
            game_state_draw => game_state_draw,
            menu_selection_draw => menu_selection_draw,
            sound_enable_draw => sound_enable_draw,
            animation_enable_draw => animation_enable_draw,
            game_mode_draw => game_mode_draw,
            mode_page_draw => mode_page_draw,
            mode_cursor_draw => mode_cursor_draw,
            mode_selection_draw => mode_selection_draw,
            multiplayer_selection_draw => multiplayer_selection_draw,
            computer_difficulty_draw => computer_difficulty_draw,
            ranked_mode_draw => ranked_mode_draw,
            ranked_selection_draw => ranked_selection_draw,
            player1_score_draw => player1_score_draw,
            player2_score_draw => player2_score_draw,
            pixel_x => pixel_x, pixel_y => pixel_y,
            display_on => display_on,
            text_scale => text_scale,
            sel_valid_o => game_sel_valid,
            sel_manual_o => game_sel_manual,
            sel_go_o => game_sel_go,
            sel_dim_o => game_sel_dim,
            sel_paused_o => game_sel_paused,
            sel_idx_o => game_sel_idx,
            sel_x_o => game_sel_x,
            sel_y_o => game_sel_y,
            sel_scale_o => game_sel_scale
        );

    -- One shared mux feeds one font ROM/pixel pipeline; no ROM duplication.
    process(
        game_state_draw, help_page_draw,
        menu_sel_valid, menu_sel_manual, menu_sel_go, menu_sel_dim, menu_sel_paused,
        menu_sel_idx, menu_sel_x, menu_sel_y, menu_sel_scale,
        game_sel_valid, game_sel_manual, game_sel_go, game_sel_dim, game_sel_paused,
        game_sel_idx, game_sel_x, game_sel_y, game_sel_scale,
        help_sel_valid, help_sel_idx, help_sel_x, help_sel_y, help_sel_scale
    )
    begin
        if game_state_draw = STATE_IDLE and help_page_draw > 0 then
            -- Help uses the shared font engine and plain foreground text.
            render_sel_valid <= help_sel_valid;
            render_sel_manual <= '0';
            render_sel_go <= '0';
            render_sel_dim <= '0';
            render_sel_paused <= '0';
            render_sel_idx <= help_sel_idx;
            render_sel_x <= help_sel_x;
            render_sel_y <= help_sel_y;
            render_sel_scale <= help_sel_scale;
        elsif game_state_draw = STATE_IDLE or game_state_draw = STATE_INTRO then
            render_sel_valid <= menu_sel_valid;
            render_sel_manual <= menu_sel_manual;
            render_sel_go <= menu_sel_go;
            render_sel_dim <= menu_sel_dim;
            render_sel_paused <= menu_sel_paused;
            render_sel_idx <= menu_sel_idx;
            render_sel_x <= menu_sel_x;
            render_sel_y <= menu_sel_y;
            render_sel_scale <= menu_sel_scale;
        else
            render_sel_valid <= game_sel_valid;
            render_sel_manual <= game_sel_manual;
            render_sel_go <= game_sel_go;
            render_sel_dim <= game_sel_dim;
            render_sel_paused <= game_sel_paused;
            render_sel_idx <= game_sel_idx;
            render_sel_x <= game_sel_x;
            render_sel_y <= game_sel_y;
            render_sel_scale <= game_sel_scale;
        end if;
    end process;

    ------------------------------------------------------------
    -- Shared font rasterizer: menu/game layers use identical glyph sizing
    -- and the same synchronous font ROM / pipeline.
    ------------------------------------------------------------
    text_renderer_inst : entity work.VGA_TEXT_RENDERER
        port map (
            clk => clk,
            pixel_x => pixel_x,
            pixel_y => pixel_y,
            sel_valid_i => render_sel_valid,
            sel_manual_i => render_sel_manual,
            sel_go_i => render_sel_go,
            sel_dim_i => render_sel_dim,
            sel_paused_i => render_sel_paused,
            sel_idx_i => render_sel_idx,
            sel_x_i => render_sel_x,
            sel_y_i => render_sel_y,
            sel_scale_i => render_sel_scale,
            text_hit => text_hit,
            text_area_hit => text_area_hit,
            go_hit => go_hit,
            paused_hit => paused_hit,
            dim_text_hit => dim_text_hit
        );

end architecture Behavioral;