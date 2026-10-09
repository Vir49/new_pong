library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity i2s_tone_generator is
port (
    reset_n       : in  std_logic;
    codec_ready   : in  std_logic;
    melody_enable : in  std_logic;
    sound_enable  : in  std_logic;

    bounce_toggle   : in  std_logic;
    wall_toggle     : in  std_logic;
    score_toggle    : in  std_logic;
    gameover_toggle : in  std_logic;
    serve_toggle    : in  std_logic;

    aud_bclk      : in  std_logic;
    aud_daclrck   : in  std_logic;
    aud_dacdat    : out std_logic;

    -- Hardware-debug status.
    debug_codec_ready          : out std_logic;
    debug_event_synced_toggle  : out std_logic;
    debug_i2s_active_toggle    : out std_logic
);
end entity;


architecture rtl of i2s_tone_generator is

    --------------------------------------------------------------------
    -- SOUND EFFECT LEVELS
    --------------------------------------------------------------------

    constant FX_LEVEL_HIGH : integer := 8192;
    constant FX_LEVEL_MID  : integer := 4096;


    --------------------------------------------------------------------
    -- 32-SAMPLE SINE TABLE
    --------------------------------------------------------------------

    type sine_table_t is array (0 to 31) of integer range -127 to 127;

    constant FX_SINE : sine_table_t := (
         0,  25,  49,  71,  90, 106, 118, 125,
       127, 125, 118, 106,  90,  71,  49,  25,
         0, -25, -49, -71, -90,-106,-118,-125,
      -127,-125,-118,-106, -90, -71, -49, -25
    );


    --------------------------------------------------------------------
    -- DDS PHASE INCREMENTS
    --------------------------------------------------------------------

    constant PHASE_250  : unsigned(31 downto 0) := to_unsigned(22369621, 32);
    constant PHASE_450  : unsigned(31 downto 0) := to_unsigned(40265318, 32);
    constant PHASE_500  : unsigned(31 downto 0) := to_unsigned(44739243, 32);
    constant PHASE_600  : unsigned(31 downto 0) := to_unsigned(53687091, 32);
    constant PHASE_700  : unsigned(31 downto 0) := to_unsigned(62634989, 32);
    constant PHASE_800  : unsigned(31 downto 0) := to_unsigned(71582788, 32);
    constant PHASE_900  : unsigned(31 downto 0) := to_unsigned(80530637, 32);
    constant PHASE_1000 : unsigned(31 downto 0) := to_unsigned(89478485, 32);
    constant PHASE_1100 : unsigned(31 downto 0) := to_unsigned(98326383, 32);


    --------------------------------------------------------------------
    -- SFX DURATIONS @ 48 kHz
    --------------------------------------------------------------------

    constant BOUNCE_SAMPLES   : integer := 2400;
    constant WALL_SAMPLES     : integer := 1920;
    constant SERVE_SAMPLES    : integer := 2880;
    constant SCORE_SAMPLES    : integer := 2880;
    constant GAMEOVER_SAMPLES : integer := 5760;


    --------------------------------------------------------------------
    -- I2S SERIALIZER
    --------------------------------------------------------------------

    signal shift_data  : std_logic_vector(31 downto 0) := (others => '0');
    signal request_bit : std_logic := '0';
    signal dac_is_left : std_logic := '0';
    signal bit_to_dac  : std_logic := '0';
    signal bit_index   : integer range 0 to 32 := 0;
    signal is_left_ch  : std_logic;


    --------------------------------------------------------------------
    -- EVENT SYNCHRONIZATION
    --------------------------------------------------------------------

    signal bounce_meta, bounce_sync, bounce_seen : std_logic := '0';
    signal wall_meta, wall_sync, wall_seen       : std_logic := '0';
    signal score_meta, score_sync, score_seen    : std_logic := '0';

    signal gameover_meta : std_logic := '0';
    signal gameover_sync : std_logic := '0';
    signal gameover_seen : std_logic := '0';

    signal serve_meta, serve_sync, serve_seen : std_logic := '0';

    -- sound_enable originates in the pixel-clock/menu domain.  Synchronize
    -- it into the audio-clock domain before using it here.
    signal sound_enable_meta : std_logic := '1';
    signal sound_enable_sync : std_logic := '1';

    -- codec_ready is generated in the 18.432 MHz configuration domain.
    -- It is synchronized here because this process is clocked by the
    -- codec-generated AUD_BCLK domain.
    signal codec_ready_meta : std_logic := '0';
    signal codec_ready_sync : std_logic := '0';
    signal audio_started    : std_logic := '0';

    -- Debug activity indicators in the AUD_BCLK domain.
    signal debug_event_synced_tgl : std_logic := '0';
    signal debug_event_seen       : std_logic_vector(4 downto 0) := (others => '0');
    signal debug_i2s_active_tgl   : std_logic := '0';
    signal debug_i2s_count        : unsigned(11 downto 0) := (others => '0');


    --------------------------------------------------------------------
    -- ACTIVE SOUND EFFECT
    --
    -- 0 = none
    -- 1 = bounce
    -- 2 = wall
    -- 3 = serve
    -- 4 = score
    -- 5 = gameover
    --------------------------------------------------------------------

    signal fx_type  : integer range 0 to 5 := 0;
    signal fx_left  : integer range 0 to GAMEOVER_SAMPLES := 0;
    signal fx_phase : unsigned(31 downto 0) := (others => '0');

