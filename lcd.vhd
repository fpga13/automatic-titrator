----------------------------------------------------------------------------------
-- Company:  -
-- Engineer: -
-- 
-- Create Date:    22:54:31 03/15/2026 
-- Design Name: 
-- Module Name:    lcd - Behavioral 
-- Project Name: 
-- Target Devices: xc3s50a
-- Tool versions: ISE 14.7
-- Description: 
-- This code automatically initializes LCD display 20x4
-- and reports the status. It also allows to send a character
-- via LCD. Clearing the display must be done with sending SPACE
-- 32 times. Cursor will move automatically and will be invisible.

-- Dependencies: -
--
-- Revision: 
-- Revision 0.01 - File Created
-- Additional Comments: 
-- Line start addresses
-- Line #1: 0x00
-- Line #2: 0x40
-- Line #3: 0x14
-- Line #4: 0x54

-- IMPORTANT: Use tri-state for SDA and SCL lines!
-- LCD chierarchy:
--    lcd.vhd (tells what should be sent)
--       +----lcd_sender.vhd (sends byte)
--               +-----lcd_i2c.vhd (takes care about i2c packaging)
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

entity lcd_drv is port(
lcd_clk  : in  std_logic;
lcd_rst  : in  std_logic;
lcd_en   : in  std_logic;
lcd_char : in  std_logic_vector(7 downto 0);
lcd_trig : in  std_logic;
lcd_clr  : in  std_logic;
lcd_rdy  : out std_logic;
lcd_busy : out std_logic;
lcd_done : out std_logic;
lcd_sda  : inout std_logic;
lcd_scl  : out std_logic);
end lcd_drv;

architecture Behavioral of lcd_drv is

-- 12MHz Board clock
-- 100kHz IIC  clock
constant limit : integer := 100;
constant lim40 : integer := 4_000;
constant lim2  : integer := 2_000;

signal counter : unsigned(31 downto 0);
signal tick : std_logic := '0';

type init_sequence_type is array (0 to 6) of std_logic_vector(7 downto 0);
constant init_sequence : init_sequence_type := (
	-- await 40ms
	0 => X"33", -- force 8bit
	1 => X"32", -- set 4bit
	2 => X"28", -- 4bit, 2lines, 5x8 font
	3 => X"08", -- display OFF
	4 => X"01", -- clear display
	-- await 2ms
	5 => X"06", -- Entry mode (move cursor automatically)
	6 => X"0C"  -- display ON, cursor OFF
);
signal index : integer range 0 to 7 := 0;

type init_fsm_type is (
	INITIAL,
	WAIT40,
	SEND_CMD,
	WAIT2,
	INIT_DONE,
	SEND_CHAR,
	CURSOR_NEWLINE,
	DISPLAY_CLEAR,
	DONE
);
signal init_fsm  : init_fsm_type := INITIAL;
signal delay_cnt : integer := 0;

-- LCD Sender component drives the I2C packager.
-- It sends entire byte (cmd/dat) via I2c to the LCD
component lcd_sender is port(
clock : in  std_logic;
reset : in  std_logic;
tick  : in  std_logic;
tbyte : in  std_logic_vector(7 downto 0);
ttrig : in  std_logic;
tcmd  : in  std_logic;
tbusy : out std_logic;
tdone : out std_logic;
i2c_d : inout std_logic;
i2c_c : out std_logic);
end component;

signal chars_sent : integer range 0 to 19 := 0;
signal lines_sent : integer range 0 to  3 := 0;

signal send_byte : std_logic_vector(7 downto 0) := (others => '0');
signal send_busy : std_logic;
signal send_done : std_logic;
signal send_trig : std_logic := '0';
signal send_mode : std_logic := '0';

begin

LCD_SEND : lcd_sender port map(
	clock => lcd_clk,
	reset => lcd_rst,
	tick => tick,
	tbyte => send_byte,
	ttrig => send_trig,
	tcmd => send_mode,
	tbusy => send_busy,
	tdone => send_done,
	i2c_d => lcd_sda,
	i2c_c => lcd_scl
);

-- Generate 100kHz ticking signal allowing to
-- achieve reliable 100kHz source without crossing
-- clock domains
TickGen : process (lcd_clk) begin
	if rising_edge(lcd_clk) then
		if (lcd_rst='1') then
			counter <= (others => '0');
			tick <= '0';
		else
			if (counter>=limit-1) then
				counter <= (others => '0');
				tick <= '1';
			else
				counter <= counter + 1;
				tick <= '0';
			end if;
		end if;
	end if;
