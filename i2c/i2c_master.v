module i2c_master (
    input  wire clk,
    input  wire rst,
    input  wire start,
    input  wire [6:0] addr,
    input  wire [7:0] data,
    output reg  scl,
    inout  wire sda,
    output reg  busy
);

    localparam IDLE=0, START=1, ADDR=2, ACK1=3, DATA=4, ACK2=5, STOP=6;
    reg [2:0] state = IDLE;
    reg [3:0] bit_cnt;
    reg sda_out = 1'b1;
    reg sda_en  = 1'b0;
    
    assign sda = (sda_en) ? sda_out : 1'bz;

    // Simplified clock divider and FSM for demonstration
    reg [7:0] clk_div = 0;
    reg i2c_tick = 0;
    
    always @(posedge clk) begin
        if (rst) clk_div <= 0;
        else begin
            clk_div <= clk_div + 1;
            i2c_tick <= (clk_div == 8'd50); // Adjust for actual frequency
            if (i2c_tick) clk_div <= 0;
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE; scl <= 1; sda_out <= 1; sda_en <= 1; busy <= 0;
        end else if (i2c_tick) begin
            case (state)
                IDLE: begin
                    sda_en <= 1; sda_out <= 1; scl <= 1;
                    if (start) begin busy <= 1; state <= START; end
                end
                START: begin
                    sda_out <= 0; scl <= 1; state <= ADDR; bit_cnt <= 7;
                end
                ADDR: begin
                    scl <= ~scl;
                    if (scl == 0) begin // Change data on SCL low
                        if (bit_cnt > 1) sda_out <= addr[bit_cnt-2];
                        else sda_out <= 1'b0; // Write bit (0)
                        bit_cnt <= bit_cnt - 1;
                        if (bit_cnt == 0) state <= ACK1;
                    end
                end
                ACK1: begin
                    scl <= ~scl;
                    if (scl == 0) sda_en <= 0; // Release bus for ACK
                    else if (scl == 1) begin state <= DATA; bit_cnt <= 8; end
                end
                DATA: begin
                    scl <= ~scl;
                    if (scl == 0) begin
                        sda_en <= 1; sda_out <= data[bit_cnt-1];
                        bit_cnt <= bit_cnt - 1;
                        if (bit_cnt == 0) state <= ACK2;
                    end
                end
                ACK2: begin
                    scl <= ~scl;
                    if (scl == 0) sda_en <= 0; // Release bus for ACK
                    else if (scl == 1) state <= STOP;
                end
                STOP: begin
                    if (scl == 0) begin sda_en <= 1; sda_out <= 0; scl <= 1; end
                    else begin sda_out <= 1; state <= IDLE; busy <= 0; end
                end
            endcase
        end
    end
endmodule