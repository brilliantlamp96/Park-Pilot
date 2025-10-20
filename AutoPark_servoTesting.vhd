library IEEE;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity AutoPark is
	port(	clk_50MHz:		in		std_logic;	--R8
			rst:				in		std_logic;	--J15(KEY0)
			btn_deg:			in		std_logic;	--E1(KEY1)
			led_out:			out	std_logic_vector(7 downto 0);
			
			--SR04 Stuff
			--Front sensor
			trigger_f:		out	std_logic;	--B6(JP1-15)
			echo_f:			in		std_logic;	--B7(JP1-17)
			
			--Back sensor
			trigger_b:		out	std_logic;	--B6(JP2-2)
			echo_b:			in		std_logic;	--B7(JP2-4)
			
			--Right front sensor
			trigger_rf:		out	std_logic;	--B6(JP1-15)
			echo_rf:			in		std_logic;	--B7(JP1-17)
			
			--Right back sensor
			trigger_rb:		out	std_logic;	--B6(JP1-15)
			echo_rb:			in		std_logic;	--B7(JP1-17)
			
			--Back right (angle) sensor
			trigger_br:		out	std_logic;	--A12(JP1-37)
			echo_br:			in		std_logic;	--D11(JP1-38)
			
			--Servo Stuff
			servo_pulse:	out	std_logic;	--E7(JP1-23)
			
			--L298N Stuff (H-Bridge)
			L298N_EnA:		out	std_logic;
			L298N_EnB:		out	std_logic;
			L298N_In1:		out	std_logic;
			L298N_In2:		out	std_logic;
			L298N_In3:		out	std_logic;
			L298N_In4:		out	std_logic;
			
			--7Seg stuff
			disp_sel:		out	std_logic_vector(3 downto 0);
			sseg_out:		out	std_logic_vector(7 downto 0);
			
			--BT stuff
			rx:				in		std_logic;
			tx:				out	std_logic
		 );
end AutoPark;

architecture main of AutoPark is

--sr04, all distances are in mm.
signal sr04_dist_f: 		integer range 0 to 1e4;
signal sr04_dist_b: 		integer range 0 to 1e4;
signal sr04_dist_rf: 	integer range 0 to 1e4;
signal sr04_dist_rb: 	integer range 0 to 1e4;
signal sr04_dist_br: 	integer range 0 to 1e4;

signal sr04_dist_normf:	integer range 0 to 400; --Normallized to display on 7seg.
signal sr04_dist_normb:	integer range 0 to 400;

--servo
signal degree_s:			integer 		:= 90;
signal degree_s_norm:	integer 		:= 90;		--After being smoothed
signal servo_offset:		integer range -20 to 20		:=	0;
signal servo_dc:			integer range 30 to 150 := 90;

--L298
signal carspeed:			integer 		:= 0;
signal L298_pwmfreq:		integer		:=	20000;
signal cardirection:		std_logic	:= '1'; --'0' for backwards, '1' for forward

--BT
signal rcv_bt:				std_logic_vector(7 downto 0);
signal rcvx:				integer	range 0 to 10e3;
signal rxbusy:				std_logic;
signal tx_ena:				std_logic;
signal snd_bt:				std_logic_vector(7 downto 0);
signal txbusy:				std_logic;

--7seg
signal showmode:			std_logic_vector(2 downto 0)	:=	"000";

constant	CMD_PARK:		std_logic_vector(7 downto 0) 	:= "01110000"; --Sent as "p".
constant	CMD_STOP:		std_logic_vector(7 downto 0) 	:= "01110011"; --Sent as "s".
constant	CMD_TEST:		std_logic_vector(7 downto 0) 	:= "01101101"; --Sent as "m". Test parking manouver
constant	CMD_STEST:		std_logic_vector(7 downto 0) 	:= "01101110"; --Sent as "n". Begin speed test
constant ASCII_X:			std_logic_vector(7 downto 0)	:=	"01011000"; --The ASCII of 'X'
constant ASCII_Y:			std_logic_vector(7 downto 0)	:=	"01011001"; --The ASCII of 'Y'
constant ASCII_AT:		std_logic_vector(7 downto 0)	:=	"01000000"; --The ASCII of '@'
constant ASCII_DOLLAR:	std_logic_vector(7 downto 0)	:=	"00100100"; --The ASCII of '$'
constant ASCII_EXCL:		std_logic_vector(7 downto 0)	:=	"00100001"; --The ASCII of '!'
constant CMD_INC_OFF:	std_logic_vector(7 downto 0)	:=	"01101100"; --The ASCII of 'l'
constant CMD_DEC_OFF:	std_logic_vector(7 downto 0)	:=	"01110010"; --The ASCII of 'r'
constant CMD_PARKMEAS:	std_logic_vector(7 downto 0) 	:=	"01110111"; --The ASCII of 'w'. Begin parking space measure

