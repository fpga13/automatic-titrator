----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date:    21:06:39 03/23/2026 
-- Design Name: 
-- Module Name:    adc_drv - Behavioral 
-- Project Name: 
-- Target Devices: 
-- Tool versions: 
-- Description: 
-- This module is designed to download data
-- from A/D converter. It's a critical component
-- so it has double verification (ACK bit and response)
-- when triggered, it will download data from ADC
-- when verification is not passed - sets adc_conn pin
-- to value '0'.
-- Dependencies: 
--
-- Revision: 
-- Revision 0.01 - File Created
-- Additional Comments: 
-- IMPORTANT: This design uses tri-state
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

entity adc_drv is port(
adc_clk  : in  std_logic; -- clock
adc_rst  : in  std_logic; -- reset
adc_en   : in  std_logic; -- enable init
adc_trig : in  std_logic; -- trigger
adc_data : out std_logic_vector(15 downto 0); -- ADC data
adc_conn : out std_logic; -- ADC connected flag
adc_busy : out std_logic; -- ADC busy flag
adc_done : out std_logic; -- ADC done flag
adc_err  : out std_logic; -- ACK bit violation
adc_sda  : inout std_logic;
adc_scl  : out std_logic);
end adc_drv;

architecture Behavioral of adc_drv is

constant address : std_logic_vector( 6 downto 0) := B"1001001";
constant cfg_dat : std_logic_vector(15 downto 0) := X"42E3";
constant  limit  : integer := (12_000_000 / 100_000);

type sequence3 is array (0 to 3) of std_logic_vector(7 downto 0);
constant init_sq : sequence3 := (
	0 => X"01",
	1 => cfg_dat(15 downto 8),
	2 => cfg_dat(7 downto 0),
	3 => X"00"
);

type adc_fsm_type is (
	INIT,
	FAIL,
	START_CONDITION,
	SEND_ADDRESS,
	RECV_ACK,
	SEND_INIT_BYTES,
	STOP_CONDITION,
	DONE_PULSE,
	IDLE,
	RECEIVE_DATA_BYTE,
	SEND_ACK
); signal adc_fsm : adc_fsm_type := INIT;

type sclk_fsm_type is (
	SCLK_HIGH,
	SCLK_FALL,
	SCLK_LOW,
	SCLK_RISE
); signal sclk_fsm : sclk_fsm_type := SCLK_HIGH;

-- internal states
signal trig : std_logic := '0';
signal data : std_logic_vector(15 downto 0);
signal busy : std_logic := '1';
signal done : std_logic := '0';
signal sda, scl : std_logic := '1';
signal sda_i : std_logic := '1';

signal tick : std_logic := '0';
signal tcnt : integer range 0 to limit-1 := 0;

signal byte_index : integer range 0   to   4 := 0;
signal bit_index  : integer range 7 downto 0 := 7;

signal byte2recv  : std_logic_vector(7 downto 0) := (others => '0');
signal byte2send  : std_logic_vector(7 downto 0) := (others => '0');
signal init_done  : boolean := false;
signal init_phase : integer range 0 to 1 := 0;
signal mode : std_logic := '0';
signal internal_acke : std_logic := '0';
begin

-- tri-state implementation
adc_sda <= 'Z' when (sda='1') else '0';
adc_scl <= 'Z' when (scl='1') else '0';
sda_i <= adc_sda;

adc_data <= data;
adc_busy <= busy;
adc_done <= done;
trig <= adc_trig;

TickGen : process (adc_clk) begin
	if rising_edge(adc_clk) then
		tick <= '0';
		if (tcnt=limit-1) then
			tick <= '1';
			tcnt <= 0;
		else tcnt <= tcnt + 1;
		end if;
	end if;
end process TickGen;

adc_conn <= '1' when (init_done=true) else '0';
MainFSM : process (adc_clk) begin
	if rising_edge(adc_clk) then
		if (adc_rst='1') then
			sda <= '1';
			scl <= '1';
			sclk_fsm <= SCLK_HIGH;
			adc_fsm <= INIT;
		elsif (tick='1') then
			busy <= '1';
			done <= '0';
			case (adc_fsm) is
				when INIT =>
					sda <= '1';
					scl <= '1';
					mode <= '0';
					init_done <= false;
					init_phase <= 0;
					byte_index <= 0;
					bit_index <= 7;
					if (adc_en='1') then
						adc_err <= '0';
						adc_fsm <= START_CONDITION;
					end if;
					sclk_fsm <= SCLK_HIGH;
				
				when START_CONDITION =>
					sda <= '0';
					scl <= '1';
					sclk_fsm <= SCLK_FALL;
					adc_fsm <= SEND_ADDRESS;
				
				when SEND_ADDRESS =>
					byte2send <= (address & mode);
					case (sclk_fsm) is
						when SCLK_FALL =>
							scl <= '0';
							sclk_fsm <= SCLK_LOW;
						
						when SCLK_LOW =>
							scl <= '0';
							sda <= byte2send(bit_index);
							sclk_fsm <= SCLK_RISE;
						
						when SCLK_RISE =>
							scl <= '1';
							sda <= sda;
							sclk_fsm <= SCLK_HIGH;
						
						when SCLK_HIGH =>
							scl <= '1';
							sda <= sda;
							sclk_fsm <= SCLK_FALL;
							if (bit_index=0) then
								adc_fsm <= RECV_ACK;
								bit_index <= 7;
							else bit_index <= bit_index - 1;
							end if;
					end case;
				
				when RECV_ACK =>
					byte2send <= (others => '0');
					case (sclk_fsm) is
						when SCLK_FALL =>
							scl <= '0';
							sda <= sda;
							sclk_fsm <= SCLK_LOW;
						
						when SCLK_LOW =>
							scl <= '0';
							sda <= '1';
							sclk_fsm <= SCLK_RISE;
						
						when SCLK_RISE =>
							scl <= '1';
							sda <= '1';
							sclk_fsm <= SCLK_HIGH;
						
						when SCLK_HIGH =>
							scl <= '1';
							sclk_fsm <= SCLK_FALL;
							
							if (sda_i='0') then -- ACK OK
								if (init_done) and (mode='1') then
									adc_fsm <= RECEIVE_DATA_BYTE;
								elsif (init_done) and (mode='0') then
									adc_fsm <= STOP_CONDITION;
								elsif (not init_done) and (init_phase=0) then
									adc_fsm <= SEND_INIT_BYTES;
								elsif (not init_done) and (init_phase=1) then
									init_phase <= 0;
									adc_fsm <= STOP_CONDITION;
								end if;
							else
								adc_fsm <= STOP_CONDITION; -- ACK failed
