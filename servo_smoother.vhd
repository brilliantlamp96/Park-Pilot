--Smoother degree changes for servo movement, to avoid big steps which make it stuck.

library IEEE;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity servo_smoother is
	generic( step_size:	integer range 1 to 10); --How many degrees to move each step.
	port(	clk_50MHz:	in		std_logic;
			degree_in:	in		integer;		--The new rotation degree
			degree_out:	out	integer
		 );
end servo_smoother;

architecture smooth of servo_smoother is

signal degree_sig:	integer		:= 90;
signal degree_target:integer;					--Freeze the target "degree_in"

signal clkcnt:			integer		:=	0;

constant clk_div:		integer		:=	25e4;	--How many clock ticks before each step is made.

begin
	process(clk_50MHz)
	begin
		if rising_edge(clk_50MHz) then
--			degree_out <= degree_sig;
--			if degree_sig /= degree_in then
--				if abs(degree_sig - degree_in) < min_diff then
--					degree_sig <= degree_in;
--					is_moving <= '0';
--				else
--					if is_moving = '0' then
--						degree_target <= degree_in;
--						is_moving <= '1';
--						clkcnt <= 0;
--					else
--						if clkcnt = clk_div then
--							if abs(degree_sig - degree_target) < step_size then
--								if degree_sig > degree_target then
--									degree_sig <= degree_sig - 1;
--								else
--									degree_sig <= degree_sig + 1;
--								end if;
--							else
--								if degree_sig > degree_target then
--									degree_sig <= degree_sig - step_size;
--								else
--									degree_sig <= degree_sig + step_size;
--								end if;								
--							end if;
--							clkcnt <= 0;
--						else
--							clkcnt <= clkcnt + 1;
--						end if;
--					end if;
--				end if;
--			else
--				is_moving <= '0';
--				clkcnt <= 0;
--				degree_sig <= degree_in;
--			end if;
			degree_out <= degree_sig;
			
			if degree_sig /= degree_in then
				degree_sig <= degree_in;
				if clkcnt = clk_div then
					clkcnt <= 0;
					if degree_sig > degree_in then
						degree_sig <= degree_sig - 1;
					else
						degree_sig <= degree_sig + 1;
					end if;
				else
					clkcnt <= clkcnt + 1;
				end if;
			end if;
		end if;
	end process;
end smooth;