import heapq
import sys

ids = list(map(lambda idx: [idx, 0], range(1000)))

for line in sys.stdin.readlines():
    idx = int(line)
    ids[idx][1] += 1

top_k = list(map(lambda x: x[0], heapq.nlargest(3, ids, key=lambda e: e[1])))

print(top_k[0] * top_k[1] * top_k[2])
