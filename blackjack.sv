module card_picker (

  input logic clk, rst,
  input logic [7:0] count_lim,
  output logic [7:0] card

); 

  logic [7:0] counter; 
  
  always_ff @(posedge clk, posedge rst) begin
    if (rst == 1) begin 
      counter <= 0; 
    end 
    else
      if (counter == 8'd52) 
        counter <= 0; 
      else 
        counter <= counter + 1; 
  end               
    
    assign card = counter; 
  
endmodule

module hit 
(
    input logic clk, en, rst, stood,
    input logic [7:0] card,
    output logic [4:0] total,   
    output logic over

);

    logic [4:0] counter; 
    logic over_temp; 
    logic [4:0] next_total;

    assign next_total = counter + card[4:0];

    always_ff @(posedge clk, posedge rst) begin
        if (rst == 1) begin
            counter <= 0; 
            over_temp <= 0;
        end
        else if (en && !stood && !over_temp) begin
            counter <= next_total;
            if (next_total > 21)
                over_temp <= 1;
        end               
    end
    
    assign total = counter; 
    assign over = over_temp; 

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