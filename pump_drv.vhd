----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 19.04.2026 23:59:09
-- Design Name: 
-- Module Name: pump_drv - Behavioral
-- Project Name: 
-- Target Devices: 
-- Tool Versions: 
-- Description: 
-- 
-- Dependencies: 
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
--use IEEE.NUMERIC_STD.ALL;

-- Uncomment the following library declaration if instantiating
-- any Xilinx leaf cells in this code.
--library UNISIM;
--use UNISIM.VComponents.all;

entity pump_drv is port(
pump_clk : in  std_logic;
pump_rst : in  std_logic;
pulse_en : in  std_logic;
pulse_wd : in  integer;
pulse_o  : out std_logic);
end pump_drv;

architecture Behavioral of pump_drv is
constant limit : integer := 240_000; -- 50Hz / 12MHz
signal counter : integer := 0;

begin

process (pump_clk) begin
	if rising_edge(pump_clk) then
		if (pump_rst='1') then
			counter <= 0;
			pulse_o <= '0';
		else
			pulse_o <= '0';
			if (pulse_en='1') then
				if (counter<=pulse_wd) then
					pulse_o <= '1';
					counter <= counter + 1;
				elsif (counter<limit) then
					counter <= counter + 1;
				else counter <= 0;
				end if;
			else counter <= 0;
			end if;
		end if;
	end if;
end process;
			

end Behavioral;
