#include "matrix.hpp"
#include "matmul.hpp"
#include <iostream>


void printMatrix(const Matrix<std::int32_t>& C) {
    for (std::size_t i = 0; i < C.rows(); i++) {
        for (std::size_t j = 0; j < C.cols(); j++) {
            std::cout << C(i, j) << "\t";
        }
        std::cout << "\n";
    }
}


void printStats(const MatmulStats& stats) {
    std::cout << "\nmultiplications: " << stats.multiplications << "\n";
    std::cout << "additions:       " << stats.additions << "\n";
    std::cout << "macs:            " << stats.macs << "\n";
    std::cout << "primitive_ops:   " << stats.primitive_ops << "\n";
}

int main() {

    
    Matrix<std::int8_t> A(2, 3);

    A(0,0) = 1;
    A(0,1) = 2;
    A(0,2) = 3;

    A(1,0) = 4;
    A(1,1) = 5;
    A(1,2) = 6;


    
    Matrix<std::int8_t> W(3, 4);

    W(0,0) = 7;
    W(0,1) = 8;
    W(0,2) = 9;
    W(0,3) = 10;

    W(1,0) = 11;
    W(1,1) = 12;
    W(1,2) = 13;
    W(1,3) = 14;

    W(2,0) = 15;
    W(2,1) = 16;
    W(2,2) = 17;
    W(2,3) = 18;


    
    MatmulStats stats{};

    
    Matrix<std::int32_t> C = matmul(A, W, &stats);


    
    std::cout << "Result Matrix C (2 x 4):\n";
    printMatrix(C);

    
    printStats(stats);

    return 0;
}