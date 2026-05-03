module i2c_top (
    input wire clk,
    input wire rst,
    input wire start,
    input wire [6:0] target_addr,
    input wire [7:0] tx_data,
    output wire busy
);

    // I2C Bus wires
    wire scl;
    tri1 sda; // "tri1" simulates a physical pull-up resistor in Verilog

    // Instantiate Master
    i2c_master master_inst (
        .clk(clk),
        .rst(rst),
        .start(start),
        .addr(target_addr),
        .data(tx_data),
        .scl(scl),
        .sda(sda),
        .busy(busy)
    );

    // Instantiate Slave
    i2c_slave slave_inst (
        .scl(scl),
        .sda(sda)
    );

endmodule