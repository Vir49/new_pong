library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity Menu_ctrl is
    port(
        clk              : in  std_logic;
        reset_n          : in  std_logic;

        key0             : in  std_logic;
        key1             : in  std_logic;
        key2             : in  std_logic;

        menu_enable      : in  std_logic;

        key0_active      : out std_logic;
        menu_selection   : out integer range 0 to 4;
        start_selected   : out std_logic;

        sound_enable     : out std_logic;
        animation_enable : out std_logic;

        -- Committed game mode:
        -- 0 = SINGLE
        -- 1 = MULTIPLAYER / VS COMPUTER
        -- 2 = MULTIPLAYER / VS PLAYER
        game_mode        : out integer range 0 to 2;

        -- Dedicated MODE page UI state.
        mode_page             : out std_logic;
        mode_cursor           : out integer range 0 to 5;
        mode_selection        : out integer range 0 to 1;
        help_page             : out integer range 0 to 3;
        help_cursor           : out integer range 0 to 1;
        multiplayer_selection : out integer range 0 to 1;
        computer_difficulty    : out integer range 0 to 2;
        ranked_mode           : out std_logic;
        ranked_selection      : out std_logic
    );
end entity Menu_ctrl;

architecture rtl of Menu_ctrl is

    constant DEBOUNCE_MAX : integer := 100000;

    signal key0_meta  : std_logic := '0';
    signal key0_sync  : std_logic := '0';
    signal key0_db    : std_logic := '0';
    signal key0_count : integer range 0 to DEBOUNCE_MAX := 0;

    signal key1_meta  : std_logic := '1';
    signal key1_sync  : std_logic := '1';
    signal key1_db    : std_logic := '1';
    signal key1_prev  : std_logic := '1';
    signal key1_count : integer range 0 to DEBOUNCE_MAX := 0;

    signal key2_meta  : std_logic := '1';
    signal key2_sync  : std_logic := '1';
    signal key2_db    : std_logic := '1';
    signal key2_prev  : std_logic := '1';
    signal key2_count : integer range 0 to DEBOUNCE_MAX := 0;

    signal select_pulse : std_logic := '0';

    -- Main menu:
    -- 0 = START
    -- 1 = MODE
    -- 2 = SOUND
    -- 3 = ANIMATION
    -- 4 = HELP
    signal selection_reg : integer range 0 to 4 := 0;

    -- MODE page cursor:
    -- 0 = RANKED
    -- 1 = SINGLE
    -- 2 = MULTIPLAYER
    -- 3 = VS PLAYER
    -- 4 = VS COMPUTER
    -- 5 = APPLY
    signal mode_page_reg             : std_logic := '0';
    signal mode_cursor_reg           : integer range 0 to 5 := 0;
    -- Help is a three-tab overlay opened from main-menu selection 4.
    -- Cursor 0 selects NEXT; cursor 1 selects BACK.
    signal help_page_reg             : integer range 0 to 3 := 0;
    signal help_cursor_reg           : integer range 0 to 1 := 0;
    signal mode_selection_reg        : integer range 0 to 1 := 0;
    signal multiplayer_selection_reg : integer range 0 to 1 := 1; -- VS PLAYER

    -- Computer difficulty:
    -- 0 = EASY, 1 = MEDIUM, 2 = HARD
    signal computer_difficulty_reg      : integer range 0 to 2 := 0;
    signal computer_difficulty_page_reg : integer range 0 to 2 := 0;

    -- Ranked mode is staged on the MODE page and committed only on APPLY.
    -- Default NO keeps games unranked unless the player opts in.
    signal ranked_selection_reg : std_logic := '0';
    signal ranked_mode_reg      : std_logic := '0';

    -- Committed mode. SINGLE is the safe power-up default.
    signal game_mode_reg : integer range 0 to 2 := 0;

    -- Both options start ON.  This logic intentionally remains
    -- independent of MODE so the audio behaviour is unchanged.
    signal sound_enable_reg     : std_logic := '1';
    signal animation_enable_reg : std_logic := '1';