constant MAXCARSPEED:	integer range 0 to 100			:=	70;
constant MINCARSPEED:	integer range 0 to 100			:=	30;
constant SEARCHSPEED:	integer range 0 to 100			:=	65;			--Speed when scanning for parking spot
constant PARKSPEED:		integer range 0 to 100			:= 60;			--Speed when reversing into parking
constant MAX_SIDE_DIST:	integer range 0 to 1000			:=	110;			--Objects further than this distance [in mm] will be ignored. They're too far.
constant MIN_SIDE_DIST:	integer range 0 to 100			:=	10;			--Objects must be further than this value [in mm] or otherwise thy're too close.
--constant MIN_TIME_OBST:	integer range 0 to 1000			:=	450;			--Minimum time[in ms] that obstacle must be present in order to be considered.
constant CLK_FREQ:		integer range 1e6 to 1e8		:=	50e6;
constant INITIAL_DEPTH:	integer range 1e3 to 5e3		:= 2500;			--We set our depth to be really high because we want to record the minimal depth of the parking space.
constant MIN_PARKING_DEPTH: integer range 100 to 500 	:= 220;			--The minimal depth of the parking space, in mm.
constant MEASURE_TIMEOUT:	 integer 						:=	250e6;		--So the car won't search forever.
constant REVERSING_TIME:	 integer 						:=	135e6;			--The time the car should reverse into each direction (2.5 seconds right, 2.5 seconds left)
constant REVERSE_RIGHT_DIST:integer							:= 250;
constant REVERSING_STR_TIME:integer							:=	70e6;			--The straight part of the reversing manouver
constant REVERSING_STR_DIST:integer							:=	145;			--in mm, at 200mm the car should start straightening
constant ANGLE_LEFT:		integer range 30 to 90			:=	40;
constant ANGLE_RIGHT:	integer range 90 to 150			:=	140;
constant ANGLE_LEFT_P:	integer range 30 to 90			:=	50;
constant ANGLE_RIGHT_P:	integer range 30 to 150			:=	130;
constant OBST_MAX_DIST:	integer								:=	40;			--in mm
constant SPEEDTEST_TIME:integer								:=	1000; 		--in ms
constant CARSPEED_AT60:	integer								:= 200;			--This is the car's movement speed at 60% D.C PWM, measured in mm/s;
constant MIN_OBST_SIZE:	integer								:=	5e2;			--Clock cycles. 5e6 = 100ms
constant CAR_LENGTH:		integer								:=	370;			--mm
constant CAR_WIDTH:		integer								:=	200;			--mm
constant STOP_DIST_F:	integer								:=	120;			--mm
constant STOP_DIST_B:	integer								:=	90;			--mm
constant STOP_DIST_BR:	integer								:=	60;			--mm
constant STOP_DIST_FP:	integer								:= 110;			--mm, the stop distance when parking
constant STOP_DIST_BP:	integer								:= 70;			--mm, the stop distance when parking
constant STOP_DIST_BRP:	integer								:= 65;			--mm, the stop distance when parking
constant STOP_DIST_RBP:	integer								:= 60;			--mm, the stop distance when parking
constant PARKING_BIG:	integer								:=	820;			--mm, can fit in 1 try
constant PARKING_SMALL:	integer								:=	1400;			--ms, can fit in 2 tries
constant CLK_DIV_FACTOR:integer								:=	50e3;			--clock division factor

--Parking
type car_states is 	(	idle, failed, parking_1st_obst, measure_1st_obst, parking_2nd_obst, 
								measure_2nd_obst, parking, parked, reversing_right, reversing_left, 
								reversing_straight, forward_right, carcenter, carstraight_r, carstraight_l, 
								measureside, speedtest, measurepark1, measurepark2, measurepark3
							);
							
signal carstate: 			car_states 	:=	idle;
signal clkcntparking:	integer		:=	0;		--Counter for calculation distances etc.
signal parking_depth:	integer		:=	INITIAL_DEPTH;
signal parkingtimer_r:	integer		:=	0;		--The time the car has spent reversing right
signal parkingtimer_l:	integer		:=	0;		--The time the car has spent reversing left
signal parkingtimer_s:	integer		:=	0;		--The time the car has spent reversing straight
signal distance_obst:	integer		:=	0;		--Distance from obstacle (to calc parking width)
signal distance_no_obst:integer		:=	0;		--Distance when there's no obstacle
signal parkmeasure_clk:	integer		:=	0;

