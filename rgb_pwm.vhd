----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 29.05.2026 16:00:20
-- Design Name: 
-- Module Name: rgb_pwm - Behavioral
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

entity rgb_pwm is port(
rgb_clk : in  std_logic;
rgb_col : in  std_logic_vector(2 downto 0); --RGB
rgb_out : out std_logic_vector(2 downto 0)); -- RGB
end rgb_pwm;

architecture Behavioral of rgb_pwm is

signal count  : integer range 0 to 7 := 0;


begin

process (rgb_clk) begin
	if rising_edge(rgb_clk) then
		if (count=3) then
			count <= 0;
			rgb_out <= (not rgb_col);
		else
			count <= count + 1;
			rgb_out <= (others => '1');
		end if;
	end if;
end process;

end Behavioral;
