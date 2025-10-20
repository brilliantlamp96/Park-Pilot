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

type 		states is 				(send_trig, wait_echo, get_echo, wait_20us);

constant	MAX_WAIT_ECHO			integer 	:= 75e4;			--Clock cycles. 750,000 = 15ms	

signal 	counter: 				integer 	:= 0; 			--General counter
signal 	state: 					states 	:= send_trig;
signal 	tmpdist:					integer 	:= 0;
signal 	counter_wait_echo:	integer 	:= 0; 			--Waiting for echo


begin
	process(clk_50MHz)
	begin
		if rising_edge(clk_50MHz) then
			if rst = '0' then
				counter <= 0;
				state <= send_trig;
				tmpdist <= 0;
				counter_wait_echo <= 0;
				trigger <= '0';
				distance <= 0;
				--led <= "0000";
				--led_rst <= '1';
			end if;
			if state = send_trig then
				if counter = 499 then --Reach 10us
					trigger <= '0';
					counter <= 0;
					state <= wait_echo;
					tmpdist <= 0;
				else
					counter <= counter + 1;
					trigger <= '1';
				end if;
			elsif state = wait_20us then
				if counter = 999 then
					counter <= 0;
					state <= send_trig;
					trigger <= '1';
				else
					counter <= counter + 1;
				end if;
			elsif state = wait_echo then
				if echo = '1' then 
					counter_wait_echo <= 0;
					state <= get_echo;
				else
					if counter_wait_echo = MAX_WAIT_ECHO-1 then --6ms elapsed
						counter_wait_echo <= 0;
						state <= send_trig;
						trigger <= '1';
						counter <= 0;
						tmpdist <= 0;
					else
						counter_wait_echo <= counter_wait_echo + 1;
					end if;
				end if;
			elsif state = get_echo then
				counter_wait_echo <= 0;
				if echo = '1' then
					if counter = 294 then --1mm
						tmpdist <= tmpdist + 1;
						counter <= 0;
					else
						counter <= counter + 1;
					end if;
				else
--					if tmpdist < 250 then
--						led <= "1111";
--					elsif tmpdist >= 250 and tmpdist < 500 then
--						led <= "0111";
--					elsif tmpdist >= 500 and tmpdist < 750 then
--						led <= "0011";
--					elsif tmpdist >= 750 and tmpdist < 1000 then
--						led <= "0001";
--					else
--						led <= "0000";
--					end if;
					if tmpdist > 0 then
						distance <= tmpdist;
					end if;
					state <= wait_20us;
					counter <= 0;
					tmpdist <= 0;
				end if;
			end if;
		end if;
	end process;
end sr04_module_arch;