`timescale 1ns / 1ps

module tb_spi;

    // --- Signals connecting to the Boss (CPU) ---
    reg clk;
    reg rst;
    reg [2:0] addr;
    reg we;
    reg [31:0] write_data;
    reg re;
    wire [31:0] read_data;

    // --- Instantiate the SPI Top Module ---
    spi uut (
        .clk(clk), 
        .rst(rst), 
        .addr(addr), 
        .we(we), 
        .write_data(write_data), 
        .re(re), 
        .read_data(read_data)
    );

    // --- Generate 100MHz System Clock ---
    always #5 clk = ~clk; // 10 ns period

    // --- Helper Task: Write to a Register ---
    task write_reg(input [2:0] target_addr, input [31:0] target_data);
        begin
            @(posedge clk);
            addr = target_addr;
            write_data = target_data;
            we = 1;            // Assert Write Enable
            @(posedge clk);
            we = 0;            // De-assert Write Enable
        end
    endtask

    // --- Helper Task: Read from a Register ---
    task read_reg(input [2:0] target_addr);
        begin
            @(posedge clk);
            addr = target_addr;
            re = 1;            // Assert Read Enable
            @(posedge clk);
            $display("---------------------------------------------------");
            $display("Time: %0t ns | Boss read DATA_OUT: %h", $time, read_data);
            $display("---------------------------------------------------");
            re = 0;            // De-assert Read Enable
        end
    endtask

    // --- Main Test Sequence ---
    initial begin
        // 1. Initialize System
        clk = 0;
        rst = 1;
        addr = 0;
        we = 0;
        write_data = 0;
        re = 0;

        // Hold reset for 100ns
        #100;
        rst = 0;
        #20;

        $display("=== Starting SPI Testbench ===");

        // =======================================================
        // TEST 1: WRITE OPERATION
        // The Boss sends data TO the slave
        // =======================================================
        $display("\n[TEST 1] Boss is configuring a WRITE operation...");
        write_reg(3'b010, 24'hABCDEF);       // Address = ABCDEF
        write_reg(3'b011, 32'hDEADBEEF);     // Data In = DEADBEEF
        write_reg(3'b001, 8'h00);            // Command = 0x00 (Write)
        
        $display("Boss says: ENABLE = 1 (Start transmission)");
        write_reg(3'b000, 1);                // Enable = 1
        
        // Wait for 64 bits to shift out. 
        // 64 bits * 2 system clocks per SPI clock = 128 clocks minimum.
        // We wait a bit longer to be safe (1500 ns).
        #1500; 
        
        $display("Boss says: ENABLE = 0 (Stop transmission)");
        write_reg(3'b000, 0);                // Enable = 0
        #100;

        // =======================================================
        // TEST 2: READ OPERATION
        // The Boss asks for data FROM the slave
        // =======================================================
        $display("\n[TEST 2] Boss is configuring a READ operation...");
        write_reg(3'b010, 24'hABCDEF);       // Address = ABCDEF
        write_reg(3'b011, 32'h00000000);     // Data In = 0 (Dummy data)
        write_reg(3'b001, 8'hFF);            // Command = 0xFF (Read)

        $display("Boss says: ENABLE = 1 (Start transmission)");
        write_reg(3'b000, 1);                // Enable = 1

        // Wait for 64 bits to shift and for slave to reply
        #1500;
        
        $display("Boss says: ENABLE = 0 (Stop transmission)");
        write_reg(3'b000, 0);                // Enable = 0
        #100;

        // Boss reads the result from the DATA_OUT register (addr 4)
        $display("Boss reads the internal DATA_OUT drawer...");
        read_reg(3'b100);

        $display("\n=== Testbench Finished ===");
        $finish;
    end


    initial begin
    $dumpfile("spi_sim.vcd"); // This names the output file
    $dumpvars(0, tb_spi);     // This tells the simulator to record ALL signals in the testbench and below
end

endmodule