end process TickGen;

-- FSM driving the LCD
LcdFSM : process (lcd_clk) begin
	if rising_edge(lcd_clk) then
		if (lcd_rst='1') then
			init_fsm <= INITIAL;
		elsif (tick='1') then
			case (init_fsm) is
				when INITIAL =>
					lcd_done <= '0';
					lcd_busy <= '1';
					lcd_rdy <= '0';
					send_byte <= (others => '0');
					send_trig <= '0';
					send_mode <= '0';
					index <= 0;
					if (lcd_en='1') then
						init_fsm <= WAIT40;
					end if;
				
				when WAIT40 =>
					lcd_busy <= '1';
					lcd_done <= '0';
					lcd_rdy <= '0';
					if (delay_cnt=lim40) then
						delay_cnt <= 0;
						init_fsm <= SEND_CMD;
					else delay_cnt <= delay_cnt + 1;
					end if;
				
				when SEND_CMD =>
					lcd_rdy <= '0';
					lcd_busy <= '1';
					lcd_done <= '0';
					send_mode <= '0';
					send_byte <= init_sequence(index);
					if (send_busy='0') and (send_done='0') then send_trig <= '1';
					elsif (send_done='1') then
						index <= index + 1;
						if (index=6) then init_fsm <= INIT_DONE; index <= 0;
						else init_fsm <= WAIT40;
						end if;
					elsif (send_busy='1') then
						send_trig <= '0';
					end if;
				
				when WAIT2 =>
					lcd_rdy <= '0';
					if (delay_cnt=lim2) then
						init_fsm <= DONE;
						delay_cnt <= 0;
					else delay_cnt <= delay_cnt + 1;
					end if;
				
				when INIT_DONE =>
					lcd_done <= '0';
					lcd_busy <= '0';
					lcd_rdy <= '1';
					send_mode <= '1';
					if (lcd_trig='1') then
						init_fsm <= SEND_CHAR;
					elsif (lcd_clr='1') then
						init_fsm <= DISPLAY_CLEAR;
					end if;
				
				when SEND_CHAR =>
					lcd_busy <= '1';
					lcd_done <= '0';
					lcd_rdy <= '1';
					send_mode <= '1';
					send_byte <= lcd_char;
					delay_cnt <= 0;
					if (send_busy='0') and (send_done='0') then send_trig <= '1';
					elsif (send_done='1') then
						chars_sent <= chars_sent + 1;
						if (chars_sent=19) then -- newline
							chars_sent <= 0;
							init_fsm <= CURSOR_NEWLINE;
--						elsif (chars_sent=19) and (lines_sent=3) then -- clear screen, cursor to home
--							chars_sent <= 0;
--							init_fsm <= DISPLAY_CLEAR;
						else init_fsm <= DONE;
						end if;
					elsif (send_busy='1') then send_trig <= '0';
					end if;
				
				
				when CURSOR_NEWLINE =>
					case (lines_sent) is
						when 0 => send_byte <= X"C0";
						when 1 => send_byte <= X"94";
						when 2 => send_byte <= X"D4";
						when 3 => send_byte <= X"0C"; -- NO-OP
					end case;
					send_mode <= '0';
					lcd_done <= '0';
					if (send_busy='0') and (send_done='0') then send_trig <= '1';
					elsif (send_done='1') then
						init_fsm <= WAIT2;
						lines_sent <= lines_sent + 1;
					elsif (send_busy='1') then send_trig <= '0';
					end if;
				
				when DISPLAY_CLEAR =>
					send_mode <= '0';
					send_byte <= X"01";
					lcd_done <= '0';
					chars_sent <= 0;
					lines_sent <= 0;
					if (send_busy='0') and (send_done='0') then send_trig <= '1';
					elsif (send_done='1') then init_fsm <= WAIT2;
					elsif (send_busy='1') then send_trig <= '0';
					end if;
				
				when DONE =>
					delay_cnt <= 0;
					lcd_rdy <= '1';
					lcd_done <= '1';
					lcd_busy <= '0';
					init_fsm <= INIT_DONE;
			end case;
		end if;
	end if;
end process LcdFSM;

end Behavioral;

