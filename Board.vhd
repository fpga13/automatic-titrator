----------------------------------------------------------------------------------
-- Company:  -
-- Engineer: -
-- 
-- Create Date:    19:53:01 03/14/2026 
-- Design Name: 	 
-- Module Name:    Board - Behavioral 
-- Project Name:   Chemical Analyser
-- Target Devices: xc7a35t
-- Tool versions:  Vivado
-- Description: 
--
-- Dependencies: -
--
-- Revision: 
-- Revision 0.01 - File Created
-- Additional Comments: 
--
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Uncomment the following library declaration if using
-- arithmetic functions with Signed or Unsigned values
use IEEE.NUMERIC_STD.ALL;

-- Uncomment the following library declaration if instantiating
-- any Xilinx primitives in this code.
--library UNISIM;
--use UNISIM.VComponents.all;

library work;
use work.dtypes.all;
use work.txt.all;

entity Board is port(
BaseClk   : in    std_logic; -- 12MHz
reset     : in    std_logic; -- global hardware reset
i2c_sda   : inout std_logic; -- I2C SDA line
i2c_clk   : out   std_logic; -- I2C SCL line
key_rows  : out   std_logic_vector(3 downto 0);
key_cols  : in    std_logic_vector(3 downto 0);
motor     : out   std_logic;  -- MOSFET driving motor
uart_rx   : in    std_logic;  -- UART RX line
uart_tx   : out   std_logic;  -- UART TX line
pump_acid : out   std_logic;  -- connector for acid pump
pump_base : out   std_logic;   -- connector for base pump
--dummy_in  : in  std_logic_vector(3 downto 0);
rgb_led   : out std_logic_vector(2 downto 0));
end Board;

architecture Behavioral of Board is

-- pump controller
-- controls pumps for acid and base
component pump_drv is port(
pump_clk : in  std_logic;
pump_rst : in  std_logic;
pulse_en : in  std_logic;
pulse_wd : in  integer;
pulse_o  : out std_logic);
end component pump_drv;

-- keypad driver component
-- change keypad signals into numbers
-- 1  2  3  A
-- 4  5  6  B
-- 7  8  9  C
-- #  0  *  D
-- where: # is 0xE and * is 0xF
component keypad is port(
key_clk : in  std_logic;
key_rst : in  std_logic;
key_col : in  std_logic_vector(3 downto 0);
key_row : out std_logic_vector(3 downto 0);
key_out : out std_logic_vector(3 downto 0);
key_val : out std_logic);
end component;
signal key : keys;


-- LCD driver component
-- sends ASCII characters via I2C
-- to the LCD display, also takes care
-- about initialization
-- As it's not critical module
-- there is no checking of connection
component lcd_drv is port(
lcd_clk  : in  std_logic; -- clock
lcd_rst  : in  std_logic; -- reset
lcd_en   : in  std_logic; -- trigger LCD boot sequence
lcd_char : in  std_logic_vector(7 downto 0); -- ASCII character
lcd_trig : in  std_logic; -- trigger
lcd_rdy  : out std_logic; -- lcd ready
lcd_clr  : in  std_logic; -- clear LCD
lcd_busy : out std_logic; -- lcd busy flag
lcd_done : out std_logic; -- lcd done flag
lcd_sda  : inout std_logic; -- lcd SDA line
lcd_scl  : out std_logic);  -- lcd SCL line
end component lcd_drv;
signal lcd : lcd_bundle;



-- ADC driver component
-- requests read from pH sensor
-- This subsystem is critical and
-- will be verified in two ways:
-- [1] ACK bit verification
-- [2] Response verification (must not be 0xFF)
-- On verification error entire system will stop
-- operating and display an adequate error message
-- verification result can be viewed by adc_conn pin
component adc_drv is port(
adc_clk  : in  std_logic; -- clock
adc_rst  : in  std_logic; -- reset
adc_en   : in  std_logic; -- trigger boot sequence of ADC
adc_trig : in  std_logic; -- trigger
adc_data : out std_logic_vector(15 downto 0); -- ADC data
adc_conn : out std_logic; -- ADC connected flag
adc_err  : out std_logic; -- ACK bit error
adc_busy : out std_logic; -- ADC busy flag
adc_done : out std_logic; -- ADC done flag
adc_sda  : inout std_logic;
adc_scl  : out std_logic);
end component adc_drv;
signal adc : adc_bundle;


