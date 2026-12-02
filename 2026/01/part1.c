#include <stdio.h>
#include <stddef.h>
#include <stdlib.h>
#include <unistd.h>


int main() {
	int map[1000] = {0};
	for (int i = 0; i < 1000; i++) {
		map[i] = 0;
	}
	char buf[4] = {0};

	while (read(STDIN_FILENO, buf, 4)) {
		buf[3] = '\0';
		int idx = atoi(buf);
		map[idx] += 1;
	}

	int val_top[3] = {0};
	int idx_top[3] = {0};

	for (int i = 0; i < 1000; i++) {
		int val = map[i];
		if (val < val_top[2]) {
			continue;
		}
		if (val > val_top[2]) {
			val_top[2] = val;
			idx_top[2] = i;
		}
		for (int j = 2; j > 0; j--) {
			if (val_top[j] > val_top[j - 1]) {
				int val_tmp = val_top[j - 1];
				int idx_tmp = idx_top[j - 1];
				val_top[j - 1] = val_top[j];
				idx_top[j - 1] = idx_top[j];
				val_top[j] = val_tmp;
				idx_top[j] = idx_tmp;
			}
		}
	}

	printf("p1: %d\n",idx_top[0] * idx_top[1] * idx_top[2]);


	return 0;
}
