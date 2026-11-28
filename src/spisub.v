/*
 * Copyright (c) 2026 Richard Miller
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module spisub #(parameter WIDTH=16) (
	input clk, rst,
	input SCLK, SS, MOSI,
	output MISO,
	input [WIDTH-1:0] misodata,
	input misovalid,
	output [WIDTH-1:0] mosidata,
	output reg mosivalid
);

	localparam LOGWIDTH = $clog2(WIDTH);
	reg [WIDTH:0] shiftreg;
	assign MISO = shiftreg[WIDTH];
	assign mosidata = shiftreg[WIDTH-1:0];
	reg [LOGWIDTH-1:0] bitcount;
	// avoid verilator WIDTHEXPAND warning
	wire [31:0] width_minus_1_int = WIDTH - 1;
	wire [LOGWIDTH-1:0] width_minus_1 = width_minus_1_int[LOGWIDTH-1:0];

	// synchronise SCLK, SS, MOSI to fabric clk
	wire sclk_sync, ss_sync, mosi_sync;
	synchroniser SYNC_SCLK (clk, rst, SCLK, sclk_sync);
	synchroniser SYNC_SS (clk, rst, SS, ss_sync);
	synchroniser SYNC_MOSI (clk, rst, MOSI, mosi_sync);

	// detect edges of synchronised SCLK
	reg sclk_prev;
	wire sclk_rising = ~sclk_prev & sclk_sync;
	wire sclk_falling = sclk_prev & ~sclk_sync;
	always @(posedge clk or posedge rst)
		if (rst)
			sclk_prev <= 0;
		else
			sclk_prev <= sclk_sync;

	// capture incoming data bit on rising SCLK edge
	always @(posedge clk or posedge rst)
		if (rst) begin
			bitcount <= 0;
			shiftreg[0] <= 0;
			mosivalid <= 0;
		end else begin
			mosivalid <= 0;
			shiftreg[0] <= mosi_sync;
			if (~ss_sync && sclk_rising) begin
				if (bitcount != width_minus_1) begin
					bitcount <= bitcount + 1;
				end else begin
					bitcount <= 0;
					mosivalid <= 1;
				end
			end else if (ss_sync)
				bitcount <= 0;
		end

	// set up next outgoing data bit on falling SCLK edge or SS high
	always @(posedge clk or posedge rst)
		if (rst)
			shiftreg[WIDTH:1] <= 0;
		else if (ss_sync || sclk_falling) begin
			if (ss_sync || ((|bitcount) == 0)) begin
				if (misovalid)
					shiftreg[WIDTH:1] <= misodata;
			end else
				shiftreg[WIDTH:1] <= shiftreg[WIDTH-1:0];
		end

endmodule

(* keep_hierarchy *)
module synchroniser (
	input clk, rst,
	input d,
	output q
	);

	(* keep *) reg [1:0] dff;
	assign q = dff[0];
	always @(posedge clk or posedge rst)
		if (rst)
			dff <= 0;
		else
			dff <= {d,dff[1]};
endmodule
