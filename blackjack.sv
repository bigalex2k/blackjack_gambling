`default_nettype none
// Empty top module


// Start with random value (we start with 2 cards)
// Make it so that you don't have to press the hit button to update the dealer total once you stand (the dealer total should udpate automatically)

module top (
  // I/O ports
  input  logic hz100, reset,
  input  logic [20:0] pb,
  output logic [7:0] left, right,
         ss7, ss6, ss5, ss4, ss3, ss2, ss1, ss0,
  output logic red, green, blue,

  // Ports from/to UART
  output logic [7:0] txdata,
  input  logic [7:0] rxdata,
  output logic txclk, rxclk,
  input  logic txready, rxready
);

  // Your code goes here...
  logic [4:0] total_player, total_dealer; 
  logic clk_dealer; 
  logic hit_pulse, stand_pulse, new_pulse;        // one cycle button pulses
  logic over_player, over_dealer; 
  logic p_add, d_add, in_result;                  // from fsm 
  logic [3:0] card_player, card_dealer; 
  assign over_player = total_player > 21;     
  assign over_dealer = total_dealer > 21; 
  
  clock_psc c1 (
    .clk(hz100),
    .rst(reset),
    .offset(22), 
    .lim(1), 
    .hzX(clk_dealer)
  ); 
  
  // pb[0] = hit, pb[1] = stand, pb[19] = new game
  edge_detect e1 (
    .clk(hz100), 
    .rst(reset), 
    .btn({pb[19], pb[1], pb[0]}),
    .pulse({new_pulse, stand_pulse, hit_pulse})
  );

  game_fsm fsm1 (
    .clk(hz100), 
    .rst(reset), 
    .hit(hit_pulse), 
    .stand(stand_pulse), 
    .new_game(new_pulse), 
    .p_total(total_player), 
    .d_total(total_dealer), 
    .p_add(p_add), 
    .d_add(d_add), 
    .in_result(in_result)
  );
  
  card_picker picker1 (
    .clk(hz100), 
    .rst(reset), 
    .card_value(card_player)
  ); 
  
  card_picker picker2 (
    .clk(clk_dealer), 
    .rst(reset), 
    .card_value(card_dealer)
  ); 
  
  hand h1(
    .clk(hz100), 
    .add(p_add),
    .clear(reset | new_pulse),
    .card(card_player), 
    .total(total_player)
  );
  
  hand h2(
    .clk(hz100), 
    .add(d_add),
    .clear(reset | new_pulse),
    .card(card_dealer), 
    .total(total_dealer)
  );

  total_display d1( 
    .in(total_player), 
    .out({ss7, ss6})
  ); 
  
  total_display d2( 
    .in(total_dealer), 
    .out({ss1, ss0})
  ); 
  
  // result lights
  assign red = in_result && (over_player || (!over_dealer && total_dealer > total_player));
  assign green = in_result && !over_player && (over_dealer || total_player > total_dealer);
  assign right[0] = in_result && !over_player && !over_dealer && (total_player == total_dealer); 
  
endmodule

// Add more modules down here...

// sends pulse on signal edge
module edge_detect (
  input logic clk, rst,
  input logic [2:0] btn, 
  output logic [2:0] pulse
);

  logic [2:0] sync, prev;                // sync -> button val, prev -> previous cycle val

  always_ff @(posedge clk, posedge rst) begin
    if (rst) begin
      sync <= 0;
      prev <= 0;
    end else begin
      sync <= btn;
      prev <= sync;
    end
  end

  assign pulse = sync & ~prev;            // output pulse on edge

endmodule

module game_fsm (
  input logic clk, rst,
  input logic hit, stand, new_game,
  input logic [4:0] p_total, d_total,
  output logic p_add, d_add, in_result
);

  typedef enum logic [1:0] {DEAL, PLAYER_TURN, DEALER_TURN, RESULT} state_t;
  state_t state;

  logic [5:0] timer;   
  logic tick, dealt_once;

  assign tick = (timer == 0);

  always_ff @(posedge clk, posedge rst) begin
    if (rst) begin
      state <= DEAL;
      dealt_once <= 0;
      timer <= 0;
    end else begin
      timer <= timer + 1;

      if (new_game) begin
        state <= DEAL;
        dealt_once <= 0;
      end else begin
        case (state)
          DEAL: begin
            if (tick) begin
              dealt_once <= 1;
              if (dealt_once) begin
                state <= PLAYER_TURN;
              end
            end
          end

          PLAYER_TURN: begin
            if (p_total > 21) begin
              state <= RESULT;
            end else if (stand) begin
              state <= DEALER_TURN;
            end
          end

          DEALER_TURN: begin
            if (tick && d_total >= 17) begin
              state <= RESULT;
            end
          end

          default: ;
        endcase
      end
    end
  end

  assign p_add = (state == DEAL && tick) || (state == PLAYER_TURN && hit);
  assign d_add = (state == DEAL && tick) || (state == DEALER_TURN && tick && d_total < 17);
  assign in_result = (state == RESULT);

endmodule

module card_picker (

  input logic clk, rst,
  output logic [3:0] card_value

); 

  logic [5:0] counter; 
  logic [3:0] rank;
  
  always_ff @(posedge clk, posedge rst) begin
    if (rst == 1) begin 
      counter <= 0; 
    end 
    else
      if (counter == 6'd51) 
        counter <= 0; 
      else 
        counter <= counter + 1; 
  end               
    
  assign rank = counter[5:2] + 4'd1;
  assign card_value = (rank > 10) ? 4'd10 : rank;            // face card value = 10
  
endmodule

// stores total, modified by clear and add
module hand (
  input  logic clk, clear, add,
  input  logic [3:0] card,
  output logic [4:0] total
);

  always_ff @(posedge clk) begin
    if (clear)
      total <= 0;
    else if (add)
      total <= total + {1'b0, card};
  end

endmodule

module stand (
  input logic clk, rst,
  input logic en,
  output logic stood
);

    always_ff @(posedge clk, posedge rst) begin
        if (rst)
            stood <= 1'b0;
        else if (en)
            stood <= 1'b1;
    end

endmodule

module total_display (
  input logic [4:0] in, 
  output logic [15:0] out
); 

  logic [7:0] out_temp; 
  
  bcd_converter b1(in, out_temp); 

  ssdec ss1 (out_temp[3:0], 1'b1, out[7:0]);
  ssdec ss2 (out_temp[7:4], (out_temp > 8'b00001111), out[15:8]); 

endmodule 

module ssdec(
  input logic [3:0] in,
  input logic enable, 
  output logic [7:0] out
);

  logic segA, segB, segC, segD, segE, segF, segG; 
  
  assign segA = ~(in == 4'b0001 | in == 4'b0100 | in == 4'b1011 | in == 4'b1101); 
  assign segB = ~(in == 4'b0101 | in == 4'b0110 | in == 4'b1011 | in == 4'b1100 | in == 4'b1110 | in == 4'b1111);
  assign segC = ~(in == 4'b0010 | in == 4'b1100 | in == 4'b1110 | in == 4'b1111); 
  assign segD = ~(in == 4'b0001 | in == 4'b0100 | in == 4'b0111 | in == 4'b1001 | in == 4'b1010 | in == 4'b1111); 
  assign segE = ~(in == 4'b0001 | in == 4'b0011 | in == 4'b0100 | in == 4'b0101 | in == 4'b0111 | in == 4'b1001);  
  assign segF = ~(in == 4'b0001 | in == 4'b0010 | in == 4'b0011 | in == 4'b0111 | in == 4'b1101); 
  assign segG = ~(in == 4'b0000 | in == 4'b0001 | in == 4'b0111 | in == 4'b1100); 

  assign out[6:0] = (enable ? {segG, segF, segE, segD, segC, segB, segA} : 7'b0000000); 

endmodule

module bcd_converter(
  input logic [4:0] in, 
  output logic [7:0] out
); 

  // with padding so that out is 8 bits
  always_comb begin 
    if (in > 29) begin
      out = {3'b0, in} + 8'd18; 
    end else if (in > 19) begin 
      out = {3'b0, in} + 8'd12; 
    end else if (in > 9) begin
      out = {3'b0, in} + 8'd6; 
    end else 
      out = {3'b0, in}; 
  end 
  
endmodule 


module keysync (

  input logic clk, rst,
  input logic [19:0] keyin,
  output logic [4:0] keyout, 
  output logic keyclk

); 

  logic [1:0] delay; 

  assign keyout[0] = keyin[1] | keyin[3] | keyin[5] | keyin[7] | keyin[9] | keyin[11] |
              keyin[13]| keyin[15]| keyin[17]| keyin[19]; 

  assign keyout[1] = keyin[2] | keyin[3] | keyin[6] | keyin[7] | keyin[10] | keyin[11] | 
              keyin[14]| keyin[15]| keyin[18]| keyin[19];

  assign keyout[2] = keyin[4] | keyin[5] | keyin[6] | keyin[7] | keyin[12] | keyin[13] |
              keyin[14]| keyin[15]; 

  assign keyout[3] = keyin[8] | keyin[9] | keyin[10]| keyin[11]| keyin[12] | keyin[13] |
              keyin[14]| keyin[15];

  assign keyout[4] = keyin[16]| keyin[17]| keyin[18]| keyin[19]; 


  always_ff @ (posedge clk, posedge rst) begin
    if (rst == 1) begin
      delay <= 0; 
    end

    else begin
      delay <= (delay << 1) | {1'b0, |keyin}; 
    end

  end 

  assign keyclk = delay[1];

endmodule

module clock_psc (

  input logic clk, rst,
  input logic [7:0] offset, 
  input logic [7:0] lim,
  output logic hzX

); 

  logic [7:0] counter; 
  logic hzX_temp; 

  always_ff @(posedge clk, posedge rst) begin

    if (rst == 1) begin
      hzX_temp <= 0; 
      counter <= 0; 
    end 
    else
      if (lim == 0) 
        hzX_temp <= hzX_temp; 
      else if (counter == lim) begin
        counter <= 0;
        hzX_temp <= ~hzX; 
      end 
      else 
        counter <= counter + 1; 
  end

  assign hzX = (lim == 0) ? clk : hzX_temp; 


endmodule

