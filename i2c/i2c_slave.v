module i2c_slave (
    input  wire scl,
    inout  wire sda
);
    localparam MY_ADDR = 7'h13;
    
    reg [6:0] shift_addr;
    reg [7:0] shift_data;
    reg [3:0] bit_cnt = 0;
    reg sda_out = 1;
    reg sda_en = 0;
    reg active = 0;

    assign sda = (sda_en) ? sda_out : 1'bz;

    // Detect START condition (SDA falls while SCL is high)
    wire start_cond;
    assign start_cond = scl & ~sda; // Simplified behavioral detection

    always @(negedge sda) begin
        if (scl) begin
            active <= 1;
            bit_cnt <= 0;
            sda_en <= 0;
        end
    end

    // Sample data on SCL rising edge, change data on SCL falling edge
    always @(posedge scl) begin
        if (active) begin
            if (bit_cnt < 7) begin
                shift_addr <= {shift_addr[5:0], sda};
            end else if (bit_cnt == 7) begin
                // Read/Write bit (Ignoring in this write-only example)
            end else if (bit_cnt > 8 && bit_cnt <= 16) begin
                shift_data <= {shift_data[6:0], sda};
            end
            bit_cnt <= bit_cnt + 1;
        end
    end

    always @(negedge scl) begin
        if (active) begin
            if (bit_cnt == 8) begin
                // Address ACK
                if (shift_addr == MY_ADDR) begin
                    sda_en <= 1; sda_out <= 0; // Send ACK
                end else active <= 0; // Not my address, go to sleep
            end else if (bit_cnt == 9) begin
                sda_en <= 0; // Release bus after Address ACK
            end else if (bit_cnt == 17) begin
                // Data ACK
                sda_en <= 1; sda_out <= 0; // Send ACK for data
            end else if (bit_cnt == 18) begin
                sda_en <= 0; // Release bus after Data ACK
                active <= 0; // Transaction done
            end
        end
    end
endmodule