signal carvelocity:		integer		:=	0;

signal clk_div_cnt:		integer 		:=	0;

component sr04_module 
	port(	clk_50MHz:		in 	std_logic;
			trigger: 		out 	std_logic;			--GPIO0 15, PIN B6
			echo: 			in 	std_logic;			--GPIO0 17, PIN B7
			distance: 		out 	integer;
			rst: 				in 	std_logic
		 );
end component;

component servo_smoother
	generic( step_size:	integer range 1 to 10); --How many degrees to move each step.
	port(	clk_50MHz:	in		std_logic;
			degree_in:	in		integer;		--The new rotation degree
			degree_out:	out	integer
		 );
end component;

component servo_module 
	port( clk_50MHz:		in 	std_logic;
			offset:			in		integer range -20 to 20;			
			degree:			in 	integer range 30 to 150;
			servo_pulse:	out	std_logic
		 );
end component;

component servo2
	port( clk_50MHz: 		in 	std_logic;
			dc:				in 	integer range 30 to 150;	--Duty cycle, in us
			servo_pulse:	out	std_logic
		 );
end component;

component speedmeasure
	port(	clk_50MHz:	in		std_logic;
			rst:			in		std_logic;
			front_dist:	in		integer;
			speed:		out	integer
		 );
end component;

component L298N_module
	port(	clk_50MHz:	in		std_logic;
			rst:			in		std_logic;
				
			forward:		in		std_logic;						--'0' - Backwards, '1' - Forward
			speed:		in 	integer	range 0 to 100;	--Actually is PWM Duty Cycle to determine speed.
			freq:			in		integer range 1000 to 20000;
			
			EnA:			out	std_logic;
			EnB:			out	std_logic;
			In1:			out	std_logic;
			In2:			out	std_logic;
			In3:			out 	std_logic;
			In4:			out	std_logic
		 );
end component;

component sevensegment
	port(	clk_50MHz: 	in 	std_logic;
			disp:			in 	integer range 0 to 9999; --Number to display
			en:			in		std_logic;
			
			disp_sel:	out	std_logic_vector(3 downto 0);
			output:		out	std_logic_vector(7 downto 0)
		 );
end component;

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
end component;

--component clk_div_block is
--	Generic ( N	:	natural);	--Division factor
--    Port (	clk 		:	in  STD_LOGIC;	--Original clock
--			rst 		: 	in  STD_LOGIC;	--Reset signal
--			en 			: 	in  STD_LOGIC;	--Enable(Active high)
--			tick_out 	: 	out	STD_LOGIC);	--Divided clock
--end component;

begin

SR04_F:	sr04_module port map(
								clk_50MHz	=> clk_50MHz,
								trigger 		=> trigger_f,
								echo 			=> echo_f,
								distance 	=> sr04_dist_f,
								rst 			=> rst
							);
							
SR04_B:	sr04_module port map(
								clk_50MHz	=> clk_50MHz,
								trigger 		=> trigger_b,
								echo 			=> echo_b,
								distance 	=> sr04_dist_b,
								rst 			=> rst
							);

SR04_RF:	sr04_module port map(
								clk_50MHz	=> clk_50MHz,
								trigger 		=> trigger_rf,
								echo 			=> echo_rf,
								distance 	=> sr04_dist_rf,
								rst 			=> rst
							);			
							
SR04_RB:	sr04_module port map(
								clk_50MHz	=> clk_50MHz,
								trigger 		=> trigger_rb,
								echo 			=> echo_rb,
								distance 	=> sr04_dist_rb,
								rst 			=> rst
							);			
SR04_BR:	sr04_module port map(
								clk_50MHz	=> clk_50MHz,
								trigger 		=> trigger_br,
								echo 			=> echo_br,
								distance 	=> sr04_dist_br,
								rst 			=> rst
							);			
							
process(sr04_dist_f)
begin
	if sr04_dist_f > 400 then
		sr04_dist_normf <= 400;
	else
		sr04_dist_normf <= sr04_dist_f;
	end if;
end process;
					
process(sr04_dist_b)
begin
	if sr04_dist_b > 400 then
		sr04_dist_normb <= 400;
	else
		sr04_dist_normb <= sr04_dist_b;
	end if;
end process;

