
colors = "roygbv"
pattern = colors * 3

matrix = {}

for idx, start in enumerate(colors):
    matrix[start] = {}
    for end in colors:
        matrix[start][end] = pattern[idx + 1:].find(end) + 1


with open('input.txt') as f:
    program = f.read()

total_counts = {}
for c in colors:
    total_counts[c] = 0
total_length = 0

prev = 'r'
for p in program.strip():
    total_counts[p] += 1
    total_length += matrix[prev][p]
    prev = p

print("p1: ", total_length)

max_length = 0

prev = 'r'

total_counts = {c: n for c, n in total_counts.items() if n > 0}

while len(total_counts) > 0:
    opt_next = max(total_counts, key=lambda c: matrix[prev][c])
    dist = matrix[prev][opt_next]
    max_length += dist
    total_counts[opt_next] -= 1
    if total_counts[opt_next] == 0:
        total_counts.pop(opt_next)
    prev = opt_next

print("p2: ", max_length)
