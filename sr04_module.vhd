library IEEE;
use ieee.std_logic_1164.all;

entity sr04_module is
	port(	clk_50MHz: in std_logic;
			trigger: out std_logic;		--GPIO0 15, PIN B6
			echo: in std_logic;			--GPIO0 17, PIN B7
			distance: out integer;
			rst: in std_logic
		 );
end sr04_module;

architecture sr04_module_arch of sr04_module is

constant	FULL_CYCLE_TIME:		integer 	:= 5e6;			--Clock cycles. 5,000,000 = 100ms	
constant TRIGGER_CYCLES:		integer 	:= 500;			--Clock cycles. 500 = 10us

signal 	tmpdist:					integer 	:= 0;
signal 	echo_high:				integer 	:= 0; 			--Waiting for echo

signal	pcount:					integer	:=	0; 

begin
	process(clk_50MHz)
	begin
		if rising_edge(clk_50MHz) then
			if rst = '0' then
				trigger <= '0';
				echo_high <= 0;
				pcount <= 0;
				tmpdist <= 0;
				distance <= 0;
			else
				if pcount = FULL_CYCLE_TIME-1 then
					distance <= tmpdist;
					tmpdist <= 0;
					pcount <= 0;
					trigger <= '0';
					echo_high <= 0;
				else
					pcount <= pcount + 1;
					if pcount < TRIGGER_CYCLES then
						trigger <= '1';
					else
						trigger <= '0';
						
						if echo = '1' then
							echo_high <= echo_high + 1;
							
							if echo_high = 294 then
								echo_high <= 0;
								tmpdist <= tmpdist + 1;
							end if;
						end if;
					end if;
				end if;
			end if;
		end if;
	end process;
end sr04_module_arch;