--								init_done <= false;
								internal_acke <= '1';
							end if;
					end case;
				
				when SEND_INIT_BYTES =>
					byte2send <= init_sq(byte_index);
					case (sclk_fsm) is
						when SCLK_FALL =>
							scl <= '0';
							sclk_fsm <= SCLK_LOW;
						
						when SCLK_LOW =>
							scl <= '0';
							sda <= byte2send(bit_index);
							sclk_fsm <= SCLK_RISE;
						
						when SCLK_RISE =>
							scl <= '1';
							sda <= sda;
							sclk_fsm <= SCLK_HIGH;
						
						when SCLK_HIGH =>
							scl <= '1';
							sda <= sda;
							sclk_fsm <= SCLK_FALL;
							
							if (bit_index=0) then
								bit_index <= 7;
								byte_index <= byte_index + 1;
								if (byte_index=2) then init_phase <= 1;
								elsif (byte_index=3) then
									byte_index <= 0;
									init_done <= true;
								end if;
								adc_fsm <= RECV_ACK;
							else bit_index <= bit_index - 1;
							end if;
					end case;
				
				when STOP_CONDITION =>
					case (sclk_fsm) is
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
							if (internal_acke='1') then
								adc_fsm <= FAIL;
							else
								if (init_done) then
									mode <= '1';
									adc_fsm <= DONE_PULSE;
								else
									mode <= '0';
									adc_fsm <= START_CONDITION;
								end if;
							end if;
					end case;
				
				when FAIL =>
					busy <= '0';
					done <= '1';
					internal_acke <= '0';
					adc_err <= '1';
--					adc_fsm <= INIT;
					data <= X"FFFF";
					if (adc_en='1') then
						adc_fsm <= INIT;
					end if;
				
				when DONE_PULSE =>
					busy <= '0';
					done <= '1';
					adc_fsm <= IDLE;
				
				when IDLE =>
					sda <= '1';
					scl <= '1';
					mode <= '1';
					busy <= '0';
					
					sclk_fsm <= SCLK_FALL;
					init_done <= true;
					byte_index <= 0;
					bit_index <= 7;
					
					if (trig='1') then
						adc_fsm <= START_CONDITION;
					end if;
				
				when RECEIVE_DATA_BYTE =>
					case (sclk_fsm) is
						when SCLK_FALL =>
							scl <= '0';
							sda <= sda;
							sclk_fsm <= SCLK_LOW;
						
						when SCLK_LOW =>
							sda <= '1';
							scl <= '0';
							sclk_fsm <= SCLK_RISE;
						
						when SCLK_RISE =>
							sda <= '1';
							scl <= '1';
							sclk_fsm <= SCLK_HIGH;
						
						when SCLK_HIGH =>
							sda <= '1';
							scl <= '1';
							sclk_fsm <= SCLK_FALL;
							
							byte2recv(bit_index) <= sda_i;
							if (bit_index=0) then
								bit_index <= 7;
								adc_fsm <= SEND_ACK;
							else bit_index <= bit_index - 1;
							end if;
					end case;
				
				when SEND_ACK =>
					case (sclk_fsm) is
						when SCLK_FALL =>
							scl <= '0';
							sclk_fsm <= SCLK_LOW;
						
						when SCLK_LOW =>
							sda <= '0';
							scl <= '0';
							sclk_fsm <= SCLK_RISE;
						
						when SCLK_RISE =>
							sda <= '0';
							scl <= '1';
							sclk_fsm <= SCLK_HIGH;
						
						when SCLK_HIGH =>
							sda <= '0';
							scl <= '1';
							sclk_fsm <= SCLK_FALL;
							
							if (byte_index=0) then
								byte_index <= 1;
								adc_fsm <= RECEIVE_DATA_BYTE;
								data(15 downto 8) <= byte2recv;
							else
								byte_index <= 0;
								adc_fsm <= DONE_PULSE;
								data(7 downto 0) <= byte2recv;
							end if;
					end case;
			end case;
		end if;
	end if;
end process MainFSM;

end architecture;