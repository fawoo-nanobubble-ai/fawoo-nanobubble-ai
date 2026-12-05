"""채점기(고정). 에이전트는 이 파일을 고치지 않는다 — ar.py 가 해시로 막는다.

가짜(합성) 데이터다. 실제 측정값이 아니다. 루프가 도는지 확인하는 연습용.
y = sin(2.5x) + 0.3x + 잡음, x ∈ [-2, 2]
"""
import math
import random

TIME_BUDGET = 5.0  # 초. 원본의 5분을 연습용으로 줄인 값

_rng = random.Random(1234)


def _make(n):
    xs = [_rng.uniform(-2, 2) for _ in range(n)]
    return [(x, math.sin(2.5 * x) + 0.3 * x + _rng.gauss(0, 0.1)) for x in xs]


TRAIN = _make(400)
VAL = _make(200)


def evaluate(predict):
    """검증 MSE(평균제곱오차). 낮을수록 좋다."""
    return sum((predict(x) - y) ** 2 for x, y in VAL) / len(VAL)
