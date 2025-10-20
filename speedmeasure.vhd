library IEEE;
use IEEE.std_logic_1164.all;

entity speedmeasure is
	port(	clk_50MHz:	in		std_logic;
			rst:			in		std_logic;
			front_dist:	in		integer;
			speed:		out	integer
		 );
end speedmeasure;

architecture sm of speedmeasure is

constant n:		natural := 500;	--measure cycle in ms

signal clkcnt:	integer := 0;

begin

	process(clk_50Mhz)
	variable dist_0: integer := 0;
	variable dist_1: integer := 0;
	begin
		if rising_edge(clk_50MHz) then
			if rst = '0' then
				clkcnt <= 0;
				dist_0 := front_dist;
				dist_1 := front_dist;
			else
				if clkcnt >= (n * 50e3) then
					dist_1 := front_dist;
					speed <= (dist_0-dist_1) * 1000 / n; -- mm/s
					dist_0 := dist_1;
					clkcnt <= 0;
				else
					clkcnt <= clkcnt + 1;
				end if;
			end if;
		end if;
	end process;
	
end sm;