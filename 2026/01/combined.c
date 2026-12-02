#include <stdio.h>
#include <stddef.h>
#include <stdlib.h>
#include <unistd.h>
#include <fcntl.h>


int main(int argc, char **argv) {
	int map[1000] = {0};
	static char buf[1 << 16];

	int f = open(argc > 1 ? argv[1] : "input.txt", O_RDONLY);
	ssize_t n = read(f, buf, sizeof buf);
	close(f);

	for (ssize_t i = 0; i + 3 <= n; i += 4) {
		map[(buf[i] - '0') * 100 + (buf[i + 1] - '0')* 10 + (buf[i + 2] - '0')] += 1;
	}

	// part 1: the three most frequent ids
	int val_max[3] = {0};
	int idx_max[3] = {0};
	// part 2: the three least frequent ids that occur at all
	int val_min[3] = {0};
	int idx_min[3] = {0};

	for (int i = 0; i < 1000; i++) {
		int val = map[i];

		if (val >= val_max[2]) {
			if (val > val_max[2]) {
				val_max[2] = val;
				idx_max[2] = i;
			}
			for (int j = 2; j > 0; j--) {
				if (val_max[j] > val_max[j - 1]) {
					int val_tmp = val_max[j - 1];
					int idx_tmp = idx_max[j - 1];
					val_max[j - 1] = val_max[j];
					idx_max[j - 1] = idx_max[j];
					val_max[j] = val_tmp;
					idx_max[j] = idx_tmp;
				}
			}
		}

		if (val == 0) continue;
		if (val > val_min[2] && val_min[2] != 0) {
			continue;
		}
		if (val < val_min[2] || val_min[2] == 0) {
			val_min[2] = val;
			idx_min[2] = i;
		}
		for (int j = 2; j > 0; j--) {
			if (val_min[j] < val_min[j - 1] || val_min[j - 1] == 0) {
				int val_tmp = val_min[j - 1];
				int idx_tmp = idx_min[j - 1];
				val_min[j - 1] = val_min[j];
				idx_min[j - 1] = idx_min[j];
				val_min[j] = val_tmp;
				idx_min[j] = idx_tmp;
			}
		}
	}

	printf("p1: %d\np2: %d\n",
		idx_max[0] * idx_max[1] * idx_max[2],
		idx_min[0] * idx_min[1] * idx_min[2]);


	return 0;
}