-- UART Core
-- This module sends and receives data via UART protocol.
-- It sends and expects to receive 2 bytes of data one after another
-- It's available to configure as follows:
-- baudrate (integer) - UART transmission speed
-- parity (character):
--------------------------
-- character -- meaning --
--    N      --  NONE   --
--    E      --  EVEN   --
--    O      --  ODD    --
--    M      --  MARK   --
--    S      --  SPACE  --
--------------------------
-- stopbits (integer 1-2) - number of stopbits
component uart_drv is
generic (
	baudrate : integer;
	uart_par : character;
	uart_stp : integer range 1 to 2
);
port(
	uart_clk : in  std_logic;
	uart_rst : in  std_logic;
	uart_rx  : in  std_logic;
	rx_data  : out std_logic_vector(15 downto 0);
	rx_done  : out std_logic;
	uart_tx  : out std_logic;
	tx_trig  : in  std_logic;
	tx_data  : in  std_logic_vector(15 downto 0);
	tx_busy  : out std_logic;
	tx_done  : out std_logic
);
end component uart_drv;

signal uart : uart_bundle;


-- RGB LED controller component
-- Sends constant PWM to the RGB pins
-- to power the LED
component rgb_pwm is port(
rgb_clk : in  std_logic;
rgb_col : in  std_logic_vector(2 downto 0);  -- RGB
rgb_out : out std_logic_vector(2 downto 0)); -- RGB
end component rgb_pwm;

type main_fsm_type is (
	INITIAL,
	INIT_ADC,
	INIT_LCD,
	WRITE_LCD,
	WAIT_BTN,
	DELAY_1S,
	READ_ADC,
	SEND_UART_SYMBOL,
	SEND_UART,
	DELAY_READ_P1,
	DELAY_READ_P0
); signal main_fsm : main_fsm_type := INITIAL;

type lcd_fsm_type is (
	CLEAR,
	PREP,
	SEND,
	PROC
); signal lcd_fsm : lcd_fsm_type := CLEAR;


type init_states is (
	INIT,     -- initial state
	CAL4,     -- calibrate pH=4
	CAL7,     -- calibrate pH=7
	CAL_SKIP, -- Question if user would like to skip the calibration
	SEL_PUMP, -- select pump in case of skipped calibration
	CLEAN,    -- clean pumps
	SAMPLE,   -- read sample's pH value
	READY,    -- device ready
	ADC_E,    -- ADC disconnected
	AN_DONE,  -- Analysis done!
	
	SETTINGS_MAIN,  -- Main settings screen
	SETTINGS_UART,  -- UART commands settings
	SETTINGS_LANG,  -- Language settings
	
	DEBUG_MAIN,     -- Debug main screen
	DEBUG_ACID,     -- Acid pump start
	DEBUG_BASE,     -- Base pump start
	DEBUG_MIXER     -- Mixer motor start
);

type ph_types is (ACID, BASE, INVALID);

signal cfg_lang : lang_type := EN;
signal cfg_uart : std_logic := '1';

signal delay_cnt  : integer range 0 to 12e6 := 0;
signal init_state : init_states := INIT;
signal init_phase : integer range 0 to  1 := 0;
signal char_index : integer range 0 to 79 := 0;

signal char : std_logic_vector(7 downto 0) := (others => '0');

signal acid_flow : integer := 0;
signal base_flow : integer := 0;
signal acid_en : std_logic := '0';
signal base_en : std_logic := '0';
signal rgb_col : std_logic_vector(2 downto 0) := "000";

signal pH  : std_logic_vector(15 downto 0) := (others => '0'); -- current pH
signal pH4 : std_logic_vector(15 downto 0) := (others => '0'); -- value for pH=4
signal pH7 : std_logic_vector(15 downto 0) := (others => '0'); -- value for pH=7
signal pHs : std_logic_vector(15 downto 0) := (others => '0'); -- starting pH

signal skip_cal : std_logic := '0';
signal pump_sel : std_logic := '0'; -- 0=ACID, 1=BASE

begin

-- connect acid pump
PMP0 : pump_drv port map(
	pump_clk => BaseClk,
	pump_rst => reset,
	pulse_en => acid_en,
	pulse_wd => acid_flow,
	pulse_o  => pump_acid
);

