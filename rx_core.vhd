----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 17.04.2026 20:35:30
-- Design Name: 
-- Module Name: rx_core - Behavioral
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

entity rx_core is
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
end rx_core;

architecture Behavioral of rx_core is

function xor_reduce(
	data : std_logic_vector
) return std_logic is
	variable temp : std_logic := '0';
begin
	for i in data'range loop
		temp := temp XOR data(i);
	end loop;
	return temp;
end function xor_reduce;

function calc_parity (
	data : std_logic_vector;
	mode : character
) return std_logic is begin
	case (mode) is
		when 'E' => return xor_reduce(data);
		when 'O' => return not xor_reduce(data);
		when 'M' => return '1';
		when 'S' => return '0';
		when others => return '1';
	end case;
end function calc_parity;


constant CLKS_PER_BIT : integer := (12_000_000/baudrate)-1;
constant pmode : character := uart_par;

type rx_fsm_type is (IDLE, START_BIT, DATA_BITS, PARITY_BIT, STOP_BITS, DONE_PULSE);
type frame_type  is array (0 to 1) of std_logic_vector(7 downto 0);
signal fsm : rx_fsm_type := IDLE;
signal rxb :  std_logic  := '1';
signal rx  :  std_logic  := '1';

signal data : frame_type := (others => (others => '0'));
signal pbit : std_logic  := '0';
signal tick :  integer   := 0;

signal bit_index  : integer range 0 to 7 := 0;
signal byte_index : integer range 0 to 1 := 0;
signal stop_index : integer range 0 to 1 := 0;

begin

sampler : process (rx_clk) begin
	if rising_edge(rx_clk) then
		rxb <= rx_line;
		rx <= rxb;
	end if;
end process sampler;

rx_data <= data(0) & data(1);
receiver : process (rx_clk) begin
	if rising_edge(rx_clk) then
		if (rx_rst='1') then
			fsm <= IDLE;
		else
			rx_done <= '0';
			case (fsm) is
				when IDLE =>
					pbit <= '0';
					tick <= 0;
					bit_index <= 0;
					stop_index <= 0;
					if (rx='0') then
						fsm <= START_BIT;
					end if;
				
				when START_BIT =>
					if (tick=CLKS_PER_BIT/2) then
						tick <= 0;
						fsm <= DATA_BITS;
					else tick <= tick + 1;
					end if;
				
				when DATA_BITS =>
					if (tick=CLKS_PER_BIT) then
						tick <= 0;
						data(byte_index)(bit_index) <= rx;
						pbit <= pbit XOR rx;
						if (bit_index=7) then
							if (uart_par='N') then
								fsm <= STOP_BITS;
							else fsm <= PARITY_BIT;
							end if;
						else bit_index <= bit_index + 1;
						end if;
					else tick <= tick + 1;
					end if;
				
				when PARITY_BIT =>
					if (tick=CLKS_PER_BIT) then
						tick <= 0;
						if (pbit=rx) then
							fsm <= STOP_BITS;
						else fsm <= IDLE;
						end if;
					else tick <= tick + 1;
					end if;
				
				when STOP_BITS =>
					if (tick=CLKS_PER_BIT) then
						tick <= 0;
						if (rx='1') then
							if (stop_index=uart_stp-1) then
								if (byte_index=1) then
									byte_index <= 0;
									fsm <= DONE_PULSE;
								else
									byte_index <= byte_index + 1;
									fsm <= IDLE;
								end if;
							else stop_index <= 1;
							end if;
						else fsm <= IDLE;
						end if;
					else tick <= tick + 1;
					end if;
				
				when DONE_PULSE =>
					rx_done <= '1';
					bit_index  <= 0;
					byte_index <= 0;
					stop_index <= 0;
					tick <= 0;
					fsm <= IDLE;
			end case;
		end if;
	end if;
end process receiver;
				


end Behavioral;
