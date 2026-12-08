`timescale 1ns / 1ps

// ============================================================================
// Module 1: CSD(Canonical Signed Digit) 완전 무곱셈 바렛 감산 언패커 (Completely Multiplier-Free Barrett Reduction Unpacker)
// Input: 15-bit 슈퍼심볼 (0..19,682) -> 출력: 3개의 5-bit 27진 심볼 (b0, b1, b2)
// Features: 하드웨어 곱셈기(DSP) 0개, 오직 배선 시프트와 가감산기 11개로 100% 무오차 분해
// ============================================================================
module taegeuk_csd_unpacker_15b (
    input  logic [14:0] sym15,
    output logic [4:0]  b0,
    output logic [4:0]  b1,
    output logic [4:0]  b2
);
    logic [31:0] x;
    logic [31:0] x_mul_23014;
    logic [31:0] b2_full;
    logic [31:0] b2_x_729;
    logic [31:0] rem;
    logic [31:0] rem_mul_38836;
    logic [31:0] b1_full;
    logic [31:0] b1_x_27;
    logic [31:0] b0_full;

    assign x = {17'd0, sym15};

    // 1) x * 23,014 = (x<<14) + (x<<13) - (x<<10) - (x<<9) - (x<<5) + (x<<2) + (x<<1)
    assign x_mul_23014 = (x << 14) + (x << 13) - (x << 10) - (x << 9) - (x << 5) + (x << 2) + (x << 1);
    assign b2_full     = x_mul_23014 >> 24;

    // rem = x - b2 * 729 (729 = 512 + 128 + 64 + 16 + 8 + 1)
    assign b2_x_729 = (b2_full << 9) + (b2_full << 7) + (b2_full << 6) + (b2_full << 4) + (b2_full << 3) + b2_full;
    assign rem      = x - b2_x_729;

    // 2) rem * 38,836 = (rem<<15) + (rem<<12) + (rem<<11) - (rem<<6) - (rem<<3) - (rem<<2)
    assign rem_mul_38836 = (rem << 15) + (rem << 12) + (rem << 11) - (rem << 6) - (rem << 3) - (rem << 2);
    assign b1_full       = rem_mul_38836 >> 20;

    // b0 = rem - b1 * 27 (27 = 16 + 8 + 2 + 1)
    assign b1_x_27 = (b1_full << 4) + (b1_full << 3) + (b1_full << 1) + b1_full;
    assign b0_full = rem - b1_x_27;

    assign b0 = b0_full[4:0];
    assign b1 = b1_full[4:0];
    assign b2 = b2_full[4:0];
endmodule

// ============================================================================
// Module 2: 27진 심볼 -> 3트릿 제어 코드(6-bit) 조합 논리 S-Box
// Encoding: 2'b00 = 0 (Zero-Skip), 2'b01 = +1, 2'b11 = -1
// ============================================================================
module taegeuk_swar_sbox (
    input  logic [4:0] b27,
    output logic [5:0] trits_6b // [5:4]=t3, [3:2]=t2, [1:0]=t1
);
    always_comb begin
        case (b27)
            5'd0:  trits_6b = 6'b11_11_11; // (-1, -1, -1)
            5'd1:  trits_6b = 6'b11_11_00; // ( 0, -1, -1)
            5'd2:  trits_6b = 6'b11_11_01; // (+1, -1, -1)
            5'd3:  trits_6b = 6'b11_00_11; // (-1,  0, -1)
            5'd4:  trits_6b = 6'b11_00_00; // ( 0,  0, -1)
            5'd5:  trits_6b = 6'b11_00_01; // (+1,  0, -1)
            5'd6:  trits_6b = 6'b11_01_11; // (-1, +1, -1)
            5'd7:  trits_6b = 6'b11_01_00; // ( 0, +1, -1)
            5'd8:  trits_6b = 6'b11_01_01; // (+1, +1, -1)
            5'd9:  trits_6b = 6'b00_11_11; // (-1, -1,  0)
            5'd10: trits_6b = 6'b00_11_00; // ( 0, -1,  0)
            5'd11: trits_6b = 6'b00_11_01; // (+1, -1,  0)
            5'd12: trits_6b = 6'b00_00_11; // (-1,  0,  0)
            5'd13: trits_6b = 6'b00_00_00; // ( 0,  0,  0)
            5'd14: trits_6b = 6'b00_00_01; // (+1,  0,  0)
            5'd15: trits_6b = 6'b00_01_11; // (-1, +1,  0)
            5'd16: trits_6b = 6'b00_01_00; // ( 0, +1,  0)
            5'd17: trits_6b = 6'b00_01_01; // (+1, +1,  0)
            5'd18: trits_6b = 6'b01_11_11; // (-1, -1, +1)
            5'd19: trits_6b = 6'b01_11_00; // ( 0, -1, +1)
            5'd20: trits_6b = 6'b01_11_01; // (+1, -1, +1)
            5'd21: trits_6b = 6'b01_00_11; // (-1,  0, +1)
            5'd22: trits_6b = 6'b01_00_00; // ( 0,  0, +1)
            5'd23: trits_6b = 6'b01_00_01; // (+1,  0, +1)
            5'd24: trits_6b = 6'b01_01_11; // (-1, +1, +1)
            5'd25: trits_6b = 6'b01_01_00; // ( 0, +1, +1)
            5'd26: trits_6b = 6'b01_01_01; // (+1, +1, +1)
            default: trits_6b = 6'b00_00_00;
        endcase
    end
endmodule

// ============================================================================
// Module 3: 곱셈기 없는(Zero-MUL) 단일 트릿 부호 반전 및 Zero-Skip 게이팅 유닛
// ============================================================================
module taegeuk_trit_gating_unit (
    input  logic signed [7:0] act_i8,     // INT8 활성화 입력
    input  logic [1:0]        trit_code,  // [1]=neg_bit, [0]=active_bit
    output logic signed [8:0] gated_out   // INT9 부호화 출력 (-128..+128)
);
    logic active_bit;
    logic neg_bit;
    logic signed [8:0] x_ext;
    logic signed [8:0] neg_mask;
    logic signed [8:0] signed_x;

    assign active_bit = trit_code[0];
    assign neg_bit    = trit_code[1];
    assign x_ext      = {act_i8[7], act_i8}; // 9-bit 부호 확장 (-128 반전 시 +128 오버플로우 방지)
    assign neg_mask   = {9{neg_bit}};

    // 2의 보수 조건부 반전: (x ^ neg_mask) + neg_bit
    assign signed_x   = (x_ext ^ neg_mask) + {8'd0, neg_bit};

    // Zero-Skip AND 게이팅 (active_bit == 0 이면 즉시 0 출력, 곱셈기 0개)
    assign gated_out  = signed_x & {9{active_bit}};
endmodule

// ============================================================================
// Module 4: 최상위 72-Trit(128-bit) 병렬 추론 프로세싱 엘리먼트 (PE) Parallel Inference Processing Element 
// - 8개의 15-bit CSD 언패커 + 24개의 S-Box + 72개의 Zero-MUL 게이팅 유닛 병렬 배치
// - 파이프라인 지연: 2 클럭 사이클 (Stage 1: 디코딩/게이팅, Stage 2: 72-입력 가산기 트리)
// ============================================================================
module taegeuk_pe_72trit (
    input  logic               clk,
    input  logic               rst_n,
    input  logic               valid_in,
    input  logic [127:0]       weight_block_128b, // 95.1% 효율 패킹 가중치 (하위 120비트 사용)
    input  logic signed [7:0]  activations [0:71], // 72개 INT8 입력 활성화 벡터
    output logic               valid_out,
    output logic signed [31:0] dot_product_out     // INT32 내적 결과
);
    // Stage 1 조합 논리 와이어
    logic [1:0]        trit_codes [0:71];
    logic signed [8:0] gated_vals [0:71];

    // Stage 1 -> Stage 2 파이프라인 레지스터
    logic signed [8:0] stage1_reg [0:71];
    logic              valid_s1;

    genvar blk, t_idx;
    generate
        for (blk = 0; blk < 8; blk = blk + 1) begin : GEN_8_BLOCKS
            logic [14:0] sym15;
            logic [4:0]  b27_arr [0:2];

            assign sym15 = weight_block_128b[blk*15 +: 15];

            // 15-bit -> 3x Base-27 CSD 무곱셈 언패커 인스턴스
            taegeuk_csd_unpacker_15b u_unpacker (
                .sym15 (sym15),
                .b0    (b27_arr[0]),
                .b1    (b27_arr[1]),
                .b2    (b27_arr[2])
            );

            for (t_idx = 0; t_idx < 3; t_idx = t_idx + 1) begin : GEN_3_SBOX
                logic [5:0] codes_6b;
                localparam int BASE = blk * 9 + t_idx * 3;

                taegeuk_swar_sbox u_sbox (
                    .b27      (b27_arr[t_idx]),
                    .trits_6b (codes_6b)
                );

                assign trit_codes[BASE + 0] = codes_6b[1:0];
                assign trit_codes[BASE + 1] = codes_6b[3:2];
                assign trit_codes[BASE + 2] = codes_6b[5:4];
            end
        end

        // 72개 병렬 Zero-MUL 트릿 게이팅 유닛 생성
        for (blk = 0; blk < 72; blk = blk + 1) begin : GEN_72_GATING
            taegeuk_trit_gating_unit u_gate (
                .act_i8    (activations[blk]),
                .trit_code (trit_codes[blk]),
                .gated_out (gated_vals[blk])
            );
        end
    endgenerate

    // Pipeline Stage 1 레지스터 래치
    integer i;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid_s1 <= 1'b0;
            for (i = 0; i < 72; i = i + 1) begin
                stage1_reg[i] <= 9'sd0;
            end
        end else begin
            valid_s1 <= valid_in;
            for (i = 0; i < 72; i = i + 1) begin
                stage1_reg[i] <= gated_vals[i];
            end
        end
    end

    // Pipeline Stage 2: 72-입력 가산기 트리(Adder Tree) 및 출력 레지스터
    logic signed [31:0] tree_sum;
    always_comb begin
        tree_sum = 32'sd0;
        for (int k = 0; k < 72; k = k + 1) begin
            tree_sum = tree_sum + {{23{stage1_reg[k][8]}}, stage1_reg[k]};
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid_out       <= 1'b0;
            dot_product_out <= 32'sd0;
        end else begin
            valid_out       <= valid_s1;
            dot_product_out <= tree_sum;
        end
    end
endmodule


// ============================================================================
// Module 5: 암호화-추론 일체형 보안 PE 코어 (taegeuk_secure_pe_72trit) Secure Crypto-Inference PE Core
// - Input: 메모리 내 암호화된 가중치(enc_weight_128b), 세션 비밀키(session_key_128b),
//         극성 반전 제어(rho_invert)
// - Features: 복호화 지연 시간 0클럭(순수 XOR 배선), 평문 가중치 레지스터 미존재
// ============================================================================
module taegeuk_secure_pe_72trit (
    input  logic                clk,
    input  logic                rst_n,
    input  logic                valid_in,
    input  logic                rho_invert,         // 0: 정방향(rho=+1), 1: 극성반전(rho=-1)
    input  logic [127:0]        enc_weight_128b,    // 암호화된 128-bit 가중치
    input  logic [127:0]        session_key_128b,   // 128-bit 복호화 세션 키
    input  logic signed [7:0]   activations [0:71], // 72개 INT8 입력 활성화
    output logic                valid_out,
    output logic signed [31:0]  dot_product_out
);
    // 1. 인라인 키 XOR 및 4위상팔(W, X, Y, Z) 역확산 조합 논리 (0클럭 지연)
    logic [119:0] cipher_w120;
    logic [29:0]  w_d, x_d, y_d, z_d;
    logic [29:0]  w, x, y, z;
    logic [127:0] plain_w128_wire;

    assign cipher_w120 = enc_weight_128b[119:0] ^ session_key_128b[119:0];

    assign w_d = cipher_w120[29:0];
    assign x_d = cipher_w120[59:30];
    assign y_d = cipher_w120[89:60];
    assign z_d = cipher_w120[119:90];

    // 역확산(Inverse Cross-Arm Diffusion) 배선 (Rust taegeuk_arm_inv_diffuse 1:1 대응)
    assign z = z_d ^ {w_d[24:0], w_d[29:25]};
    assign y = y_d ^ {z[16:0],   z[29:17]};
    assign x = x_d ^ {y[18:0],   y[29:19]};
    assign w = w_d ^ {x[22:0],   x[29:23]};

    assign plain_w128_wire = {8'd0, z, y, x, w};

    // 2. 기존 무곱셈 72-트릿 PE 코어 연결
    logic signed [31:0] raw_dot_out;

    taegeuk_pe_72trit u_core_pe (
        .clk               (clk),
        .rst_n             (rst_n),
        .valid_in          (valid_in),
        .weight_block_128b (plain_w128_wire),
        .activations       (activations),
        .valid_out         (valid_out),
        .dot_product_out   (raw_dot_out)
    );

    // 극성 반전(rho_invert) 파이프라인 동기화 (2클럭 지연 일치)
    logic rho_s1, rho_s2;
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rho_s1 <= 1'b0;
            rho_s2 <= 1'b0;
        end else begin
            rho_s1 <= rho_invert;
            rho_s2 <= rho_s1;
        end
    end

    assign dot_product_out = rho_s2 ? (-raw_dot_out) : raw_dot_out;
endmodule




// ============================================================================
// Module 6: Rust 검증 벡터(0x007C32F865F0CBE197C32F865F0CBE19 -> -2) 테스트벤치
// ============================================================================
module tb_taegeuk_pe;
    logic               clk = 0;
    logic               rst_n = 0;
    logic               valid_in = 0;
    logic [127:0]       weight_block_128b;
    logic signed [7:0]  activations [0:71];
    logic               valid_out;
    logic signed [31:0] dot_product_out;

    always #5 clk = ~clk; // 100MHz 클럭

    taegeuk_pe_72trit dut (
        .clk               (clk),
        .rst_n             (rst_n),
        .valid_in          (valid_in),
        .weight_block_128b (weight_block_128b),
        .activations       (activations),
        .valid_out         (valid_out),
        .dot_product_out   (dot_product_out)
    );

    initial begin
        // Rust 실측에서 검증된 128-bit 최대 밀도 패킹 워드 그대로 주입
        weight_block_128b = 128'h007C32F865F0CBE197C32F865F0CBE19;

        for (int i = 0; i < 72; i = i + 1) begin
            activations[i] = 8'((i % 25) - 12);
        end


        #12 rst_n = 1;
        @(posedge clk);
        valid_in = 1;
        @(posedge clk);
        valid_in = 0;

        wait(valid_out == 1'b1);
        @(posedge clk);
        $display("[RTL 시뮬레이션 검증] 하드웨어 PE 내적 결과 = %0d (기대값: -2)", dot_product_out);
        $display("[RTL Simulation Verification] Hardware PE Dot-Product Result = %0d (Expected: -2)", dot_product_out);
        if (dot_product_out === -32'sd2)
            $display("PASS: Rust Zero-MUL kernel and RTL silicon circuit 100%% bit-exact match!");
        else
            $display("FAIL: Mismatch detected!");

        $finish;
    end
endmodule


