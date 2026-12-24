`ifndef COMPUTE_TXN_SV
`define COMPUTE_TXN_SV
import accelerator_pkg::*;
class compute_txn;
//rand
    rand logic signed[7:0] A[4][4];
    rand logic signed[7:0] B[4][4];

    rand dim_t valid_m;
    rand dim_t valid_n;
    rand dim_t valid_k;

    rand bit rd_bank;
    rand logic [7:0]a_tile_id;
    rand logic [7:0]b_tile_id;
    rand logic [4:0]c_tile_id;

    rand bit clear_accum;
    rand bit is_last_k;
    rand bit relu_enable;
//not_rand
        string tag = "RAND";
        logic [127:0]A_packed;
        logic [127:0]B_packed;
        acc_t actual_c[4][4];

//constraint 
constraint valid_check{
    valid_m inside {[3'd1:3'd4]};
    valid_n inside {[3'd1:3'd4]};
    valid_k inside {[3'd1:3'd4]};
}

//method_new
function new(string tag = "RAND");
    this.tag = tag;
    for(int r=0;r<4; r++)begin
        for(int c=0;c<4;c++)begin
            A[r][c] = 8'sd0;
            B[r][c] = 8'sd0;
            actual_c[r][c] = 32'sd0;
        end
    end
    A_packed = '0;
    B_packed = '0;    
endfunction

function logic[127:0] pack_a();
    logic [127:0]vec = '0;
    for(int r=0; r<4; r++)begin
        for(int c=0; c<4; c++)begin
            vec[((r*4+c)*8)+:8] = A[r][c];
        end
    end
    return vec;
endfunction


function logic[127:0] pack_b();
    logic [127:0]vec = '0;
    for(int r=0; r<4; r++)begin
        for(int c=0; c<4; c++)begin
            vec[((r*4+c)*8)+:8] = B[r][c];
        end
    end
    return vec;
endfunction

function void pack_all();
    A_packed = pack_a();
    B_packed = pack_b();    
endfunction

function void post_randomize();
    pack_all();
endfunction

function compute_txn copy();
    compute_txn tr = new(this.tag);
    tr.A = this.A;
    tr.B = this.B;
    tr.actual_c = this.actual_c;
    tr.A_packed = this.A_packed;
    tr.B_packed = this.B_packed;
    tr.valid_m = this.valid_m;
    tr.valid_n = this.valid_n;
    tr.valid_k = this.valid_k;
    tr.rd_bank = this.rd_bank; 
    tr.a_tile_id = this.a_tile_id; 
    tr.b_tile_id = this.b_tile_id;
    tr.c_tile_id = this.c_tile_id;

    tr.clear_accum = this.clear_accum;
    tr.is_last_k = this.is_last_k;
    tr.relu_enable = this.relu_enable;

    return tr;
    
endfunction

function void display(string prefix = "");
    $display("[%0t] %s [%s] bank=%0b a_id=%0d b_id=%0d c_id=%0d | dims=(%0dx%0dx%0d) | clr=%0b last_k=%0b relu=%0b",
             $time, prefix, tag, rd_bank, a_tile_id, b_tile_id, c_tile_id,
             valid_m, valid_k, valid_n, clear_accum, is_last_k, relu_enable);
endfunction

endclass

`endif //COMPUTE_TXN_SV