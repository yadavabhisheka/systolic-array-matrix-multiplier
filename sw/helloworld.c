#include <stdio.h>
#include "platform.h"
#include "xil_printf.h"
#include "sleep.h"

int main()
{
    init_platform();
    int count = 0;

    while (1) {
        xil_printf("Hello World [%d] from ZedBoard!\r\n", count++);
        sleep(2);
    }

    cleanup_platform();
    return 0;
}