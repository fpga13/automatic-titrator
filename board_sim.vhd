----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 25.04.2026 12:19:33
-- Design Name: 
-- Module Name: board_sim - Behavioral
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

entity board_sim is
end board_sim;

architecture Behavioral of board_sim is

signal SimClk : std_logic := '0';
signal pump_a : std_logic := 'L'; 

component Board is port(
BaseClk   : in std_logic;
i2c_sda   : inout std_logic; -- LCD SDA line
i2c_clk   : out std_logic;  -- LCD SCL line
button    : in  std_logic;
uart_rx   : in  std_logic;  -- UART RX line
uart_tx   : out std_logic;  -- UART TX line
pump_acid : out std_logic;  -- connector for acid pump
pump_base : out std_logic); -- connector for base pump
end component Board;

begin

UUT : Board port map(
BaseClk => SimClk,
i2c_sda => open,
i2c_scl => open,
button  => '0',
uart_rx => '1',
uart_tx => open,
pump_acid => pump_a,
pump_base => open);

process begin
	while true loop
		SimClk <= '0';
		wait for 41.666 ns;
		SimClk <= '1';
		wait for 41.666 ns;
	end loop;
end process;

end Behavioral;
