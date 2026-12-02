
colors = "roygbv"
pattern = colors * 3

matrix = {}

for idx, start in enumerate(colors):
    matrix[start] = {}
    for end in colors:
        matrix[start][end] = pattern[idx + 1:].find(end) + 1


with open('input.txt') as f:
    program = f.read()

total_length = 0

prev = 'r'
for p in program.strip():
    total_length += matrix[prev][p]
    prev = p

print(total_length)
