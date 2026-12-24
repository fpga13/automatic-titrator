----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date:    17:29:45 04/04/2026 
-- Design Name: 
-- Module Name:    tx_core - Behavioral 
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

library work;
use work.utils.all;

entity tx_core is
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
end tx_core;

architecture Behavioral of tx_core is

constant   CLK_FREQ   : integer := 12_000_000;
constant CLKS_PER_BIT : integer := (CLK_FREQ / BAUDRATE)-1;


signal tx : std_logic := '1';

signal byte2send  : std_logic_vector(7 downto 0) := (others => '0');
signal byte_index : integer range 0 to 1 := 0;
signal bit_index  : integer range 0 to 7 := 0;
signal timer : integer range 0 to CLKS_PER_BIT := 0;

type uart_fsm_type is (
	IDLE,
	START_BIT,
	DATA_BITS,
	PARITY_BIT,
	STOP_BITS,
	DONE_PULSE
); signal fsm : uart_fsm_type := IDLE;


begin

tx_line <= tx;
TXFSM : process (tx_clk) begin
	if rising_edge(tx_clk) then
		if (tx_rst='1') then
			fsm <= IDLE;
		else
			tx_done <= '0';
			tx_busy <= '1';
			case (fsm) is
				when IDLE =>
					tx <= '1';
					tx_busy <= '0';
					timer <= 0;
					byte_index <= 0;
					bit_index <= 0;
					
					if (tx_trig='1') then
						fsm <= START_BIT;
					end if;
				
				when START_BIT =>
					tx <= '0';
					bit_index <= 0;
					
					case (byte_index) is
						when 0 => byte2send <= tx_data(15 downto 8);
						when 1 => byte2send <= tx_data(7 downto 0);
					end case;
					
					if (timer=CLKS_PER_BIT) then
						timer <= 0;
						fsm <= DATA_BITS;
					else timer <= timer + 1;
					end if;
				
				when DATA_BITS =>
					tx <= byte2send(bit_index);
					if (timer=CLKS_PER_BIT) then
						timer <= 0;
						if (bit_index=7) then
							bit_index <= 0;
							if (uart_par /= 'N') then
								fsm <= PARITY_BIT;
							else fsm <= STOP_BITS;
							end if;
						else bit_index <= bit_index + 1;
						end if;
					else timer <= timer + 1;
					end if;
				
				when PARITY_BIT =>
					tx <= calc_parity(byte2send, uart_par);
					if (timer=CLKS_PER_BIT) then
						timer <= 0;
						fsm <= STOP_BITS;
					else timer <= timer + 1;
					end if;
				
				when STOP_BITS =>
					tx <= '1';
					if (timer=CLKS_PER_BIT) then
						timer <= 0;
						if (bit_index=uart_stp-1) then
							if (byte_index=0) then fsm <= START_BIT; byte_index <= 1;
							else fsm <= DONE_PULSE;
							end if;
						else bit_index <= bit_index + 1;
						end if;
					else timer <= timer + 1;
					end if;
				
				when DONE_PULSE =>
					tx <= '1';
					tx_done <= '1';
					tx_busy <= '0';
					fsm <= IDLE;
			end case;
		end if;
	end if;
end process TXFSM;

end Behavioral;