begin

    is_left_ch <= not aud_daclrck;


    --------------------------------------------------------------------
    -- MAIN AUDIO PROCESS
    --------------------------------------------------------------------

    process(aud_bclk, reset_n)

        variable selected_phase  : unsigned(31 downto 0);
        variable next_phase      : unsigned(31 downto 0);
        variable selected_sample : std_logic_vector(15 downto 0);

        variable fx_type_v : integer range 0 to 5;
        variable fx_left_v : integer range 0 to GAMEOVER_SAMPLES;

        variable amp_v   : integer range 0 to FX_LEVEL_HIGH;
        variable total_v : integer range 0 to GAMEOVER_SAMPLES;

        variable wave_v   : integer range -127 to 127;
        variable sample_v : integer range -8192 to 8192;

        variable step_v : integer range 0 to 31;

    begin

        if reset_n = '0' then

            request_bit <= '0';
            dac_is_left <= '0';
            bit_to_dac  <= '0';
            bit_index   <= 0;
            shift_data  <= (others => '0');

            bounce_meta <= '0';
            bounce_sync <= '0';
            bounce_seen <= '0';

            wall_meta <= '0';
            wall_sync <= '0';
            wall_seen <= '0';

            score_meta <= '0';
            score_sync <= '0';
            score_seen <= '0';

            gameover_meta <= '0';
            gameover_sync <= '0';
            gameover_seen <= '0';

            serve_meta <= '0';
            serve_sync <= '0';
            serve_seen <= '0';

            sound_enable_meta <= '1';
            sound_enable_sync <= '1';

            codec_ready_meta <= '0';
            codec_ready_sync <= '0';
            audio_started    <= '0';

            debug_event_synced_tgl <= '0';
            debug_event_seen       <= (others => '0');
            debug_i2s_active_tgl   <= '0';
            debug_i2s_count        <= (others => '0');

            fx_type  <= 0;
            fx_left  <= 0;
            fx_phase <= (others => '0');


        elsif falling_edge(aud_bclk) then

            ----------------------------------------------------------------
            -- Synchronize event toggles
            ----------------------------------------------------------------

            bounce_meta <= bounce_toggle;
            bounce_sync <= bounce_meta;

            wall_meta <= wall_toggle;
            wall_sync <= wall_meta;

            score_meta <= score_toggle;
            score_sync <= score_meta;

            gameover_meta <= gameover_toggle;
            gameover_sync <= gameover_meta;

            serve_meta <= serve_toggle;
            serve_sync <= serve_meta;

            sound_enable_meta <= sound_enable;
            sound_enable_sync <= sound_enable_meta;

            codec_ready_meta <= codec_ready;
            codec_ready_sync <= codec_ready_meta;

            -- AUD_BCLK itself is the proof that the codec is producing the
            -- serial clock. Toggle a heartbeat periodically while the
            -- codec is accepted as ready.
            if codec_ready_sync = '1' then
                if debug_i2s_count = to_unsigned(4095, 12) then
                    debug_i2s_count      <= (others => '0');
                    debug_i2s_active_tgl <= not debug_i2s_active_tgl;
                else
                    debug_i2s_count <= debug_i2s_count + 1;
                end if;
            else
                debug_i2s_count <= (others => '0');
            end if;


            ----------------------------------------------------------------
            -- DEBUG: detect an event as soon as it reaches the BCLK domain.
            -- This is independent of SOUND ENABLE and playback priority.
            ----------------------------------------------------------------

            if codec_ready_sync = '1' and audio_started = '1' then
                if bounce_sync /= debug_event_seen(0) or
                   wall_sync   /= debug_event_seen(1) or
                   score_sync  /= debug_event_seen(2) or
                   gameover_sync /= debug_event_seen(3) or
                   serve_sync  /= debug_event_seen(4) then
                    debug_event_synced_tgl <= not debug_event_synced_tgl;
                end if;

                debug_event_seen(0) <= bounce_sync;
                debug_event_seen(1) <= wall_sync;
                debug_event_seen(2) <= score_sync;
                debug_event_seen(3) <= gameover_sync;
                debug_event_seen(4) <= serve_sync;
            else
                debug_event_seen(0) <= bounce_sync;
                debug_event_seen(1) <= wall_sync;
                debug_event_seen(2) <= score_sync;
                debug_event_seen(3) <= gameover_sync;
                debug_event_seen(4) <= serve_sync;
            end if;


            ----------------------------------------------------------------
            -- CODEC NOT READY / AUDIO STARTUP
            ----------------------------------------------------------------

            if codec_ready_sync = '0' then

                audio_started <= '0';

                request_bit <= '0';
                bit_index   <= 0;
                bit_to_dac  <= '0';
                dac_is_left <= is_left_ch;
                shift_data  <= (others => '0');

                fx_type  <= 0;
                fx_left  <= 0;
                fx_phase <= (others => '0');

                bounce_seen   <= bounce_sync;
                wall_seen     <= wall_sync;
                score_seen    <= score_sync;
                gameover_seen <= gameover_sync;
                serve_seen    <= serve_sync;


            elsif audio_started = '0' then
                -- First synchronized codec-ready cycle: establish the
                -- current toggle baseline so events generated during codec
                -- configuration are not replayed as fresh sounds.
                audio_started <= '1';

                bounce_seen   <= bounce_sync;
                wall_seen     <= wall_sync;
                score_seen    <= score_sync;
                gameover_seen <= gameover_sync;
                serve_seen    <= serve_sync;

                request_bit <= '0';
                bit_to_dac  <= '0';
                shift_data  <= (others => '0');

            else

                ----------------------------------------------------------------
                -- MASTER SOUND OFF
                --
                -- Consume/remember all pending event toggles while muted so
                -- sounds that happened while OFF are not replayed after the
                -- user turns SOUND back ON. Also stop any currently playing
                -- effect immediately.
                ----------------------------------------------------------------

                if sound_enable_sync = '0' then

                    fx_type  <= 0;
                    fx_left  <= 0;
                    fx_phase <= (others => '0');

                    bounce_seen   <= bounce_sync;
                    wall_seen     <= wall_sync;
                    score_seen    <= score_sync;
                    gameover_seen <= gameover_sync;
                    serve_seen    <= serve_sync;

                    request_bit <= '0';
                    bit_to_dac  <= '0';
                    shift_data  <= (others => '0');

                elsif dac_is_left /= is_left_ch then

                    dac_is_left <= is_left_ch;
                    request_bit <= '1';


                    if is_left_ch = '1' then

                        selected_phase  := (others => '0');
                        selected_sample := (others => '0');

                        fx_type_v := fx_type;
                        fx_left_v := fx_left;


                        ----------------------------------------------------------------
                        -- GAMEOVER EVENT
                        ----------------------------------------------------------------

                        if gameover_sync /= gameover_seen then

                            gameover_seen <= gameover_sync;

                            if fx_type_v = 0 then
                                fx_type_v := 5;
                                fx_left_v := GAMEOVER_SAMPLES;
                                fx_phase  <= (others => '0');
                            end if;

                        end if;


                        ----------------------------------------------------------------
                        -- SCORE EVENT
                        ----------------------------------------------------------------

                        if score_sync /= score_seen then

                            score_seen <= score_sync;

                            if fx_type_v = 0 then
                                fx_type_v := 4;
                                fx_left_v := SCORE_SAMPLES;
                                fx_phase  <= (others => '0');
                            end if;

                        end if;


                        ----------------------------------------------------------------
                        -- BOUNCE EVENT
                        ----------------------------------------------------------------

                        if bounce_sync /= bounce_seen then

                            bounce_seen <= bounce_sync;

                            if fx_type_v = 0 then
                                fx_type_v := 1;
                                fx_left_v := BOUNCE_SAMPLES;
                                fx_phase  <= (others => '0');
                            end if;

                        end if;


                        ----------------------------------------------------------------
                        -- WALL EVENT
                        ----------------------------------------------------------------

                        if wall_sync /= wall_seen then

                            wall_seen <= wall_sync;

                            if fx_type_v = 0 then
                                fx_type_v := 2;
                                fx_left_v := WALL_SAMPLES;
                                fx_phase  <= (others => '0');
                            end if;

                        end if;


                        ----------------------------------------------------------------
                        -- SERVE EVENT
                        ----------------------------------------------------------------

                        if serve_sync /= serve_seen then

                            serve_seen <= serve_sync;

                            if fx_type_v = 0 then
                                fx_type_v := 3;
                                fx_left_v := SERVE_SAMPLES;
                                fx_phase  <= (others => '0');
                            end if;

                        end if;


                        ----------------------------------------------------------------
                        -- SOUND EFFECT PLAYBACK
                        ----------------------------------------------------------------

                        if fx_type_v /= 0 and fx_left_v > 0 then

                            step_v := to_integer(fx_phase(31 downto 27));
                            wave_v := FX_SINE(step_v);


                            case fx_type_v is

                                ----------------------------------------------------------------
                                -- BOUNCE
                                ----------------------------------------------------------------

                                when 1 =>

                                    total_v := BOUNCE_SAMPLES;

                                    if fx_left_v > 1920 then
                                        selected_phase := PHASE_1000;

                                    elsif fx_left_v > 1440 then
                                        selected_phase := PHASE_900;

                                    elsif fx_left_v > 960 then
                                        selected_phase := PHASE_800;

                                    else
                                        selected_phase := PHASE_700;
                                    end if;

                                    amp_v := FX_LEVEL_HIGH;


                                ----------------------------------------------------------------
                                -- WALL
                                ----------------------------------------------------------------

                                when 2 =>

                                    total_v := WALL_SAMPLES;

                                    if fx_left_v > 960 then
                                        selected_phase := PHASE_600;
                                    else
                                        selected_phase := PHASE_450;
                                    end if;

                                    amp_v := FX_LEVEL_MID;


                                ----------------------------------------------------------------
                                -- SERVE
                                ----------------------------------------------------------------

                                when 3 =>

                                    total_v := SERVE_SAMPLES;

                                    if fx_left_v > 1920 then
                                        selected_phase := PHASE_600;

                                    elsif fx_left_v > 960 then
                                        selected_phase := PHASE_800;

                                    else
                                        selected_phase := PHASE_1000;
                                    end if;

                                    amp_v := FX_LEVEL_MID;


                                ----------------------------------------------------------------
                                -- SCORE
                                ----------------------------------------------------------------

                                when 4 =>

                                    total_v := SCORE_SAMPLES;

                                    if fx_left_v > 1920 then
                                        selected_phase := PHASE_600;

                                    elsif fx_left_v > 960 then
                                        selected_phase := PHASE_800;

                                    else
                                        selected_phase := PHASE_1100;
                                    end if;

                                    amp_v := FX_LEVEL_HIGH;


                                ----------------------------------------------------------------
                                -- GAMEOVER
                                ----------------------------------------------------------------

                                when 5 =>

                                    total_v := GAMEOVER_SAMPLES;

                                    if fx_left_v > 4320 then
                                        selected_phase := PHASE_900;

                                    elsif fx_left_v > 2880 then
                                        selected_phase := PHASE_700;

                                    elsif fx_left_v > 1440 then
                                        selected_phase := PHASE_500;

                                    else
                                        selected_phase := PHASE_250;
                                    end if;

                                    amp_v := FX_LEVEL_MID;


                                when others =>

                                    total_v := 0;
                                    selected_phase := (others => '0');
                                    amp_v := 0;

                            end case;


                            ----------------------------------------------------------------
                            -- ATTACK / RELEASE
                            ----------------------------------------------------------------

                            if total_v > 480 and
                               fx_left_v > (total_v - 480) and
                               fx_left_v <= total_v then

                                if fx_left_v > (total_v - 120) then
                                    amp_v := amp_v / 8;

                                elsif fx_left_v > (total_v - 240) then
                                    amp_v := amp_v / 4;

                                else
                                    amp_v := amp_v / 2;
                                end if;


                            elsif fx_left_v < 480 then

                                if fx_left_v < 120 then
                                    amp_v := amp_v / 8;

                                elsif fx_left_v < 240 then
                                    amp_v := amp_v / 4;

                                else
                                    amp_v := amp_v / 2;
                                end if;

                            end if;


                            ----------------------------------------------------------------
                            -- GENERATE SFX SAMPLE
                            ----------------------------------------------------------------

                            sample_v := wave_v * (amp_v / 128);

                            next_phase := fx_phase + selected_phase;

                            fx_phase <= next_phase;

                            selected_sample :=
                                std_logic_vector(to_signed(sample_v, 16));


                            ----------------------------------------------------------------
                            -- END SFX
                            ----------------------------------------------------------------

                            if fx_left_v = 1 then

                                fx_type_v := 0;
                                fx_left_v := 0;

                                fx_phase <= (others => '0');

                                selected_sample := (others => '0');

                            else

                                fx_left_v := fx_left_v - 1;

                            end if;


                            fx_type <= fx_type_v;
                            fx_left <= fx_left_v;


                        else

                            ----------------------------------------------------------------
                            -- SILENCE
                            ----------------------------------------------------------------

                            selected_sample := (others => '0');

                        end if;


                        ----------------------------------------------------------------
                        -- LEFT + RIGHT CHANNEL
                        ----------------------------------------------------------------

                        shift_data <= selected_sample & selected_sample;
                        bit_index  <= 32;

                    end if;

                end if;


                ----------------------------------------------------------------
                -- I2S SERIALIZER
                ----------------------------------------------------------------

                if request_bit = '1' then

                    if bit_index > 0 then

                        bit_to_dac <= shift_data(bit_index - 1);
                        bit_index  <= bit_index - 1;

                    end if;


                    if (bit_index = 1) or (bit_index = 17) then
                        request_bit <= '0';
                    end if;

                else

                    bit_to_dac <= '0';

                end if;

            end if;

        end if;

    end process;


    --------------------------------------------------------------------
    -- SERIAL DATA OUTPUT
    --------------------------------------------------------------------

    aud_dacdat <= bit_to_dac;

    debug_codec_ready         <= codec_ready_sync;
    debug_event_synced_toggle <= debug_event_synced_tgl;
    debug_i2s_active_toggle   <= debug_i2s_active_tgl;

end architecture;