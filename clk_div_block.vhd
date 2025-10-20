----------------------------------------------------------------------------------
-- Company: 
-- Engineer: 
-- 
-- Create Date:    10:37:38 07/27/2015 
-- Design Name: 
-- Module Name:    clk_div_block - Behavioral 
-- Project Name: 
-- Target Devices: 
-- Tool versions: 
-- Description: 
--
-- Dependencies: 
--
-- Revision: 
-- Revision 0.01 - File Created
-- Additional Comments: 
--
----------------------------------------------------------------------------------
--Frequency division unit

library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity clk_div_block is
	Generic ( N	:	natural);	--Division factor
    Port (	clk 		:	in  STD_LOGIC;	--Original clock
			rst 		: 	in  STD_LOGIC;	--Reset signal
			en 			: 	in  STD_LOGIC;	--Enable(Active high)
			tick_out 	: 	out	STD_LOGIC);	--Divided clock
end clk_div_block;

architecture Behavioral of clk_div_block is
	
	signal	cnt_reg	:	integer range 0 to N;
begin
	
	-- Next_state_Register:
	--Logic: Count until N-1. (N Times). Every N times, the target clock rises to '1', and the counter register is reset. 
	-----------------------
	process(clk,rst)
	begin
		if rst = '0' then
			cnt_reg	<=	0;
			tick_out<=	'0';
			-- prsnt_state <= 0;
		elsif rising_edge(clk) then
			tick_out <= '0';
			if en = '1' then
				if cnt_reg = N-1 then
					cnt_reg <= 0;
					tick_out <= '1';
				else
					cnt_reg <= cnt_reg+1;
				end if;
			end if;
			-- prsnt_state <= next_state;
		end if;
	end process;
	
	-- -- Next_state_Logic:
	-- -----------------------
	-- next_state <= 	0				when prsnt_state = N 	else
					-- prsnt_state+1 	when (en = '1') 		else 
					-- prsnt_state;

	-- -- Output Logic:
	-- -----------------------
	-- tick_out <= '1' when prsnt_state = N else '0';
	
end Behavioral;

