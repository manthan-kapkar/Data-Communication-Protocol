`timescale 1ns / 1ps

module uart_TB();

    reg [7:0] data = 0;
    reg clk = 0;
    reg enable = 0;
    reg Rx_en = 0;

    wire Tx_busy;
    wire ready;
    wire [7:0] Rx_data;
    wire loopback;
    reg ready_clr = 0;

    uart test_uart(
        .data_in(data),
        .Tx_en(enable),
        .clear(1'b0),        // Tied off unused clear signal
        .clk_50m(clk),
        .Tx(loopback),
        .Tx_busy(Tx_busy),
        .Rx(loopback),
        .ready(ready),
        .ready_clr(ready_clr),
        .Rx_en(Rx_en),
        .data_out(Rx_data)
    );

    // Clock generation (50MHz)
    always #10 clk = ~clk; 

    initial begin
        $dumpfile("uart.vcd");
        $dumpvars(0, uart_TB);
        
        Rx_en = 1;   // Receiver is always listening
        enable = 0;
        data = 8'h00;
        ready_clr = 0;

        #100;

        // Trigger the very first transmission
        @(posedge clk);
        enable = 1;
    end

    // Main Synchronous Test Process
    always @(posedge clk) begin
        
        // Ensure 'enable' acts as a 1-clock-cycle pulse
        if (enable) enable <= 0;

        // Cleanly handle the ready_clr handshake
        if (ready_clr && !ready) begin
            ready_clr <= 0; 
        end

        // Check data when it arrives
        if (ready && !ready_clr) begin
            
            if (Rx_data != data) begin
                $display("[%0t] FAIL: rx data %x does not match tx %x", $time, Rx_data, data);
                $finish; // FIXED: Added $finish to stop simulation on error
            end 
            else begin
                $display("[%0t] MATCH: Sent %x, Received %x", $time, data, Rx_data);
                
                if (Rx_data == 8'h02) begin  
                    $display("SUCCESS: all bytes verified");
                    $finish; // FIXED: Added $finish to stop simulation on success
                end 
                else begin
                    // Move to next byte
                    data <= data + 1'b1;
                    enable <= 1;     // Pulse enable for next transmission
                    ready_clr <= 1;  // Clear the receiver's ready flag
                end
            end
        end
    end

endmodule