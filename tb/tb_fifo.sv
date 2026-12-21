// Random test for the FIFO.
// Every clock cycle it compares the FIFO with a simple queue model.
module tb_fifo #(
    parameter int DEPTH  = 16,
    parameter int CYCLES = 20000
);
    localparam int WIDTH = 8;

    // ---------------- Clock and the FIFO under test ----------------
    logic clock = 0;
    always #5 clock = ~clock;

    logic             reset, write_enable, read_enable, full, empty;
    logic [WIDTH-1:0] write_data, read_data;

    // .* connects every port to the signal with the same name
    fifo #(.WIDTH(WIDTH), .DEPTH(DEPTH)) fifo_under_test (.*);

    // ---------------- Reference model ----------------
    // What the FIFO should contain. It never looks at the FIFO's own flags.
    logic [WIDTH-1:0] model [$];

    // ---------------- Coverage counters ----------------
    // level: 0 = empty, 1 = middle, 2 = full.   request: {write, read}
    int    times_seen       [3][4];
    int    times_reset_seen [3];
    string LEVEL_NAME       [3] = '{"empty", "middle", "full"};

    function automatic int level();
        if (model.size() == 0)     return 0;
        if (model.size() == DEPTH) return 2;
        return 1;
    endfunction

    // ---------------- One clock cycle ----------------
    logic [WIDTH-1:0] last_read_data;
    bit               have_last_read_data = 0;

    task automatic step(bit write_request, logic [WIDTH-1:0] data,
                        bit read_request,  bit reset_request);
        logic [WIDTH-1:0] expected;
        bit can_write, can_read;
        bit read_accepted = 0;

        // 1. Inputs change on the falling edge, so they are stable at the rising edge.
        write_enable = write_request;
        write_data   = data;
        read_enable  = read_request;
        reset        = reset_request;

        // 2. The FIFO acts on the rising edge. The model decides on its own.
        @(posedge clock);
        if (reset_request) begin
            times_reset_seen[level()]++;
            model.delete();
        end else begin
            times_seen[level()][{write_request, read_request}]++;
            can_write = (model.size() < DEPTH);   // decided before this cycle's read
            can_read  = (model.size() > 0);
            if (read_request && can_read) begin
                expected      = model.pop_front();
                read_accepted = 1;
            end
            if (write_request && can_write) model.push_back(data);
        end

        // 3. Check on the next falling edge.
        @(negedge clock);
        if (empty !== (model.size() == 0))
            $fatal(1, "empty is wrong: model holds %0d", model.size());
        if (full !== (model.size() == DEPTH))
            $fatal(1, "full is wrong: model holds %0d", model.size());
        if (read_accepted && read_data !== expected)
            $fatal(1, "read %h, expected %h", read_data, expected);
        if (!read_accepted && have_last_read_data && read_data !== last_read_data)
            $fatal(1, "read_data changed without an accepted read");
        last_read_data      = read_data;
        have_last_read_data = 1;
    endtask

    // ---------------- The test ----------------
    // Phases: fill up, drain, balanced, heavy traffic. Probabilities in percent.
    int WRITE_PERCENT [4] = '{90, 20, 50, 95};
    int READ_PERCENT  [4] = '{20, 90, 50, 95};

    initial begin
        int phase;
        int missing;

        @(negedge clock);
        step(0, 0, 0, 1);  // start with a reset

        for (int cycle = 0; cycle < CYCLES; cycle++) begin
            phase = (cycle / (8 * DEPTH)) % 4;
            step($urandom_range(99) < WRITE_PERCENT[phase],   // write?
                 WIDTH'($urandom),                            // random data
                 $urandom_range(99) < READ_PERCENT[phase],    // read?
                 $urandom_range(999) < 5);                    // reset? (0.5%)
        end

        // Passing is not enough: every situation must really have happened.
        missing = 0;
        $display("DEPTH %0d, %0d cycles. Times each situation happened:", DEPTH, CYCLES);
        for (int level_index = 0; level_index < 3; level_index++)
            for (int request = 0; request < 4; request++) begin
                $display("  %-6s write=%0d read=%0d  %6d", LEVEL_NAME[level_index],
                         request[1], request[0], times_seen[level_index][request]);
                if (times_seen[level_index][request] == 0) missing++;
            end
        for (int level_index = 0; level_index < 3; level_index++) begin
            $display("  reset when %-6s       %6d", LEVEL_NAME[level_index],
                     times_reset_seen[level_index]);
            if (times_reset_seen[level_index] == 0) missing++;
        end
        if (missing > 0) $fatal(1, "%0d situations were never tested", missing);

        $display("PASS");
        $finish;
    end
endmodule
