----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date: 10.05.2026 17:04:20
-- Design Name: 
-- Module Name: keypad - Behavioral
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

entity keypad is port(
key_clk : in std_logic;
key_rst : in std_logic;
key_col : in std_logic_vector(3 downto 0);
key_row : out std_logic_vector(3 downto 0);
key_out : out std_logic_vector(3 downto 0);
key_val : out std_logic);
end keypad;

architecture Behavioral of keypad is

-- keypad layout
-- 1 2 3 A -- row 1
-- 4 5 6 B -- row 2
-- 7 8 9 C -- row 3
-- # 0 * D -- row 4
-- columns:
-- 1 2 3 4

-- "one-hot" encoding of pseudo-fsm
-- this FSM is responsible for "scanning" to find
-- first pressed button, then when it finds pressed key
-- then signal is converted into corresponding symbol
-- where:
-- # = 0xE
-- * = 0xF
constant STATE_ROW1 : std_logic_vector(3 downto 0) := "0001";
constant STATE_ROW2 : std_logic_vector(3 downto 0) := "0010";
constant STATE_ROW3 : std_logic_vector(3 downto 0) := "0100";
constant STATE_ROW4 : std_logic_vector(3 downto 0) := "1000";
signal state : std_logic_vector(3 downto 0) := STATE_ROW1;

signal tick  : std_logic := '0';
signal count :  integer  := 0;

begin

delayer : process (key_clk) begin
	if rising_edge(key_clk) then
		if (key_rst='1') then
			tick <= '0';
			count <= 0;
		else
			if (count=99_999) then
				tick <= '1';
				count <= 0;
			else
				tick <= '0';
				count <= count + 1;
			end if;
		end if;
	end if;
end process delayer;

scanner : process (key_clk) begin
	if rising_edge(key_clk) then
		if (key_rst='1') then
			key_val <= '0';
			key_out <= X"0";
			key_row <= STATE_ROW1;
		else
			key_val <= '0';
			key_out <= X"0";
			key_row <= state;
			if (tick='1') then
				case (state) is
					when STATE_ROW1 =>
						state <= STATE_ROW2;
						case (key_col) is
							when "0001" => key_out <= X"1"; key_val <= '1';
							when "0010" => key_out <= X"2"; key_val <= '1';
							when "0100" => key_out <= X"3"; key_val <= '1';
							when "1000" => key_out <= X"A"; key_val <= '1';
							when others => key_out <= X"0"; key_val <= '0';
						end case;
					
					when STATE_ROW2 =>
						state <= STATE_ROW3;
						case (key_col) is
							when "0001" => key_out <= X"4"; key_val <= '1';
							when "0010" => key_out <= X"5"; key_val <= '1';
							when "0100" => key_out <= X"6"; key_val <= '1';
							when "1000" => key_out <= X"B"; key_val <= '1';
							when others => key_out <= X"0"; key_val <= '0';
						end case;
					
					when STATE_ROW3 =>
						state <= STATE_ROW4;
						case (key_col) is
							when "0001" => key_out <= X"7"; key_val <= '1';
							when "0010" => key_out <= X"8"; key_val <= '1';
							when "0100" => key_out <= X"9"; key_val <= '1';
							when "1000" => key_out <= X"C"; key_val <= '1';
							when others => key_out <= X"0"; key_val <= '0';
						end case;
					
					when STATE_ROW4 =>
						state <= STATE_ROW1;
						case (key_col) is
							when "0001" => key_out <= X"E"; key_val <= '1';
							when "0010" => key_out <= X"0"; key_val <= '1';
							when "0100" => key_out <= X"F"; key_val <= '1';
							when "1000" => key_out <= X"D"; key_val <= '1';
							when others => key_out <= X"0"; key_val <= '0';
						end case;
					
					when others =>
						state <= STATE_ROW1;
				end case;
			end if;
		end if;
	end if;
end process scanner;

end Behavioral;
