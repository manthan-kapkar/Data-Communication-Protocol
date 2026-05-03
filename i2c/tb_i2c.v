`timescale 1ns / 1ps

module tb_i2c_bidir;

    // I2C Bus wires
    reg scl;
    wire sda;

    // Simulate the physical pull-up resistor
    pullup(sda);

    // ---------------------------------------------------------
    // MASTER Bus Controls
    // ---------------------------------------------------------
    reg m_sda_out = 1;
    reg m_sda_en  = 0;
    assign sda = m_sda_en ? m_sda_out : 1'bz;

    // ---------------------------------------------------------
    // SLAVE Bus Controls
    // ---------------------------------------------------------
    reg s_sda_out = 1;
    reg s_sda_en  = 0;
    assign sda = s_sda_en ? s_sda_out : 1'bz;

    // ---------------------------------------------------------
    // Master Tasks
    // ---------------------------------------------------------
    task i2c_start;
        begin
            m_sda_en = 1; m_sda_out = 1; scl = 1; #20;
            m_sda_out = 0; #20; // SDA falls while SCL high
            scl = 0; #20;
        end
    endtask

    task i2c_stop;
        begin
            m_sda_en = 1; m_sda_out = 0; scl = 0; #20;
            scl = 1; #20;
            m_sda_out = 1; #20; // SDA rises while SCL high
            m_sda_en = 0;
        end
    endtask

    task master_write_byte(input [7:0] data, output ack);
        integer i;
        begin
            m_sda_en = 1;
            for (i = 7; i >= 0; i = i - 1) begin
                m_sda_out = data[i]; #20; 
                scl = 1; #40; 
                scl = 0; #20;
            end
            // Read ACK from Slave
            m_sda_en = 0; // Master releases bus
            #20; scl = 1; #20; ack = sda; #20; scl = 0; #20;
        end
    endtask

    task master_read_byte(input send_ack, output [7:0] data);
        integer i;
        begin
            m_sda_en = 0; // Master releases bus so Slave can drive it
            for (i = 7; i >= 0; i = i - 1) begin
                #20; scl = 1; #20; 
                data[i] = sda; // Master samples Slave data
                #20; scl = 0; #20;
            end
            // Send ACK/NACK to Slave
            m_sda_en = 1; 
            m_sda_out = send_ack; // 0 = ACK (want more), 1 = NACK (stop)
            #20; scl = 1; #40; scl = 0; #20;
            m_sda_en = 0;
        end
    endtask

    // ---------------------------------------------------------
    // Mock Slave Background Process
    // ---------------------------------------------------------
    reg [6:0] slave_addr = 7'h55;
    reg [7:0] slave_mem  = 8'hAA; // Data the slave holds
    
    integer bit_idx;
    reg [7:0] rx_byte;
    reg is_read_op;

    always @(negedge sda) begin
        // Detect START
        if (scl === 1'b1) begin
            rx_byte = 0;
            
            // 1. Receive Address + R/W bit
            for (bit_idx = 7; bit_idx >= 0; bit_idx = bit_idx - 1) begin
                @(posedge scl);
                rx_byte[bit_idx] = sda;
            end
            
            @(negedge scl);
            is_read_op = rx_byte[0];

            // 2. Address ACK
            if (rx_byte[7:1] == slave_addr) begin
                s_sda_en <= 1; s_sda_out <= 0; // Send ACK
                @(negedge scl);
                s_sda_en <= 0; // Release ACK

                if (is_read_op == 0) begin
                    // SLAVE RECEIVES DATA (Master Write)
                    for (bit_idx = 7; bit_idx >= 0; bit_idx = bit_idx - 1) begin
                        @(posedge scl);
                        rx_byte[bit_idx] = sda;
                    end
                    @(negedge scl);
                    s_sda_en <= 1; s_sda_out <= 0; // Send Data ACK
                    slave_mem <= rx_byte; // Save received data
                    @(negedge scl);
                    s_sda_en <= 0;
                end 
                else begin
                    // SLAVE SENDS DATA (Master Read)
                    s_sda_en <= 1;
                    for (bit_idx = 7; bit_idx >= 0; bit_idx = bit_idx - 1) begin
                        s_sda_out <= slave_mem[bit_idx];
                        @(negedge scl);
                    end
                    s_sda_en <= 0; // Release bus so Master can ACK/NACK
                end
            end
        end
    end

    // ---------------------------------------------------------
    // Main Test Sequence
    // ---------------------------------------------------------
    reg ack_status;
    reg [7:0] read_data;

    initial begin
        $dumpfile("i2c_bidir.vcd");
        $dumpvars(0, tb_i2c_bidir);
        
        scl = 1;
        #100;

        // --- PHASE 1: Master Writes 0x77 to Slave ---
        $display("[%0t] Master: Writing 0x77 to Slave (Addr 0x55)", $time);
        i2c_start();
        
        // Send Addr (0x55 << 1) + Write bit (0) = 0xAA
        master_write_byte(8'hAA, ack_status); 
        
        // Send Data (0x77)
        master_write_byte(8'h77, ack_status);
        
        i2c_stop();
        #200;

        // --- PHASE 2: Master Reads from Slave ---
        $display("[%0t] Master: Reading data back from Slave (Addr 0x55)", $time);
        i2c_start();
        
        // Send Addr (0x55 << 1) + Read bit (1) = 0xAB
        master_write_byte(8'hAB, ack_status);
        
        // Master gives up the SDA line and reads 8 bits from the slave.
        // It responds with a NACK (1) to tell the slave "I am done reading".
        master_read_byte(1'b1, read_data); 
        
        i2c_stop();

        $display("[%0t] Master: Read successful. Received: 0x%h", $time, read_data);
        if (read_data == 8'h77) 
            $display("-> SUCCESS: Master read back what it wrote!");
        else 
            $display("-> ERROR: Data mismatch.");

        #100;
        $finish;
    end

endmodule