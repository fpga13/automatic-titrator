----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date:    23:27:14 03/16/2026 
-- Design Name: 
-- Module Name:    lcd_i2c - Behavioral 
-- Project Name: 
-- Target Devices: 
-- Tool versions: 
-- Description: 
-- This file is responsig=ble for sending bytes via i2c protocol
-- It's a simple i2c master implementation with hard-coded device
-- address (0x27)
-- Dependencies: -
--
-- Revision: 
-- Revision 0.01 - File Created
-- Additional Comments: 
-- IMPORTANT: This file uses tri-state with pullup resistor OUTSIDE
-- the file. So 'Z' means high and '0' means low voltage level. This is
-- passed directly to the `Board.vhd` file
-- (*) LCD address is hard-coded available to change in constants
-- (*) ACK bit is ignored in this design as it's not critical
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

entity lcd_i2c is port(
clock : in  std_logic;
tick  : in  std_logic;
tbyte : in  std_logic_vector(7 downto 0);
ttrig : in  std_logic;
tbusy : out std_logic;
tdone : out std_logic;
i2c_d : inout std_logic;
i2c_c : out std_logic);
end lcd_i2c;

architecture Behavioral of lcd_i2c is

constant address : std_logic_vector(7 downto 0) := X"4E"; -- 0x27+W

type i2c_fsm_type is (
	IDLE,
	START,
	SEND_ADDR,
	ACK_ADDR,
	SEND_BYTE,
	ACK_BYTE,
	STOP,
	DONE
);

type sclk_fsm_type is (
	SCLK_HIGH,
	SCLK_FALL,
	SCLK_LOW,
	SCLK_RISE
);

signal i2c_fsm : i2c_fsm_type := IDLE;
signal sclk_fsm : sclk_fsm_type := SCLK_HIGH;
signal index : integer range 7 downto 0 := 7;
signal step  : integer range 0 to 7 := 0;
-- tri-state signals
signal sda : std_logic := '1';
signal scl : std_logic := '1';
--signal sda_i : std_logic;

begin

-- tri-state
i2c_d <= 'Z' when (sda='1') else '0';
i2c_c <= 'Z' when (scl='1') else '0';
--sda_i <= i2c_d;

i2cFSM : process (clock) begin
	if rising_edge(clock) then
		if (tick='1') then
			case (i2c_fsm) is
				when IDLE =>
					index <= 7;
					step <= 0;
					sclk_fsm <= SCLK_FALL;
					scl <= '1';
					sda <= '1';
					if (ttrig='1') then
						i2c_fsm <= START;
					end if;
					
					tbusy <= '0';
					tdone <= '0';
				
				when START =>
					case step is
						when 0 => sda <= '1'; scl <= '1'; step <= 1; -- idle
						when 1 => sda <= '0'; scl <= '1'; step <= 2; -- START condition
						when 2 => sda <= '0'; scl <= '0'; step <= 3; -- prepare for data
						when others =>
							step <= 0;
							i2c_fsm <= SEND_ADDR;
					end case;
					tbusy <= '1';
					tdone <= '0';

				when SEND_ADDR =>
					tbusy <= '1';
					tdone <= '0';
					case sclk_fsm is
						when SCLK_FALL =>
							scl <= '0';
							sclk_fsm <= SCLK_LOW;
						
						when SCLK_LOW =>
							scl <= '0';
							sda <= address(index);
							sclk_fsm <= SCLK_RISE;
						
						when SCLK_RISE =>
							scl <= '1';
							sclk_fsm <= SCLK_HIGH;
						
						when SCLK_HIGH =>
							scl <= '1';
							sclk_fsm <= SCLK_FALL;
							if (index=0) then
								index <= 7;
								i2c_fsm <= ACK_ADDR;
							else index <= index - 1;
							end if;
					end case;
				
				when ACK_ADDR => -- ACK bit sampling is ignored in this design
					tbusy <= '1';
					tdone <= '0';
					case sclk_fsm is
						when SCLK_FALL => scl <= '0'; sclk_fsm <= SCLK_LOW;
						when SCLK_LOW  => scl <= '0'; sclk_fsm <= SCLK_RISE;
						when SCLK_RISE => scl <= '1'; sclk_fsm <= SCLK_HIGH;
						when SCLK_HIGH => scl <= '1'; sclk_fsm <= SCLK_FALL; i2c_fsm <= SEND_BYTE;
					end case;
				
				when SEND_BYTE =>
					tbusy <= '1';
					tdone <= '0';
					case sclk_fsm is
						when SCLK_FALL =>
							scl <= '0';
							sclk_fsm <= SCLK_LOW;
						
						when SCLK_LOW =>
							scl <= '0';
							sda <= tbyte(index);
							sclk_fsm <= SCLK_RISE;
						
						when SCLK_RISE =>
							scl <= '1';
							sclk_fsm <= SCLK_HIGH;
						
						when SCLK_HIGH =>
							scl <= '1';
							sclk_fsm <= SCLK_FALL;
							if (index=0) then
								i2c_fsm <= ACK_BYTE;
								index <= 7;
							else index <= index - 1;
							end if;
					end case;
				
				when ACK_BYTE =>
					tbusy <= '1';
					tdone <= '0';
					case sclk_fsm is
						when SCLK_FALL => scl <= '0'; sclk_fsm <= SCLK_LOW;
						when SCLK_LOW  => scl <= '0'; sclk_fsm <= SCLK_RISE;
						when SCLK_RISE => scl <= '1'; sclk_fsm <= SCLK_HIGH;
						when SCLK_HIGH => scl <= '1'; sclk_fsm <= SCLK_FALL; i2c_fsm <= STOP;
					end case;
				
				when STOP =>
					tbusy <= '1';
					tdone <= '0';
					case sclk_fsm is
						when SCLK_FALL =>
							scl <= '0';
							sclk_fsm <= SCLK_LOW;
						
						when SCLK_LOW =>
							scl <= '0';
							sda <= '0';
							sclk_fsm <= SCLK_RISE;
						
						when SCLK_RISE =>
							scl <= '1';
							sda <= '0';
							sclk_fsm <= SCLK_HIGH;
						
						when SCLK_HIGH =>
							scl <= '1';
							sda <= '1';
							sclk_fsm <= SCLK_FALL;
							i2c_fsm <= DONE;
					end case;
				
				when DONE =>
					tbusy <= '0';
					tdone <= '1';
					i2c_fsm <= IDLE;
			end case;
		end if;
	end if;
end process i2cFSM;

end Behavioral;