--type car_states is (idle, parking_1st_obst, measure_1st_obst, parking_2nd_obst, measure_2nd_obst, parking, parked);			
--process(carstate)
--begin
--	case carstate is 
--		when parking_1st_obst =>
--			led_out <= "10000000";
--		when measure_1st_obst =>
--			led_out <= "11000000";
--		when parking_2nd_obst =>
--			led_out <= "11100000";
--		when measure_2nd_obst =>
--			led_out <= "11110000";
--		when parking =>
--			led_out <= "11111000";
--		when reversing_right =>
--			led_out <= "11111100";
--		when reversing_left =>
--			led_out <= "11111110";
--		when parked =>
--			led_out <= (others => '1');
--		when others =>
--			led_out <= (others => '0');
--	end case;
--end process;
--
--CLD:		clk_div_block generic map(
--								N				=>	50e3
--							)
--							 port map(
--								clk			=>	clk_50MHz,
--								rst			=>	rst,
--								en				=> '1',
--								tick_out		=>	clk_1KHz 
--							);
								
SMT:		servo_smoother generic map (
								step_size	=> 1
							)
							 port map(
								clk_50MHz	=>	clk_50MHz,
								degree_in	=>	degree_s,
								degree_out 	=>	degree_s_norm
							);

SPD:		speedmeasure port map(
								clk_50MHz 	=> clk_50MHz,
								rst 			=> rst,
								front_dist	=> sr04_dist_f,
								speed			=>	carvelocity
							);
							
L298N:	L298N_module port map(
								clk_50MHz	=> clk_50MHz,
								rst 			=> rst,
								
								forward		=> cardirection,
								speed 		=> carspeed,
								freq			=>	L298_pwmfreq,
								EnA			=>	L298N_EnA,
								EnB			=>	L298N_EnB,
								In1			=>	L298N_In1,
								In2			=>	L298N_In2,
								In3			=>	L298N_In3,
								In4			=>	L298N_In4
							);

SSEG:		sevensegment port map(
								clk_50MHz 	=> clk_50MHz,
								disp   		=>	rcvx,
								en 			=> '1',
								disp_sel 	=>	disp_sel,
								output		=>	sseg_out
							);

UART_I:		uart port map(
								clk			=>	clk_50MHz,
								reset_n		=>	rst,
								tx_ena		=>	tx_ena,
								tx_data		=>	snd_bt,
								rx				=>	rx,
								rx_data		=>	rcv_bt,
								tx				=>	tx,
								rx_busy		=> rxbusy,
								tx_busy		=>	txbusy
							);
							
SRV2:			servo_module port map(
								clk_50MHz 	=>	clk_50MHz,
								dc				=>	degree_s,
								servo_pulse	=>	servo_pulse
							);
		
process(clk_50MHz)

procedure StartParking is
begin
	parkingtimer_l <= 0;
	parkingtimer_r <= 0;
	clkcntparking <= 0;
	
	cardirection <= '0';
	degree_s <= ANGLE_RIGHT;
	carspeed <= PARKSPEED;
	carstate <= reversing_right;	
end StartParking;

procedure CarParked is
begin
	parkingtimer_r <= 0;
	parkingtimer_l <= 0;
	parkingtimer_s <= 0;
	carstate <= idle;
	carspeed <= 0;
	cardirection <= '1';
	degree_s <= 90;
end CarParked;

type arrnum is array(1 downto 0) of integer;
type pstates is (idle, x1, x2, wait_y, y1, y2);

type arr_offset is array(1 downto 0) of integer;
type offstates is (idle, n1, n2);

type arr_speed is array(2 downto 0) of integer;
type spstates is (idle, n1, n2, n3, wait_excl);

type arr_srv is array(2 downto 0) of integer;
type srvstates is (idle, n1, n2, n3);

--variable rcv_last:			std_logic_vector(63 downto 0);
--variable rcv_last_s: 		std_logic_vector(63 downto 0);

variable rcv_x:				arrnum;
variable rcv_y:				arrnum;

variable rcv_off:				arr_offset;

variable rcv_spd:				arr_speed;

variable rcv_int:				integer;
variable rcv_xx:				integer;
variable rcv_yy:				integer;

variable rcv_srv:				arr_srv;
variable	srvstate:			srvstates := idle;

variable pstate: 				pstates := idle;
variable offstate:			offstates := idle;
variable spdstate:			spstates		:= idle;

variable rxbusy_old:			std_logic;

variable obstsize:			integer;
variable parkingsize:		integer;

variable tmpvar:				integer;

variable sr04_dist_rb_avg:	integer;
variable sr04_dist_rf_avg: integer;
variable dist_rb_sum:		integer := 0;
variable dist_rf_sum:		integer := 0;
variable pulsecount:			integer := 0;

