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
end uart_drv;

architecture Behavioral of uart_drv is

component rx_core is
generic(
	baudrate : integer;
	uart_par : character;
	uart_stp : integer range 1 to 2
);
port(
	rx_clk  : in  std_logic;
	rx_rst  : in  std_logic;
	rx_line : in  std_logic;
	rx_data : out std_logic_vector(15 downto 0);
	rx_done : out std_logic
);
end component rx_core;

component tx_core is
generic (
	baudrate : integer;
	uart_par : character;
	uart_stp : integer range 1 to 2
);
port(
	tx_clk  : in  std_logic;
	tx_rst  : in  std_logic;
	tx_trig : in  std_logic;
	tx_data : in  std_logic_vector(15 downto 0);
	tx_busy : out std_logic;
	tx_done : out std_logic;
	tx_line : out std_logic
);
end component tx_core;

begin

-- check parity mode
assert (
	uart_par='N' or -- NONE
	uart_par='E' or -- EVEN
	uart_par='O' or -- ODD
	uart_par='M' or -- MARK
	uart_par='S'    -- SPACE
) report "Invalid UART parity mode"
severity failure;

TXCore : tx_core
generic map(
	baudrate => baudrate,
	uart_par => uart_par,
	uart_stp => uart_stp
) port map (
	tx_clk => uart_clk,
	tx_rst => uart_rst,
	tx_trig => tx_trig,
	tx_data => tx_data,
	tx_busy => tx_busy,
	tx_done => tx_done,
	tx_line => uart_tx
);

RXCore : rx_core
generic map (
	baudrate => baudrate,
	uart_par => uart_par,
	uart_stp => uart_stp
) port map (
	rx_clk => uart_clk,
	rx_rst => uart_rst,
	rx_line => uart_rx,
	rx_data => rx_data,
	rx_done => rx_done
);

end Behavioral;

