----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date:    17:15:15 04/04/2026 
-- Design Name: 
-- Module Name:    uart_drv - Behavioral 
-- Project Name: 
-- Target Devices: 
-- Tool versions: 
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
-- any Xilinx primitives in this code.
--library UNISIM;
--use UNISIM.VComponents.all;

entity uart_drv is
generic(baudrate : integer);
port(
uart_clk : in  std_logic;
uart_rx  : in  std_logic;
rx_data  : out std_logic_vector(15 downto 0);
rx_done  : out std_logic;
uart_tx  : out std_logic;
tx_trig  : in  std_logic;
tx_data  : in  std_logic_vector(15 downto 0);
tx_busy  : out std_logic;
tx_done  : out std_logic;

-- config
parity_mode : in character;
stopbit_mode: in integer range 1 to 2);
end uart_drv;

architecture Behavioral of uart_drv is

component rx_core is
generic(baudrate : integer);
port(
rx_clk  : in  std_logic;
rx_line : in  std_logic;
rx_data : out std_logic_vector(15 downto 0);
rx_done : out std_logic;
parity_mode  : in character;
stopbit_mode : in integer range 1 to 2);
end component rx_core;

component tx_core is
generic (baudrate : integer);
port(
tx_clk  : in  std_logic;
tx_trig : in  std_logic;
tx_data : in  std_logic_vector(15 downto 0);
tx_busy : out std_logic;
tx_done : out std_logic;
tx_line : out std_logic;
parity_mode  : character;
stopbit_mode : integer range 1 to 2);
end component tx_core;

begin

-- check parity mode
assert (
	parity_mode='N' or -- NONE
	parity_mode='E' or -- EVEN
	parity_mode='O' or -- ODD
	parity_mode='M' or -- MARK
	parity_mode='S'    -- SPACE
) report "Invalid UART parity mode"
severity failure;

TXCore : tx_core
generic map(baudrate => baudrate)
port map(
tx_clk => uart_clk,
tx_trig => tx_trig,
tx_data => tx_data,
tx_busy => tx_busy,
tx_done => tx_done,
tx_line => uart_tx,
parity_mode => parity_mode,
stopbit_mode => stopbit_mode);

RXCore : rx_core
generic map(baudrate => baudrate)
port map(
rx_clk => uart_clk,
rx_line => uart_rx,
rx_data => rx_data,
rx_done => rx_done,
parity_mode => parity_mode,
stopbit_mode => stopbit_mode);

end Behavioral;

