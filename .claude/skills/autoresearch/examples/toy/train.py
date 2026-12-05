"""에이전트가 고치는 파일. 모델·학습률·특성 무엇이든 바꿔도 된다.
마지막에 'val_mse: 값' 한 줄만 찍으면 ar.py 가 읽는다."""
import time

from prepare import TIME_BUDGET, TRAIN, evaluate

DEGREE = 3   # 다항식 차수
LR = 0.01    # 학습률


def feats(x):
    return [x ** k for k in range(DEGREE + 1)]


w = [0.0] * (DEGREE + 1)
t0 = time.time()
steps = 0
while time.time() - t0 < TIME_BUDGET:
    for x, y in TRAIN:
        f = feats(x)
        err = sum(wi * fi for wi, fi in zip(w, f)) - y
        w = [wi - LR * err * fi for wi, fi in zip(w, f)]
    steps += 1

mse = evaluate(lambda x: sum(wi * fi for wi, fi in zip(w, feats(x))))
print("---")
print(f"val_mse: {mse:.6f}")
print(f"epochs: {steps}")
