--Bluetooth module
--Sent info comes as "{I,N,F,O}", can contain up to 8 characters in ASCII.
library IEEE;
use ieee.std_logic_1164.all;

entity bt is
	port(	clk_50MHz:		in		std_logic;
			rst:				in		std_logic;
			
			rx:				in		std_logic;
			tx:				out	std_logic;
			received_data: out 	std_logic_vector(63 downto 0)
	);
end bt;

architecture bluetooth of bt is

component uart
	generic(	clk_freq:			INTEGER		:= 50000000;					--frequency of system clock in Hertz
				baud_rate:			INTEGER		:= 9600;							--data link baud rate in bits/second
				os_rate:				INTEGER		:= 16;							--oversampling rate to find center of receive bits (in samples per baud period)
				d_width:				INTEGER		:= 8; 							--data bus width
				parity:				INTEGER		:= 0;								--0 for no parity, 1 for parity
				parity_eo:			STD_LOGIC	:= '0');							--'0' for even, '1' for odd parity
	port(		clk:			IN		STD_LOGIC;										--system clock
				reset_n:		IN		STD_LOGIC;										--ascynchronous reset
				tx_ena:		IN		STD_LOGIC;										--initiate transmission
				tx_data:		IN		STD_LOGIC_VECTOR(d_width-1 DOWNTO 0);  --data to transmit
				rx:			IN		STD_LOGIC;										--receive pin
				rx_busy:		OUT	STD_LOGIC;										--data reception in progress
				rx_error:	OUT	STD_LOGIC;										--start, parity, or stop bit error detected
				rx_data:		OUT	STD_LOGIC_VECTOR(d_width-1 DOWNTO 0);	--data received
				tx_busy:		OUT	STD_LOGIC;  									--transmission in progress
				tx:			OUT	STD_LOGIC										--transmit pin
		);					

signal received_pack: std_logic_vector(7 downto 0);
type states is (idle, rcv);
signal state: states := idle;
signal rcv_vec:std_logic_vector(63 downto 0) := (others => '0');

constant CHAR_START:	std_logic_vector(7 downto 0) := "01111011"; --'{' in ASCII
constant CHAR_END:	std_logic_vector(7 downto 0) := "01111101"; --'}' in ASCII
constant CHAR_COMMA:	std_logic_vector(7 downto 0) := "00101100"; -- ',' in ASCII - used as buffer

begin

UART_I2:		uart port map(
								clk			=>	clk_50MHz,
								reset_n		=>	rst,
								tx_ena		=>	'0',
								tx_data		=>	"00000000",
								rx				=>	rx,
								rx_data		=>	received_pack,
								tx				=>	tx
		);
						

	
	process(received_pack, rst)
	variable pack_count: integer range 0 to 8 := 0;
	variable pack_index: integer range 0 to 63 := 63;
	begin
		if rst = '0' then
			state <= idle;
			pack_count := 0;
			rcv_vec <= (others => '0');
			received_data <= (others => '0');
			pack_index := 63;
		else
			if state = idle then
				if received_pack = CHAR_START then
					state <= rcv;
					pack_count := 0;
					rcv_vec <= (others => '0');
					pack_index := 63;
					received_data <= (others => '0');
				end if;
			else
				if received_pack = CHAR_END then
					pack_count := 0;
					pack_index := 63;
					state <= idle;
					received_data <= rcv_vec;
				elsif received_pack /= CHAR_COMMA then
					if pack_count <= 7 then
						pack_index := 63 - (pack_count*8);
						
						rcv_vec(pack_index downto pack_index-7) <= received_pack;
						pack_count := pack_count + 1;
					else
						pack_count := 0;
						pack_index := 63;
						state <= idle;
						received_data <= rcv_vec;
					end if;
				end if;
			end if;
		end if;
	end process;
end bluetooth;
			
