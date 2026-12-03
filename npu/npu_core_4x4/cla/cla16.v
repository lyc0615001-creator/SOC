`timescale 1ns / 1ps
module cla16 (
    input  wire [15:0] a,
    input  wire [15:0] b,
    input  wire        cin,

    output wire [15:0] sum,
    output wire        cout,

    output wire        group_p,
    output wire        group_g
);

    wire [3:0] P;
    wire [3:0] G;

    wire c4;
    wire c8;
    wire c12;
    wire c16;

    // 关键：
    // 四个4-bit block之间也采用lookahead，
    // 不能简单 cout0 -> cin1 -> cout1 -> cin2

    assign c4 =
          G[0]
        | (P[0] & cin);

    assign c8 =
          G[1]
        | (P[1] & G[0])
        | (P[1] & P[0] & cin);

    assign c12 =
          G[2]
        | (P[2] & G[1])
        | (P[2] & P[1] & G[0])
        | (P[2] & P[1] & P[0] & cin);

    assign c16 =
          G[3]
        | (P[3] & G[2])
        | (P[3] & P[2] & G[1])
        | (P[3] & P[2] & P[1] & G[0])
        | (P[3] & P[2] & P[1] & P[0] & cin);


    cla4 u_cla4_0 (
        .a       (a[3:0]),
        .b       (b[3:0]),
        .cin     (cin),
        .sum     (sum[3:0]),
        .cout    (),
        .group_p (P[0]),
        .group_g (G[0])
    );

    cla4 u_cla4_1 (
        .a       (a[7:4]),
        .b       (b[7:4]),
        .cin     (c4),
        .sum     (sum[7:4]),
        .cout    (),
        .group_p (P[1]),
        .group_g (G[1])
    );

    cla4 u_cla4_2 (
        .a       (a[11:8]),
        .b       (b[11:8]),
        .cin     (c8),
        .sum     (sum[11:8]),
        .cout    (),
        .group_p (P[2]),
        .group_g (G[2])
    );

    cla4 u_cla4_3 (
        .a       (a[15:12]),
        .b       (b[15:12]),
        .cin     (c12),
        .sum     (sum[15:12]),
        .cout    (),
        .group_p (P[3]),
        .group_g (G[3])
    );


    assign group_p =
          P[3] & P[2] & P[1] & P[0];

    assign group_g =
          G[3]
        | (P[3] & G[2])
        | (P[3] & P[2] & G[1])
        | (P[3] & P[2] & P[1] & G[0]);

    assign cout = c16;

endmodule