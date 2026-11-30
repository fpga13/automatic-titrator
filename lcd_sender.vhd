----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date:    22:43:18 03/16/2026 
-- Design Name: 
-- Module Name:    lcd_sender - Behavioral 
-- Project Name: 
-- Target Devices: xc3s50a
-- Tool versions: ISE 14.7
-- Description: 
-- This file isresponsible only for packaging LCD
-- commands/characters into IIC blocks that will be sent
-- in `lcd_sender.vhd` file.
-- Dependencies: -
--
-- Revision: 
-- Revision 0.01 - File Created
-- Additional Comments: 
-- I2C rail is bypassed directly into the `Board.vhd`
----------------------------------------------------------------------------------
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

-- Uncomment the following library declaration if using
-- arithmetic functions with Signed or Unsigned values
--use IEEE.NUMERIC_STD.ALL;

-- Uncomment the following library declaration if instantiating
-- any Xilinx primitives in this code.
--library UNISIM;
--use UNISIM.VComponents.all;

entity lcd_sender is port(
clock : in  std_logic;
tick  : in  std_logic;
tbyte : in  std_logic_vector(7 downto 0);
ttrig : in  std_logic;
tcmd  : in  std_logic; -- '0'=CMD, '1'=DAT
tbusy : out std_logic;
tdone : out std_logic;
i2c_d : inout std_logic;
i2c_c : out std_logic);
end lcd_sender;

architecture Behavioral of lcd_sender is

-- I2C component - sends I2C packets to the I2C display
component lcd_i2c is port(
clock : in  std_logic;
tick  : in  std_logic;
tbyte : in  std_logic_vector(7 downto 0);
ttrig : in  std_logic;
tbusy : out std_logic;
tdone : out std_logic;
i2c_d : inout std_logic;
i2c_c : out std_logic);
end component lcd_i2c;

type send_fsm_type is (
	IDLE,
	PREP_BYTE,
	SEND_BYTE,
	WAIT_BYTE,
	DELAY_BYTE,
	DONE
);

signal send_fsm  : send_fsm_type := IDLE;
signal byte_index: integer range 0 to 3 := 0;

signal i2c_byte  : std_logic_vector(7 downto 0) := (others => '0');
signal i2c_trig  : std_logic := '0';
signal i2c_busy  : std_logic;
signal i2c_done  : std_logic;

signal delay_cnt : integer range 0 to 40_000 := 0;

begin

LCD_IIC0 : lcd_i2c port map(
clock => clock,
tick => tick,
tbyte => i2c_byte,
ttrig => i2c_trig,
tbusy => i2c_busy,
tdone => i2c_done,
i2c_d => i2c_d,
i2c_c => i2c_c);

SendFSM : process (clock)
	variable char_data : std_logic_vector(3 downto 0) := (others  => '0');
	variable  enabler  : std_logic := '1';
begin
	if rising_edge(clock) then
		if (tick='1') then
			tdone <= '0';
			tbusy <= '1';
			case (send_fsm) is
				when IDLE =>
					tbusy <= '0';
					if (ttrig='1') then
						send_fsm <= PREP_BYTE;
					end if;
				
				when PREP_BYTE =>
					case byte_index is
						when 0 => enabler := '1'; char_data := tbyte(7 downto 4);
						when 1 => enabler := '0'; char_data := tbyte(7 downto 4);
						when 2 => enabler := '1'; char_data := tbyte(3 downto 0);
						when 3 => enabler := '0'; char_data := tbyte(3 downto 0);
					end case;
					
					
					i2c_byte <= (char_data & '1' & enabler & '0' & tcmd);
					send_fsm <= SEND_BYTE;
				
				when SEND_BYTE =>
					if (i2c_busy='0') and (i2c_done='0') then i2c_trig <= '1';
					elsif (i2c_done='1') then send_fsm <= WAIT_BYTE;
					elsif (i2c_busy='1') then i2c_trig <= '0';
					end if;
				
				when WAIT_BYTE =>
					if (byte_index=3) then
						send_fsm <= DONE;
						byte_index <= 0;
					else
						send_fsm <= DELAY_BYTE;
						byte_index <= byte_index + 1;
					end if;
				
				when DELAY_BYTE =>
					send_fsm <= PREP_BYTE;
--					if (delay_cnt=10_000) then
--						delay_cnt <= 0;
--						send_fsm <= PREP_BYTE;
--					else delay_cnt <= delay_cnt + 1;
--					end if;
				
				when DONE =>
					tbusy <= '0';
					tdone <= '1';
					send_fsm <= IDLE;
			end case;
		end if;
	end if;
end process SendFSM;

end Behavioral;