variable corr_direction:	std_logic := '1'; --The direction to go when correcting '1' forward '0' backward

variable parking_w_avg:	integer;
variable parking_w_sum:	integer;
variable parking_w_cnt:	integer;

begin
	if rising_edge(clk_50MHz) then
		
		
--		if carstate = measurepark1 or carstate = measurepark2 or carstate = measurepark3 then
--			--rcvx <= (parkmeasure_clk / (CLK_FREQ/1000));
--			rcvx <= parkmeasure_clk;
--		elsif carstate = failed then
--			--rcvx <= sr04_dist_rf - distance_obst;
--			rcvx <= parking_w_avg;
--			led_out <= (others => '0');
--		else
--			if showmode = "000" then
--				rcvx <= distance_obst;
--			elsif showmode = "001" then
--				rcvx <= sr04_dist_rf;
--			elsif showmode = "010" then
--				rcvx <= sr04_dist_rf - distance_obst;
--			elsif showmode = "011" then
--				rcvx <= sr04_dist_f;
--			elsif showmode = "100" then
--				rcvx <= sr04_dist_b;
--			elsif showmode = "101" then
--				rcvx <= sr04_dist_br;
--			end if;
--		end if;

		rcvx <= servo_dc;
		
		if txbusy = '0' and tx_ena = '1' then
			tx_ena <= '0';
		end if;
		
		if rxbusy = '1' then
			rxbusy_old := '1';
		end if;
				
		if rst = '0' then
			rcvx <= 0;
			carspeed <= 0;
			carstate <= idle;
			degree_s <= 90;
			cardirection <= '1';
			clkcntparking <= 0;
			parking_depth <= INITIAL_DEPTH;
			parkingtimer_r <= 0;
			parkingtimer_l <= 0;
			led_out <= (others => '1');
		else
			
			if rcv_bt = CMD_STOP and carstate /= idle and rxbusy = '0' and rxbusy_old = '1' then
				rxbusy_old := '0';
				carstate <= idle;
				carspeed <= 0;
				degree_s <= 90;
				cardirection <= '1';
				clkcntparking <= 0;
				parking_depth <= INITIAL_DEPTH;
				led_out <= (others => '1');
			end if;
			
			if carstate = reversing_right then
				if parkingtimer_r >= REVERSING_TIME then --and sr04_dist_br <= REVERSE_RIGHT_DIST then
					--tx_ena <= '1';
					--snd_bt <= std_logic_vector(to_unsigned(parkingtimer_r / 50e4, snd_bt'length)); 
					parkingtimer_l <= 0;
					parkingtimer_s <= 0;
					carstate <= reversing_straight;
					carspeed <= PARKSPEED;
					cardirection <= '0';
					degree_s <= 90;
				else
					parkingtimer_r <= parkingtimer_r + 1;
				end if;

			elsif carstate = reversing_straight then
				if sr04_dist_br <= REVERSING_STR_DIST then
					parkingtimer_l <= 0;
					parkingtimer_s <= 0;
					carstate <= reversing_left;
					carspeed <= PARKSPEED;
					cardirection <= '0';
					degree_s <= ANGLE_LEFT;
				else
					if sr04_dist_b <= STOP_DIST_BP then
						cardirection <= '1';
						degree_s <= ANGLE_RIGHT;
						carstate <= forward_right;
					end if;
				end if;
			elsif carstate = reversing_left or carstate = forward_right then
				tmpvar := abs(sr04_dist_rf - sr04_dist_rb);
				
				if parkingtimer_l >= parkingtimer_r then
					carspeed <= 0;
					pulsecount := 0;
					dist_rb_sum := 0;
					dist_rf_sum := 0;
					carstate <= measureside;
					degree_s <= 90;
					parkingtimer_r <= 0;
					parkingtimer_l <= 0;
					parkingtimer_s <= 0;
				else
					parkingtimer_l <= parkingtimer_l + 1;
					if carstate = reversing_left then
						if sr04_dist_b <= STOP_DIST_BP or sr04_dist_br <= STOP_DIST_BRP then
							degree_s <= ANGLE_RIGHT;
							cardirection <= '1';
							carstate <= forward_right;
						else
							degree_s <= ANGLE_LEFT;
							cardirection <= '0';
							carstate <= reversing_left;
						end if;
					else
						if sr04_dist_f <= STOP_DIST_FP then
							degree_s <= ANGLE_LEFT;
							cardirection <= '0';
							carstate <= reversing_left;
						else
							degree_s <= ANGLE_RIGHT;
							cardirection <= '1';
							carstate <= forward_right;						
						end if;
					end if;
				end if;
			
			elsif carstate = measurepark1 then
				if sr04_dist_rf > MAX_SIDE_DIST then
					parkmeasure_clk <= 0;
					clk_div_cnt <= 1;
					carstate <= measurepark2;
					led_out <= (others => '1');
				end if;
			elsif carstate = measurepark2 then 
				if sr04_dist_rf > 200 then
					if clk_div_cnt	=	CLK_DIV_FACTOR then
						parkmeasure_clk <= parkmeasure_clk + 1;
						clk_div_cnt <= 0;
					else
						clk_div_cnt <= clk_div_cnt + 1;
					end if;
				else
					carstate <= measurepark3;
				end if;
			elsif carstate = measurepark3 then
				if sr04_dist_br < 150 then
					carspeed <= 0;
					degree_s <= 90;
					carstate <= idle;
					led_out <= (others => '0');
				end if;
				

			elsif carstate = measureside then
				if pulsecount = 25e5 then
					
					sr04_dist_rb_avg := dist_rb_sum * 10 / pulsecount;
					sr04_dist_rf_avg := dist_rf_sum * 10 / pulsecount;
					
					if sr04_dist_rf >= sr04_dist_rb then
						corr_direction := '1';
					else
						corr_direction := '0';
					end if;
					
					if sr04_dist_rf_avg > sr04_dist_rb_avg and (sr04_dist_rf_avg-sr04_dist_rb_avg) >= 5 then
						carstate <= carstraight_r;
						
					elsif sr04_dist_rb_avg > sr04_dist_rf_avg and (sr04_dist_rb_avg-sr04_dist_rf_avg) >= 5 then
						carstate <= carstraight_l;
					else
						CarParked;
					end if;
					
					pulsecount := 0;
					dist_rb_sum := 0;
					dist_rf_sum := 0;
				else
					carspeed <= 0;
					if pulsecount mod 10 = 0 then
						dist_rb_sum := dist_rb_sum + sr04_dist_rb;
						dist_rf_sum := dist_rf_sum + sr04_dist_rf;
					end if;
					pulsecount := pulsecount + 1;
				end if;
			elsif carstate = carstraight_r then --Straighten the car
				if sr04_dist_rf> sr04_dist_rb and (sr04_dist_rf_avg-sr04_dist_rb) >= 5 then
					if corr_direction = '1' then
						cardirection <= '1';
						degree_s <= ANGLE_RIGHT_P;
						carspeed <= PARKSPEED;
					elsif corr_direction = '0' then
						cardirection <= '0';
						degree_s <= ANGLE_LEFT_P;
						carspeed <= PARKSPEED;
					else
						carstate <= failed;
					end if;
					
					if sr04_dist_f <= STOP_DIST_FP then
						corr_direction := '0';
					elsif sr04_dist_b <= STOP_DIST_BP or sr04_dist_br <= STOP_DIST_BRP then
						corr_direction := '1';
					end if;
				else
					pulsecount := 0;
					dist_rb_sum := 0;
					dist_rf_sum := 0;
					carspeed <= 0;
					carstate <= measureside;
				end if;
			elsif carstate = carstraight_l then
				if sr04_dist_rb > sr04_dist_rf and (sr04_dist_rb - sr04_dist_rf) >= 5 then
					if corr_direction = '1' then
						cardirection <= '1';
						degree_s <= ANGLE_LEFT_P;
						carspeed <= PARKSPEED;
					elsif corr_direction = '0' then
						cardirection <= '0';
						degree_s <= ANGLE_RIGHT_P;
						carspeed <= PARKSPEED;
					else
						carstate <= failed;
					end if;
					
					if sr04_dist_f <= STOP_DIST_FP then
						corr_direction := '0';
					elsif sr04_dist_b <= STOP_DIST_BP then
						corr_direction := '1';
					end if;
				else
					pulsecount := 0;
					dist_rb_sum := 0;
					dist_rf_sum := 0;
					carspeed <= 0;
					carstate <= measureside;
				end if;

			elsif carstate = idle then
				
				if sr04_dist_normf < STOP_DIST_F and cardirection = '1' then
					carspeed <= 0;
				end if;
				
				if sr04_dist_normb < STOP_DIST_B and cardirection = '0' then
					carspeed <= 0;
				end if;
				
				if rxbusy = '0' and rxbusy_old = '1' then --New data!
					rxbusy_old := '0';
					case rcv_bt is
						when CMD_PARK =>
							if sr04_dist_normf >= STOP_DIST_F then --Make sure nothing is infront of the car.
								clkcntparking <= 0;
								carstate <= parking_1st_obst; --Start looking for first obstacle
								carspeed <= SEARCHSPEED;
								cardirection <= '1';
								degree_s <= 90;
							else
								carstate <= idle;
							end if;
						when CMD_DEC_OFF =>
							if servo_offset < 10 then 
								servo_offset <= servo_offset + 1;
							end if;
						when CMD_INC_OFF =>
							if servo_offset > -10 then
								servo_offset <= servo_offset - 1;
							end if;
						when CMD_TEST =>				
							StartParking;
						when CMD_PARKMEAS =>
							if sr04_dist_rf <= MAX_SIDE_DIST then
								carstate <= measurepark1;
								carspeed <= SEARCHSPEED;
								degree_s <= 90;
								parkmeasure_clk <= 0;
								cardirection <= '1';
							end if;
							
						when CMD_STEST =>
							if showmode = "000" then
								showmode <= "001";
							elsif showmode = "001" then
								showmode <= "010";
							elsif showmode = "010" then
								showmode <= "011";
							elsif showmode = "011" then
								showmode <= "100";
							elsif showmode = "100" then
								showmode <= "101";
							else
								showmode <= "000";
							end if;
						when ASCII_X =>
							pstate := x1;
						when ASCII_Y =>
							pstate := y1;
						when ASCII_AT =>
							offstate := n1;
						when ASCII_DOLLAR	=>
							srvstate := n1;
						when ASCII_EXCL =>
							case spdstate is
								when n2 => --Only 1 char received
									carspeed <= rcv_spd(2);
								when n3 =>
									carspeed <= rcv_spd(2) * 10 + rcv_spd(1);
								when wait_excl =>
									carspeed <= rcv_spd(2) * 100 + rcv_spd(1) * 10 + rcv_spd(0);
								when others =>
									carspeed <= 0;
							end case;
							spdstate := idle;
							
						when others =>
							rcv_int := to_integer(unsigned(rcv_bt)) - 48;
							
							if rcv_int >= 0 and rcv_int <= 9 then 
								
								if offstate = n1 then
									rcv_off(1) := rcv_int;
									offstate := n2;
								elsif offstate = n2 then
									rcv_off(0) := rcv_int;
									offstate := idle;
									
									servo_offset <= (rcv_off(1) * 10 + rcv_off(0)) - 20;
								end if;
								
								if srvstate = n1 then
									rcv_srv(2) := rcv_int;
									srvstate := n2;
								elsif srvstate = n2 then
									rcv_srv(1) := rcv_int;
									srvstate := n3;
								elsif srvstate = n3 then
									rcv_srv(0) := rcv_int;
									srvstate := idle;
									
									servo_dc <= rcv_srv(2) * 100 + rcv_srv(1) * 10 + rcv_srv(0) - 100;
								end if;
								
								if spdstate = n1 then
									rcv_spd(2) := rcv_int;
									spdstate := n2;
								elsif spdstate = n2 then
									rcv_spd(1) := rcv_int;
									spdstate := n3;
								elsif spdstate = n3 then
									rcv_spd(0) := rcv_int;
									spdstate := wait_excl;
								end if;
								
								if pstate = x1 then
									rcv_x(1) := rcv_int;
									pstate := x2;
								elsif pstate = x2 then
									rcv_x(0) := rcv_int;
									pstate := wait_y;
								elsif pstate = y1 then
									rcv_y(1) := rcv_int;
									pstate := y2;
								elsif pstate = y2 then
									rcv_y(0) := rcv_int;
									pstate := idle;
									rcv_xx := rcv_x(1)*10 + rcv_x(0);
									rcv_yy := rcv_y(1)*10 + rcv_y(0);
									
									if rcv_xx >= 17 or rcv_xx <= 13 then
										degree_s <= (ANGLE_RIGHT-ANGLE_LEFT)*rcv_xx / 10 - ANGLE_RIGHT + 2 * ANGLE_LEFT;
									else
										degree_s <= 90;
									end if;
									
									if rcv_yy = 15 then
										carspeed <= 0;
									elsif rcv_yy > 15 then --go back
										cardirection <= '0';
										if sr04_dist_normb >= STOP_DIST_B then
											carspeed <= ((MAXCARSPEED-MINCARSPEED)/5)*rcv_yy-3*MAXCARSPEED+4*MINCARSPEED;									
										else 
											carspeed <= 0;
										end if;
									else --go forward
										cardirection <= '1';
										if sr04_dist_normf >= STOP_DIST_F then
											carspeed <= ((MINCARSPEED-MAXCARSPEED)/5)*rcv_yy+3*MAXCARSPEED-2*MINCARSPEED;										
										else
											carspeed <= 0;
										end if;
									end if;
								end if;
								
							else
								pstate := idle;
							end if;
					end case;
				end if;
			elsif carstate = parking_1st_obst then
				if sr04_dist_normf < STOP_DIST_F and cardirection = '1' then --Parking failed. Obstacle in front of car.
					carspeed <= 0;
					carstate <= idle;
				else
					if sr04_dist_rf <= MAX_SIDE_DIST and sr04_dist_rf >= MIN_SIDE_DIST then
						carstate <= measure_1st_obst; --Start measuring first obstacle.
						clkcntparking <= 0;
					end if;
				end if;
			elsif carstate = measure_1st_obst then
				if sr04_dist_rf <= MAX_SIDE_DIST and sr04_dist_rf >= MIN_SIDE_DIST then
					clkcntparking <= clkcntparking + 1;
					distance_obst <= sr04_dist_rf;
				else
					if clkcntparking >= MIN_OBST_SIZE then
						--Obstacle detected successfully. Continue to next stage.
						clkcntparking <= 0;
						carstate <= parking_2nd_obst; --Start looking for 2nd obstacle.
						distance_no_obst <= sr04_dist_rf;

						parking_w_avg := 0;
						parking_w_sum := 0;
						parking_w_cnt := 0;
					else
						--Obstacle was too small, could've been a noise or an error. Ignore and keep looking.
						clkcntparking <= 0;
						carspeed <= SEARCHSPEED;
						cardirection <= '1';
						degree_s <= 90;		
						carstate <= parking_1st_obst;
--						if carstate = measure_1st_obst then
--							carstate <= parking_1st_obst;
--						else
--							carstate <= parking_2nd_obst;
--							parking_depth <= INITIAL_DEPTH;
--						end if;	
					end if;
				end if;
			elsif carstate = parking_2nd_obst then --Measure the parking space
				if sr04_dist_rf >= MAX_SIDE_DIST then

					
					if clk_div_cnt = CLK_DIV_FACTOR then
						clkcntparking <= clkcntparking + 1;
						clk_div_cnt <= 0;
						parking_w_sum := parking_w_sum + sr04_dist_rf;
						parking_w_cnt := parking_w_cnt + 1;
					else
						clk_div_cnt <= clk_div_cnt +1 ;
					end if;
					
					if clkcntparking >= 2500 then
						parking_w_avg := parking_w_sum / parking_w_cnt;
						
						if parking_w_avg >= MIN_PARKING_DEPTH then
							StartParking;
							parking_w_avg := 0;
							parking_w_cnt := 0;
							parking_w_sum := 0;
						else
							carstate <= failed;
							carspeed <= 0;
							degree_s <= 90;
							cardirection <= '1';
						end if;
					end if;
				else --Got to end of parking spot
					parking_w_avg := parking_w_sum / parking_w_cnt;
					if clkcntparking >= PARKING_SMALL and parking_w_avg >= MIN_PARKING_DEPTH then
						carstate <= measure_2nd_obst;
						clkcntparking <= 0;
						clk_div_cnt <= 0;
					else
						carstate <= failed;
						carspeed <= 0;
						degree_s <= 90;
						clkcntparking <= 0;
						clk_div_cnt <= 0;
						
					end if;
				end if;
			elsif carstate = measure_2nd_obst then
				clkcntparking <= clkcntparking + 1;
				if sr04_dist_br <= 150 then
					carspeed <= 0;
					StartParking;
				else
					if clkcntparking >= 50e6 then
						StartParking;
						clkcntparking <= 0;
					end if;
				end if;
				
--			elsif carstate = measure_2nd_obst then
--				obstsize := clkcntparking / (CLK_FREQ/CARSPEED_AT60);
--				if sr04_dist_rf <= MAX_SIDE_DIST and sr04_dist_rf >= MIN_SIDE_DIST then
--					if obstsize >= MIN_OBST_SIZE then
--						clkcntparking <= 0;		
--						carspeed <= 0;
--						StartParking;
--					else
--						clkcntparking <= clkcntparking + 1;
--					end if;
--				else
--					if obstsize >= MIN_OBST_SIZE then
--						clkcntparking <= 0;		
--						StartParking;
--					else
--						--Obstacle was too small, could've been a noise or an error. Ignore and start over.
--						clkcntparking <= 0;
--						carspeed <= 0;
--						cardirection <= '1';
--						degree_s <= 90;		
--						carstate <= idle;
--					end if;
--				end if;				
			end if;
		end if;
	end if;
	end process;
end main;