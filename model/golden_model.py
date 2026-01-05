#!/usr/bin/env python3
"""
TinyTPU Golden Model
用于生成参考结果，验证 RTL 正确性
"""

import numpy as np
from typing import List


class PE:
    """Processing Element 黄金模型"""
    
    def __init__(self):
        self.weight = 0
        self.accumulator = 0
    
    def reset(self):
        self.weight = 0
        self.accumulator = 0
    
    def load_weight(self, weight: int):
        self.weight = np.clip(weight, -128, 127)
    
    def mac(self, activation: int, psum_in: int = 0) -> int:
        activation = np.clip(activation, -128, 127)
        self.accumulator = psum_in + self.weight * int(activation)
        return self.accumulator


def matmul_golden(weights: np.ndarray, activations: np.ndarray) -> np.ndarray:
    """矩阵乘法黄金模型"""
    return np.matmul(activations.astype(np.int32), weights.astype(np.int32))


def test_pe():
    """测试 PE 黄金模型"""
    print("=" * 50)
    print("PE 黄金模型测试")
    print("=" * 50)
    
    pe = PE()
    test_cases = [
        (3, 4, 0, 12),
        (3, 4, 10, 22),
        (-5, 6, 0, -30),
        (7, -8, 0, -56),
        (-3, -4, 0, 12),
        (127, 127, 0, 16129),
        (-128, -128, 0, 16384),
    ]
    
    passed = 0
    for weight, activation, psum_in, expected in test_cases:
        pe.reset()
        pe.load_weight(weight)
        result = pe.mac(activation, psum_in)
        
        status = "PASS" if result == expected else "FAIL"
        print(f"[{status}] {weight} × {activation} + {psum_in} = {result}")
        if result == expected:
            passed += 1
    
    print(f"\n总计: {passed}/{len(test_cases)} 通过")
    return passed == len(test_cases)


def generate_test_vectors(num_tests: int = 10) -> List[dict]:
    """生成随机测试向量"""
    np.random.seed(42)
    vectors = []
    for _ in range(num_tests):
        w = int(np.random.randint(-128, 128))
        a = int(np.random.randint(-128, 128))
        p = int(np.random.randint(-1000000, 1000000))
        vectors.append({
            'weight': w, 'activation': a,
            'psum_in': p, 'expected': w * a + p
        })
    return vectors


if __name__ == "__main__":
    print("TinyTPU Golden Model\n")
    test_pe()
    
    print("\n" + "=" * 50)
    print("生成测试向量")
    print("=" * 50)
    vectors = generate_test_vectors(5)
    for i, v in enumerate(vectors):
        print(f"[{i}] w={v['weight']:4d}, a={v['activation']:4d}, "
              f"psum={v['psum_in']:10d} => {v['expected']}")
