--
--	Package File Template
--
--	Purpose: This package defines supplemental types, subtypes, 
--		 constants, and functions 
--
--   To use any of the example code shown below, uncomment the lines and modify as necessary
--

library IEEE;
use IEEE.STD_LOGIC_1164.all;

package dtypes is

type lcd_bundle is record
	en    : std_logic;
	char  : std_logic_vector(7 downto 0);
	clear : std_logic;
	busy  : std_logic;
	done  : std_logic;
	trig  : std_logic;
	ready : std_logic;
end record lcd_bundle;

type adc_bundle is record
	trig : std_logic;
	en   : std_logic;
	data : std_logic_vector(15 downto 0);
	conn : std_logic;
	aerr : std_logic;
	busy : std_logic;
	done : std_logic;
end record adc_bundle;

type uart_bundle is record
	tdata : std_logic_vector(15 downto 0);
	ttrig : std_logic;
	tbusy : std_logic;
	tdone : std_logic;
	rdata : std_logic_vector(15 downto 0);
	rdone : std_logic;
	rbusy : std_logic;
end record uart_bundle;

type keys is record
	value : std_logic_vector(3 downto 0);
	valid : std_logic;
end record keys;

type i2c_dest_type is (DISPLAY, CONVERTER);

-- type <new_type> is
--  record
--    <type_name>        : std_logic_vector( 7 downto 0);
--    <type_name>        : std_logic;
-- end record;
--
-- Declare constants
--
-- constant <constant_name>		: time := <time_unit> ns;
-- constant <constant_name>		: integer := <value;
--
-- Declare functions and procedure
--
-- function <function_name>  (signal <signal_name> : in <type_declaration>) return <type_declaration>;
-- procedure <procedure_name> (<type_declaration> <constant_name>	: in <type_declaration>);
--

end dtypes;

package body dtypes is

---- Example 1
--  function <function_name>  (signal <signal_name> : in <type_declaration>  ) return <type_declaration> is
--    variable <variable_name>     : <type_declaration>;
--  begin
--    <variable_name> := <signal_name> xor <signal_name>;
--    return <variable_name>; 
--  end <function_name>;

---- Example 2
--  function <function_name>  (signal <signal_name> : in <type_declaration>;
--                         signal <signal_name>   : in <type_declaration>  ) return <type_declaration> is
--  begin
--    if (<signal_name> = '1') then
--      return <signal_name>;
--    else
--      return 'Z';
--    end if;
--  end <function_name>;

---- Procedure Example
--  procedure <procedure_name>  (<type_declaration> <constant_name>  : in <type_declaration>) is
--    
--  begin
--    
--  end <procedure_name>;
 
end dtypes;