-- connect base pump
PMP1 : pump_drv port map(
	pump_clk => BaseClk,
	pump_rst => reset,
	pulse_en => base_en,
	pulse_wd => base_flow,
	pulse_o  => pump_base
);

-- Connect LCD module
LCD0 : lcd_drv port map(
	lcd_clk => BaseClk,
	lcd_rst => reset,
	lcd_en => lcd.en,
	lcd_rdy => lcd.ready,
	lcd_clr => lcd.clear,
	lcd_char => lcd.char,
	lcd_trig => lcd.trig,
	lcd_busy => lcd.busy,
	lcd_done => lcd.done,
	lcd_sda => i2c_sda,
	lcd_scl => i2c_clk
);

-- Keypad connection
KEY0 : keypad port map(
	key_clk => BaseClk,
	key_rst => reset,
	key_col => key_cols,
	key_row => key_rows,
	key_out => key.value,
	key_val => key.valid
);

-- Connect ADC module
ADC0 : adc_drv port map (
	adc_clk => BaseClk,
	adc_rst => reset,
	adc_en => adc.en,
	adc_trig => adc.trig,
	adc_data => adc.data,
	adc_done => adc.done,
	adc_busy => adc.busy,
	adc_conn => adc.conn,
	adc_err => adc.aerr,
	adc_sda => i2c_sda,
	adc_scl => i2c_clk
);

UART0 : uart_drv
generic map(
	baudrate => 19_200,
	uart_par => 'E',
	uart_stp => 1
)
port map (
	uart_clk => BaseClk,
	uart_rst => reset,
	uart_tx => uart_tx,
	uart_rx => uart_rx,
	rx_data => uart.rdata,
	rx_done => uart.rdone,
	tx_data => uart.tdata,
	tx_trig => uart.ttrig,
	tx_busy => uart.tbusy,
	tx_done => uart.tdone
);


-- Process setting the speed of pumps
PumpDrive : process (init_state) begin
	case (init_state) is
		when CAL4 => acid_flow <= 0; base_flow <= 0; motor <= '0';
		when CAL7 => acid_flow <= 0; base_flow <= 0; motor <= '0';
		when SAMPLE => acid_flow <= 0; base_flow <= 0; motor <= '0';
		when CLEAN => acid_flow <= 4_000; base_flow <= 4_000; motor <= '0';
		when READY => acid_flow <= 7_000; base_flow <= 7_000; motor <= '1';
		when DEBUG_ACID | DEBUG_BASE => acid_flow <= 7_000; base_flow <= 7_000; motor <= '0';
		when DEBUG_MIXER => acid_flow <= 0; base_flow <= 0; motor <= '1';
		when others => acid_flow <= 0; base_flow <= 0; motor <= '0';
	end case;
end process PumpDrive;

-- Process selecting working pump
PumpEnable : process (
	main_fsm,
	init_state,
	pH4,
	pH7,
	pHs,
	pump_sel
) begin
	if (init_state=CLEAN) then -- cleaning
		acid_en <= '1';
		base_en <= '1';
	elsif (pH4=X"0000" and pH7=X"0000" and pHs=X"0000") then -- calibration skipped
		if (main_fsm=READ_ADC) or (main_fsm=SEND_UART) or (main_fsm=DELAY_READ_P1) then
			case (pump_sel) is
				when '0' => acid_en <= '1'; base_en <= '0';
				when '1' => acid_en <= '0'; base_en <= '1';
			end case;
		else
			acid_en <= '0';
			base_en <= '0';
		end if;
	elsif (init_state=READY) then -- normal operation
		if (main_fsm=READ_ADC) or (main_fsm=SEND_UART) or (main_fsm=DELAY_READ_P1) then
			if ((pH4<pH7) and (pHs>pH7)) or ((pH4>pH7) and (pHs<pH7)) then -- began with alkaline sample
				acid_en <= '1';
				base_en <= '0';
			elsif ((pH4<pH7) and (pHs<pH7)) or ((pH4>pH7) and (pHs>pH7)) then -- began with acidic sample
				acid_en <= '0';
				base_en <= '1';
			else -- ???
				acid_en <= '0';
				base_en <= '0';
			end if;
		else
			acid_en <= '0';
			base_en <= '0';
		end if;
	
	elsif (init_state=DEBUG_ACID) then
		acid_en <= '1';
		base_en <= '0';
	elsif (init_state=DEBUG_BASE) then
		acid_en <= '0';
		base_en <= '1';
	elsif (init_state=DEBUG_MIXER) then
		acid_en <= '0';
		base_en <= '0';
	else
		acid_en <= '0';
		base_en <= '0';
	end if;