begin

    process(clk)
    begin
        if rising_edge(clk) then

            if reset_n = '0' then

                key0_meta  <= '0';
                key0_sync  <= '0';
                key0_db    <= '0';
                key0_count <= 0;

                key1_meta  <= '1';
                key1_sync  <= '1';
                key1_db    <= '1';
                key1_prev  <= '1';
                key1_count <= 0;

                key2_meta  <= '1';
                key2_sync  <= '1';
                key2_db    <= '1';
                key2_prev  <= '1';
                key2_count <= 0;

                select_pulse <= '0';

                selection_reg        <= 0;
                mode_page_reg        <= '0';
                mode_cursor_reg      <= 0;
                help_page_reg        <= 0;
                help_cursor_reg      <= 0;
                mode_selection_reg   <= 0;
                ranked_selection_reg <= '0';
                ranked_mode_reg      <= '0';
                multiplayer_selection_reg <= 1;
                computer_difficulty_reg <= 0;
                computer_difficulty_page_reg <= 0;
                game_mode_reg        <= 0;

                sound_enable_reg     <= '1';
                animation_enable_reg <= '1';

            else

                ------------------------------------------------
                -- Synchronization
                ------------------------------------------------
                key0_meta <= key0;
                key0_sync <= key0_meta;

                key1_meta <= key1;
                key1_sync <= key1_meta;

                key2_meta <= key2;
                key2_sync <= key2_meta;

                ------------------------------------------------
                -- KEY0 debounce
                ------------------------------------------------
                if key0_sync = key0_db then
                    key0_count <= 0;
                else
                    if key0_count = DEBOUNCE_MAX then
                        key0_db    <= key0_sync;
                        key0_count <= 0;
                    else
                        key0_count <= key0_count + 1;
                    end if;
                end if;

                ------------------------------------------------
                -- KEY1 debounce
                ------------------------------------------------
                if key1_sync = key1_db then
                    key1_count <= 0;
                else
                    if key1_count = DEBOUNCE_MAX then
                        key1_db    <= key1_sync;
                        key1_count <= 0;
                    else
                        key1_count <= key1_count + 1;
                    end if;
                end if;

                ------------------------------------------------
                -- KEY2 debounce
                ------------------------------------------------
                if key2_sync = key2_db then
                    key2_count <= 0;
                else
                    if key2_count = DEBOUNCE_MAX then
                        key2_db    <= key2_sync;
                        key2_count <= 0;
                    else
                        key2_count <= key2_count + 1;
                    end if;
                end if;

                select_pulse <= '0';

                ------------------------------------------------
                -- MENU / MODE PAGE
                ------------------------------------------------
                if menu_enable = '0' then

                    selection_reg   <= 0;
                    mode_page_reg   <= '0';
                    mode_cursor_reg <= 0;
                    help_page_reg   <= 0;
                    help_cursor_reg <= 0;

                    key1_prev <= key1_db;
                    key2_prev <= key2_db;

                else
                    ------------------------------------------------
                    -- HELP PAGE INPUTS take priority while the help overlay is open.
                    -- KEY1 toggles NEXT/BACK; KEY2 activates the highlighted action.
                    ------------------------------------------------
                    if help_page_reg > 0 then
                        if key1_db = '0' and key1_prev = '1' then
                            help_cursor_reg <= 1 - help_cursor_reg;
                        end if;

                        if key2_db = '0' and key2_prev = '1' then
                            if help_cursor_reg = 0 then
                                if help_page_reg = 3 then
                                    help_page_reg <= 1;
                                else
                                    help_page_reg <= help_page_reg + 1;
                                end if;
                            else
                                help_page_reg <= 0;
                                help_cursor_reg <= 0;
                            end if;
                        end if;

                        key1_prev <= key1_db;
                        key2_prev <= key2_db;

                    else
                        ------------------------------------------------
                        -- KEY1 = DOWN
                        ------------------------------------------------
                        if key1_db = '0' and key1_prev = '1' then

                            if mode_page_reg = '0' then
                                -- Main menu wraps normally.
                                if selection_reg = 4 then
                                    selection_reg <= 0;
                                else
                                    selection_reg <= selection_reg + 1;
                                end if;
                            else
                                -- KEY1 moves the MODE-page cursor.
                                if mode_selection_reg = 0 then
                                    case mode_cursor_reg is
                                        when 0 => mode_cursor_reg <= 1;
                                        when 1 => mode_cursor_reg <= 2;
                                        when 2 => mode_cursor_reg <= 5;
                                        when 5 => mode_cursor_reg <= 0;
                                        when others => mode_cursor_reg <= 0;
                                    end case;
                                else
                                    case mode_cursor_reg is
                                        when 0 => mode_cursor_reg <= 1;
                                        when 1 => mode_cursor_reg <= 2;
                                        when 2 => mode_cursor_reg <= 3;
                                        when 3 => mode_cursor_reg <= 4;
                                        when 4 => mode_cursor_reg <= 5;
                                        when 5 => mode_cursor_reg <= 0;
                                        when others => mode_cursor_reg <= 0;
                                    end case;
                                end if;
                            end if;
                        end if;

                        key1_prev <= key1_db;

                        ------------------------------------------------
                        -- KEY2 = SELECT / ENTER
                        ------------------------------------------------
                        if key2_db = '0' and key2_prev = '1' then
                            if mode_page_reg = '0' then
                                case selection_reg is
                                    when 0 =>
                                        select_pulse <= '1';
                                    when 1 =>
                                        -- Open dedicated MODE page.
                                        mode_page_reg <= '1';
                                        mode_cursor_reg <= 0;
                                        ranked_selection_reg <= ranked_mode_reg;
                                        if game_mode_reg = 0 then
                                            mode_selection_reg <= 0;
                                            multiplayer_selection_reg <= 1;
                                        elsif game_mode_reg = 1 then
                                            mode_selection_reg <= 1;
                                            multiplayer_selection_reg <= 0;
                                        else
                                            mode_selection_reg <= 1;
                                            multiplayer_selection_reg <= 1;
                                        end if;
                                        computer_difficulty_page_reg <= computer_difficulty_reg;
                                    when 2 =>
                                        sound_enable_reg <= not sound_enable_reg;
                                    when 3 =>
                                        animation_enable_reg <= not animation_enable_reg;
                                    when 4 =>
                                        -- Open help page 1; keep HELP selected behind it.
                                        help_page_reg <= 1;
                                        help_cursor_reg <= 0;
                                    when others =>
                                        null;
                                end case;
                            else
                                case mode_cursor_reg is
                                    when 0 =>
                                        ranked_selection_reg <= not ranked_selection_reg;
                                    when 1 =>
                                        mode_selection_reg <= 0;
                                        multiplayer_selection_reg <= 1;
                                    when 2 =>
                                        mode_selection_reg <= 1;
                                        mode_cursor_reg <= 3;
                                        multiplayer_selection_reg <= 1;
                                    when 3 =>
                                        if mode_selection_reg = 1 then
                                            multiplayer_selection_reg <= 1;
                                        end if;
                                    when 4 =>
                                        if mode_selection_reg = 1 then
                                            if multiplayer_selection_reg = 1 then
                                                multiplayer_selection_reg <= 0;
                                                computer_difficulty_reg <= 0;
                                                computer_difficulty_page_reg <= 0;
                                            elsif computer_difficulty_reg = 0 then
                                                computer_difficulty_reg <= 1;
                                            elsif computer_difficulty_reg = 1 then
                                                computer_difficulty_reg <= 2;
                                            else
                                                computer_difficulty_reg <= 0;
                                            end if;
                                        end if;
                                    when 5 =>
                                        ranked_mode_reg <= ranked_selection_reg;
                                        if mode_selection_reg = 0 then
                                            game_mode_reg <= 0;
                                        elsif multiplayer_selection_reg = 0 then
                                            game_mode_reg <= 1;
                                        else
                                            game_mode_reg <= 2;
                                        end if;
                                        mode_page_reg <= '0';
                                        mode_cursor_reg <= 0;
                                        selection_reg <= 1;
                                    when others =>
                                        null;
                                end case;
                            end if;
                        end if;
                        key2_prev <= key2_db;
                    end if;
                end if;

            end if;
        end if;
    end process;

    ------------------------------------------------
    -- KEY0 is an active-low physical pushbutton.
    -- Pressed (0) -> key0_active = 0 -> reset/IDLE.
    -- Released (1) -> key0_active = 1 -> normal operation.
    -- This signal feeds active-low reset_n ports and the IDLE gate.
    ------------------------------------------------
    key0_active <= key0_db;

    ------------------------------------------------
    -- Outputs
    ------------------------------------------------
    menu_selection <= selection_reg;

    sound_enable     <= sound_enable_reg;
    animation_enable <= animation_enable_reg;

    game_mode             <= game_mode_reg;
    mode_page             <= mode_page_reg;
    mode_cursor           <= mode_cursor_reg;
    mode_selection        <= mode_selection_reg;
    help_page             <= help_page_reg;
    help_cursor           <= help_cursor_reg;
    multiplayer_selection <= multiplayer_selection_reg;
    computer_difficulty    <= computer_difficulty_reg;
    ranked_mode            <= ranked_mode_reg;
    ranked_selection       <= ranked_selection_reg;

    ------------------------------------------------
    -- START selection only
    ------------------------------------------------
    start_selected <= '1'
        when (menu_enable = '1' and
              mode_page_reg = '0' and
              selection_reg = 0 and
              select_pulse = '1')
        else '0';

end architecture rtl;
