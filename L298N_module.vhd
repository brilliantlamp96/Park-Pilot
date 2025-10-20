--L298N Module(Dual H-Bridge) for DC Motor control

library IEEE;
use IEEE.std_logic_1164.all;

entity L298N_module is
	port(	clk_50MHz:	in		std_logic;
			rst:			in		std_logic;
			
			freq:			in		integer range 1000 to 20000;
			forward:		in		std_logic;	--'0' - Backwards, '1' - Forward
			speed:		in 	integer	range 0 to 100;	--Actually is PWM Duty Cycle to determine speed.
			
			EnA:			out	std_logic;	--PIN_A3	(JP1-6)
			EnB:			out	std_logic;	--PIN_A2 (JP1-5)
			In1:			out	std_logic;	--PIN_B3	(JP1-7)
			In2:			out	std_logic;	--PIN_B4 (JP1-8)
			In3:			out 	std_logic;	--PIN_A4 (JP1-9)
			In4:			out	std_logic	--PIN_B5 (JP1-10)
		 );
end L298N_module;


architecture l298n of L298N_module is
signal pulsecount:	integer range 0 to 25000 	:= 0;
signal hightime:		integer range 0 to 100 		:= 0;

begin
	process(clk_50MHz)
	begin
		if rising_edge(clk_50MHz) then
			EnB <= '0';
			if pulsecount = (50000000/freq)-1 then --500us elapsed	
				pulsecount <= 0;
				hightime <= 0;
			elsif pulsecount mod (500000/freq) = 0 then --5us elapsed
				pulsecount <= pulsecount + 1;
				if hightime >= speed then
					EnA <= '0';
					--EnB <= '0';
				else
					hightime <= hightime + 1;
					EnA <= '1';
					--EnB <= '1';
				end if;
			else
				pulsecount <= pulsecount + 1;
			end if;
			
			if speed = 0 then 
				--Stop car
				In1 <= '0';
				In2 <= '0';
				In3 <= '0';
				In4 <= '0';
			else
				if forward = '1' then
					In1 <= '1';
					In2 <= '0';
					
					In3 <= '1';
					In4 <= '0';
				else
					In1 <= '0';
					In2 <= '1';
					
					In3 <= '0';
					In4 <= '1';
				end if;
			end if;
		end if;
	end process;
end l298n;