end process PumpEnable;


RGBDrive : process (main_fsm, init_state) begin
	case (main_fsm) is
		when INITIAL    => rgb_col <= "100"; -- not ready
		when INIT_ADC   => rgb_col <= "100"; -- not ready
		when INIT_LCD   => rgb_col <= "100"; -- not ready
		when WRITE_LCD  => rgb_col <= "011"; -- I2C bus used
		when WAIT_BTN   =>
			if (init_state=AN_DONE) then
				rgb_col <= "010";
			else rgb_col <= "111"; -- wait for user
			end if;
		when DELAY_1S   => rgb_col <= "000"; -- IDLE
		when READ_ADC   => rgb_col <= "011"; -- I2C bus used
		when SEND_UART  => rgb_col <= "010"; -- UART flow
		when DELAY_READ_P0 | DELAY_READ_P1 => rgb_col <= "001"; -- analysis in progress
		when SEND_UART_SYMBOL => rgb_col <= "010"; -- UART flow
		when others => rgb_col <= "000";
	end case;
end process RGBDrive;

RGB0 : rgb_pwm port map(
	rgb_clk => BaseClk,
	rgb_col => rgb_col,
	rgb_out => rgb_led
);

MainFSM : process (BaseClk)
	variable ipHs : integer := 0;
	variable ipH4 : integer := 0;
	variable ipH7 : integer := 0;
	variable iadc : integer := 0;
