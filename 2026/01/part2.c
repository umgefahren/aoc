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


	int val_top[3] = {0};
	int idx_top[3] = {0};

	for (int i = 0; i < 1000; i++) {
		int val = map[i];
		if (val == 0) continue;
		if (val > val_top[2] && val_top[2] != 0) {
			continue;
		}
		if (val < val_top[2] || val_top[2] == 0) {
			val_top[2] = val;
			idx_top[2] = i;
		}
		for (int j = 2; j > 0; j--) {
			if (val_top[j] < val_top[j - 1] || val_top[j - 1] == 0) {
				int val_tmp = val_top[j - 1];
				int idx_tmp = idx_top[j - 1];
				val_top[j - 1] = val_top[j];
				idx_top[j - 1] = idx_top[j];
				val_top[j] = val_tmp;
				idx_top[j] = idx_tmp;
			}
		}
	}

	printf("p2: %d\n",idx_top[0] * idx_top[1] * idx_top[2]);


	return 0;
}
