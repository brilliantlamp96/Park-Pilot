--5641AS 7-seg display module

library IEEE;
use IEEE.std_logic_1164.all;

entity sevensegment is
	port(	clk_50MHz: 	in 	std_logic;
			disp:			in 	integer range 0 to 9999; --Number to display
			en:			in 	std_logic;
			
			disp_sel:	out	std_logic_vector(3 downto 0);
			output:		out	std_logic_vector(7 downto 0) --(a,b,c,d,e,f,g,dp) - a = 7, dp = 0;
		 );
end sevensegment;

--output mapping:
--o1	(e) 	-> JP2-13	(GPIO-18)
--o2	(d)	-> JP2-15	(GPIO-110)
--o3	(dp)	-> JP2-17	(GPIO-112)
--o4	(c) 	-> JP2-19	(GPIO-114)
--o5	(g) 	-> JP2-21 	(GPIO-116)
--o6	(d4) 	-> JP2-23	(GPIO-118)
--o7	(b) 	-> JP2-24	(GPIO-119)
--o8	(d3) 	-> JP2-22	(GPIO-117)
--o9	(d2) 	-> JP2-20	(GPIO-115)
--o10	(f)	-> JP2-18	(GPIO-113)
--o11	(a)	-> JP2-16	(GPIO-111)
--o12	(d1)	-> JP2-14	(GPIO-19)

--output mapping
--o(7) (a)		-> JP2-16	(GPIO-111)
--o(6) (b)		-> JP2-24	(GPIO-119)
--o(5) (c)		-> JP2-19	(GPIO-114)
--o(4) (d)		-> JP2-15	(GPIO-110)
--o(3) (e)		-> JP2-13	(GPIO-18)
--o(2) (f)		-> JP2-18	(GPIO-113)
--o(1) (g)		-> JP2-21 	(GPIO-116)
--o(0) (dp)		-> JP2-17	(GPIO-112)

--select mapping
--ds(3)			-> JP2-14	(GPIO-19)
--ds(2) 			-> JP2-20	(GPIO-115)
--ds(1) 			-> JP2-22	(GPIO-117)
--ds(0) 			-> JP2-23	(GPIO-118)


architecture sseg of sevensegment is

signal disp_0: 		integer range 0 to 9; --lsb
signal disp_1: 		integer range 0 to 9;
signal disp_2: 		integer range 0 to 9;
signal disp_3: 		integer range 0 to 9; --msb
signal curdisp:		integer range 0 to 9; --Currently displayed figure

signal pulsecount:	integer range 0 to 10000 := 0;
signal show_disp:		std_logic_vector(1 downto 0) := "11";

begin

	process(clk_50MHz) 
	begin
		if rising_edge(clk_50MHz) then
			if en = '1' then
				if disp < 10 then
					disp_3 <= 0;
					disp_2 <= 0;
					disp_1 <= 0;
					disp_0 <= disp;
				elsif disp < 100 and disp >= 10 then
					disp_3 <= 0;
					disp_2 <= 0;
					disp_1 <= disp / 10;
					disp_0 <= disp mod 10;
				elsif disp < 1000 and disp >= 100 then
					disp_3 <= 0;
					disp_2 <= disp / 100;
					disp_1 <= (disp / 10) mod 10;
					disp_0 <= disp mod 10;
				else
					disp_3 <= disp / 1000;
					disp_2 <= (disp / 100) mod 10;
					disp_1 <= (disp / 10) mod 10;
					disp_0 <= disp mod 10;
				end if;
				
				if pulsecount = 999 then
					pulsecount <= 0;
					
					case show_disp is
						when "11" =>
							show_disp <= "10";
							curdisp <= disp_2;
						when "10" =>
							show_disp <= "01";
							curdisp <= disp_1;
						when "01" =>
							show_disp <= "00";
							curdisp <= disp_0;
						when others =>
							show_disp <= "11";
							curdisp <= disp_3;
					end case;
				else
					pulsecount <= pulsecount + 1;
				end if;
				
				case curdisp is
					when 0 		=> output <= "11111100";
					when 1 		=> output <= "01100000";
					when 2 		=> output <= "11011010";
					when 3 		=> output <= "11110010";
					when 4 		=> output <= "01100110";
					when 5 		=> output <= "10110110";
					when 6 		=> output <= "10111110";
					when 7 		=> output <= "11100000";
					when 8 		=> output <= "11111110";
					when others	=> output <= "11110110";
				end case;
				
				case show_disp is
					when "11" =>
						disp_sel <= "0111";
					when "10" =>
						disp_sel <= "1011";
					when "01" => 
						disp_sel <= "1101";
					when others =>
						disp_sel <= "1110";
				end case;
			else
				output <= "00000000";
			end if;
		end if;
	end process;

end sseg;
			
			