module cla32 (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire        cin,

    output wire [31:0] sum,
    output wire        cout
);

    wire P0;
    wire G0;
    wire P1;
    wire G1;

    wire c16;

    assign c16 =
          G0
        | (P0 & cin);

    cla16 u_cla16_0 (
        .a       (a[15:0]),
        .b       (b[15:0]),
        .cin     (cin),
        .sum     (sum[15:0]),
        .cout    (),
        .group_p (P0),
        .group_g (G0)
    );

    cla16 u_cla16_1 (
        .a       (a[31:16]),
        .b       (b[31:16]),
        .cin     (c16),
        .sum     (sum[31:16]),
        .cout    (),
        .group_p (P1),
        .group_g (G1)
    );

    assign cout =
          G1
        | (P1 & G0)
        | (P1 & P0 & cin);

endmodule