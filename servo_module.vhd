--Control MG995 Servo motor
--Each clock is 20ns, so to achieve 0.5ms we need 25,000 clocks
--0.5ms = 25,000 clocks
--1.5ms = 75,000 clocks
--2.5ms = 125,000 clocks
--20ms  = 1,000,000 clocks

library IEEE;
use IEEE.std_logic_1164.all;

entity servo_module is
	port( clk_50MHz: 		in 	std_logic;
			dc:				in 	integer range 30 to 150;	--Duty cycle, in us
			offset:			in		integer range 0 to 40; 
			servo_pulse:	out	std_logic
		 );
end servo_module;

--left = 1250 = 60
--right = 1750 = 120
--middle = 1500 = 90

architecture srv_mod of servo_module is

constant FULL_CYCLE:		integer							:=	1e6; 		--1,000,000 cycles of 20ns = 20ms

constant	MIN_PULSE:		integer							:=	50e3;		--50,000 cycles of 20ns = 1ms
constant MAX_PULSE:		integer							:=	100e3;	--100,000 cycles of 20ns = 2ms.

signal 	pulsecount: 	integer range 0 to 1500000	:= 1;
signal 	targetcount:	integer range 0 to 150000	:=	0;
signal 	dc_sig:			integer range 30 to 150 	:= 90;

begin
	process(clk_50MHz)
	begin		
		
		--targetcount <= MIN_PULSE + ( (MAX_PULSE-MIN_PULSE) * degree_sig ) / 120;
		
		targetcount <= MAX_PULSE + ( ( MAX_PULSE - MIN_PULSE ) * ( dc_sig - 150 ) ) / 120;
		
		if rising_edge(clk_50MHz) then
			if pulsecount = FULL_CYCLE then
				servo_pulse <= '1';
				pulsecount <= 1;
				
				if offset = 20 then
					dc_sig <= dc;
				elsif offset > 20 then --Add
					if dc + (offset - 20) > 120 then
						dc_sig <= 120;
					else
						dc_sig <= dc + (offset - 20);
					end if;
				else --Substract
					if dc - (20 - offset) < 60 then
						dc_sig <= 60;
					else
						dc_sig <= dc - (20 - offset);
					end if;
				end if;
			else			
				if pulsecount >= targetcount then
					servo_pulse <= '0';
				else
					servo_pulse <= '1';
				end if;
				pulsecount <= pulsecount + 1;
			end if;	
		end if;
	end process;
end srv_mod;