begin
	if rising_edge(BaseClk) then
		adc.en     <= '0';
		lcd.en     <= '0';
		adc.trig   <= '0';
		lcd.trig   <= '0';
		lcd.clear  <= '0';
		uart.ttrig <= '0';
		if (reset='1') then
			main_fsm <= INITIAL;
			lcd_fsm <= CLEAR;
		elsif (uart.rdone='1') and (uart.rdata /= X"AAAA") and (uart.rdata/=X"BBBB") and (cfg_uart='1') then
			main_fsm <= WRITE_LCD;
			init_phase <= 0;
			case (uart.rdata) is
				when X"0000" => main_fsm <= INITIAL;
				when X"0001" => init_state <= CAL4;
				when X"0002" => init_state <= CAL7;
				when X"0003" =>
					if (main_fsm=READ_ADC or main_fsm=DELAY_READ_P0 or main_fsm=DELAY_READ_P1 or main_fsm=SEND_UART) then
						init_state <= CLEAN;
					else
						main_fsm <= main_fsm;
						init_phase <= init_phase;
					end if;
				when X"0004" => init_state <= CLEAN;
				when X"0005" => init_state <= READY;
				when X"0006" => init_state <= AN_DONE;
				
				when X"DB00" => init_state <= DEBUG_ACID;
				when X"DB01" => init_state <= DEBUG_BASE;
				when X"DB02" => init_state <= DEBUG_MIXER;
				
				when others =>
					main_fsm <= main_fsm;
					init_state <= init_state;
					init_phase <= init_phase;
			end case;
		else
			case (main_fsm) is
				when INITIAL =>
					init_state <= INIT;
					init_phase <= 0;
					char_index <= 0;
					main_fsm <= INIT_ADC;
				
				when INIT_ADC =>
					adc.en <= '1';
					if (adc.conn='1') then
						main_fsm <= INIT_LCD;
					end if;
				
				when INIT_LCD =>
					lcd.en <= '1';
					if (lcd.ready='1') then
						main_fsm <= WRITE_LCD;
					end if;
				
				when WRITE_LCD =>
					case (lcd_fsm) is
						when CLEAR =>
							if (lcd.busy='0') and (lcd.done='0') then
								lcd.clear <= '1';
							elsif (lcd.done='1') then
								lcd_fsm <= PREP;
							else lcd.clear <= '0';
							end if;
						
						when PREP =>
							if (init_phase=0) then
								case (init_state) is
									when INIT     => lcd.char <= sel_lang(cfg_lang, char_index, EN_INITIAL_SCREEN, PL_INITIAL_SCREEN);
									when CAL4     => lcd.char <= sel_lang(cfg_lang, char_index, EN_CALIBRATE_PH4, PL_CALIBRATE_PH4);
									when CAL7     => lcd.char <= sel_lang(cfg_lang, char_index, EN_CALIBRATE_PH7, PL_CALIBRATE_PH7);
									when SEL_PUMP => lcd.char <= EN_SEL_PUMP(char_index);
									when CAL_SKIP => lcd.char <= EN_CAL_SKIP(char_index);
									when CLEAN    => lcd.char <= sel_lang(cfg_lang, char_index, EN_PREP_PUMPS_PROG, PL_PREP_PUMPS_PROG);
									when SAMPLE   => lcd.char <= sel_lang(cfg_lang, char_index, EN_PREPARE_SAMPLE, PL_PREPARE_SAMPLE);
									when READY    => lcd.char <= sel_lang(cfg_lang, char_index, EN_DEVICE_READY, PL_DEVICE_READY);
									when ADC_E    => lcd.char <= sel_lang(cfg_lang, char_index, EN_ADC_DISCONNECTED, PL_ADC_DISCONNECTED);
									when AN_DONE  => lcd.char <= sel_lang(cfg_lang, char_index, EN_ANALYSIS_DONE, PL_ANALYSIS_DONE); 
									when SETTINGS_MAIN => lcd.char <= sel_lang(cfg_lang, char_index, EN_SETTINGS_MAINSCREEN, PL_SETTINGS_MAINSCREEN);
									when SETTINGS_LANG => lcd.char <= sel_lang(cfg_lang, char_index, EN_SETTINGS_LANG_SEL, PL_SETTINGS_LANG_SEL);
									when SETTINGS_UART => lcd.char <= sel_lang(cfg_lang, char_index, EN_SETTINGS_UART_CMDS, PL_SETTINGS_UART_CMDS);
									when DEBUG_MAIN  => lcd.char <= sel_lang(cfg_lang, char_index, EN_DEBUG_MAIN_SCREEN, PL_DEBUG_MAIN_SCREEN);
									when DEBUG_ACID  => lcd.char <= sel_lang(cfg_lang, char_index, EN_DEBUG_ACID, PL_DEBUG_ACID);
									when DEBUG_BASE  => lcd.char <= sel_lang(cfg_lang, char_index, EN_DEBUG_BASE, PL_DEBUG_BASE);
									when DEBUG_MIXER => lcd.char <= sel_lang(cfg_lang, char_index, EN_DEBUG_MIXER, PL_DEBUG_MIXER);
								end case;
							else
								if (init_state /= READY) and (init_state /= CLEAN) then
									lcd.char <= sel_lang(cfg_lang, char_index, EN_CALIBRATION_WAIT, PL_CALIBRATION_WAIT);
								elsif (init_state=CLEAN) then
									lcd.char <= X"20"; -- [SPACE]
								elsif (init_state=SAMPLE) then
									lcd.char <= sel_lang(cfg_lang, char_index, EN_CALIBRATION_WAIT, PL_CALIBRATION_WAIT);
								else lcd.char <= sel_lang(cfg_lang, char_index, EN_ANALYSIS, PL_ANALYSIS);
								end if;
							end if;
							
							if (lcd.busy='0') and (lcd.done='0') then
								lcd_fsm <= SEND;
							end if;

						
						when SEND =>
							if (lcd.busy='0') and (lcd.done='0') then
								lcd.trig <= '1';
							elsif (lcd.done='1') then
								lcd_fsm <= PROC;
							end if;
						
						when PROC =>
							if (lcd.done='0') then
								if (char_index=79) then -- exit state
									lcd_fsm <= CLEAR;
									char_index <= 0;
									if (init_phase=0) or (init_state=ADC_E) then
										main_fsm <= WAIT_BTN;
									else main_fsm <= DELAY_1S;
									end if;
								else
									char_index <= char_index + 1;
									lcd_fsm <= PREP;
								end if;
							end if;
					end case;
				
				when WAIT_BTN =>
					if (key.valid='1') or (uart.rdone='1') then
						main_fsm <= WRITE_LCD;
						case (init_state) is
							when INIT =>
								if (key.value=X"1") then
									init_state <= SETTINGS_MAIN;
								elsif (key.value=X"2") then
									init_state <= CAL_SKIP;
								elsif (key.value=X"3") then
									init_state <= DEBUG_MAIN;
								else main_fsm <= WAIT_BTN;
								end if;
							
							when SETTINGS_MAIN =>
								if (key.value=X"1") then
									init_state <= SETTINGS_UART;
								elsif (key.value=X"2") then
									init_state <= SETTINGS_LANG;
								elsif (key.value=X"3") then
									init_state <= INIT;
								else main_fsm <= WAIT_BTN;
								end if;
							
							when SETTINGS_LANG =>
								if (key.value=X"1") then
									cfg_lang <= EN;
									init_state <= SETTINGS_MAIN;
								elsif (key.value=X"2") then
									cfg_lang <= PL;
									init_state <= SETTINGS_MAIN;
								end if;
							
							when SETTINGS_UART =>
								if (key.value=X"1") then
									cfg_uart <= '1';
									init_state <= SETTINGS_MAIN;
								elsif (key.value=X"2") then
									cfg_uart <= '0';
									init_state <= SETTINGS_MAIN;
								end if;
							
							when DEBUG_MAIN =>
								if (key.value=X"1") then
									init_state <= DEBUG_ACID;
								elsif (key.value=X"2") then
									init_state <= DEBUG_BASE;
								elsif (key.value=X"3") then
									init_state <= DEBUG_MIXER;
								else main_fsm <= WAIT_BTN;
								end if;
							
							when DEBUG_ACID | DEBUG_BASE | DEBUG_MIXER =>
								if (key.value=X"A") or (uart.rdata=X"AAAA") then
									init_state <= INIT;
								else main_fsm <= WAIT_BTN;
								end if;
							
							when ADC_E =>
								main_fsm <= WAIT_BTN;
								init_state <= ADC_E;
							
							when CAL_SKIP =>
								if (key.value=X"2") then
									init_state <= CAL4;
								elsif (key.value=X"1") then
									skip_cal <= '1';
									init_state <= SEL_PUMP;
								else main_fsm <= WAIT_BTN;
								end if;
							
							when SEL_PUMP =>
								if (key.value=X"A") then
									pump_sel <= '0';
									init_phase <= 0;
									init_state <= CLEAN;
									main_fsm <= SEND_UART_SYMBOL;
								elsif (key.value=X"B") then
									pump_sel <= '1';
									init_phase <= 0;
									init_state <= CLEAN;
									main_fsm <= SEND_UART_SYMBOL;
								else main_fsm <= WAIT_BTN;
								end if;
							
							when CAL4 =>
								if (key.value=X"A") or (uart.rdata=X"AAAA") then
									if (init_phase=0) then
										init_phase <= 1;
									else init_state <= CAL7;
									end if;
								elsif (key.value=X"B") or (uart.rdata=X"BBBB") then
									init_state <= INIT;
								else main_fsm <= WAIT_BTN;
								end if;
							
							when CAL7 =>
								if (key.value=X"A") or (uart.rdata=X"AAAA") then
									if (init_phase=0) then
										init_phase <= 1;
									else init_state <= CLEAN;
									end if;
								elsif (key.value=X"B") or (uart.rdata=X"BBBB") then
									init_state <= CAL4;
								else main_fsm <= WAIT_BTN;
								end if;
							
							when CLEAN =>
								if (key.value=X"A") or (uart.rdata=X"AAAA") then
									if ((pH4=X"0000") and (pH7=X"0000")) then
										init_state <= READY;
									else init_state <= SAMPLE;
									end if;
								elsif (key.value=X"B") or (uart.rdata=X"BBBB") then
									if ((pH4=X"0000") and (pH7=X"0000")) then
										init_state <= SEL_PUMP;
									else init_state <= CAL7;
									end if;
								else main_fsm <= WAIT_BTN;
								end if;
							
							when SAMPLE =>
								if (key.value=X"A") or (uart.rdata=X"AAAA") then
									if (init_phase=0) then
										init_phase <= 1;
									else init_state <= READY;
									end if;
								elsif (key.value=X"B") or (uart.rdata=X"BBBB") then
									init_state <= CLEAN;
								else main_fsm <= WAIT_BTN;
								end if;
								
							when READY =>
								if (key.value=X"A") or (uart.rdata=X"AAAA") then
									init_state <= READY;
									if (init_phase=0) then
										init_phase <= 1;
									end if;
								elsif (key.value=X"B") or (uart.rdata=X"BBBB") then
									init_state <= SAMPLE;
								else main_fsm <= WAIT_BTN;
								end if;
							
							when AN_DONE =>
								if (key.value=X"7") then
									init_state <= CAL4;
								else main_fsm <= WAIT_BTN;
								end if;
							
							
							when others =>
								init_state <= CAL4;
						end case;
					else main_fsm <= WAIT_BTN;
					end if;
				
				when DELAY_1S =>
					if (delay_cnt>=11_999_999) then
						delay_cnt <= 0;
						main_fsm <= READ_ADC;
					else delay_cnt <= delay_cnt + 1;
					end if;
				
				when READ_ADC =>
					if (adc.busy='0') and (adc.done='0') then
						adc.trig <= '1';
					elsif (adc.done='1') then
						if (adc.data=X"FFFF") then
							main_fsm <= WRITE_LCD;
							init_phase <= 0;
							init_state <= ADC_E;
						elsif (init_state=READY) then
							main_fsm <= SEND_UART;
						elsif (init_state=SAMPLE) then
							pHs <= adc.data;
							main_fsm <= WRITE_LCD;
							init_state <= READY;
							init_phase <= 0;
						else main_fsm <= SEND_UART_SYMBOL;
						end if;
					end if;
				
				when SEND_UART_SYMBOL =>
					case (init_state) is
						when CAL4 => uart.tdata <= X"FFFE"; pH4 <= adc.data;
						when CAL7 => uart.tdata <= X"FFFF"; pH7 <= adc.data;
						when CLEAN =>
							if (skip_cal='1') then uart.tdata <= X"FFCA";
							else uart.tdata <= X"FEFE";
							end if;
						when others => uart.tdata <= X"FEFE";
					end case;
					
					if (uart.tbusy='0') and (uart.tdone='0') then
						uart.ttrig <= '1';
					elsif (uart.tdone='1') then
						if (skip_cal='1') then
							main_fsm <= WRITE_LCD;
						else main_fsm <= SEND_UART;
						end if;
					end if;
				
				when SEND_UART =>
					uart.tdata <= adc.data;
					if (uart.tbusy='0') and (uart.tdone='0') then
						uart.ttrig <= '1';
					elsif (uart.tdone='1') then
						init_phase <= 0;
						case (init_state) is
							when CAL4   => init_state <= CAL7;   main_fsm <= WRITE_LCD;
							when CAL7   => init_state <= CLEAN;  main_fsm <= WRITE_LCD;
							when CLEAN  => init_state <= SAMPLE; main_fsm <= WRITE_LCD;
							when SAMPLE => init_state <= READY;  main_fsm <= WRITE_LCD;
							when READY  => init_state <= READY;  main_fsm <= DELAY_READ_P1;
							when others  => init_state <= CAL4;   main_fsm <= INITIAL;
						end case;
					end if;
				
				when DELAY_READ_P1 =>
					ipHs := to_integer(unsigned(pHs));
					ipH4 := to_integer(unsigned(pH4));
					ipH7 := to_integer(unsigned(pH7));
					iadc := to_integer(unsigned(adc.data));
					
					-- Analysis exit conditions
					if ((ipH4>ipH7) and (ipHs>ipH7) and (iadc<=3*(ipH7-ipH4)+ipH4)) or
					   ((ipH4<ipH7) and (ipHs<ipH7) and (iadc>=3*(ipH7-ipH4)+ipH4)) or
					   ((ipH4>ipH7) and (ipHs<ipH7) and (iadc>=(ipH4-ipH7)/2+ipH4)) or
					   ((ipH4<ipH7) and (ipHs>ipH7) and (iadc<=(ipH4-ipH7)/2+ipH4))
					then
						main_fsm <= WRITE_LCD;
						init_phase <= 0;
						init_state <= AN_DONE;
					else
						if (delay_cnt>=2_999_999) then
							delay_cnt <= 0;
							main_fsm <= DELAY_READ_P0;
						else delay_cnt <= delay_cnt + 1;
						end if;
					end if;
				
				when DELAY_READ_P0 =>
				    if (delay_cnt>=5_999_999) then
				        delay_cnt <= 0;
				        main_fsm <= READ_ADC;
				    else delay_cnt <= delay_cnt + 1;
				    end if;
				    
			end case;
		end if;
	end if;
end process MainFSM;

end Behavioral;

