/* demo.c —— 可在 v2.1 RV32IM 单周期 CPU 上运行的裸机 C 示例 */
int poly(int a, int b) {
    return a * b + a / 3;
}

int main(void) {
    int arr[5] = { 9, -3, 7, 1, 5 };
    int i, j, t;

    for (i = 0; i < 4; i++) {
        for (j = 0; j < 4 - i; j++) {
            if (arr[j] > arr[j + 1]) {
                t = arr[j];
                arr[j] = arr[j + 1];
                arr[j + 1] = t;
            }
        }
    }

    /* 排序后为 {-3, 1, 5, 7, 9}，返回 poly(9, 7) = 63 + 3 = 66 (0x42) */
    return poly(arr[4], arr[3]);
}
