// Synchronous FIFO: one clock, first in - first out.
// DEPTH must be a power of two, at least 2.
module fifo #(
    parameter int WIDTH = 8,
    parameter int DEPTH = 16
) (
    input  logic             clock,
    input  logic             reset,         // synchronous, active high

    input  logic             write_enable,  // write request, ignored when full
    input  logic [WIDTH-1:0] write_data,
    output logic             full,

    input  logic             read_enable,   // read request, ignored when empty
    output logic [WIDTH-1:0] read_data,     // valid one clock after an accepted read
    output logic             empty
);
    localparam int ADDRESS_WIDTH = $clog2(DEPTH);

    logic [WIDTH-1:0] memory [0:DEPTH-1];

    // Each pointer has one bit more than the address.
    // The extra top bit (the "lap" bit) flips every time the pointer wraps around.
    logic [ADDRESS_WIDTH:0] write_pointer;
    logic [ADDRESS_WIDTH:0] read_pointer;

    // The two parts of each pointer, given their own names
    logic                     write_lap,  read_lap;
    logic [ADDRESS_WIDTH-1:0] write_cell, read_cell;

    assign write_lap  = write_pointer[ADDRESS_WIDTH];
    assign read_lap   = read_pointer[ADDRESS_WIDTH];
    assign write_cell = write_pointer[ADDRESS_WIDTH-1:0];
    assign read_cell  = read_pointer[ADDRESS_WIDTH-1:0];

    // Same cell, same lap: empty. Same cell, writer one lap ahead: full.
    assign empty = (write_pointer == read_pointer);
    assign full  = (write_lap != read_lap) && (write_cell == read_cell);

    // A request is accepted only if there is room (write) or data (read)
    logic write_accepted;
    logic read_accepted;

    assign write_accepted = write_enable && !full;
    assign read_accepted  = read_enable  && !empty;

    // Pointers
    always_ff @(posedge clock) begin
        if (reset) begin
            write_pointer <= '0;
            read_pointer  <= '0;
        end else begin
            if (write_accepted) write_pointer <= write_pointer + 1'b1;
            if (read_accepted)  read_pointer  <= read_pointer  + 1'b1;
        end
    end

    // Memory. Its contents are not cleared: after reset, empty = 1 hides them.
    // During reset nothing is written or read.
    always_ff @(posedge clock) begin
        if (!reset) begin
            if (write_accepted) memory[write_cell] <= write_data;
            if (read_accepted)  read_data <= memory[read_cell];
        end
    end
endmodule
